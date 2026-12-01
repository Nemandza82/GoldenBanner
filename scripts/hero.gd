class_name Hero
extends Unit
## Autonomous hero. The player never commands heroes directly; they react to bounties,
## explore flags and their own needs. Priorities (each frame):
## retreat when hurt -> fight back -> best bounty / flag -> shopping -> nearby enemies -> wander.
## Warrior: brave melee tank. Rogue: lives for gold, bolts the moment it gets crowded.

enum State { IDLE, FIGHT, BOUNTY, EXPLORE, RETREAT, SHOPPING, REST, DRINK, SUPPORT, SCOUT }

const STATE_LABEL := ["Idle", "Fighting", "Hunting a bounty", "Exploring", "Fleeing", "Shopping", "Resting", "Drinking", "Supporting", "Scouting"]
const ROGUE_DRINK_LINES := ["Another round!", "Not my problem.", "Pay me and I'll go.", "Where's my ale?"]
const ROGUE_FLEE_LINES := ["Not worth it!", "I'm out!", "Too many!", "Run!", "Nope!", "My gold!"]
const ROGUE_GREED_LINES := ["Gold!", "Mine!", "Easy money.", "Shiny!"]

var hero_class: String = "warrior"
var def: Dictionary = {}
## The guild that recruited this hero (counts toward its capacity); may be freed.
var home: Building = null
var state: State = State.IDLE
var hero_name: String = ""
## Carried gold (float: taverns charge per second).
var gold: float = 0.0
var level: int = 1
var xp: float = 0.0
## Personal features gained by level: id -> Config.HERO_FEATURES entry.
var features: Dictionary = {}
var _second_wind_used: bool = false
var kills: int = 0
## Bought gear tier per slot ("weapon"/"armor"), 0 = none.
var gear := {"weapon": 0, "armor": 0}
## Abilities granted by the guild's level: id -> Config.ABILITIES entry.
var abilities: Dictionary = {}
## Personality, rolled per hero from the class ranges in Config.HEROES.
var greed: float = 1.0
## Flees below this HP fraction.
var retreat_at: float = Config.HERO_RETREAT_FRACTION
## Goes back out after resting at this HP fraction.
var rest_until: float = 1.0
## The reward this hero is going for (other heroes count pursuers); may be freed.
var goal: Entity = null
## Healing potions carried and how much the one carried heals.
var potions: int = 0
var potion_heal: float = 0.0
## The building this hero is resting inside (hidden, untargetable), or null; may be freed.
var inside: Building = null
## Lost its guild (destroyed) and is waiting at the castle for a new guild of its class; it
## still counts against that class's guild capacity.
var orphan: bool = false
## Drinking rogues stay inside until this time (Game.elapsed).
var _drink_until: float = 0.0
var _last_hurt: float = -100.0
## Door discipline (see Config.ENTER_CALM / MIN_STAY / REENTER_COOLDOWN).
var _melee_threat_at: float = -100.0
var _entered_at: float = -100.0
var _left_at: float = -100.0
## Since when the hero has been waiting at the door unable to go in (-1: not waiting), and the
## other healing building it switched to after waiting too long (until _rest_alt_until).
var _door_wait_since: float = -1.0
var _rest_alt: Building = null
var _rest_alt_until: float = -100.0
var _leveled_at: float = -100.0
## Enter + leave count (regression probe for door flicker).
var door_transitions: int = 0
var _vanished_until: float = -1.0
var _vanish_ready_at: float = 0.0
var _quip_cooldown: float = 0.0
var _last_target: Entity = null
## Support heroes (priestess): next heal time, the hero being looked after, and when each hero
## was last healed (instance id -> Game.elapsed; healed heroes share their kill rewards).
var _heal_ready_at: float = 0.0
var ward: Hero = null
## Role cooperation (Config.COOP): heroes on the same bounty, cached; the gathering state for the
## current target (rally point, since when it waits there, released).
var _mates: Array[Hero] = []
## Monk: the bounty whose party it goes along with (null = none).
var escort_goal: Entity = null
## Scouting (Config.SCOUT): the fog-frontier spot it walks to (INF = none) and when it was picked;
## fog cells and XP it earned scouting (balance logs).
var _scout_spot: Vector2 = Vector2.INF
var _scout_at: float = -100.0
var scout_cells: int = 0
var _mates_at: float = -100.0
var _gather_t: Entity = null
var _gather_rally: Vector2 = Vector2.INF
var _gather_since: float = -1.0
var _gather_free: bool = false
## Since when it lets a tank go first at this target (COOP "lead_wait_max").
var _lead_t: Entity = null
var _lead_since: float = -1.0
## Recent heals given: [time, amount, hero instance id] (shared payouts).
var heal_log: Array = []
## Priestess: when her Martyr / Resurrection can save a hero again. Mage: casts so far (meteor).
var revive_ready_at: float = 0.0
var _casts: int = 0
## Knight charge (first blow after a run-up), Berserker's Undying (once per fight), Monk aura.
var _charge_ready: bool = false
var _charge_target: Entity = null
var _undying_used: bool = false
var _aura_tick: float = 0.0
## Decision cadence: the planned target / shop, since when, the plan timer and "hurt since".
var _plan_t: Entity = null
var _plan_shop: Building = null
var _plan_since: float = -100.0
var _plan_left: float = -1.0
var _hit_since_plan: bool = false
var _plan_had_target: bool = false


func setup(cls: String, guild: Building) -> Hero:
	hero_class = cls
	unit_kind = cls
	home = guild
	def = Config.HEROES[cls]
	placeholder = def.get("placeholder", {})
	ranged = def.get("ranged", false)
	projectile = def.get("projectile", "arrow")
	# Big units (mounted knight): wider contact shadow and selection ring.
	shadow_scale = float(def.get("shadow_scale", 1.0))
	ring_radii = Vector2(16, 8) * float(def.get("ring_scale", 1.0))
	projectile_speed = def.get("projectile_speed", Config.ARROW_SPEED)
	return self


func _ready() -> void:
	max_hp = def["max_hp"]
	damage = def["damage"]
	attack_range = def["attack_range"]
	attack_cooldown = def["attack_cooldown"]
	attack_windup = def["attack_windup"]
	speed = def["speed"]
	radius = 9.0
	bar_height = 56.0
	hero_name = _unused_name()
	greed = randf_range(def["greed_range"][0], def["greed_range"][1])
	retreat_at = randf_range(def["retreat_range"][0], def["retreat_range"][1])
	rest_until = randf_range(def["rest_until_range"][0], def["rest_until_range"][1])
	add_to_group("heroes")
	# Spread the re-planning over frames.
	_plan_left = randf() * Config.HERO_PLAN_INTERVAL
	super()
	refresh_abilities()


## A name no living hero has, if possible.
func _unused_name() -> String:
	# Names (and their portraits) come from data/hero_portraits.json (HeroNames); names not used
	# yet in this match come first, then the least-used.
	var used: Dictionary = Game.stats.get("names_used", {})
	var n := HeroNames.pick(hero_class, used)
	used[n] = int(used.get(n, 0)) + 1
	Game.stats["names_used"] = used
	return n


## This hero's face: the portrait bound to its name, else the class portrait.
func portrait_path() -> String:
	if has_meta("portrait"):
		return str(get_meta("portrait"))  # quest heroes (William) have a fixed face
	return HeroNames.portrait_path(hero_class, hero_name)


func portrait_texture() -> Texture2D:
	var p := portrait_path()
	return load(p) if p != "" else SelectionPanel.portrait(hero_class, placeholder)


func is_rogue() -> bool:
	return hero_class == "rogue"


func display_name() -> String:
	return hero_name


func class_label() -> String:
	return def["name"]


func is_vanished() -> bool:
	return Game.elapsed < _vanished_until


func is_targetable() -> bool:
	return is_alive() and not is_vanished() and inside == null


func is_ghost() -> bool:
	return is_vanished()


## Heroes get the abilities of their guild's current level.
func refresh_abilities() -> void:
	abilities.clear()
	if not is_instance_valid(home):
		return
	for a in Config.abilities_for(home.kind, home.level, hero_class):
		abilities[a] = Config.ABILITIES[a]
	if is_inside_tree():
		refresh_combat_stats()


# --- AI ---------------------------------------------------------------------------------

