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
## Wave timers of the stronger creep tiers (Config.RAID_TIERS): tier -> next wave time; and how
## many waves each tier has joined (their allowance grows with it). The weak tier uses _next_raid.
var _tier_next: Dictionary = {}
var _tier_waves: Dictionary = {}
var _pack_i: int = 0
## The Monastery's order on this map: "" until the first recruit there, then that class (the
## other order leaves for the rest of the map; saved).
var monastery_order: String = ""
## Zone maps (Phase 3): which zones are awake (raid and grow). Null on classic maps.
var zones: ZoneState = null


func setup(world_node: Node2D, castle_building: Building) -> Kingdom:
	world = world_node
	castle = castle_building
	if Game.layout != null and not Game.layout.zones.is_empty():
		zones = ZoneState.new().setup(Game.layout)
	return self


## A lair takes part in raids and growth (always, except in a dormant zone).
func den_awake(den: Building) -> bool:
	return zones == null or zones.den_awake(den)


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

	if zones != null:
		zones.update(delta, get_tree())
	_update_raids()
	_update_workers()
	_update_towers(delta)

	_fog_timer -= delta
	if _fog_timer <= 0.0:
		_fog_timer = Config.FOG_UPDATE
		update_fog()

	# Maps with quest objectives (Scenario) win and lose by them; others by clearing the lairs.
	if (scenario == null or not scenario.has_objectives()) and (dens_left() == 0 or _share_victory()):
		finish(true)


## Raid waves (map info "raids": {"first": s, "interval": s, "min": n, "growth": n per wave,
## "size_cap": n, "level": monster level, "level_growth": levels per wave, "pack": [kinds],
## "tiers": {tier: overrides}}). Between waves the lairs' monsters muster at home (they only
## fight heroes who come close). When a wave starts, EVERY lair sends part of its muster at once
## and extra raiders fill the weak part up to "min" (+ "growth" per weak wave), spread over the
## lairs, so the attack comes from several sides together; stronger tiers (Config.RAID_TIERS)
## join on their own timers. Each lair's group marches at its slowest member's speed so it
## arrives as one. Announced RAID_WARNING s ahead.
const RAID_WARNING := 12.0
## Quest objectives and events (scripts/scenario.gd); null on maps without them.
var scenario: Scenario = null
## Quest events may hold the waves back (Scenario pause_raids) until this time.
var raids_paused_until: float = -1.0
## Wave log for the wave probe: [{"t", "den", "n"}] per lair group sent.
var wave_log: Array = []


func _update_raids() -> void:
	var raids: Dictionary = Game.map_value("raids", {})
	if raids.is_empty() or dens_left() == 0:
		return
	if _next_raid < 0.0:
		_next_raid = float(raids["first"])
	for tier: String in Config.RAID_TIERS:
		if not _tier_next.has(tier):
			_tier_next[tier] = float(_tier_def(tier, raids)["first"])
	if Game.elapsed < raids_paused_until:
		var hold := Game.elapsed + RAID_WARNING + 1.0
		_next_raid = maxf(_next_raid, hold)
		for tier: String in _tier_next:
			_tier_next[tier] = maxf(float(_tier_next[tier]), hold)
		_raid_warned = false
		return
	# The next wave: the earliest tier timer, joined by every tier due within RAID_MERGE of it.
	var t0 := _next_raid
	for tier: String in _tier_next:
		t0 = minf(t0, float(_tier_next[tier]))
	var due := _tiers_due(t0)
	# Tiers no lair can send just let their timer run on (no empty wave, no warning).
	var tiers: Array[String] = []
	for tier in due:
		if tier == "weak" or _tier_has_lairs(tier):
			tiers.append(tier)
	if not tiers.is_empty() and not _raid_warned and Game.elapsed >= t0 - RAID_WARNING:
		_raid_warned = true
		_warn_wave(tiers)
	if Game.elapsed >= t0:
		if not tiers.is_empty():
			_send_wave(raids, tiers)
			_raids_sent += 1
		_raid_warned = false
		# Timers stay on a fixed grid from the map start (first + k * interval): a pause or a
		# merge delays one wave, the next ones snap back to the grid.
		var now := Game.elapsed
		if due.has("weak"):
			_next_raid = _grid_next(float(raids["first"]), float(raids["interval"]), now)
			if tiers.has("weak"):
				_tier_waves["weak"] = int(_tier_waves.get("weak", 0)) + 1
		for tier in due:
			if tier != "weak":
				if tiers.has(tier):
					_tier_waves[tier] = int(_tier_waves.get(tier, 0)) + 1
				var td := _tier_def(tier, raids)
				_tier_next[tier] = _grid_next(float(td["first"]), float(td["interval"]), now)


## The first grid time (first + k * interval) after `now` (+ a margin so a wave sent a bit late
## does not fire twice).
func _grid_next(first: float, interval: float, now: float) -> float:
	if interval <= 0.0:
		return INF
	var k := floori((now - first) / interval + 0.5) + 1
	return first + maxi(k, 1) * interval


