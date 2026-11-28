class_name Kingdom
extends Node
## Rules of the running map: income, peaceful time, den growth, fog of war, player actions
## (build, recruit, upgrade, bounties, explore flags), rewards, victory and defeat.
## Every player action returns the message to show (the HUD toasts it).

signal finished(won: bool, text: String)

## Node the entities live in (y-sorted world).
var world: Node2D
## Terrain renderer (WorldMap.build); new buildings wear the ground around them. May be null.
var terrain: Terrain = null
var castle: Building
var started: bool = false
var _income: float = 0.0
var _growth_timer: float = -1.0
var _fog_timer: float = 0.0
var _was_peaceful: bool = true
## Where the last "under attack" alert happened (Tab jumps there), INF = none yet.
var last_alert_pos: Vector2 = Vector2(INF, INF)
## Building instance id -> game time of its last alert (throttled per building).
var _alert_times: Dictionary = {}
const ALERT_INTERVAL := 15.0
## Raid waves (map info "raids"): game time of the next raid and how many came so far.
var _next_raid: float = -1.0
var _raids_sent: int = 0
var _raid_warned: bool = false


func setup(world_node: Node2D, castle_building: Building) -> Kingdom:
	world = world_node
	castle = castle_building
	return self


func start() -> void:
	started = true
	# Maps that show their dens from the start also show the land around them.
	for n in get_tree().get_nodes_in_group("lairs"):
		var d := n as Building
		if d.discovered:
			Game.fog.reveal(d.global_position, 260.0)
	update_fog()


func _process(delta: float) -> void:
	if not started or Game.over:
		return
	Game.elapsed += delta

	# Income from the castle (by level) and any other finished building with income.
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.is_ready():
			_income += delta * float(b.stats.get("income", 0))
	if _income >= 1.0:
		var whole := int(_income)
		_income -= whole
		Game.add_gold(whole)
		Game.stats["income"] += whole

	var peaceful := Game.grace_remaining() > 0.0
	if _was_peaceful and not peaceful:
		Game.say("The monsters are on the move!")
	_was_peaceful = peaceful
	# Waiting is punished: every DEN_GROWTH_INTERVAL all dens spawn one level higher.
	var interval := float(Game.map_value("den_growth_interval", Config.DEN_GROWTH_INTERVAL))
	if _growth_timer < 0.0:
		_growth_timer = interval
	if not peaceful and dens_left() > 0 and Game.den_growth < int(Game.map_value("den_growth_cap", Config.DEN_GROWTH_CAP)):
		_growth_timer -= delta
		if _growth_timer <= 0.0:
			_growth_timer = interval
			Game.den_growth += 1
			Game.say("The monster lairs grow stronger!")

	_update_raids()
	_update_towers(delta)

	_fog_timer -= delta
	if _fog_timer <= 0.0:
		_fog_timer = Config.FOG_UPDATE
		update_fog()

	if dens_left() == 0:
		finish(true)


## Raid waves from map info "raids": {"first": s, "interval": s, "size": n, "growth": n per raid,
## "level": monster level, "level_growth": levels per raid}. A pack spawns at a random den (extra to its normal monsters) and
## marches on the town; it is announced RAID_WARNING seconds ahead with its direction.
const RAID_WARNING := 10.0


func _update_raids() -> void:
	var raids: Dictionary = Game.map_value("raids", {})
	if raids.is_empty() or dens_left() == 0:
		return
	if _next_raid < 0.0:
		_next_raid = float(raids["first"])
	var den := _raid_den()
	if den == null:
		return
	var size := int(raids["size"]) + int(raids.get("growth", 0)) * _raids_sent
	if not _raid_warned and Game.elapsed >= _next_raid - RAID_WARNING:
		_raid_warned = true
		Game.say("A pack of %d %s is gathering in the %s!" % [size, den.spawns_text(), _direction(den.global_position)])
	if Game.elapsed >= _next_raid:
		# Raids escalate until the dens are gone: level_growth levels per raid sent.
		var lvl := int(raids.get("level", 1)) + int(float(raids.get("level_growth", 0.0)) * _raids_sent) + Game.den_growth
		for i in size:
			var m := den.spawn_monster(lvl)
			m.den = null  # not counted against the den's own monsters
			m.raider = true
		_raids_sent += 1
		_raid_warned = false
		_next_raid = Game.elapsed + float(raids["interval"])
		Game.say("Monsters are raiding the town!")