func think(delta: float) -> void:
	_quip_cooldown = maxf(0.0, _quip_cooldown - delta)
	if inside != null:
		_rest_inside(delta)
		return
	# Small scratches heal in the field after a few calm seconds.
	if Game.elapsed - _last_hurt > Config.REGEN_DELAY and hp < max_hp:
		hp = minf(max_hp, hp + Config.REGEN_PER_SECOND * delta)
	if Game.elapsed - _last_hurt > Config.SECOND_WIND_RESET:
		_second_wind_used = false
		_undying_used = false
	# Monk aura: heroes close by heal a little every second.
	if float(def.get("aura_heal", 0.0)) > 0.0:
		_aura_tick += delta
		if _aura_tick >= 1.0:
			_aura_tick -= 1.0
			var aura := aura_heal()
			var healed := false
			for n in get_tree().get_nodes_in_group("heroes"):
				var o := n as Hero
				if o.is_targetable() and o.hp < o.max_hp and o.global_position.distance_to(global_position) < float(def["aura_radius"]):
					o.hp = minf(o.max_hp, o.hp + aura)
					healed = healed or o != self
			# The monk's prayer ("cast") while it mends someone and is not fighting.
			if healed and attack_anim_left <= 0.0 and not valid(target):
				casting = true
				attack_anim_left = ATTACK_ANIM_TIME
	# Drink a potion in the field when badly hurt.
	if potions > 0 and hp < max_hp * Config.POTION_USE_AT:
		potions -= 1
		hp = minf(max_hp, hp + potion_heal)
		Game.float_text(global_position + Vector2(0, -70), "Potion", Color(0.6, 1.0, 0.7))
	# Rangers keep their distance: step back from a foe that gets too close (unless cornered).
	if ranged and state != State.RETREAT and _kite(delta):
		return

	# Flee to rest when badly hurt; rogues also bolt when monsters crowd them (unless already
	# at their rest place, where they stand their ground).
	var rest := _rest_place()
	if state != State.RETREAT and rest != null:
		if hp < max_hp * retreat_at:
			if is_rogue():
				quip(ROGUE_FLEE_LINES.pick_random())
			_start_rest(true)
		elif is_rogue() and _crowd() >= Config.ROGUE_CROWD and not _near(rest) and not _tank_close():
			quip(ROGUE_FLEE_LINES.pick_random())
			_start_rest(true)
		elif hp < max_hp * float(Config.COOP["group_retreat_self"]) and _group_hp() < float(Config.COOP["group_retreat_at"]):
			_start_rest(true)  # the bounty mates fall back together
	if state == State.RETREAT:
		_go_rest(delta)
		return
	if def.get("support", false):
		_support(delta)
		return
	if def.get("town_guard", false):
		_guard_town(delta)
		return

	# What to go for (target / bounty / flag / loot / shop): re-planned every HERO_PLAN_INTERVAL s
	# (own random offset) with a sticky commitment, or at once on an interrupt (see _plan_now).
	var healthy := hp >= max_hp * Config.IDLE_REST_BELOW
	_plan_left -= delta
	var urgent := _plan_now()
	if urgent or _plan_left <= 0.0 or Unit.cadence_off:
		_plan_left = Config.HERO_PLAN_INTERVAL
		_hit_since_plan = false
		var fresh := _choose(healthy)
		_commit(fresh[0], fresh[1], urgent)
	var t: Entity = _plan_t if valid(_plan_t) else null
	if t == null and is_instance_valid(_plan_shop) and _plan_shop.is_ready():
		goal = null
		state = State.SHOPPING
		if move_to(_plan_shop.entrance(), delta) or _near(_plan_shop):
			Game.kingdom.buy_from(self, _plan_shop)
			_plan_shop = null
			_plan_left = 0.0
		return

	# A rogue drinking (or on its way to the tavern) ignores raids; only rewards pull it out.
	if state == State.DRINK and (t == null or t.bounty <= 0):
		var tavern := _tavern()
		if tavern != null and gold >= Config.ROGUE_DRINK_MIN_GOLD and Game.elapsed < _drink_until:
			if move_to(tavern.entrance(), delta) or _near(tavern):
				_enter(tavern)
				if is_rogue():
					quip(ROGUE_DRINK_LINES.pick_random())
			return
		state = State.IDLE
	# Idle heroes sometimes go for a drink or a meal (rogues most often), more likely right
	# after a fight or a level-up, never while the town is being raided.
	var chance: float = def.get("drink_chance", 0.0)
	if Game.elapsed - _last_hurt < Config.DRINK_AFTER_FIGHT or Game.elapsed - _leveled_at < Config.DRINK_AFTER_FIGHT:
		chance *= Config.DRINK_AFTER_FIGHT_MULT
	var may_drink := t == null and chance > 0.0 and healthy and gold >= Config.ROGUE_DRINK_MIN_GOLD
	may_drink = may_drink and Game.elapsed - _left_at >= Config.REENTER_COOLDOWN and not Game.kingdom.raid_active()
	if may_drink and randf() < chance * delta and _tavern() != null:
		state = State.DRINK
		var span: Array = def.get("drink_time", Config.ROGUE_DRINK_TIME)
		var mood := clampf(greed / 2.0, 0.6, 1.4) * clampf(1.0 + gold / 200.0, 1.0, 1.6) if is_rogue() else 1.0
		_drink_until = Game.elapsed + randf_range(span[0], span[1]) * mood
		return

	# Nothing worth doing and hurt: walk calmly to rest (and stay until healthy enough).
	if t == null and rest != null and (not healthy or (state == State.REST and hp < max_hp * rest_until)):
		if state != State.REST:
			_start_rest(false)
		_go_rest(delta)
		return

	goal = t
	if t is LootBag:
		state = State.EXPLORE
		move_to(t.global_position, delta)
		if global_position.distance_to(t.global_position) <= Config.LOOT_REACH:
			Game.kingdom.loot(t as LootBag, self)
		return
	if t is Caravan:
		_escort(t as Caravan, delta)
		return
	if t is ExploreFlag:
		state = State.EXPLORE
		move_to(t.global_position, delta)
		if global_position.distance_to(t.global_position) <= Config.EXPLORE_REACH:
			Game.kingdom.claim_flag(t as ExploreFlag, self)
		return
	if t != null:
		state = State.BOUNTY if t.bounty > 0 else State.FIGHT
		if t != _last_target and t.bounty > 0 and is_rogue():
			quip(ROGUE_GREED_LINES.pick_random())
		_last_target = t
		if t.bounty > 0 and _coop_hold(t, delta):
			return
		target = t
		engage(t, delta)
		return

	if def.get("scout", false) and _scout(delta):
		return
	state = State.IDLE
	target = null
	var castle := _castle()
	var c := castle.global_position + Vector2(0, 60) if castle else global_position
	wander(c, Config.HERO_WANDER_RADIUS, delta)


## Scouting on its own initiative (heroes with "scout"): with nothing else to do, healthy and no
## raid on, walk to a fog-frontier spot that suits its level (Kingdom.scout_spot). False when it
## doesn't scout now (the caller idles).
func _scout(delta: float) -> bool:
	var sc: Dictionary = Config.SCOUT
	var hurt := hp < max_hp * float(sc["return_hp"]) or (state != State.SCOUT and hp < max_hp * float(sc["min_hp"]))
	if hurt or Game.kingdom.raid_active():
		_scout_spot = Vector2.INF
		return false
	var reached := _scout_spot != Vector2.INF and (global_position.distance_to(_scout_spot) < 60.0 or Game.fog.is_explored(_scout_spot))
	if _scout_spot == Vector2.INF or reached or Game.elapsed - _scout_at > float(sc["retarget"]):
		_scout_at = Game.elapsed
		var tier := 1 + level / int(sc["levels_per_tier"])
		_scout_spot = Game.kingdom.scout_spot(self, float(sc["base_dist"]) + float(sc["dist_per_level"]) * level, tier)
	if _scout_spot == Vector2.INF:
		return false
	state = State.SCOUT
	target = null
	goal = null
	move_to(_scout_spot, delta)
	return true


## Fog cells it just uncovered itself (Kingdom.update_fog): scouts earn XP for them.
func on_explored(cells: int) -> void:
	if not def.get("scout", false):
		return
	scout_cells += cells
	gain_xp(cells * Config.SCOUT_XP_PER_CELL)
	Game.stats["scout_cells"] = int(Game.stats.get("scout_cells", 0)) + cells


# --- Role cooperation on a shared bounty (Config.COOP) ---------------------------------------

func role() -> String:
	return Config.hero_role(hero_class)


## Heroes going for the same bounty as this one (refreshed every COOP "mates_refresh" s).
func bounty_mates() -> Array[Hero]:
	if Game.elapsed - _mates_at < float(Config.COOP["mates_refresh"]):
		var live: Array[Hero] = []
		for m in _mates:
			if is_instance_valid(m) and m.is_targetable():
				live.append(m)
		return live
	_mates_at = Game.elapsed
	_mates.clear()
	if not valid(goal) or goal.bounty <= 0:
		return _mates
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		if o == self or not o.is_targetable():
			continue
		# A healer counts as a mate while she follows one of them; a monk while it escorts them.
		if o.goal == goal or (o.def.get("support", false) and is_instance_valid(o.ward) and o.ward.goal == goal) \
				or (is_instance_valid(o.escort_goal) and o.escort_goal == goal):
			_mates.append(o)
	return _mates.duplicate()


## A tank mate within COOP "rogue_safe_radius" (a rogue stands its ground then).
func _tank_close() -> bool:
	for m in bounty_mates():
		if m.role() == "tank" and m.global_position.distance_to(global_position) < float(Config.COOP["rogue_safe_radius"]):
			return true
	return false


## Total HP fraction of this hero and its bounty mates (1.0 without mates).
func _group_hp() -> float:
	var mates := bounty_mates()
	if mates.is_empty():
		return 1.0
	var have := hp
	var full := max_hp
	for m in mates:
		have += m.hp
		full += m.max_hp
	return have / maxf(1.0, full)


## A far or dangerous bounty: a boss (or its lair), or a lair far from the castle.
func _dangerous(t: Entity) -> bool:
	if t is Monster and (t as Monster).is_boss():
		return true
	if t is Building and (t as Building).is_den():
		var b := t as Building
		var castle := _castle()
		if b.living_boss() != null:
			return true
		return castle != null and b.global_position.distance_to(castle.global_position) > float(Config.COOP["gather_distance"])
	return false


## Cooperation before engaging bounty `t`: gather at a rally point before a far / dangerous one,
## then (ranged, rogue) let a tank mate go first. True while holding back (this frame handled).
func _coop_hold(t: Entity, delta: float) -> bool:
	if t != _gather_t:
		_gather_t = t
		_gather_since = -1.0
		_gather_free = false
		_gather_rally = Vector2.INF
	var mates := bounty_mates()
	var back := float(Config.COOP["rally_back"])
	if not _gather_free and _threatens_town(t):
		_gather_free = true  # it attacks the town: no time to gather, go now
	if not _gather_free and _dangerous(t):
		if _gather_rally == Vector2.INF:
			var castle := _castle()
			var from := castle.global_position if castle != null else global_position
			_gather_rally = Game.nearest_open_point(t.global_position - (t.global_position - from).normalized() * back)
		var to_t := global_position.distance_to(t.global_position)
		# Already past the rally point (at the target): no waiting there, fight now.
		if to_t <= back * 0.5:
			_gather_free = true
			return _lead_hold(t, mates)
		if to_t > back + 60.0 and global_position.distance_to(_gather_rally) > 40.0:
			move_to(_gather_rally, delta)
			return true
		if _gather_since < 0.0:
			_gather_since = Game.elapsed
		var waited := Game.elapsed - _gather_since
		var ready := true
		for m in mates:
			if m.global_position.distance_to(_gather_rally) > float(Config.COOP["gather_radius"]) and m.global_position.distance_to(t.global_position) > back:
				ready = false
		var most := float(Config.COOP["gather_wait"]) * float((Config.COOP["gather_mult"] as Dictionary).get(hero_class, 1.0))
		if (ready and waited >= float(Config.COOP["gather_min_wait"])) or waited >= most or Game.elapsed - _last_hurt < 1.0:
			_gather_free = true
			for m in mates:
				if m._gather_t == t:
					m._gather_free = true  # set off together
		else:
			facing = (t.global_position - global_position).normalized()
			return true
	return _lead_hold(t, mates)


## A foe attacking the town: marching on it (raider) or close to one of our buildings.
func _threatens_town(t: Entity) -> bool:
	if t is Monster and (t as Monster).raider:
		return true
	var r := float(Config.COOP["town_threat_radius"])
	for n in get_tree().get_nodes_in_group("buildings"):
		if (n as Node2D).global_position.distance_to(t.global_position) < r:
			return true
	return false