## A tier's wave timing and size (Config.RAID_TIERS, map "raids" "tiers" overrides per key).
func _tier_def(tier: String, raids: Dictionary) -> Dictionary:
	var d: Dictionary = (Config.RAID_TIERS.get(tier, {}) as Dictionary).duplicate()
	d.merge(raids.get("tiers", {}).get(tier, {}), true)
	return d


## The tiers whose timers fall within RAID_MERGE s of t0 (one big wave when they line up).
func _tiers_due(t0: float) -> Array[String]:
	var out: Array[String] = []
	if _next_raid <= t0 + Config.RAID_MERGE:
		out.append("weak")
	for tier: String in _tier_next:
		if float(_tier_next[tier]) <= t0 + Config.RAID_MERGE:
			out.append(tier)
	return out


## True if an awake lair (or the map's raid pack) can send monsters of `tier`.
func _tier_has_lairs(tier: String) -> bool:
	for k: String in Game.map_value("raids", {}).get("pack", []):
		if Config.creep_tier(k) == tier:
			return true
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.is_alive() and b.lair_state == "awake" and den_awake(b):
			for k: String in b.stats.get("enemies", []):
				if Config.creep_tier(k) == tier:
					return true
	return false


func _warn_wave(tiers: Array[String]) -> void:
	var sides := _sides_text()
	if tiers.has("strong") and tiers.size() >= 3:
		_banner("A great host gathers! Every lair marches on you at once, from %s." % sides)
	elif tiers.has("strong"):
		_banner("Trolls and wyverns march with the next attack, from %s! Gather your heroes." % sides)
	elif tiers.has("medium") and tiers.size() >= 2:
		Game.say("A big attack gathers at the lairs! It comes from %s." % sides)
	else:
		Game.say("The monsters are gathering at their lairs! An attack comes from %s." % sides)


func _banner(text: String) -> void:
	if scenario != null:
		scenario.say(text, "banner")
	else:
		Game.say(text)


## Every lair sends its mustered monsters of the wave's tiers plus its share of the extra raiders.
func _send_wave(raids: Dictionary, tiers: Array[String]) -> void:
	var dens: Array[Building] = []
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.is_alive() and den_awake(b) and b.lair_state == "awake":
			dens.append(b)
	# Extra (weak) raiders grow per weak wave up to "size_cap"; past the cap only their level grows.
	# The weak part of a wave: "min" monsters (muster included) at the first weak wave, "growth"
	# more per weak wave after it, up to "size_cap".
	var extra := 0
	if tiers.has("weak"):
		var n := int(_tier_waves.get("weak", 0))
		extra = mini(int(raids.get("min", Config.WAVE_MIN_SIZE)) + roundi(float(raids.get("growth", 1)) * n), int(raids.get("size_cap", 999)))
	var lvl := int(raids.get("level", 1)) + int(float(raids.get("level_growth", 0.0)) * _raids_sent) + Game.den_growth
	_wave(dens, extra, lvl, raids, tiers)


## A quest wave right now (Scenario raid_now): from every awake lair ("all") or those of a tag/id.
## It brings every tier whose first wave time has come.
func wave_from(sel: String, extra: int) -> void:
	var raids: Dictionary = Game.map_value("raids", {})
	var dens: Array[Building] = []
	if sel == "all" or scenario == null:
		for n in get_tree().get_nodes_in_group("lairs"):
			var b := n as Building
			if b.is_alive() and b.lair_state != "sealed":
				dens.append(b)
	else:
		for b in scenario.lairs(sel):
			if b.is_alive() and b.lair_state != "sealed":
				dens.append(b)
	var tiers: Array[String] = ["weak"]
	for tier: String in Config.RAID_TIERS:
		if Game.elapsed >= float(_tier_def(tier, raids)["first"]):
			tiers.append(tier)
	var lvl := int(raids.get("level", 1)) + int(float(raids.get("level_growth", 0.0)) * _raids_sent) + Game.den_growth
	_wave(dens, extra, lvl, raids, tiers)


## How many monsters of a non-weak tier one wave may bring: "per_wave", one more every
## "grow_waves" waves of that tier, up to "cap".
func _tier_allowance(tier: String, raids: Dictionary) -> int:
	var d := _tier_def(tier, raids)
	var n := int(d.get("per_wave", 1)) + int(_tier_waves.get(tier, 0)) / maxi(1, int(d.get("grow_waves", 2)))
	return mini(n, int(d.get("cap", n)))