## Guard towers shoot the nearest visible monster in range on their cooldown.
var _tower_cooldown: Dictionary = {}


func _update_towers(delta: float) -> void:
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if not b.stats.get("tower", false) or not b.is_ready():
			continue
		var id := b.get_instance_id()
		var cd := float(_tower_cooldown.get(id, 0.0)) - delta
		if cd <= 0.0:
			var tgt: Monster = null
			var best := float(b.stats["range"])
			for m in get_tree().get_nodes_in_group("monsters"):
				var mo := m as Monster
				var d := mo.global_position.distance_to(b.global_position)
				if mo.is_alive() and mo.visible and d < best:
					best = d
					tgt = mo
			if tgt != null:
				cd = float(b.stats["cooldown"])
				Projectile.launch(world, b.global_position, 70.0, tgt, b, float(b.stats["damage"]), "arrow", Config.ARROW_SPEED)
		_tower_cooldown[id] = maxf(cd, 0.0)


## Seconds until the next raid wave (INF when this map has none).
func seconds_to_raid() -> float:
	if _next_raid < 0.0:
		return INF
	return maxf(0.0, _next_raid - Game.elapsed)


## The den the next raid comes from (stable until it is sent).
func _raid_den() -> Building:
	var dens := get_tree().get_nodes_in_group("lairs")
	if dens.is_empty():
		return null
	return dens[_raids_sent % dens.size()] as Building


## Compass direction of a point as seen from the castle ("north", "south-east", ...).
func _direction(p: Vector2) -> String:
	var d := p - castle.global_position if is_instance_valid(castle) else p
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	return names[(int(roundf(d.angle() / (PI / 4.0))) % 8 + 8) % 8]


func dens_left() -> int:
	return get_tree().get_nodes_in_group("lairs").size()


func dens_found() -> int:
	var n := 0
	for d in get_tree().get_nodes_in_group("lairs"):
		if (d as Building).discovered:
			n += 1
	return n


func hero_capacity() -> int:
	var total := 0
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.is_ready():
			total += b.hero_capacity()
	# Heroes the castle started with don't take guild slots.
	if is_instance_valid(castle):
		total += castle.hero_count()
	return total


# --- Fog of war --------------------------------------------------------------------------

func update_fog() -> void:
	var sources: Array = []
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		sources.append([b.global_position, Config.CASTLE_SIGHT if b.kind == "castle" else Config.BUILDING_SIGHT])
	for n in get_tree().get_nodes_in_group("heroes"):
		sources.append([(n as Node2D).global_position, (n as Hero).sight()])
	# Explore flags reveal nothing by themselves: the land is seen when a hero gets there.
	Game.fog.update(sources)
	# Monsters outside sight are hidden; dens stay visible once discovered.
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		m.visible = Game.fog.is_visible(m.global_position)
	for n in get_tree().get_nodes_in_group("lairs"):
		var d := n as Building
		if not d.discovered and Game.fog.is_visible(d.global_position):
			d.discovered = true
			Game.say("%s found! Select it and add a reward." % d.display_name())
		d.visible = d.discovered


## Can the player see (and so select) this entity right now?
func is_shown(e: Entity) -> bool:
	if e is Monster:
		return e.visible
	if e is Building and (e as Building).is_den():
		return (e as Building).discovered
	return true


# --- Player actions ---------------------------------------------------------------------