## Ranged heroes and rogues let a tank mate close in first: at most COOP "lead_wait_max" s per
## target (a tank that does not come never keeps them standing at the target).
func _lead_hold(t: Entity, mates: Array[Hero]) -> bool:
	if role() != "ranged" and role() != "rogue":
		return false
	var my_d := global_position.distance_to(t.global_position)
	if my_d >= float(Config.COOP["lead_zone"]) or Game.elapsed - _last_hurt <= 2.0:
		return false
	if _lead_t != t:
		_lead_t = t
		_lead_since = Game.elapsed
	if Game.elapsed - _lead_since > float(Config.COOP["lead_wait_max"]):
		return false
	for m in mates:
		if m.role() == "tank" and m.global_position.distance_to(global_position) < float(Config.COOP["lead_wait_radius"]) \
				and m.global_position.distance_to(t.global_position) > my_d - float(Config.COOP["lead_margin"]):
			facing = (t.global_position - global_position).normalized()
			return true
	return false


## Support AI (priestess): heal the most wounded hero in reach, otherwise follow the heroes who
## are fighting; fight back only when something is on her. Never hunts rewards.
func _support(delta: float) -> void:
	casting = false
	if state == State.REST and hp < max_hp * rest_until:
		_go_rest(delta)
		return
	goal = null
	var foe := nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true)
	var patient := _most_wounded(float(def["follow_range"]), true)
	if patient != null:
		ward = patient
		state = State.SUPPORT
		var reach := float(def["heal_range"])
		if global_position.distance_to(patient.global_position) > reach * 0.8:
			move_to(patient.global_position, delta)
			return
		facing = (patient.global_position - global_position).normalized()
		if Game.elapsed >= _heal_ready_at:
			_heal(patient)
			return
		if foe != null:
			target = foe
			engage(foe, delta)
		return
	if foe != null:
		state = State.FIGHT
		target = foe
		engage(foe, delta)
		return
	# Nobody hurt: stay with a hero who is out fighting (the nearest), a little behind. She keeps
	# following the party she is with on a bounty even when it gets ahead of her.
	var lead: Hero = null
	if is_instance_valid(ward) and ward.is_targetable() and ward.state == State.BOUNTY 			and global_position.distance_to(ward.global_position) < float(def["follow_range"]) * float(Config.COOP["healer_leash"]):
		lead = ward
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == self or h.def.get("support", false) or not h.is_targetable() or (lead != null and lead == ward):
			continue
		if h.state in [State.FIGHT, State.BOUNTY, State.EXPLORE] and global_position.distance_to(h.global_position) < float(def["follow_range"]):
			# Heroes on a bounty first (a tank among them best), then the nearest.
			if lead == null or _lead_rank(h) > _lead_rank(lead) or (_lead_rank(h) == _lead_rank(lead) and _closer(h, lead)):
				lead = h
	if lead != null:
		ward = lead
		state = State.SUPPORT
		# A little behind the one she follows (away from what it goes for).
		var spot := lead.global_position
		if valid(lead.goal):
			spot -= (lead.goal.global_position - lead.global_position).normalized() * float(Config.COOP["healer_behind"])
		if global_position.distance_to(spot) > 40.0:
			move_to(spot, delta)
		return
	ward = null
	if hp < max_hp * Config.IDLE_REST_BELOW and _rest_place() != null:
		_start_rest(false)
		_go_rest(delta)
		return
	# Nobody needs her: potions, gear and services with her own gold, like any hero.
	if _idle_shop(delta, false):
		return
	state = State.IDLE
	target = null
	var castle := _castle()
	wander(castle.global_position + Vector2(0, 60) if castle else global_position, Config.HERO_WANDER_RADIUS, delta)


## Shopping for heroes outside the bounty AI (Priestess, Monk) when idle and healthy: the hero's
## own gold (_find_shopping), or for a Monk (`treasury`) the next item for monks at a Blacksmith,
## free (Kingdom.treasury_equip; user 2026-12-01). True while on the way.
var _idle_shop_at: float = 0.0


func _idle_shop(delta: float, treasury: bool) -> bool:
	if hp < max_hp * Config.IDLE_REST_BELOW:
		return false
	if not (is_instance_valid(_plan_shop) and _plan_shop.is_ready()):
		_plan_shop = null
		if Game.elapsed < _idle_shop_at:
			return false
		_idle_shop_at = Game.elapsed + 2.0
		_plan_shop = _treasury_smith() if treasury else _find_shopping()
		if _plan_shop == null:
			return false
	state = State.SHOPPING
	target = null
	if move_to(_plan_shop.entrance(), delta) or _near(_plan_shop):
		if treasury:
			Game.kingdom.treasury_equip(self, _plan_shop)
		else:
			Game.kingdom.buy_from(self, _plan_shop)
		_plan_shop = null
	return true


## The nearest ready Blacksmith with a better item for this hero (a Monk's gear is free).
func _treasury_smith() -> Building:
	var best: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind != "blacksmith" or not b.is_ready() or (best != null and not _closer(b, best)):
			continue
		for slot: String in ["weapon", "armor"]:
			if not next_gear(slot, int(b.stats["gear_tier"]), INF).is_empty():
				best = b
				break
	return best


func _lead_rank(h: Hero) -> int:
	return (2 if h.state == State.BOUNTY else 0) + (1 if h.role() == "tank" else 0)


## The biggest Prayer of Healing radius she has.
func _mass_radius() -> float:
	var r := 0.0
	for f: Dictionary in features.values():
		r = maxf(r, float(f.get("mass_heal", 0.0)))
	return r


## Town guard AI (monk): fights monsters inside the town (build zone) or attacking a building,
## otherwise patrols around the castle. Never hunts rewards.
func _guard_town(delta: float) -> void:
	goal = null
	if attack_anim_left <= 0.0:
		casting = false
	if state == State.REST and hp < max_hp * rest_until:
		_go_rest(delta)
		return
	var foe: Entity = nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true)
	if foe == null:
		var best_d := INF
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if not m.is_targetable() or not m.visible:
				continue
			var near_town := Game.kingdom.in_build_radius(m.global_position) or (is_instance_valid(m.target) and m.target is Building)
			var d := global_position.distance_to(m.global_position)
			if near_town and d < best_d and d < float(def["aggro"]) * 2.0:
				best_d = d
				foe = m
	if foe != null:
		escort_goal = null
		state = State.FIGHT
		target = foe
		engage(foe, delta)
		return
	if hp < max_hp * Config.IDLE_REST_BELOW and _rest_place() != null:
		escort_goal = null
		_start_rest(false)
		_go_rest(delta)
		return
	if _escort_party(delta):
		return
	# Idle in town: a better item for monks at the Blacksmith, free.
	if not Game.kingdom.raid_active() and _idle_shop(delta, true):
		return
	state = State.IDLE
	target = null
	var castle := _castle()
	wander(castle.global_position + Vector2(0, 60) if castle else global_position, Config.HERO_WANDER_RADIUS, delta)


## Monk: go along with a bounty party as melee support (Config.COOP "monk_*"). False when there
## is no party to join or a raid keeps it in town.
func _escort_party(delta: float) -> bool:
	var castle := _castle()
	var co: Dictionary = Config.COOP
	if Game.kingdom.raid_active() and castle != null \
			and global_position.distance_to(castle.global_position) < float(co["monk_town_radius"]):
		escort_goal = null
		return false
	# The party: heroes who hunt the same bounty (enough of them, or one going somewhere dangerous).
	var parties := {}
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		if o == self or not o.is_targetable() or not valid(o.goal) or o.goal.bounty <= 0 or o.state != State.BOUNTY:
			continue
		if not parties.has(o.goal):
			parties[o.goal] = []
		(parties[o.goal] as Array).append(o)
	var pick: Entity = escort_goal if valid(escort_goal) and parties.has(escort_goal) else null
	if pick == null:
		var best_d := INF
		for g: Entity in parties:
			var members: Array = parties[g]
			if members.size() < int(co["monk_party_min"]) and not (members[0] as Hero)._dangerous(g):
				continue
			var d := global_position.distance_to((members[0] as Hero).global_position)
			if d < best_d:
				best_d = d
				pick = g
	escort_goal = pick
	if pick == null:
		return false
	var lead: Hero = null
	for o: Hero in parties[pick]:
		if lead == null or _lead_rank(o) > _lead_rank(lead):
			lead = o
	ward = lead
	# Fight what the party fights (near the party), else keep a little behind the lead.
	var foe: Entity = null
	var best := INF
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if not m.is_targetable() or not m.visible:
			continue
		var d := m.global_position.distance_to(lead.global_position)
		if d < float(co["monk_assist"]) and d < best:
			best = d
			foe = m
	if foe != null:
		state = State.FIGHT
		target = foe
		engage(foe, delta)
		return true
	state = State.SUPPORT
	target = null
	var spot := lead.global_position
	if valid(lead.goal):
		spot -= (lead.goal.global_position - lead.global_position).normalized() * float(co["monk_behind"])
	if global_position.distance_to(spot) > 30.0:
		move_to(spot, delta)
	return true


## The hero (not herself) with the lowest HP fraction below 95% within max_dist, or null.
## `coop`: heroes out on a bounty count as COOP "healer_mate_bonus" more wounded (healed first).
func _most_wounded(max_dist: float, coop: bool = false) -> Hero:
	var best: Hero = null
	var best_frac := 0.95
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == self or not h.is_targetable():
			continue
		var f := h.hp / h.max_hp
		if f >= 0.95:
			continue
		if coop and h.state == State.BOUNTY:
			f -= float(Config.COOP["healer_mate_bonus"])
		if f < best_frac and global_position.distance_to(h.global_position) < max_dist:
			best_frac = f
			best = h
	return best


## One heal of a healer (Priestess): base + per level, features, guild, holy weapon.
func heal_amount() -> float:
	return (float(def.get("heal", 0.0)) + float(def.get("heal_per_level", 0.0)) * (level - 1)) * bonus_prod("heal_mult") * gear_heal_mult()


## HP per second the Monk's aura gives heroes close by.
func aura_heal() -> float:
	return float(def.get("aura_heal", 0.0)) + bonus_sum("aura_heal")