func _wave(dens: Array[Building], extra: int, lvl: int, raids: Dictionary, tiers: Array[String]) -> void:
	if dens.is_empty():
		return
	var total := 0
	# Monsters of a tier not in this wave (or past its allowance) stay home and guard their lair.
	var left := {}
	for tier: String in Config.RAID_TIERS:
		left[tier] = _tier_allowance(tier, raids) if tiers.has(tier) else 0
	var kinds := {}
	var sides := 0
	# Pass 1: the mustered monsters that join (WAVE_DEN_SHARE of each lair's, rounded up).
	var groups: Array = []
	var mustered_n := 0
	for den in dens:
		var group: Array[Monster] = []
		var mustered: Array[Monster] = []
		for m in den.monsters():
			if m.is_alive() and not m.raider and not m.is_boss() and not m.guardian:
				var tier := Config.creep_tier(m.enemy_kind)
				if tier == "elite" or not _kind_ready(m.enemy_kind, raids):
					continue
				if tier != "weak":
					if int(left.get(tier, 0)) <= 0:
						continue
					left[tier] = int(left[tier]) - 1
				elif not tiers.has("weak"):
					continue
				mustered.append(m)
		for k in ceili(mustered.size() * Config.WAVE_DEN_SHARE):
			group.append(mustered[k])
			if Config.creep_tier(mustered[k].enemy_kind) == "weak":
				mustered_n += 1
		groups.append(group)
	# Pass 2: extra raiders fill the weak part up to its size (`extra`, counting the muster),
	# spread round-robin from a random lair so a wave always comes from several sides.
	var fill := maxi(0, extra - mustered_n)
	var shares: Array[int] = []
	shares.resize(dens.size())
	shares.fill(0)
	var start := randi() % dens.size()
	for i in fill:
		shares[(start + i) % dens.size()] += 1
	for di in dens.size():
		var den := dens[di]
		var group: Array[Monster] = groups[di]
		var pack: Array[String] = []
		for kind in _raid_pack(den, shares[di]):
			var tier := Config.creep_tier(kind)
			if not _kind_ready(kind, raids):
				pack.append(_light_kind(den))
			elif tier == "weak":
				pack.append(kind)
			elif int(left.get(tier, 0)) > 0:
				left[tier] = int(left[tier]) - 1
				pack.append(kind)
			else:
				pack.append(_light_kind(den))
		# Medium/strong tiers bring the rest of their allowance from the map's pack (from a lair
		# of that tier if there is one, else the last lair).
		for tier: String in left:
			if tiers.has(tier) and int(left[tier]) > 0 and (_den_has_tier(den, tier) or di == dens.size() - 1):
				for k: String in raids.get("pack", den.stats.get("enemies", [])):
					if Config.creep_tier(k) == tier and int(left[tier]) > 0 and _kind_ready(k, raids):
						left[tier] = int(left[tier]) - 1
						pack.append(k)
		# A deep lair's raiders are at least its own level (zone maps).
		var den_lvl := maxi(lvl, int(den.stats.get("min_level", 1)) + Game.den_growth)
		for kind: String in pack:
			var m := den.spawn_monster(den_lvl, kind)
			m.den = null  # not counted against the den's own monsters
			group.append(m)
		if group.is_empty():
			continue
		# March together: the group moves at its slowest member's speed.
		var slowest := INF
		for m in group:
			slowest = minf(slowest, m.speed)
		for m in group:
			m.raider = true
			m.speed = slowest
			m.set_meta("wave", _raids_sent)
			m.set_meta("wave_sent", Game.elapsed)
		total += group.size()
		for m in group:
			kinds[m.enemy_kind] = int(kinds.get(m.enemy_kind, 0)) + 1
		sides += 1
		wave_log.append({"t": Game.elapsed, "den": den.display_name(), "n": group.size(), "pos": den.global_position})
	# Scripted bands waiting for a wave (Scenario spawn "raid") march with this one.
	var joiners: Array[Monster] = []
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.has_meta("join_wave") and not m.raider:
			joiners.append(m)
	for m in joiners:
		m.remove_meta("join_wave")
		m.guardian = false
		m.raider = true
		m.set_meta("wave", _raids_sent)
		m.set_meta("wave_sent", Game.elapsed)
		kinds[m.enemy_kind] = int(kinds.get(m.enemy_kind, 0)) + 1
	total += joiners.size()
	Game.stats["waves"] = int(Game.stats.get("waves", 0)) + 1
	if total > 0:
		print("WAVE t=%d tiers=%s n=%d lairs=%d %s" % [int(Game.elapsed), ",".join(tiers), total, sides, kinds])
	Game.say("RAID! %d monsters attack from %s!" % [total, _sides_text()])


## "the north, the east and the south-west": where the lairs are, as seen from the castle.
func _sides_text() -> String:
	var sides: Array[String] = []
	for n in get_tree().get_nodes_in_group("lairs"):
		if not den_awake(n as Building):
			continue
		var d := _direction((n as Node2D).global_position)
		if not sides.has(d):
			sides.append(d)
	if sides.is_empty():
		return "the wilds"
	if sides.size() >= 4:
		return "all sides"
	if sides.size() == 1:
		return "the " + sides[0]
	return "the " + ", the ".join(sides.slice(0, sides.size() - 1)) + " and the " + sides[-1]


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


## Workers: the castle keeps WORKERS_BASE + castle level of them; a dead one is replaced after
## WORKER_REPLACE_TIME.
var _worker_ready_at: float = 0.0


func max_workers() -> int:
	return Config.WORKERS_BASE + castle_level() if is_instance_valid(castle) and castle.is_alive() else 0