## Why `kind` can't be built at `pos`, or "" if it can.
func placement_error(kind: String, pos: Vector2) -> String:
	if not Config.BUILD_ORDER.has(kind):
		return "Unknown building"
	if not Game.unlocked_buildings().has(kind):
		return "You haven't unlocked this building yet"
	var limit := build_blocked(kind)
	if limit != "":
		return limit
	if not in_build_radius(pos):
		return "Too far from your castle"
	if not Game.fog.is_explored(pos):
		return "You can't build in unexplored land"
	if not Game.is_area_free(pos, Building.footprint(kind) + Vector2(10, 10)):
		return "You can't build there"
	# Keep buildings apart so their (tall) sprites don't cover each other.
	# Each building has a lot (meta lot_half, the old plinth width): keep lots apart with a margin.
	var my_half := Building.lot_half(kind)
	for group in ["buildings", "lairs"]:
		for n in get_tree().get_nodes_in_group(group):
			var b := n as Building
			var half := my_half + Building.lot_half(b.kind) + 24.0
			var d := (b.global_position - pos).abs()
			# Extra depth so a building in front doesn't hide the one behind it.
			if d.x / half + d.y / (half * 0.5 + 110.0) < 1.0:
				return "Too close to the %s" % b.display_name()
	return ""


## How many buildings of `kind` stand (or are being built).
func count_of(kind: String) -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("buildings"):
		if (b as Building).kind == kind:
			n += 1
	return n


func is_guild(kind: String) -> bool:
	return Config.BUILDINGS[kind].has("recruits")


## How many guilds of a kind may stand: one, two once the castle reaches
## Config.SECOND_GUILD_CASTLE_LEVEL. Other buildings are not limited.
func guild_limit() -> int:
	var lvl := castle.level if is_instance_valid(castle) else 1
	return 2 if lvl >= Config.SECOND_GUILD_CASTLE_LEVEL else 1


## Why `kind` can't be built at all right now (regardless of the spot), or "".
func build_blocked(kind: String) -> String:
	# Data-driven requirement: "requires_castle" on the building definition.
	var need := int(Config.BUILDINGS[kind].get("requires_castle", 0))
	if need > 0 and (not is_instance_valid(castle) or castle.level < need):
		return "Needs Castle Lv%d" % need
	if not is_guild(kind):
		return ""
	var n := count_of(kind)
	if n >= 2 or (n >= 1 and guild_limit() < 2 and Config.SECOND_GUILD_CASTLE_LEVEL > max_building_level()):
		return "Already built"
	if n >= guild_limit():
		return "Already built (2nd at Castle Lv%d)" % Config.SECOND_GUILD_CASTLE_LEVEL
	return ""


## Cost of the next building of `kind`: a second guild costs more.
func building_cost(kind: String) -> int:
	var base := int(Config.BUILDINGS[kind]["cost"])
	if is_guild(kind) and count_of(kind) >= 1:
		return int(base * Config.SECOND_GUILD_COST_MULT)
	return base


func in_build_radius(pos: Vector2) -> bool:
	if not is_instance_valid(castle):
		return false
	var d := pos - castle.global_position
	d.y /= Config.BUILD_ELLIPSE_Y
	return d.length() <= build_radius()


func build_radius() -> float:
	return Game.layout.build_radius if Game.layout != null else 490.0


func max_building_level() -> int:
	return int(Game.map_value("max_building_level", Config.MAX_BUILDING_LEVEL))


func try_place_building(kind: String, pos: Vector2) -> String:
	if Game.over:
		return "The battle is over"
	var err := placement_error(kind, pos)
	if err != "":
		return err
	var cost := building_cost(kind)
	if Game.gold < cost:
		return "Not enough gold"
	Game.spend(cost)
	var b := Building.new().setup(kind)
	b.position = pos
	world.add_child(b)
	b.start_construction()
	if is_instance_valid(terrain):
		terrain.wear_ground(pos, Building.wear_radius(kind))
	Game.selected = b
	return "Building %s..." % b.display_name()