func _heal(h: Hero) -> void:
	var amount := heal_amount()
	h.hp = minf(h.max_hp, h.hp + amount)
	# Prayer of Healing: everyone near the patient; Mend: herself too.
	var mass := _mass_radius()
	if mass > 0.0:
		for n in get_tree().get_nodes_in_group("heroes"):
			var o := n as Hero
			if o != h and o.is_targetable() and o.global_position.distance_to(h.global_position) < mass:
				o.hp = minf(o.max_hp, o.hp + amount * Config.PRAYER_SHARE)
	if features.has("mend"):
		hp = minf(max_hp, hp + amount * Config.MEND_SELF)
	heal_log.append([Game.elapsed, amount, h.get_instance_id()])
	if heal_log.size() > 40:
		heal_log.pop_front()
	_heal_ready_at = Game.elapsed + float(def["heal_cooldown"])
	casting = true
	attack_anim_left = ATTACK_ANIM_TIME
	Game.float_text(h.global_position + Vector2(0, -62), "+%d" % int(amount), Color(0.6, 1.0, 0.7))
	Game.stats["heals"] = int(Game.stats.get("heals", 0)) + 1


## Guard duty: stay by the caravan, fight whatever comes for it or near it.
func _escort(c: Caravan, delta: float) -> void:
	state = State.BOUNTY
	var r := float(Config.CARAVAN["guard_radius"])
	var foe: Monster = null
	var best := INF
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if not m.is_targetable():
			continue
		var d := m.global_position.distance_to(c.global_position)
		if (m.target == c or d < r) and d < best:
			best = d
			foe = m
	if foe != null:
		target = foe
		engage(foe, delta)
		return
	target = null
	var spot := c.global_position + (global_position - c.global_position).normalized() * 40.0
	if global_position.distance_to(c.global_position) > 70.0:
		move_to(spot, delta)


## Healing this hero gave to any of `heroes` in the last `window` s.
func healed_recently(heroes: Array, window: float) -> float:
	var s := 0.0
	for e: Array in heal_log:
		if Game.elapsed - float(e[0]) <= window and heroes.has(instance_from_id(int(e[2]))):
			s += float(e[1])
	return s


## Interrupts that re-plan at once instead of waiting for the timer: hurt since the last plan,
## the planned target gone / untargetable, a monster right next to us while we go elsewhere,
## or (defenders) a raider hitting a building nearby while we are not fighting one.
func _plan_now() -> bool:
	if _hit_since_plan:
		return true
	# The planned target died / vanished (a freed one compares equal to null, so track it).
	if _plan_had_target and (not valid(_plan_t) or not _plan_t.is_targetable()):
		_plan_had_target = false
		return true
	if not (valid(_plan_t) and _plan_t is Monster):
		if nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true) != null:
			return true
		if not is_rogue() and _raider_near(Config.DEFEND_RANGE) != null:
			return true
	return false


## The best thing to do right now: [target or null, shop or null].
func _choose(healthy: bool) -> Array:
	# Fight back against monsters right next to us; warriors defend buildings; then rewards.
	var t: Entity = nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true)
	if t == null and not is_rogue():
		t = _raider_near(Config.DEFEND_RANGE)
	if t == null:
		t = _find_bounty()
	# Loot bags compete with rewards by personality (a rogue grabs them even mid-hunt).
	if t == null or not (t is Monster and gap_to(t) < 60.0):
		var lt := _find_loot()
		if lt[0] != null and (t == null or t.bounty <= 0 or float(lt[1]) > _bounty_score(t)):
			t = lt[0]
	if t == null and healthy:
		var shop := _find_shopping()
		if shop != null:
			return [null, shop]
		# Warriors hunt anything nearby for free; a rogue only fights when cornered (above).
		if ranged:
			t = _weakest_monster(def["aggro"])
		elif not is_rogue():
			t = nearest_in_group("monsters", def["aggro"], true)
			if t == null:
				t = _nearest_known_den(def["aggro"])
	return [t, null]


## Sticky commitment: within HERO_STICKY s of picking it, the current target is only dropped for
## one that scores HERO_SWITCH_FACTOR x better (urgent re-plans switch at once).
func _commit(t: Entity, shop: Building, urgent: bool) -> void:
	var cur_ok := valid(_plan_t) and _plan_t.is_targetable()
	if t == _plan_t and cur_ok:
		return
	# Still nothing to do (no target before or now): only the shop may change.
	if t == null and not cur_ok and not _plan_had_target:
		_plan_t = null
		_plan_shop = shop
		return
	if cur_ok and not urgent and not Unit.cadence_off and Game.elapsed - _plan_since < Config.HERO_STICKY \
			and _plan_score(t) < _plan_score(_plan_t) * Config.HERO_SWITCH_FACTOR:
		return
	# Counters: voluntary switches (the cadence should make these rare) vs forced re-targets.
	Monster.note("hero_retargets" if urgent or not cur_ok else "hero_switches")
	_plan_t = t
	_plan_had_target = t != null
	_plan_shop = shop
	_plan_since = Game.elapsed


## How attractive a planned target is (rewards like _find_bounty; a free fight like a 10g one).
func _plan_score(e: Entity) -> float:
	if not valid(e):
		return 0.0
	var dist := global_position.distance_to(e.global_position)
	if e is LootBag:
		return float((e as LootBag).value()) / (dist + Config.BOUNTY_DISTANCE_BIAS)
	if e.bounty > 0:
		return _bounty_score(e)
	return 10.0 / (dist + Config.BOUNTY_DISTANCE_BIAS)


## fleeing: a hurried retreat (RETREAT, faster while monsters are near); else a calm walk (REST).
func _start_rest(fleeing: bool) -> void:
	state = State.RETREAT if fleeing else State.REST
	target = null
	goal = null
	_path = PackedVector2Array()


func _castle() -> Building:
	for n in get_tree().get_nodes_in_group("castle"):
		var b := n as Building
		if b.is_alive():
			return b
	return null


## Where a hurt hero rests: the nearest finished tavern if it can pay, otherwise the castle.
func _rest_place() -> Building:
	if is_instance_valid(_rest_alt) and _rest_alt.is_ready() and Game.elapsed < _rest_alt_until 			and (_rest_alt.kind != "tavern" or can_pay_tavern(_rest_alt)):
		return _rest_alt
	# The nearest tavern if the hero can pay for the whole heal there (it heals faster), else the
	# castle, where healing is free (user 2026-12-01). A hero that still runs dry inside a tavern
	# rests on at the castle's free rate (_rest_inside).
	var t := _tavern()
	if t != null and can_pay_tavern(t):
		return t
	var c := _castle()
	return c if c != null else t


## Gold for a full heal in tavern `t` (its heal_rate, Config.TAVERN_GOLD_PER_SECOND).
func tavern_heal_cost(t: Building) -> float:
	var secs := maxf(0.0, max_hp - hp) / maxf(1.0, float(t.stats.get("heal_rate", 1.0)))
	return secs * Config.TAVERN_GOLD_PER_SECOND


func can_pay_tavern(t: Building) -> bool:
	return gold > 0.0 and gold >= tavern_heal_cost(t)


func _tavern() -> Building:
	var best: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind == "tavern" and b.is_ready() and (best == null or _closer(b, best)):
			best = b
	return best


func _closer(a: Node2D, b: Node2D) -> bool:
	return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)


func _near(b: Building) -> bool:
	return global_position.distance_to(b.entrance()) < 40.0


## Walks to the rest place and heals there (tavern: pays; castle: free). A monster that catches
## the hero on the way (in melee, attacking it, and at least as fast) gets fought off first; at the
## door a hurt hero goes in at once. Inside it heals to full (see _rest_inside).
func _go_rest(delta: float) -> void:
	var rest := _rest_place()
	if rest == null:
		state = State.IDLE
		return
	var arrived := _near(rest)
	var biter := _biter()
	if biter != null or _melee_threat():
		_melee_threat_at = Game.elapsed
	var flee_mult: float = Config.QUICK_ESCAPE_SPEED if features.has("quick_escape") else Config.FLEE_SPEED_MULT
	var flee_speed := speed * (flee_mult if state == State.RETREAT else 1.0)
	# A hurt hero at the door ducks inside at once, monsters or not (the building is the refuge;
	# it used to stand at the door fighting and die, user 2026-12-01). It stays until healed
	# a third of the way up (_leave_early_at), so it does not flicker in and out.
	if arrived and _needs_refuge():
		_enter(rest)
		return
	if biter != null and (arrived or biter.speed >= flee_speed):
		target = biter
		engage(biter, delta)
		return
	# Kept out at the door too long by monsters: fight the nearest one off (see below).
	var waited := _door_wait_since >= 0.0 and Game.elapsed - _door_wait_since >= Config.ENTER_MAX_WAIT
	var threat := nearest_in_group("monsters", 60.0, true)
	if waited and threat != null and _rest_alt != rest:
		var other := _other_rest(rest)
		if other != null and (is_rogue() or hp < max_hp * retreat_at):
			_rest_alt = other
			_rest_alt_until = Game.elapsed + Config.REST_SWITCH_TIME
			_door_wait_since = -1.0
			_path = PackedVector2Array()
			return
		target = threat
		engage(threat, delta)
		return
	if not arrived:
		var s := speed
		if state == State.RETREAT and _crowd() > 0:
			speed = flee_speed
		var spot := rest.door_spot(get_tree().get_nodes_in_group("heroes").find(self))
		arrived = move_to(spot, delta) or global_position.distance_to(spot) < 24.0
		speed = s
	if not arrived:
		if global_position.distance_to(rest.entrance()) > 120.0:
			_door_wait_since = -1.0
		return
	if _needs_refuge():
		_enter(rest)
		return
	# Only go in once nothing has been at our throat for a moment and not right after leaving;
	# meanwhile wait at the door (fighting back is handled above).
	if Game.elapsed - _melee_threat_at >= Config.ENTER_CALM \
			and Game.elapsed - _left_at >= Config.REENTER_COOLDOWN:
		_enter(rest)
		return
	if _door_wait_since < 0.0:
		_door_wait_since = Game.elapsed
	# (After ENTER_MAX_WAIT the block above makes a rogue or a badly hurt hero go to the other
	# healing building, and anyone else fight the monsters off, instead of idling here.)


## The other place to heal (castle <-> tavern), or null.
func _other_rest(current: Building) -> Building:
	if current.kind == "tavern":
		var c := _castle()
		return c if c != current else null
	var t := _tavern()
	return t if t != null and can_pay_tavern(t) else null