func _update_workers() -> void:
	if not is_instance_valid(castle) or not castle.is_alive():
		return
	var n := get_tree().get_nodes_in_group("workers").size()
	if n < max_workers() and Game.elapsed >= _worker_ready_at:
		var w := Worker.new()
		w.position = castle.door()
		world.add_child(w)
		_worker_ready_at = Game.elapsed + 0.5


func on_worker_died() -> void:
	_worker_ready_at = maxf(_worker_ready_at, Game.elapsed + Config.WORKER_REPLACE_TIME)
	Game.say("A worker was killed. The castle will send another in %d s." % int(Config.WORKER_REPLACE_TIME))


## "Workers 2/3: Building the Tavern, Repairing the Castle, Idle" for the castle panel.
func workers_text() -> String:
	var parts: Array[String] = []
	for w in get_tree().get_nodes_in_group("workers"):
		parts.append((w as Worker).status_text())
	return "Workers %d/%d%s" % [parts.size(), max_workers(), (": " + ", ".join(parts)) if not parts.is_empty() else ""]


## Is a raid pack in the field right now?
func raid_active() -> bool:
	for n in get_tree().get_nodes_in_group("monsters"):
		if (n as Monster).raider:
			return true
	return false


## Seconds until the next raid wave (INF when this map has none).
func seconds_to_raid() -> float:
	var raids: Dictionary = Game.map_value("raids", {})
	if raids.is_empty() or dens_left() == 0:
		return INF
	var t := _next_raid if _next_raid >= 0.0 else float(raids.get("first", 120.0))
	for tier: String in _tier_next:
		if _tier_has_lairs(tier):
			t = minf(t, float(_tier_next[tier]))
	t = maxf(t, raids_paused_until)
	return maxf(0.0, t - Game.elapsed)


## The kinds in a raid of `size`: the map's "pack" list repeated (e.g. ["wolf", "wolf", "bandit"]),
## else the den's own spawn list.
func _raid_pack(den: Building, size: int) -> Array[String]:
	var src: Array = Game.map_value("raids", {}).get("pack", den.stats.get("enemies", ["wolf"]))
	var out: Array[String] = []
	for i in size:
		# A running index across lairs and waves, so the whole pack list shows up (not only its head).
		var k: String = src[_pack_i % src.size()]
		_pack_i += 1
		out.append(k if Config.ENEMIES.has(k) else Config.FALLBACK_ENEMY)
	return out


func _den_has_tier(den: Building, tier: String) -> bool:
	for k: String in den.stats.get("enemies", []):
		if Config.creep_tier(k) == tier:
			return true
	return false


## False while the map holds `kind` out of the waves ("raids" "kind_after": {kind: s}).
func _kind_ready(kind: String, raids: Dictionary) -> bool:
	return Game.elapsed >= float((raids.get("kind_after", {}) as Dictionary).get(kind, 0.0))


## A weak raider kind: the map pack's or the den's first light kind.
func _light_kind(den: Building) -> String:
	for src: Array in [Game.map_value("raids", {}).get("pack", []), den.stats.get("enemies", [])]:
		for k: String in src:
			if Config.creep_tier(k) == "weak" and Config.ENEMIES.has(k) and _kind_ready(k, Game.map_value("raids", {})):
				return k
	return Config.FALLBACK_ENEMY


## "wolves and bandits" for a pack.
func _pack_names(pack: Array[String]) -> String:
	var names: Array[String] = []
	for k in pack:
		var n := Config.plural(k).to_lower()
		if not names.has(n):
			names.append(n)
	return " and ".join(names)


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
	var n := 0
	for d in get_tree().get_nodes_in_group("lairs"):
		if (d as Building).lair_state != "sealed":
			n += 1
	return n