func try_place_flag(pos: Vector2) -> String:
	if Game.over:
		return "The battle is over"
	if not Game.world_rect.grow(-20.0).has_point(pos):
		return "That's outside your lands"
	if not Game.is_open(Game.cell_of(pos)):
		return "Heroes can't reach that spot"
	if Game.gold < Config.EXPLORE_FLAG_REWARD:
		return "Not enough gold"
	Game.spend(Config.EXPLORE_FLAG_REWARD)
	var f := ExploreFlag.new()
	f.position = pos
	f.bounty = Config.EXPLORE_FLAG_REWARD
	world.add_child(f)
	update_fog()
	return "Explore flag placed (%dg). Click it to raise the reward." % Config.EXPLORE_FLAG_REWARD


## Cost of an action on a target (amount = the chosen bounty), or -1 if it isn't possible.
func action_cost(target: Entity, action: String, amount: int) -> int:
	match action:
		"recruit":
			var b := target as Building
			return int(Config.HEROES[b.recruits()]["cost"])
		"upgrade":
			var b := target as Building
			return Config.upgrade_cost(b.kind, b.level)
		"bounty":
			return amount
		"cancel_train", "cancel_upgrade":
			return 0
	return -1


## Why an action can't be used right now regardless of gold (shown on the button), or "".
func action_blocked(target: Entity, action: String) -> String:
	var b := target as Building
	if b != null and b.constructing:
		return "Building..."
	match action:
		"recruit":
			if b.hero_count() + b.train_queue.size() >= b.hero_capacity():
				return "Guild full"
			if b.train_queue.size() >= 1 + Config.RECRUIT_QUEUE_MAX:
				return "Queue full"
		"cancel_train", "cancel_upgrade":
			return ""
		"upgrade":
			if b.upgrading:
				return "Upgrading..."
			if Config.upgrade_cost(b.kind, b.level) < 0:
				return "Max level"
			if b.level >= max_building_level():
				return "Locked"
			var need := int(Config.building_stats(b.kind, b.level + 1).get("requires_castle", 0))
			if need > 0 and (not is_instance_valid(castle) or castle.level < need):
				return "Needs Castle Lv%d" % need
	return ""


func try_action(target: Entity, action: String, amount: int) -> String:
	if Game.over:
		return "The battle is over"
	if not is_instance_valid(target) or not target.is_alive():
		return "That is no longer there"
	if not target.actions().has(action):
		return "You can't do that here"
	var blocked := action_blocked(target, action)
	if blocked != "":
		return blocked
	if action == "bounty" and not Config.is_bounty_amount(amount):
		return "Invalid amount"
	var cost := action_cost(target, action, amount)
	if cost < 0:
		return "You can't do that here"
	if Game.gold < cost:
		return "Not enough gold"
	Game.spend(cost)
	match action:
		"recruit":
			var guild := target as Building
			var cls := guild.recruits()
			guild.queue_hero(cls)
			var wait := ""
			if guild.upgrading:
				wait = " (after the upgrade)"
			return "Training a %s at the %s%s..." % [Config.HEROES[cls]["name"], guild.display_name(), wait]
		"upgrade":
			var b := target as Building
			b.start_upgrade(cost)
			return "Upgrading the %s to level %d (%d s)..." % [b.display_name(), b.level + 1, int(b.upgrade_total)]
		"cancel_train":
			var b := target as Building
			var cls := b.unqueue_hero()
			if cls == "":
				return "Nobody in training"
			Game.add_gold(int(Config.HEROES[cls]["cost"]))
			return "Training cancelled (refunded %dg)" % int(Config.HEROES[cls]["cost"])
		"cancel_upgrade":
			var b := target as Building
			if not b.upgrading:
				return "No upgrade in progress"
			var refund := b.cancel_upgrade()
			Game.add_gold(refund)
			return "Upgrade cancelled (refunded %dg)" % refund
		"bounty":
			target.bounty += amount
			if target is ExploreFlag:
				return "Explore reward is now %dg" % target.bounty
			return "Bounty is now %dg" % target.bounty
	return ""