## Is any monster in melee range of this hero (attacking us or not)?
func _melee_threat() -> bool:
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and not m.ranged and gap_to(m) <= m.attack_range + 16.0:
			return true
	return false


## Goes inside the building to rest: hidden, untargetable, no collision.
func _enter(b: Building) -> void:
	inside = b
	target = null
	goal = null
	is_moving = false
	global_position = b.entrance()
	visible = false
	_door_wait_since = -1.0
	_rest_alt = null
	_entered_at = Game.elapsed
	door_transitions += 1


## Comes out of the door.
func leave_building() -> void:
	var b := inside
	inside = null
	visible = true
	if is_instance_valid(b):
		global_position = Game.nearest_open_point(b.door())
	_path = PackedVector2Array()
	state = State.IDLE
	_left_at = Game.elapsed
	door_transitions += 1


## Heals inside (tavern: pays per second; castle: free). Leaves when healthy enough, or earlier
## when something worth doing appears and HP is above the flee threshold, or when the hero can
## no longer pay the tavern.
func _rest_inside(delta: float) -> void:
	var b := inside
	if not is_instance_valid(b) or not b.is_alive():
		leave_building()
		return
	if state == State.DRINK:
		var spend := minf(gold, Config.ROGUE_DRINK_GOLD_PER_SECOND * delta)
		gold -= spend
		Game.collect_tax(spend, b.tax_rate())
		hp = minf(max_hp, hp + Config.REGEN_PER_SECOND * delta)
		var stayed := Game.elapsed - _entered_at >= Config.MIN_STAY
		var tempting := stayed and fmod(Game.elapsed, 1.0) < delta and _find_bounty() != null
		# Only rogues ignore raids on the town ("not my problem").
		var raid_call := stayed and not is_rogue() and _raider_near(Config.DEFEND_RANGE) != null
		if Game.elapsed >= _drink_until or gold <= 0.0 or tempting or raid_call:
			if tempting or gold <= 0.0:
				if is_rogue():
					quip("Pay me and I'll go." if tempting else "Out of coin...")
			leave_building()
		return
	# Broke in the tavern: rest on at the castle's free rate instead of walking out hurt (it used
	# to throw the hero out into the monsters at the door, user 2026-12-01).
	if b.kind == "tavern" and gold > 0.0:
		Game.kingdom.rest_at_tavern(self, b, delta)
	else:
		hp = minf(max_hp, hp + Config.HERO_HEAL_PER_SECOND * delta)
	# Full HP when nothing calls; at the personal rest_until only for a raid or a bounty (user
	# 2026-12-01: heroes walked out at 90% with nothing to do).
	if hp >= max_hp:
		leave_building()
		return
	# Something worth doing outside? A raid on the town calls the hero out once healed a third of
	# the way from the flee line to rest_until (just above the flee line it went straight back into the
	# raid at the door and died, user 2026-12-01); a bounty waits for the personal rest_until.
	if Game.elapsed - _entered_at >= Config.MIN_STAY and fmod(Game.elapsed, 1.0) < delta:
		var raid := not is_rogue() and hp >= max_hp * _leave_early_at() and _raider_near(Config.DEFEND_RANGE) != null
		if raid or (hp >= max_hp * rest_until and _find_bounty() != null):
			leave_building()


## Hurt enough to go in at once, monsters at the door or not: below the leave-early line, and not
## right after leaving (unless below the flee line), so it does not flicker at the door.
func _needs_refuge() -> bool:
	if hp >= max_hp * _leave_early_at():
		return false
	return hp < max_hp * retreat_at or Game.elapsed - _left_at >= Config.REENTER_COOLDOWN


## HP fraction from which a raid on the town calls a resting hero out: a third of the way from
## retreat_at to rest_until (flee 30%, bounties at 90% -> 50%; user 2026-12-01).
func _leave_early_at() -> float:
	return retreat_at + (rest_until - retreat_at) / 3.0


## Ranger kiting: backs away from the nearest monster inside kite distance. Returns true when it
## moved this frame.
func _kite(delta: float) -> bool:
	var kd: float = def.get("kite_distance", 0.0)
	if kd <= 0.0:
		return false
	var m := nearest_in_group("monsters", kd, true)
	if m == null or (m as Unit).ranged:
		return false
	var away := (global_position - m.global_position).normalized()
	var spot := global_position + away * 60.0
	if not Game.is_open(Game.cell_of(spot)):
		return false  # cornered: stand and shoot
	move_to(spot, delta)
	facing = -away
	return true


## The weakest visible monster within max_dist (rangers prefer easy targets).
func _weakest_monster(max_dist: float) -> Entity:
	var best: Entity = null
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_targetable() and m.visible and global_position.distance_to(m.global_position) < max_dist:
			if best == null or m.hp < best.hp:
				best = m
	return best


## Sight radius for the fog of war (Eagle Eye adds to it).
func sight() -> float:
	var s := Config.HERO_SIGHT
	var eye: Dictionary = abilities.get("eagle_eye", {})
	if not eye.is_empty():
		s += float(eye["sight_bonus"])
	return s


## Applies range bonuses (Eagle Eye ability, Steady Aim feature) and attack speed features.
func refresh_combat_stats() -> void:
	attack_range = float(def["attack_range"])
	var eye: Dictionary = abilities.get("eagle_eye", {})
	if not eye.is_empty():
		attack_range += float(eye["range_bonus"])
	if features.has("steady_aim"):
		attack_range += Config.STEADY_AIM_RANGE
	attack_range += feat_sum("range_bonus")
	armor = bonus_sum("armor") + Config.ARMOR_PER_EPIC_LEVEL * maxi(0, level - Config.EPIC_FROM_LEVEL + 1)


## Product of a multiplier over features and guild abilities (heal_mult).
func bonus_prod(key: String) -> float:
	var p := feat_prod(key)
	for a: Dictionary in abilities.values():
		p *= float(a.get(key, 1.0))
	return p


## Smallest positive value over features and guild abilities (meteor_every), 0 if none.
func bonus_min(key: String) -> float:
	var m := feat_min(key)
	for a: Dictionary in abilities.values():
		if a.has(key) and (m == 0.0 or float(a[key]) < m):
			m = float(a[key])
	return m


## A dynamic effect summed over the hero's features AND its guild's abilities (new-style keys
## only: armor, dmg_bonus, charge_bonus, rage_bonus, aura_heal, kill_heal).
func bonus_sum(key: String) -> float:
	var s := feat_sum(key)
	for a: Dictionary in abilities.values():
		s += float(a.get(key, 0.0))
	return s


## Sum / product of a generic feature effect over this hero's features.
func feat_sum(key: String) -> float:
	var s := 0.0
	for f: Dictionary in features.values():
		s += float(f.get(key, 0.0))
	return s


func feat_prod(key: String) -> float:
	var p := 1.0
	for f: Dictionary in features.values():
		p *= float(f.get(key, 1.0))
	return p


func feat_min(key: String) -> float:
	var m := 0.0
	for f: Dictionary in features.values():
		if f.has(key) and (m == 0.0 or float(f[key]) < m):
			m = float(f[key])
	return m


## A monster in melee range that is attacking this hero, or null.
func _biter() -> Monster:
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.target == self and gap_to(m) <= m.attack_range + 12.0:
			return m
	return null


func _crowd() -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		var e := m as Entity
		if e.is_alive() and global_position.distance_to(e.global_position) < Config.CROWD_RADIUS:
			n += 1
	return n


## How many other heroes are already going for `e`.
func _pursuers(e: Entity) -> int:
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		var o := h as Hero
		if o != self and o.goal == e:
			n += 1
	return n


## Best reward (monster, den or explore flag): reward * bias / (distance + bias distance),
## weighed by the hero's health (a hurt hero prefers to heal unless the reward is big or the
## target weak) and shared with other heroes (fewer pursuers = more attractive, capped).
## Score of a reward target the way _find_bounty weighs it (for comparing with loot).
func _bounty_score(e: Entity) -> float:
	var dist := global_position.distance_to(e.global_position)
	var reward := maxi(e.bounty, int(e.get_meta("lair_bounty", 0)))
	return reward * _bounty_bias(e) / (dist + Config.BOUNTY_DISTANCE_BIAS)


## How much this hero wants a reward of `e`'s kind: explore flags by "explore", caravan guard
## duty (knights love it) and everything else by greed. One rule for _find_bounty and
## _bounty_score.
func _bounty_bias(e: Entity) -> float:
	if e is ExploreFlag:
		return float(def["explore"])
	if e is Caravan:
		return greed * (1.6 if def.get("defender", false) else 1.0)
	return greed


## Veteran pride: the smallest reward this hero still cares about (0 below veteran levels).
func min_bounty() -> int:
	return maxi(0, level - Config.VETERAN_FROM_LEVEL + 1) * Config.VETERAN_BOUNTY_PER_LEVEL


func _find_bounty() -> Entity:
	var best: Entity = null
	var best_score := 0.0
	var hp_frac := hp / max_hp
	var hurt := Config.HURT_MIN + (1.0 - Config.HURT_MIN) * hp_frac * hp_frac
	for group: String in ["monsters", "lairs", "flags", "caravans"]:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e == null or not e.is_alive() or e.bounty <= 0:
				continue
			# Sealed or sleeping lairs without a bounty are left alone (is_targetable).
			if e is Building and not (e as Building).guarded() and not e.is_targetable():
				continue
			# A lair guarded by its boss: the reward pulls heroes to the boss instead.
			if e is Building and (e as Building).guarded():
				var boss := (e as Building).living_boss()
				if boss == null or not boss.is_targetable():
					continue
				var bounty := e.bounty
				e = boss
				if e.bounty < bounty:
					e.set_meta("lair_bounty", bounty)
			var others := _pursuers(e)
			var cap := int(Config.MAX_PURSUERS["lairs"]) if e is Monster and (e as Monster).is_boss() else int(Config.MAX_PURSUERS[group])
			if others >= cap and goal != e:
				continue
			if maxi(e.bounty, int(e.get_meta("lair_bounty", 0))) < min_bounty():
				continue  # veteran pride: too small to bother
			var bias := _bounty_bias(e)
			var dist := global_position.distance_to(e.global_position)
			var factor := hurt
			if e is Monster and e.hp < hp * 0.5:
				factor = maxf(factor, 0.8)  # a weak target is fine even when hurt
			var reward := maxi(e.bounty, int(e.get_meta("lair_bounty", 0)))
			var score := reward * bias / (dist + Config.BOUNTY_DISTANCE_BIAS) * factor / (1.0 + others)
			if score > best_score:
				best_score = score
				best = e
	# A tiny reward is not worth leaving the tavern for.
	if state == State.REST and best != null and best_score < 0.05:
		return null
	# A drinking rogue only gets up for a properly tempting reward.
	if state == State.DRINK and best != null and best_score < 0.08:
		return null
	return best