## Big zone maps (map info "victory_lair_share" < 1, docs/MAPGEN-PLAN.md 5.5): won when every
## boss lair is gone and that share of all lairs is destroyed.
func _share_victory() -> bool:
	var share := float(Game.map_value("victory_lair_share", 1.0))
	if share >= 1.0 or Game.layout == null:
		return false
	for n in get_tree().get_nodes_in_group("lairs"):
		if str((n as Building).stats.get("boss", "")) != "":
			return false
	var total := Game.layout.dens.size()
	return total > 0 and float(total - dens_left()) / total >= share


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
		sources.append([b.global_position, Config.building_sight(b)])
	for n in get_tree().get_nodes_in_group("heroes"):
		sources.append([(n as Node2D).global_position, (n as Hero).sight()])
	# Monsters that just attacked us show themselves and a small ring around them.
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.revealed_until > Game.elapsed and m.is_alive():
			sources.append([m.global_position, Config.ATTACKER_REVEAL_RADIUS])
	# Our caravans light their road like a hero (their route and attackers stay in view).
	for n in get_tree().get_nodes_in_group("caravans"):
		if (n as Caravan).is_alive():
			sources.append([(n as Node2D).global_position, Config.CARAVAN_SIGHT])
	# Explore flags reveal nothing by themselves: the land is seen when a hero gets there.
	Game.fog.update(sources)
	# Monsters outside sight are hidden; dens stay visible once discovered.
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		m.visible = not m.in_lair and Game.fog.is_visible(m.global_position)
		# Stealthy monsters (forest spirits) show themselves only to a hero right next to them.
		var st := float(m.def.get("stealth", 0.0))
		if st > 0.0:
			m.stealthed = true
			for h in get_tree().get_nodes_in_group("heroes"):
				if (h as Hero).is_targetable() and (h as Node2D).global_position.distance_to(m.global_position) < st:
					m.stealthed = false
					break
			if m.stealthed:
				m.visible = false
	for n in get_tree().get_nodes_in_group("treasures"):
		var tr := n as Treasure
		if not tr.discovered and Game.fog.is_visible(tr.global_position):
			tr.discover()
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
		return "Outside your town: build next to your castle or other buildings"
	if not Game.fog.is_explored(pos):
		return "You can't build in unexplored land"
	for n in get_tree().get_nodes_in_group("lairs"):
		var den := n as Building
		if den.is_alive() and den.global_position.distance_to(pos) < Config.BUILD_DEN_CLEARANCE:
			return "Too close to a monster lair"
	if not Game.is_area_free(pos, Building.footprint(kind) + Vector2(10, 10)):
		return "You can't build there"
	# Keep buildings apart so their (tall) sprites don't cover each other.
	# Spacing is measured on the ground: the two isometric footprint diamonds (at the level each
	# building can grow to) must not overlap (with a small margin), and neither may cover the
	# other's door. Sprites overlapping is fine: y-sorting draws the front one over the back one.
	var mine := Building.footprint(kind, Config.max_level(kind))
	var my_door := pos + Building.door_offset(kind)
	for group in ["buildings", "lairs"]:
		for n in get_tree().get_nodes_in_group(group):
			var b := n as Building
			var lvl := Config.max_level(b.kind) if Config.BUILDINGS.has(b.kind) else b.level
			var theirs := Building.footprint(b.kind, lvl)
			if _diamonds_overlap(pos, mine, b.global_position, theirs, Config.BUILD_GAP):
				return "Too close to the %s" % b.display_name()
			if _in_diamond(b.entrance(), pos, mine, 6.0) or _in_diamond(my_door, b.global_position, theirs, 6.0):
				return "That would block the %s's door" % b.display_name()
	return ""


## Do two isometric diamonds (half extents ha, hb) overlap, with `gap` px between them?
## (Approximation: the sum diamond, i.e. both footprints grown by the gap.)
static func _diamonds_overlap(a: Vector2, ha: Vector2, b: Vector2, hb: Vector2, gap: float) -> bool:
	var d := (b - a).abs()
	var h := ha + hb + Vector2(gap, gap * 0.5)
	return d.x / h.x + d.y / h.y < 1.0


static func _in_diamond(p: Vector2, c: Vector2, h: Vector2, margin: float) -> bool:
	var d := (p - c).abs()
	return d.x / (h.x + margin) + d.y / (h.y + margin * 0.5) < 1.0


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
## Test hook: extra exclusive pairs (kind -> [kinds]) on top of Config "exclusive_with".
var exclusive_override: Dictionary = {}


## The first recruit at a Monastery picks its order for the map; the other one leaves.
func _choose_order(guild: Building, cls: String) -> void:
	monastery_order = cls
	var gone := ""
	for o: String in guild.stats["orders"]:
		if o != cls:
			gone = o
	var t := "The %s are offended that you favoured the %s. They will not serve you here." % [
		Config.hero_plural(gone), Config.hero_plural(cls)]
	if scenario != null:
		scenario.say(t, "banner")
	else:
		Game.say(t)


## Kinds that can't stand together with `kind` in one match (Config "exclusive_with"): building
## one locks the others.
func exclusive_of(kind: String) -> Array:
	var out: Array = (Config.BUILDINGS.get(kind, {}) as Dictionary).get("exclusive_with", []).duplicate()
	out.append_array(exclusive_override.get(kind, []))
	return out


func build_blocked(kind: String) -> String:
	for other: String in exclusive_of(kind):
		if count_of(other) > 0:
			return "Your kingdom has the %s" % Building.label_for(other)
	# The castle level decides when a known building can be built (Config "castle_level").
	var need := int(Config.BUILDINGS[kind].get("castle_level", 1))
	if need > max_castle_level():
		return "Locked on this map"
	if need > castle_level():
		return "Requires Castle Lv%d" % need
	var limit := int(Config.BUILDINGS[kind].get("limit", 0))
	if limit > 0 and count_of(kind) >= limit:
		return "Only one per town" if limit == 1 else "At most %d per town" % limit
	if not is_guild(kind):
		return ""
	var n := count_of(kind)
	if n >= 2 or (n >= 1 and Config.SECOND_GUILD_CASTLE_LEVEL > max_castle_level()):
		return "Already built"
	if n >= guild_limit():
		return "Already built (2nd at Castle Lv%d)" % Config.SECOND_GUILD_CASTLE_LEVEL
	return ""