func spawn_hero(cls: String, guild: Building) -> Hero:
	var h := Hero.new().setup(cls, guild)
	h.position = guild.door()
	world.add_child(h)
	Game.stats["recruited"] += 1
	return h


# --- Hero needs -------------------------------------------------------------------------

## Tavern: a resting hero pays for drink and bed; the kingdom keeps the tavern's tax.
func rest_at_tavern(hero: Hero, tavern: Building, delta: float) -> void:
	var spend := minf(hero.gold, Config.TAVERN_GOLD_PER_SECOND * delta)
	if spend <= 0.0:
		return
	hero.gold -= spend
	Game.collect_tax(spend, float(tavern.stats["tax"]))
	hero.hp = minf(hero.max_hp, hero.hp + float(tavern.stats["heal_rate"]) * delta)


## The hero buys every gear upgrade it can afford; the kingdom keeps SHOP_TAX %.
func buy_from(hero: Hero, smith: Building) -> void:
	var spent := 0
	if smith.stats.get("shop", "") == "potion":
		var p := hero.next_potion(int(smith.stats["potion_tier"]))
		if not p.is_empty() and hero.potions < Config.POTION_MAX:
			hero.gold -= int(p["cost"])
			hero.potions += 1
			hero.potion_heal = float(p["heal"])
			Game.collect_tax(int(p["cost"]), Config.SHOP_TAX)
			Game.float_text(hero.global_position + Vector2(0, -64), p["name"], Color(0.75, 1.0, 0.8))
		return
	for slot: String in ["weapon", "armor"]:
		var item := hero.next_gear(slot, int(smith.stats["gear_tier"]))
		if item.is_empty():
			continue
		var prev_tier: int = hero.gear[slot]
		var prev: Dictionary = Config.GEAR[slot][prev_tier - 1] if prev_tier > 0 else {}
		hero.gold -= int(item["cost"])
		spent += int(item["cost"])
		hero.gear[slot] = prev_tier + 1
		if slot == "weapon":
			hero.damage += float(item["damage"]) - float(prev.get("damage", 0.0))
		else:
			var gain := float(item["health"]) - float(prev.get("health", 0.0))
			hero.max_hp += gain
			hero.hp += gain
		Game.float_text(hero.global_position + Vector2(0, -64), item["name"], Color(0.75, 0.85, 1.0))
	if spent > 0:
		Game.collect_tax(spent, Config.SHOP_TAX)


func claim_flag(flag: ExploreFlag, hero: Hero) -> void:
	if not is_instance_valid(flag) or not flag.is_alive():
		return
	var amount := flag.bounty
	flag.claim()
	hero.reward(amount, false)
	hero.gain_xp(Config.XP_FLAG)
	Game.say("%s explored the area and earned %dg!" % [hero.hero_name, amount])


# --- Deaths, rewards, end ------------------------------------------------------------------