## The nearest monster attacking one of the kingdom's buildings within max_dist of this hero.
func _raider_near(max_dist: float) -> Entity:
	var best: Entity = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and is_instance_valid(m.target) and m.target is Building:
			var d := global_position.distance_to(m.global_position)
			if d < best_d:
				best_d = d
				best = m
	return best


func _nearest_known_den(max_dist: float) -> Entity:
	var best: Entity = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.is_targetable() and b.discovered:
			var d := global_position.distance_to(b.global_position) - b.radius
			if d < best_d:
				best_d = d
				best = b
	return best


## A blacksmith with gear this hero wants and can afford right now, or null.
func _find_shopping() -> Building:
	# A healing potion first (Marketplace), then gear (Blacksmith).
	if potions < Config.POTION_MAX:
		var market := _nearest_ready("marketplace")
		if market != null and not next_potion(int(market.stats["potion_tier"])).is_empty():
			return market
	# The nearest Blacksmith that has something better for this hero (a town may have two, of
	# different levels: a near Lv1 one must not hide a farther Lv3 one).
	var smith: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind != "blacksmith" or not b.is_ready() or (smith != null and not _closer(b, smith)):
			continue
		for slot: String in ["weapon", "armor"]:
			if not next_gear(slot, int(b.stats["gear_tier"])).is_empty():
				smith = b
				break
	if smith != null:
		return smith
	return _service_place()


func _nearest_ready(kind: String) -> Building:
	var best: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind == kind and b.is_ready() and (best == null or _closer(b, best)):
			best = b
	return best


## What this hero's bought gear cost in total (every tier up to the current one).
func gear_value() -> int:
	var v := 0
	for slot: String in ["weapon", "armor"]:
		for t in int(gear[slot]):
			v += int(Config.GEAR_TIERS[slot][t]["cost"])
	return v


## The best loot bag for this hero's personality, with its score (see Config "loot_*").
func _find_loot() -> Array:
	var best: LootBag = null
	var best_score := 0.0
	var bias: float = def.get("loot_bias", 0.0)
	var greedy := greed >= Config.LOOT_GREEDY
	if bias <= 0.0 and not greedy:
		return [null, 0.0]
	for n in get_tree().get_nodes_in_group("loot"):
		var bag := n as LootBag
		if bag == null or not bag.is_alive() or bag.value() <= 0 or bag.value() < int(def.get("loot_min", 0)):
			continue
		if _pursuers(bag) >= 1 and goal != bag:
			continue
		var dist := global_position.distance_to(bag.global_position)
		var ok := true
		if def.has("loot_max_dist") and dist > float(def["loot_max_dist"]) and not greedy:
			ok = false  # only on the way
		if def.get("loot_safe", false) and _monsters_near(bag.global_position, Config.LOOT_SAFE_RADIUS) > 0:
			ok = false
		if def.get("loot_no_crowd", false) and _monsters_near(bag.global_position, Config.CROWD_RADIUS) >= Config.ROGUE_CROWD:
			ok = false
		if not ok:
			continue
		var score := bag.value() * maxf(bias, 1.0 if greedy else 0.0) * (greed if greedy else 1.0) / (dist + Config.BOUNTY_DISTANCE_BIAS)
		if score > best_score:
			best_score = score
			best = bag
	return [best, best_score]


func _monsters_near(p: Vector2, r: float) -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		var e := m as Entity
		if e.is_alive() and e.global_position.distance_to(p) < r:
			n += 1
	return n


## The best potion a marketplace of `tier` sells that this hero can afford, or {}.
func next_potion(tier: int) -> Dictionary:
	for t in range(mini(tier, Config.POTIONS.size()), 0, -1):
		var p: Dictionary = Config.POTIONS[t - 1]
		if gold >= int(p["cost"]):
			return p
	return {}


## The next gear item of this hero's class (Config.gear_item) in `slot` that a smithy of `tier`
## sells and `purse` covers (the hero's gold; INF for a Monk, whose gear is free), or {}.
func next_gear(slot: String, tier: int, purse: float = -1.0) -> Dictionary:
	var next_tier: int = gear[slot] + 1
	var item := Config.gear_item(hero_class, slot, next_tier)
	if item.is_empty():
		return {}
	var money := gold if purse < 0.0 else purse
	if int(item.get("smith", next_tier)) <= tier and level >= int(item.get("hero_level", 1)) and money >= int(item["cost"]):
		return item
	return {}


## Puts on a bought gear item (the next tier of its slot): its bonus replaces the previous tier's.
func equip(slot: String, item: Dictionary) -> void:
	var prev := Config.gear_item(hero_class, slot, int(gear[slot]))
	gear[slot] = int(gear[slot]) + 1
	match str(item["effect"]):
		"damage":
			damage += float(item["damage"]) - (float(prev.get("damage", 0.0)) if str(prev.get("effect", "")) == "damage" else 0.0)
		"health":
			var gain := float(item["health"]) - float(prev.get("health", 0.0))
			max_hp += gain
			hp += gain
	# ("heal": her weapon's tier is read by _heal through gear_heal_mult)
	var by: Dictionary = Game.stats.get("gear_bought", {})
	by[hero_class] = int(by.get(hero_class, 0)) + 1
	Game.stats["gear_bought"] = by
	Game.float_text(global_position + Vector2(0, -64), str(item["name"]), Color(0.75, 0.85, 1.0))


## Heal multiplier of a holy weapon (Config.GEAR_EFFECT "heal"), 1.0 for every other weapon.
func gear_heal_mult() -> float:
	var it := Config.gear_item(hero_class, "weapon", int(gear["weapon"]))
	return 1.0 + float(it.get("heal", 0.0)) if str(it.get("effect", "")) == "heal" else 1.0


# --- Buffs and services (gold sinks) ------------------------------------------------------

## Active buffs: id -> {"until": t, "dmg", "armor", "taken"}; also when a service was last used.
var buffs: Dictionary = {}
var service_used: Dictionary = {}


func buff_sum(key: String) -> float:
	var s := 0.0
	for b: Dictionary in buffs.values():
		if Game.elapsed < float(b["until"]):
			s += float(b.get(key, 0.0))
	return s


func buff_prod(key: String) -> float:
	var p := 1.0
	for b: Dictionary in buffs.values():
		if Game.elapsed < float(b["until"]):
			p *= float(b.get(key, 1.0))
	return p


## Price of a service (Config.SERVICES) for this hero.
func service_cost(id: String) -> int:
	var s: Dictionary = Config.SERVICES[id]
	return int(s["cost"]) + int(s.get("cost_per_level", 0)) * level


## Would this hero buy service `id` now (affordable with reserve, not active, its kind of hero)?
func wants_service(id: String) -> bool:
	var s: Dictionary = Config.SERVICES[id]
	if s.get("who", "") == "greedy" and greed < Config.LOOT_GREEDY:
		return false
	if def.get("no_gold", false):
		return false
	if gold < service_cost(id) * float(s.get("reserve", 2.0)):
		return false
	if buffs.has(id) and Game.elapsed < float(buffs[id]["until"]):
		return false
	if Game.elapsed - float(service_used.get(id, -1000.0)) < float(s.get("cooldown", 0.0)):
		return false
	if float(s.get("heal", 0.0)) > 0.0 and not s.has("buff") and hp >= max_hp * 0.9:
		return false
	return true


## Applies a bought service's effect.
func use_service(id: String) -> void:
	var s: Dictionary = Config.SERVICES[id]
	service_used[id] = Game.elapsed
	if s.has("buff"):
		var b: Dictionary = (s["buff"] as Dictionary).duplicate()
		b["until"] = Game.elapsed + float(b.get("time", 60.0))
		buffs[id] = b
	if s.has("xp"):
		gain_xp(float(s["xp"]) * level)
	if s.has("heal"):
		hp = minf(max_hp, hp + max_hp * float(s["heal"]))
	Game.float_text(global_position + Vector2(0, -64), s["name"], Color(0.85, 0.8, 1.0))


## A building offering a service this hero wants now, or null.
func _service_place() -> Building:
	for id: String in Config.SERVICES:
		if not wants_service(id):
			continue
		var s: Dictionary = Config.SERVICES[id]
		var b: Building = home if s["where"] == "home" else _nearest_ready(s["where"])
		if is_instance_valid(b) and b.is_ready() and b.level >= int(s.get("min_level", 1)):
			return b
	return null


func quip(text: String) -> void:
	if _quip_cooldown > 0.0:
		return
	_quip_cooldown = 4.0
	Game.float_text(global_position + Vector2(0, -66), text, Color(0.95, 0.92, 0.85))


# --- Combat -----------------------------------------------------------------------------

## A blow before situational bonuses (rage, Rally, charge, sneak attack, backstab): damage with
## expertise, guild / feature bonuses and service buffs. The panel shows this number.
func base_hit() -> float:
	return damage * (1.0 + float(_expertise()[1]) + bonus_sum("dmg_bonus") + buff_sum("dmg"))


func attack_damage(t: Entity) -> float:
	var d := base_hit()
	# Berserker rage: more damage the more wounded (+rage x missing HP fraction).
	var rage: float = def.get("rage", 0.0)
	if rage > 0.0:
		d *= 1.0 + (rage + bonus_sum("rage_bonus")) * (1.0 - hp / max_hp)
	# A knight's Rally: heroes near one hit harder.
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		var rally: Dictionary = o.features.get("rally", {}).get("rally", {})
		if o != self and not rally.is_empty() and o.is_alive() and o.global_position.distance_to(global_position) < float(rally["radius"]):
			d *= 1.0 + float(rally["bonus"])
			break
	# Knight charge: the first blow after a run-up.
	var charge: Dictionary = def.get("charge", {})
	if not charge.is_empty() and _charge_ready:
		_charge_ready = false
		d *= float(charge["damage"]) + bonus_sum("charge_bonus")
		Game.float_text(global_position + Vector2(0, -60), "Charge!", Color(1.0, 0.8, 0.4))
	# Sneak Attack: extra damage against a foe already fighting another hero.
	if features.has("sneak_attack") and t != null and _engaged_by_other(t):
		d += Config.SNEAK_PER_2_LEVELS * ceilf(level / 2.0) * feat_prod("sneak_mult")
	var backstab: Dictionary = abilities.get("backstab", {})
	if not backstab.is_empty() and randf() < float(backstab["chance"]):
		d *= float(backstab["multiplier"])
		Game.float_text(global_position + Vector2(0, -60), "Backstab!", Color(1.0, 0.5, 0.4))
	return d