## Cost of the next building of `kind`: a second guild costs more.
func building_cost(kind: String) -> int:
	var base := int(Config.BUILDINGS[kind]["cost"])
	if is_guild(kind) and count_of(kind) >= 1:
		return int(base * Config.SECOND_GUILD_COST_MULT)
	# Some buildings (guard towers) cost more for every one already standing.
	var growth := float(Config.BUILDINGS[kind].get("cost_growth", 0.0))
	if growth > 0.0:
		return int(roundf(base * (1.0 + growth * count_of(kind)) / 10.0) * 10.0)
	return base


## The build zone: [[center, radius, y_scale], ...], the vision circles of the castle and every
## finished building (as the fog of war reveals them) times Config.BUILD_AREA_OF_VISION.
func build_areas() -> Array:
	var out: Array = []
	if not is_instance_valid(castle) or not castle.is_alive():
		return out
	var f := Config.BUILD_AREA_OF_VISION
	out.append([castle.global_position, Config.CASTLE_SIGHT * f, 1.0])
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b != castle and b.is_ready():
			out.append([b.global_position, Config.building_sight(b) * f, 1.0])
	return out


func in_build_radius(pos: Vector2) -> bool:
	for a: Array in build_areas():
		if BuildRing.inside(pos, a[0], float(a[1]), float(a[2])):
			return true
	return false


func build_radius() -> float:
	return Game.layout.build_radius if Game.layout != null else 490.0


## Highest castle level on this map (map info "max_castle_level").
func max_castle_level() -> int:
	return int(Game.map_value("max_castle_level", Config.MAX_CASTLE_LEVEL))


func castle_level() -> int:
	return castle.level if is_instance_valid(castle) else 1


## Why the castle can't go to the next level yet ("Needs 2 buildings"), or "".
func castle_requirement(next_level: int) -> String:
	var req: Array = Config.building_stats("castle", next_level).get("requires_buildings", [0, 0])
	var count := 0
	var at_two := 0
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		# Towers don't count, and the upgraded building must be a guild: a castle tier is a real
		# investment, not a row of cheap towers.
		if b == castle or not b.is_ready() or b.stats.get("tower", false):
			continue
		count += 1
		if b.level >= 2 and is_guild(b.kind):
			at_two += 1
	if count < int(req[0]):
		return "Needs %d buildings (towers not counted)" % int(req[0])
	if at_two < int(req[1]):
		return "Needs a guild at Lv2"
	return ""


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
		"recruit", "recruit_alt":
			var b := target as Building
			return int(Config.HEROES[b.recruit_class(action)]["cost"])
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
		"recruit", "recruit_alt":
			if b.hero_count() + b.train_queue.size() + orphans_of(b.recruit_class(action)).size() >= b.hero_capacity():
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
			var nxt := b.level + 1
			if b == castle:
				if nxt > max_castle_level():
					return "Locked on this map"
				var why := castle_requirement(nxt)
				if why != "":
					return why
			if is_guild(b.kind) and nxt == 4 and not bool(Game.map_value("guild_lv4", true)):
				return "Locked on this map"
			if b != castle and nxt > castle_level() and not (is_guild(b.kind) and nxt == 4):
				# Buildings can't outgrow the castle (a guild's level 4 is the exception).
				if nxt > max_castle_level():
					return "Locked on this map"
				return "Requires Castle Lv%d" % nxt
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
		"recruit", "recruit_alt":
			var guild := target as Building
			var cls := guild.recruit_class(action)
			if guild.order_open():
				_choose_order(guild, cls)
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
	_buy_services(hero, smith)
	if smith.stats.get("shop", "") == "":
		return  # a service-only building (monastery, tavern, the hero's guild)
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
	if scenario != null:
		scenario.on_killed(target)
	if target is Monster or (target is Building and (target as Building).is_den()):
		if target is Monster:
			Game.add_gold(Config.KILL_REWARD_KINGDOM)
			Game.stats["monsters_killed"] += 1
		var hero := killer as Hero
		if hero != null and is_instance_valid(hero) and hero.is_alive():
			# The pot (gold + bounty) is shared by everyone who fought for it (Config BOUNTY_SHARE_*).
			_pay_participants(target, hero, target.gold_reward + target.bounty)
			var heal := hero.bonus_sum("kill_heal")
			if heal > 0.0:
				hero.hp = minf(hero.max_hp, hero.hp + hero.max_hp * heal)
		if target is Building:
			# A den is a big deal: every hero close by learns from it.
			for n in get_tree().get_nodes_in_group("heroes"):
				var h := n as Hero
				if h.is_alive() and h.global_position.distance_to(target.global_position) < Config.XP_SHARE_RADIUS:
					h.gain_xp(_den_xp(target as Building))
			if target.bounty > 0:
				Game.say("%s claimed a %dg bounty!" % [hero.hero_name, target.bounty])
		# A slain boss: every hero close by learns from it (its lair can now be destroyed).
		if target is Monster and (target as Monster).is_boss():
			var boss := target as Monster
			for n in get_tree().get_nodes_in_group("heroes"):
				var h := n as Hero
				if h.is_alive() and h.global_position.distance_to(boss.global_position) < Config.XP_SHARE_RADIUS:
					h.gain_xp(Config.XP_BOSS_PER_LEVEL * boss.level)
			Game.say("The %s is slain! Its lair can be destroyed now." % boss.def["name"])
		if not (target is Building) and target.bounty > 0 and not (hero != null and is_instance_valid(hero) and hero.is_alive()):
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
	elif target is Worker:
		on_worker_died()
	elif target is Hero:
		Game.stats["hero_deaths"] += 1
		# Who kills heroes (balance runs): monster kind -> count.
		var by: Dictionary = Game.stats.get("hero_killers", {})
		var who := (killer as Monster).enemy_kind if killer is Monster else ("dot/other" if killer == null else killer.get_class())
		by[who] = int(by.get(who, 0)) + 1
		Game.stats["hero_killers"] = by
		var fallen := target as Hero
		Game.say("%s (level %d) has fallen!" % [fallen.hero_name, fallen.level])
		_hero_fell(fallen)
	elif target == castle:
		finish(false)
	elif target is Building:
		Game.say("Your %s was destroyed!" % target.display_name())
	if target is Building:
		eject_heroes(target as Building)
		rehome_heroes(target as Building)