## Called by Entity right before it dies.
func on_killed(target: Entity, killer: Entity) -> void:
	if target is Monster or (target is Building and (target as Building).is_den()):
		if target is Monster:
			Game.add_gold(Config.KILL_REWARD_KINGDOM)
			Game.stats["monsters_killed"] += 1
		var hero := killer as Hero
		if hero != null and is_instance_valid(hero) and hero.is_alive():
			hero.reward(target.gold_reward + target.bounty, true)
			if target is Monster:
				hero.gain_xp(hero.xp_for_kill((target as Monster).level))
		if target is Building:
			# A den is a big deal: every hero close by learns from it.
			for n in get_tree().get_nodes_in_group("heroes"):
				var h := n as Hero
				if h.is_alive() and h.global_position.distance_to(target.global_position) < Config.XP_SHARE_RADIUS:
					h.gain_xp(Config.XP_DEN)
			if target.bounty > 0:
				Game.say("%s claimed a %dg bounty!" % [hero.hero_name, target.bounty])
		elif target.bounty > 0:
			# Nobody claimed it: the unclaimed bounty goes back to the treasury.
			Game.add_gold(target.bounty)
		# Gold a bandit stole goes to its killer, else back to the treasury.
		var loot := (target as Monster).carried_gold if target is Monster else 0
		if loot > 0:
			if hero != null and is_instance_valid(hero) and hero.is_alive():
				hero.gold += loot
			else:
				Game.add_gold(loot)
		if target is Building:
			var left := dens_left() - 1
			Game.say("%s destroyed!" % target.display_name() + (" %d left." % left if left > 0 else ""))
	elif target is Hero:
		Game.stats["hero_deaths"] += 1
		var fallen := target as Hero
		Game.say("%s (level %d) has fallen!" % [fallen.hero_name, fallen.level])
	elif target == castle:
		finish(false)
	elif target is Building:
		Game.say("Your %s was destroyed!" % target.display_name())
	if target is Building:
		eject_heroes(target as Building)
		rehome_heroes(target as Building)


## Heroes inside a destroyed building stumble out of the door, a little hurt.
func eject_heroes(b: Building) -> void:
	for h in heroes_inside(b):
		h.leave_building()
		h.take_damage(h.max_hp * 0.15, null)


## Heroes of a destroyed guild move to another guild of their class with room, else the castle
## (so the hero count never exceeds the capacity).
func rehome_heroes(b: Building) -> void:
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.home != b:
			continue
		var new_home: Building = castle if is_instance_valid(castle) else null
		for g in get_tree().get_nodes_in_group("guilds"):
			var gb := g as Building
			if gb != b and gb.is_ready() and gb.recruits() == h.hero_class and gb.hero_count() < gb.hero_capacity():
				new_home = gb
				break
		h.home = new_home
		h.refresh_abilities()


func heroes_inside(b: Building) -> Array[Hero]:
	var out: Array[Hero] = []
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.inside == b:
			out.append(h)
	return out


## Throttled alert (once per ALERT_INTERVAL per building) when one of our buildings is hit.
func on_building_hit(b: Building) -> void:
	if b.is_den() or Game.over:
		return
	var id := b.get_instance_id()
	if Game.elapsed - float(_alert_times.get(id, -1000.0)) < ALERT_INTERVAL:
		return
	_alert_times[id] = Game.elapsed
	last_alert_pos = b.global_position
	Game.say("Your %s is under attack!  [Tab] to look" % b.display_name())


## A timed upgrade finished: guild heroes get the new abilities.
func on_upgraded(b: Building) -> void:
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.home == b:
			h.refresh_abilities()
	if b.stats.has("ability"):
		Game.say("%s upgraded! New ability: %s" % [b.display_name(), Config.ABILITIES[b.stats["ability"]]["name"]])
	else:
		Game.say("%s upgraded to level %d!" % [b.display_name(), b.level])


## Returns true when it already told the player (so the building skips its own message).
func on_building_completed(b: Building) -> bool:
	if b.recruits() != "" and not has_meta("guild_tip"):
		set_meta("guild_tip", true)
		Game.say("Your %s is ready! Click it to recruit heroes." % b.display_name())
		if dens_found() < dens_left():
			Game.say("Then plant an Explore flag [F] to send heroes looking for the dens.")
		return true
	return false


func finish(won: bool) -> void:
	if Game.over:
		return
	Game.over = true
	var text: String = Game.map_value("victory_text", Config.VICTORY_TEXT) if won 			else Game.map_value("defeat_text", Config.DEFEAT_TEXT)
	finished.emit(won, text)