## Knights charge: farther than "min_dist" from the target they ride in faster, and the next
## blow hits harder (attack_damage).
func engage(t: Entity, delta: float) -> void:
	var charge: Dictionary = def.get("charge", {})
	if charge.is_empty() or t == null:
		super(t, delta)
		return
	if t != _charge_target:
		_charge_target = t
		_charge_ready = false
	if gap_to(t) > float(charge["min_dist"]):
		_charge_ready = true
	var s := speed
	if _charge_ready:
		speed = s * float(charge["speed"])
	super(t, delta)
	speed = s


func hit(t: Entity) -> void:
	var d := attack_damage(t)
	if ranged:
		# Deadeye: a double-damage shot now and then. Volley: up to N targets.
		if features.has("deadeye") and randf() < Config.DEADEYE_CHANCE:
			d *= Config.DEADEYE_MULT
		var splash := float(def.get("aoe", 0.0))
		if splash > 0.0:
			splash += bonus_sum("aoe_bonus")
		_casts += 1
		var every := int(bonus_min("meteor_every"))
		if every > 0 and _casts % every == 0:
			d *= Config.METEOR_DAMAGE
			splash *= Config.METEOR_AREA
		var p := shoot(t, d)
		p.splash = splash
		# Multishot / Spark / Chain Fire: more missiles at other foes in range.
		var more := int(feat_sum("targets") + bonus_sum("extra_arrows"))
		for n in get_tree().get_nodes_in_group("monsters"):
			if more <= 0:
				break
			var om := n as Monster
			if om != t and om.is_targetable() and om.visible and gap_to(om) <= attack_range:
				var q := shoot(om, attack_damage(om))
				q.splash = float(def.get("aoe", 0.0))
				more -= 1
		var volley: Dictionary = abilities.get("volley", {})
		if not volley.is_empty():
			var extra := int(volley["targets"]) - 1
			for n in get_tree().get_nodes_in_group("monsters"):
				if extra <= 0:
					break
				var m := n as Monster
				if m != t and m.is_alive() and m.visible and gap_to(m) <= attack_range:
					shoot(m, attack_damage(m))
					extra -= 1
		return
	var center := t.global_position
	t.take_damage(d, self)
	for cleave: Dictionary in [abilities.get("cleave", {}), features.get("great_cleave", {}).get("cleave", {})]:
		if cleave.is_empty():
			continue
		var left := int(cleave.get("targets", 99))
		for group in ["monsters", "lairs"]:
			for n in get_tree().get_nodes_in_group(group):
				var e := n as Entity
				if left > 0 and e != t and e.is_alive() and e.is_targetable() and e.global_position.distance_to(center) <= float(cleave["radius"]) + e.radius:
					e.take_damage(d * float(cleave["fraction"]), self)
					left -= 1


## Chance to dodge a blow from `attacker` (null: the chance against any foe, for the panel):
## expertise, features, guild abilities.
func dodge_chance(attacker: Entity = null) -> float:
	var dodge := float(_expertise()[2])
	if features.has("elusive"):
		dodge += Config.ELUSIVE_DODGE
	if features.has("slippery") and attacker is Monster and (attacker as Monster).raider:
		dodge += Config.SLIPPERY_DODGE
	if features.has("unbreakable"):
		dodge += Config.UNBREAKABLE_CHANCE
	if features.has("camouflage") and attacker is Unit and not (attacker as Unit).ranged:
		dodge += Config.CAMOUFLAGE_DODGE
	return dodge + bonus_sum("dodge")


## Armor right now: base, features, a curse, service buffs.
func armor_now() -> float:
	return current_armor() + buff_sum("armor")


func take_damage(amount: float, attacker: Entity) -> void:
	if not is_alive() or is_vanished():
		return
	var pierce := attacker is Monster and (attacker as Monster).ignores_armor()
	var shield: Dictionary = abilities.get("shield_wall", {})
	if not shield.is_empty() and not pierce:
		amount *= float(shield["damage_taken"])
	if randf() < dodge_chance(attacker):
		Game.float_text(global_position + Vector2(0, -58), "Dodge", Color(0.8, 0.9, 1.0))
		return
	if features.has("tough") and not pierce:
		amount *= Config.TOUGH_DAMAGE_TAKEN
	if Game.elapsed < vuln_until:
		amount *= 1.0 + vuln_mult
	amount *= buff_prod("taken")
	var arm := armor_now()
	if not pierce and arm > 0.0:
		amount = Unit.after_armor(amount, arm)
	# Berserker's Undying: once per fight a killing blow leaves it at 1 HP.
	if hp - amount <= 0.0 and bonus_sum("undying") > 0.0 and not _undying_used:
		_undying_used = true
		hp = 1.0
		Game.float_text(global_position + Vector2(0, -72), "Undying!", Color(1.0, 0.4, 0.3))
		return
	# Martyr / Resurrection: a priestess close by saves a hero from a killing blow.
	if hp - amount <= 0.0 and _saved_by_priestess():
		return
	if features.has("second_wind") and not _second_wind_used and hp - amount < max_hp * Config.SECOND_WIND_BELOW:
		_second_wind_used = true
		hp = minf(max_hp, hp + max_hp * Config.SECOND_WIND_HEAL)
		Game.float_text(global_position + Vector2(0, -72), "Second Wind!", Color(0.6, 1.0, 0.6))
	# Vanish: a rogue about to drop low disappears instead of taking the hit.
	var vanish: Dictionary = abilities.get("vanish", {})
	if not vanish.is_empty() and Game.elapsed >= _vanish_ready_at \
			and hp - amount < max_hp * float(vanish["at_fraction"]):
		_vanished_until = Game.elapsed + float(vanish["duration"])
		_vanish_ready_at = Game.elapsed + float(vanish["cooldown"])
		_start_rest(true)
		Game.say("%s vanishes into the shadows!" % hero_name)
		return
	_last_hurt = Game.elapsed
	_hit_since_plan = true  # interrupt: re-plan at once
	super(amount, attacker)


## Expected combat numbers for the power table (--probe-power): HP, damage per hit and hits per
## second against `foe`, extra targets per attack in a crowd, and the share of a hit `attacker`
## would land on this hero (dodge, armor, Tough).
func power_profile(foe: Monster) -> Dictionary:
	var dmg := 0.0
	for i in 20:
		dmg += attack_damage(foe)
	dmg /= 20.0
	if features.has("deadeye"):
		dmg *= 1.0 + Config.DEADEYE_CHANCE * (Config.DEADEYE_MULT - 1.0)
	var every := int(feat_min("meteor_every"))
	if every > 0:
		dmg *= 1.0 + (Config.METEOR_DAMAGE - 1.0) / every
	var extra := feat_sum("targets")
	if def.get("aoe", 0.0) > 0.0:
		extra += 3.0 * (1.0 + feat_sum("aoe_bonus") / 40.0)  # a fire bolt splashes a clump
	for cl: Dictionary in [abilities.get("cleave", {}), features.get("great_cleave", {}).get("cleave", {})]:
		if not cl.is_empty():
			extra += float(cl.get("targets", 2)) * float(cl["fraction"])
	var taken := 1.0 - minf(dodge_chance(foe), 0.75)
	if features.has("tough"):
		taken *= Config.TOUGH_DAMAGE_TAKEN
	return {"hp": max_hp, "hit": dmg, "rate": 1.0 / attack_cooldown, "extra": extra, "taken": taken, "armor": armor}


func _saved_by_priestess() -> bool:
	for n in get_tree().get_nodes_in_group("heroes"):
		var p := n as Hero
		var cd := p.feat_min("revive_cooldown")
		if p.is_alive() and p != self and cd > 0.0 and Game.elapsed >= p.revive_ready_at \
				and p.inside == null and p.global_position.distance_to(global_position) < Config.MARTYR_RADIUS:
			p.revive_ready_at = Game.elapsed + cd
			hp = max_hp * Config.MARTYR_HP
			Game.float_text(global_position + Vector2(0, -74), "Saved!", Color(1.0, 0.95, 0.6))
			Game.say("%s pulled %s back from death!" % [p.hero_name, hero_name])
			return true
	return false


## Called by the kingdom when this hero killed something worth `reward` gold.
## Gold (and a kill) from the kingdom; XP comes separately through gain_xp.
func reward(amount: int, was_kill: bool) -> void:
	# Monks take no gold: it goes to the treasury.
	if def.get("no_gold", false):
		Game.add_gold(amount)
		if was_kill:
			kills += 1
		return
	gold += amount
	if amount > 0:
		Game.float_text(global_position + Vector2(0, -64), "+%dg" % amount, Color(1.0, 0.85, 0.35))
	if was_kill:
		kills += 1


## XP for killing a monster of `monster_level`: less from foes below the hero's level.
func xp_for_kill(monster_level: int) -> float:
	var diff := monster_level - level
	var f := 1.0 + (Config.XP_ABOVE * diff if diff >= 0 else Config.XP_BELOW * diff)
	f = clampf(f, Config.XP_DIFF_RANGE[0], Config.XP_DIFF_RANGE[1])
	return Config.XP_PER_MONSTER_LEVEL * monster_level * f


func gain_xp(amount: float) -> void:
	xp += amount
	while level < Config.HERO_MAX_LEVEL and xp >= xp_needed(level + 1):
		_level_up()


## Total XP needed to reach `lvl` (lvl >= 2).
static func xp_needed(lvl: int) -> float:
	return float(Config.XP_TO_LEVEL[clampi(lvl - 2, 0, Config.XP_TO_LEVEL.size() - 1)])


## 0..1 progress toward the next level.
func xp_fraction() -> float:
	if level >= Config.HERO_MAX_LEVEL:
		return 1.0
	var lo := 0.0 if level <= 1 else xp_needed(level)
	return clampf((xp - lo) / (xp_needed(level + 1) - lo), 0.0, 1.0)


## [from level, damage bonus, dodge] of the hero's current expertise step.
func _expertise() -> Array:
	var best: Array = Config.EXPERTISE[0]
	for e: Array in Config.EXPERTISE:
		if level >= int(e[0]):
			best = e
	return best