## XP for a destroyed lair: XP_DEN per lair level, more for lairs of high-level monsters (deep
## zones of big maps; lairs of level 1-2 monsters, all campaign lairs today, are unchanged).
func _den_xp(den: Building) -> float:
	var lv := int(den.stats.get("max_level", 1)) + (Game.den_growth if den_awake(den) else 0)
	return Config.XP_DEN * int(den.stats.get("lair_level", 1)) * (1.0 + maxi(0, lv - 2) / 5.0)


## Shared payout: participants are heroes who damaged `target` in the last BOUNTY_SHARE_WINDOW s
## (or healed one of them) and are within BOUNTY_SHARE_RADIUS; BOUNTY_SHARE_EQUAL of the pot is
## split equally, the rest by contribution (healing x HEAL_CREDIT). The killer counts a kill and
## full XP, the others SHARE_XP of it.
func _pay_participants(target: Entity, killer: Hero, pot: int) -> void:
	var now := Game.elapsed
	var contrib := {}
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if not h.is_alive() or h.global_position.distance_to(target.global_position) > Config.BOUNTY_SHARE_RADIUS:
			continue
		var rec: Array = target.hits.get(h.get_instance_id(), [])
		if not rec.is_empty() and now - float(rec[1]) <= Config.BOUNTY_SHARE_WINDOW:
			contrib[h] = float(rec[0])
	if not contrib.has(killer):
		contrib[killer] = maxf(1.0, killer.damage)
	# Healers who kept a participant up lately.
	for n in get_tree().get_nodes_in_group("heroes"):
		var p := n as Hero
		if contrib.has(p) or not p.is_alive() or p.global_position.distance_to(target.global_position) > Config.BOUNTY_SHARE_RADIUS:
			continue
		var healed := p.healed_recently(contrib.keys(), Config.BOUNTY_SHARE_WINDOW)
		if healed > 0.0:
			contrib[p] = healed * Config.HEAL_CREDIT
	var total := 0.0
	for h: Hero in contrib:
		total += float(contrib[h])
	var n_part := contrib.size()
	var paid := 0
	var order: Array = contrib.keys()
	for i in order.size():
		var h := order[i] as Hero
		var part := int(pot * (Config.BOUNTY_SHARE_EQUAL / n_part + (1.0 - Config.BOUNTY_SHARE_EQUAL) * float(contrib[h]) / maxf(total, 0.001)))
		if i == order.size() - 1:
			part = pot - paid  # rounding leftovers to the last one
		paid += part
		h.reward(part, h == killer)
		if target is Monster and not (target as Monster).is_boss():
			var xp := h.xp_for_kill((target as Monster).level)
			h.gain_xp(xp if h == killer else xp * Config.SHARE_XP)
	Game.stats["shared_kills"] = int(Game.stats.get("shared_kills", 0)) + (1 if n_part > 1 else 0)


## Support heroes (priestess) who healed `hero` in the last 20 s close by take their "share"
## of its kill reward (out of the hero's purse) and half the XP.
func _share_with_healers(hero: Hero, amount: int, target: Entity) -> void:
	for n in get_tree().get_nodes_in_group("heroes"):
		var p := n as Hero
		if p == hero or not p.is_alive() or not p.def.get("support", false):
			continue
		var at: float = p.healed_at.get(hero.get_instance_id(), -100.0)
		if Game.elapsed - at > 20.0 or p.global_position.distance_to(hero.global_position) > Config.XP_SHARE_RADIUS:
			continue
		var cut := int(amount * float(p.def.get("share", 0.25)))
		cut = mini(cut, int(hero.gold))
		hero.gold -= cut
		p.gold += cut
		if target is Monster:
			p.gain_xp(p.xp_for_kill((target as Monster).level) * 0.5)