func _engaged_by_other(t: Entity) -> bool:
	for h in get_tree().get_nodes_in_group("heroes"):
		if h != self and (h as Hero).target == t:
			return true
	return false


## Every level: HP (class hit die, x3 from level 11) and damage; stat boosts at 4/8/12/16/19
## (brave heroes train toughness, greedy ones their blade); class features at 3/5/7/9 and
## 11/13/15/17/20. Full heal.
func _level_up() -> void:
	level += 1
	_leveled_at = Game.elapsed
	var epic := level >= Config.EPIC_FROM_LEVEL
	max_hp += float(def["hp_per_level"]) * (Config.EPIC_HP_MULT if epic else 1.0)
	damage += float(def["damage"]) * Config.EPIC_DAMAGE_GROWTH if epic else 1.0
	var news := ""
	if Config.STAT_BOOST_LEVELS.has(level):
		if greed >= 1.3:
			damage *= 1.0 + Config.STAT_BOOST
			news = "sharper blade"
		else:
			max_hp *= 1.0 + Config.STAT_BOOST
			news = "tougher"
	var feats: Dictionary = Config.HERO_FEATURES.get(hero_class, {})
	if feats.has(level):
		var f: Dictionary = feats[level]
		features[f["id"]] = f
		news = f["name"]
		if f["id"] == "extra_attack":
			attack_cooldown /= Config.WARRIOR_EXTRA_ATTACK
		elif f["id"] == "double_shot":
			attack_cooldown /= Config.EXTRA_ATTACK_SPEED
		# Generic one-time effects (see Config.HERO_FEATURES).
		attack_cooldown /= float(f.get("attack_speed", 1.0))
		damage *= float(f.get("damage_mult", 1.0))
		max_hp *= float(f.get("hp_mult", 1.0))
	refresh_combat_stats()
	hp = max_hp
	Game.float_text(global_position + Vector2(0, -76), "Level %d!" % level, Color(0.6, 1.0, 0.6))
	Game.say("%s reached level %d%s!" % [hero_name, level, (": " + news) if news != "" else ""])


## The next level that brings a feature or a boost, as text ("Level 5: Extra Attack"), or "".
func next_milestone() -> String:
	var feats: Dictionary = Config.HERO_FEATURES.get(hero_class, {})
	for l in range(level + 1, Config.HERO_MAX_LEVEL + 1):
		if feats.has(l):
			return "Level %d: %s" % [l, feats[l]["name"]]
		if Config.STAT_BOOST_LEVELS.has(l):
			return "Level %d: training (+%d%% %s)" % [l, int(Config.STAT_BOOST * 100.0), "damage" if greed >= 1.3 else "HP"]
		for e: Array in Config.EXPERTISE:
			if int(e[0]) == l:
				return "Level %d: expertise (+%d%% damage)" % [l, int(float(e[1]) * 100.0)]
	return ""


# --- Selection panel ---------------------------------------------------------------------

func subtitle() -> String:
	return "Hero  ·  %s" % class_label()


func _personality() -> String:
	var parts: Array[String] = []
	var g := "Greedy" if greed >= 1.6 else ("Dutiful" if greed < 1.0 else "Fair")
	parts.append("%s (bounties x%.1f)" % [g, greed])
	var brave := "Brave" if retreat_at < 0.3 else ("Cautious" if retreat_at >= 0.45 else "Steady")
	parts.append("%s: flees below %d%% HP, back to bounties at %d%%" % [brave, int(retreat_at * 100.0), int(rest_until * 100.0)])
	if is_rogue():
		parts.append("bolts when %d+ monsters are near" % Config.ROGUE_CROWD)
	if def.get("support", false):
		parts[0] = "Selfless (hunts no rewards)"
	if def.get("town_guard", false):
		parts[0] = "Takes no gold, guards the town and joins bounty parties"
	if def.get("rage", 0.0) > 0.0:
		parts[1] = "Never retreats; rage grows as it bleeds"
	return "[color=#c9a878]%s[/color]" % ", ".join(parts)


## "Weapon: Steel Sword (+6 dmg)  ·  Armor: Padded Jerkin (base)" for any class.
func gear_text() -> String:
	var base: Dictionary = Config.BASE_GEAR.get(hero_class, {"weapon": "Weapon", "armor": "Clothes"})
	var parts: Array[String] = []
	for slot: String in ["weapon", "armor"]:
		var label := "Weapon" if slot == "weapon" else "Armor"
		var t: int = gear[slot]
		if t > 0:
			var it := Config.gear_item(hero_class, slot, t)
			parts.append("%s: %s (%s)" % [label, it["name"], Config.gear_fx(it)])
		else:
			parts.append("%s: %s (base)" % [label, base[slot]])
	return "\n".join(parts)


## Status line for the panel, e.g. "Heading to the Tavern" / "Resting at the Castle".
func status_text() -> String:
	if inside != null and state == State.DRINK:
		return "Drinking at the %s" % inside.display_name()
	if inside != null:
		return "Resting in the %s  %d%% -> 100%%" % [inside.display_name(), int(hp / max_hp * 100.0)]
	if state == State.SUPPORT and is_instance_valid(ward):
		return ("Healing %s" if ward.hp < ward.max_hp * 0.95 else "Following %s") % ward.hero_name
	if state == State.REST or state == State.RETREAT:
		var rest := _rest_place()
		var where := rest.display_name() if rest != null else "safety"
		if rest != null and _near(rest):
			return "Resting at the %s" % where
		return ("Fleeing to the %s" if state == State.RETREAT else "Heading to the %s") % where
	return STATE_LABEL[state]


## The hero card (selection panel): every number read from the live hero (after level, features,
## guild abilities, gear and buffs), grouped: stats in two columns, then gear, buffs, abilities,
## personality. Long descriptions are tooltips ([hint]).
func describe() -> String:
	var lines: Array[String] = ["Status: %s" % status_text()]
	if level < Config.HERO_MAX_LEVEL:
		var need := xp_needed(level + 1)
		lines.append("Level %d  ·  XP %d / %d (%d to go)" % [level, int(xp), int(need), maxi(0, int(need - xp))])
	else:
		lines.append("Level %d (max)" % level)
	var cells: Array[String] = []
	var weapon := Config.gear_item(hero_class, "weapon", int(gear["weapon"]))
	var gear_dmg := float(weapon.get("damage", 0.0)) if str(weapon.get("effect", "")) == "damage" else 0.0
	cells.append("Damage %d%s" % [roundi(base_hit()), (" (+%d gear)" % int(gear_dmg)) if gear_dmg > 0.0 else ""])
	cells.append("Attacks %.2f/s" % (1.0 / maxf(attack_cooldown, 0.01)))
	cells.append("Range %d" % int(attack_range))
	cells.append("Armor %s" % _num(armor_now()))
	cells.append("Dodge %d%%" % roundi(dodge_chance() * 100.0))
	cells.append("Speed %d" % int(speed))
	cells.append("Notices %d px" % int(float(def.get("aggro", 0.0))))
	cells.append("%s damage" % str(def.get("damage_type", "physical")).capitalize())
	var resist: Dictionary = def.get("resist", {})
	for kind: String in resist:
		cells.append("Resists %s %d%%" % [kind, roundi(float(resist[kind]) * 100.0)])
	if float(def.get("heal", 0.0)) > 0.0:
		var gh := gear_heal_mult() - 1.0
		cells.append("Heals %d / %.1fs%s" % [roundi(heal_amount()), float(def["heal_cooldown"]), (" (+%d%% gear)" % roundi(gh * 100.0)) if gh > 0.0 else ""])
	if aura_heal() > 0.0:
		cells.append("Aura %s HP/s, %d px" % [_num(aura_heal()), int(float(def.get("aura_radius", 0.0)))])
	cells.append("Gold %d" % int(gold) if not def.get("no_gold", false) else "No gold")
	cells.append("Kills %d" % kills)
	var table := "[font_size=13][table=2]"
	for c in cells:
		table += "[cell]%s   [/cell]" % c
	lines.append(table + "[/table][/font_size]")
	lines.append(gear_text())
	if potions > 0:
		lines.append("Potions: %d (heals %d)" % [potions, int(potion_heal)])
	var active: Array[String] = []
	for id: String in buffs:
		var b: Dictionary = buffs[id]
		var left := float(b["until"]) - Game.elapsed
		if left <= 0.0:
			continue
		var fx: Array[String] = []
		if float(b.get("dmg", 0.0)) != 0.0:
			fx.append("+%d%% dmg" % roundi(float(b["dmg"]) * 100.0))
		if float(b.get("armor", 0.0)) != 0.0:
			fx.append("+%s armor" % _num(float(b["armor"])))
		if b.has("taken") and float(b["taken"]) != 1.0:
			fx.append("-%d%% damage taken" % roundi((1.0 - float(b["taken"])) * 100.0))
		var bname := str((Config.SERVICES.get(id, {}) as Dictionary).get("name", id))
		active.append("%s %s (%ds)" % [bname, " ".join(fx), int(ceilf(left))])
	if not active.is_empty():
		lines.append("[color=#ffd27a]Buffs: %s[/color]" % ", ".join(active))
	var names: Array[String] = []
	for a: String in abilities:
		names.append("[hint=%s]%s[/hint]" % [_hint_text(str(abilities[a].get("description", ""))), abilities[a]["name"]])
	if not names.is_empty():
		lines.append("[color=#9fd8ff]Guild: %s[/color]" % ", ".join(names))
	var fnames: Array[String] = []
	for f: String in features:
		fnames.append("[hint=%s]%s[/hint]" % [_hint_text(str(features[f].get("description", ""))), features[f]["name"]])
	if not fnames.is_empty():
		lines.append("[color=#b6e39c]%s[/color]" % ", ".join(fnames))
	lines.append(_personality())
	var nxt := next_milestone()
	if nxt != "":
		lines.append("[color=#aaaab9]Next: %s[/color]" % nxt)
	if min_bounty() > 0:
		lines.append("[color=#e0b070]Veteran: ignores bounties under %dg[/color]" % min_bounty())
	lines.append("[color=#aaaab9][hint=%s]About the %s[/hint][/color]" % [_hint_text(str(def["description"])), class_label()])
	return "\n".join(lines)


## A number without a needless ".0".
static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


## Text safe inside a [hint=...] tag.
static func _hint_text(t: String) -> String:
	return t.replace("[", "(").replace("]", ")").replace("\n", " ")