## Services and consumables this building offers that the hero wants (Config.SERVICES).
func _buy_services(hero: Hero, b: Building) -> void:
	for id: String in Config.SERVICES:
		var s: Dictionary = Config.SERVICES[id]
		var here: bool = (s["where"] == "home" and b == hero.home) or s["where"] == b.kind
		if not here or b.level < int(s.get("min_level", 1)) or not hero.wants_service(id):
			continue
		var cost := hero.service_cost(id)
		hero.gold -= cost
		Game.collect_tax(cost, float(b.stats.get("tax", Config.SHOP_TAX)))
		Game.stats["services"] = int(Game.stats.get("services", 0)) + 1
		hero.use_service(id)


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
		h.orphan = true
		for g in get_tree().get_nodes_in_group("guilds"):
			var gb := g as Building
			if gb != b and gb.is_ready() and gb.recruits() == h.hero_class and gb.hero_count() < gb.hero_capacity():
				new_home = gb
				h.orphan = false
				break
		h.home = new_home
		h.refresh_abilities()


## Heroes of `cls` whose guild was destroyed and who have no new guild yet.
func orphans_of(cls: String) -> Array[Hero]:
	var out: Array[Hero] = []
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.orphan and h.hero_class == cls and h.is_alive():
			out.append(h)
	return out


## A new guild takes in the orphans of its class, up to its capacity.
func adopt_orphans(g: Building) -> void:
	var cls := g.recruits()
	if cls == "":
		return
	for h in orphans_of(cls):
		if g.hero_count() >= g.hero_capacity():
			break
		h.home = g
		h.orphan = false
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
	if b == castle:
		var unl := Config.castle_unlocks(b.level)
		Game.say("The Castle is now a %s (level %d)!%s" % [Config.CASTLE_NAMES[b.level - 1], b.level,
				(" New buildings: " + ", ".join(unl)) if not unl.is_empty() else ""])
		return
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.home == b:
			h.refresh_abilities()
	if b.stats.has("ability"):
		Game.say("%s upgraded! New ability: %s" % [b.display_name(), Config.ABILITIES[b.stats["ability"]]["name"]])
	else:
		Game.say("%s upgraded to level %d!" % [b.display_name(), b.level])


## Returns true when it already told the player (so the building skips its own message).
## A hero died: loot bag, grave marker and an entry in the chronicle of the fallen.
func _hero_fell(h: Hero) -> void:
	var pos := h.global_position
	var bag_gold := int(h.gold) + int(h.gear_value() * Config.LOOT_GEAR_SHARE)
	if bag_gold > 0 or h.potions > 0:
		var bag := LootBag.new()
		bag.position = pos + Vector2(6, 4)
		bag.gold = bag_gold
		bag.potions = h.potions
		bag.potion_heal = h.potion_heal
		bag.owner_name = h.hero_name
		world.add_child(bag)
	var grave := GraveMarker.new()
	grave.position = pos
	grave.hero_name = h.hero_name
	world.add_child(grave)
	var entry := {
		"name": h.hero_name, "class": h.class_label(), "level": h.level, "kills": h.kills,
		"map": str(Game.map_value("name", "")), "time": int(Game.elapsed),
		"hero_class": h.hero_class, "portrait": h.portrait_path() if h.portrait_path() != "" else "res://assets/ui/portrait_%s.png" % h.hero_class,
	}
	var fallen: Array = Game.stats.get("fallen", [])
	fallen.append(entry)
	Game.stats["fallen"] = fallen
	Campaign.add_fallen(entry)


## A hero picks up a loot bag: gold (and any reward on it), potions if it has room.
func loot(bag: LootBag, h: Hero) -> void:
	if not is_instance_valid(bag) or not bag.is_alive():
		return
	var got := bag.value()
	if bag is Treasure:
		var tr := bag as Treasure
		got = tr.gold + tr.bounty
		if tr.xp > 0.0:
			h.gain_xp(tr.xp)
		if Treasure.KINDS.get(tr.kind, {}).has("heal"):
			h.hp = h.max_hp
		Game.stats["treasures"] = int(Game.stats.get("treasures", 0)) + 1
		Game.stats["treasure_gold"] = int(Game.stats.get("treasure_gold", 0)) + tr.gold
	# Some heroes (priestess) hand the gold to the treasury instead of keeping it.
	if h.def.get("loot_mode", "") == "return":
		Game.add_gold(got)
	else:
		h.gold += got
	if bag.potions > 0 and h.potions < Config.POTION_MAX:
		h.potions += 1
		h.potion_heal = maxf(h.potion_heal, bag.potion_heal)
	Game.say("%s looted %s (+%dg)" % [h.hero_name, bag.display_name(), got])
	Game.stats["looted"] = int(Game.stats.get("looted", 0)) + 1
	var line: String = h.def.get("loot_line", "")
	if line != "":
		h.quip(line)
	bag.take()


func on_building_completed(b: Building) -> bool:
	adopt_orphans(b)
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
