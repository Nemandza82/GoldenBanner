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
var _fog_timer: float = 0.0
var _was_peaceful: bool = true
## Where the last "under attack" alert happened (Tab jumps there), INF = none yet.
var last_alert_pos: Vector2 = Vector2(INF, INF)
## Building instance id -> game time of its last alert (throttled per building).
var _alert_times: Dictionary = {}
const ALERT_INTERVAL := 15.0
## Raid waves (map info "waves", WaveTable): game time of the next wave and how many came so far.
var _next_raid: float = -1.0
var _raids_sent: int = 0
## The Monastery's order on this map: "" until the first recruit there, then that class (the
## other order leaves for the rest of the map; saved).
var monastery_order: String = ""
## Size of the last timed wave (lair bursts copy it); -1 before the first one.
var last_wave_size: int = -1
## Where the groups of the wave on its way come from ({"den", "pos", "n"}): its warning and its
## "RAID!" name these sides and count these monsters; a group whose lair falls before it sets out
## is taken off (it never comes).
var _wave_from: Array = []
## Every planned wave (timed or scripted) gets a number; its delayed groups carry it, so only a
## group of the timed wave on its way (_timed_serial) changes that wave's count.
var _wave_serial: int = 0
var _timed_serial: int = -1
## Coordinated arrival: members waiting to leave (meta "march"), extra raiders still to spawn
## ({den, kinds, lvl, march}), when the timed wave on its way arrives (-1 = none) and its tiers.
var _waiting: Array[Monster] = []
var _pending_packs: Array = []
## Lair bursts still coming out (wake / destroy): {"at": time, "pos": door, "units": [[kind, lvl]],
## "speed": the group's pace}, one entry per batch; saved with the match (BUG-AUDIT #22).
var _burst_queue: Array = []
var _arrival_at: float = -1.0
var _arrival_warned: bool = false
## What the wave on its way brings, for its warning: {"n", "strong" (trolls / wyverns), "big"}.
var _arrival_note: Dictionary = {}
var _last_travel: float = -1.0
var _estimate: float = 0.0
var _estimate_at: float = -1.0
var _pace_left: float = 0.0
var _plan_arrive: float = -1.0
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

	if zones != null:
		zones.update(delta, get_tree())
	_update_raids()
	_update_bursts()
	_check_castle_ready(delta)
	_update_workers()
	_update_towers(delta)

	_fog_timer -= delta
	if _fog_timer <= 0.0:
		_fog_timer = Config.FOG_UPDATE
		update_fog()

	# (Victory and defeat by objectives: Scenario. Every map has them; the castle's fall loses.)


## Raid waves (scripts/wave_table.gd): at every wave time (a fixed grid: "first" + k x
## "interval") each living lair sends the group the map's wave table names for it (maps without a
## table: WaveTable's TEMPORARY generator), and all groups reach the town together (coordinated
## arrival below). Lairs have no guards between waves. Announced RAID_WARNING s before arrival.
const RAID_WARNING := 12.0
## Quest objectives and events (scripts/scenario.gd); null on maps without them.
var scenario: Scenario = null
## Quest events may hold the waves back (Scenario pause_raids) until this time.
var raids_paused_until: float = -1.0
## Wave log for the wave probe: [{"t", "den", "n"}] per lair group sent.
var wave_log: Array = []


func _update_raids() -> void:
	_launch_due()
	_pace_marchers(get_process_delta_time())
	_arrival_messages()
	var clock := WaveTable.timing()
	if clock.is_empty() or dens_left() == 0:
		_release_joiners()
		return
	if _next_raid < 0.0:
		_next_raid = float(clock["first"])
	# A wave time inside a pause (caravans) is skipped: it plays no wave and uses no table row.
	if Game.elapsed < raids_paused_until:
		if Game.elapsed >= _next_raid:
			_next_raid = _grid_next(float(clock["first"]), float(clock["interval"]), Game.elapsed)
		return
	if Game.elapsed >= _next_raid:
		_send_wave()
		_raids_sent += 1
		# A fixed grid from the map start: a pause delays one wave, the next ones snap back.
		_next_raid = _grid_next(float(clock["first"]), float(clock["interval"]), Game.elapsed)


## True if some lair will send a group in the coming wave.
func _any_sender() -> bool:
	for den in wave_lairs():
		if not WaveTable.group_for(den, _raids_sent).is_empty():
			return true
	return false


## No more waves will come (no lairs, or no table): scripted bands waiting for a wave set out now
## instead of waiting forever (e.g. a quest boss spawned "raid" after the last lair fell).
func _release_joiners() -> void:
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.has_meta("join_wave") and not m.raider:
			_make_raider(m, m.speed)


## The first grid time (first + k * interval) after `now` (+ a margin so a wave sent a bit late
## does not fire twice).
func _grid_next(first: float, interval: float, now: float) -> float:
	if interval <= 0.0:
		return INF
	var k := floori((now - first) / interval + 0.5) + 1
	return first + maxi(k, 1) * interval


## Lairs that take part in waves now: alive, awake (not sealed / dormant, zone awake).
func wave_lairs() -> Array[Building]:
	var out: Array[Building] = []
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.is_alive() and den_awake(b) and b.lair_state == "awake":
			out.append(b)
	return out


func _warn_wave(note: Dictionary) -> void:
	var sides := _sides_text()
	if bool(note.get("big", false)):
		_banner("A great host gathers! Every lair marches on you at once, from %s." % sides)
	elif bool(note.get("strong", false)):
		_banner("Trolls and wyverns march with the next attack, from %s! Gather your heroes." % sides)
	else:
		Game.say("The monsters are gathering at their lairs! An attack comes from %s." % sides)


func _banner(text: String) -> void:
	if scenario != null:
		scenario.say(text, "banner")
	else:
		Game.say(text)


## Every living lair sends its group from the wave table (wave _raids_sent).
func _send_wave() -> void:
	var before := Game.elapsed
	_plan_arrive = before
	var groups := {}
	for den in wave_lairs():
		# The first wave a lair takes part in ("after_wake" rows count from it).
		if not den.has_meta("first_wave"):
			den.set_meta("first_wave", _raids_sent)
		# Woken by an attack: its row of this wave already came out (wake_lair).
		if int(den.get_meta("skip_wave", -1)) == _raids_sent and not WaveTable.has_after_wake(den):
			continue
		groups[den] = WaveTable.group_for(den, _raids_sent)
	var say := WaveTable.say_for(_raids_sent)
	if say != "":
		_banner(say)
	var prev := last_wave_size
	last_wave_size = _wave(groups)
	_timed_serial = _wave_serial
	_wave_from.clear()
	for den: Building in groups:
		var n := WaveTable.units(groups[den]).size()
		if n > 0:
			_wave_from.append({"den": den, "pos": den.global_position, "n": n})
	if last_wave_size <= 0:
		_arrival_at = -1.0  # nothing set out: no warning, no "RAID!"
		return
	_arrival_at = maxf(before, _plan_arrive)
	_arrival_note = {"n": last_wave_size, "big": prev > 0 and last_wave_size >= prev * 1.5, "strong": _last_strong}
	_arrival_warned = Game.elapsed >= _arrival_at - RAID_WARNING
	_last_travel = _arrival_at - before
	if _arrival_warned:
		_warn_wave(_arrival_note)


## The next timed wave sets out now (Scenario next_wave_now): no extra wave, the table row of
## the coming wave is played early and the grid goes on from its usual next time.
func next_wave_now() -> void:
	if WaveTable.timing().is_empty() or dens_left() == 0:
		return
	if Game.elapsed < raids_paused_until:
		_next_raid = raids_paused_until  # (a pause holds it back; it comes when the pause ends)
		return
	_send_wave()
	_raids_sent += 1
	var clock := WaveTable.timing()
	_next_raid = _grid_next(float(clock["first"]), float(clock["interval"]), maxf(Game.elapsed, _next_raid))


## A quest wave right now (Scenario raid_now): every selected lair ("all", or a tag / id) sends
## its group of the coming wave from the table, or `group` ([[kind, count, level]]) if given.
func wave_from(sel: String, group: Array = []) -> void:
	var dens: Array[Building] = []
	if sel == "all" or sel == "*" or scenario == null:
		# Every lair that sends waves (sleeping and sealed lairs stay quiet).
		dens = wave_lairs()
	else:
		for b in scenario.lairs(sel):
			if b.is_alive() and b.lair_state != "sealed":
				dens.append(b)
	var groups := {}
	for den in dens:
		groups[den] = group if not group.is_empty() else WaveTable.group_for(den, _raids_sent)
	_wave(groups)


var _last_strong: bool = false


## Plans one wave: {lair: [[kind, count, level]]} plus the scripted bands waiting for a wave;
## every group leaves its lair so all arrive together. Returns how many monsters march.
func _wave(groups: Dictionary) -> int:
	var total := 0
	var kinds := {}
	var sides := 0
	var plan: Array = []
	_last_strong = false
	_wave_serial += 1
	for den: Building in groups:
		var units := WaveTable.units(groups[den])
		if units.is_empty():
			continue
		plan.append({"den": den, "members": [], "pack": units, "from": den.door()})
		total += units.size()
		sides += 1
		var gk: Array[String] = []
		for u: Array in units:
			kinds[u[0]] = int(kinds.get(u[0], 0)) + 1
			gk.append("%s L%d" % [u[0], int(u[1])])
			_last_strong = _last_strong or Config.creep_tier(str(u[0])) == "strong"
		print("  GROUP t=%d %s: %s" % [int(Game.elapsed), den.display_name(), ", ".join(gk)])
		wave_log.append({"t": Game.elapsed, "den": den.display_name(), "n": units.size(), "pos": den.global_position})
	# Scripted bands waiting for a wave (Scenario spawn "raid") march with this one, on the same plan.
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		var joins := m.is_alive() and m.has_meta("join_wave") and not m.raider and not m.has_meta("march")
		# (Saves from the first burst test: burst monsters waiting at a ruin.)
		if m.is_alive() and m.has_meta("burst_join_at") and not m.raider:
			m.remove_meta("burst_join_at")
			m.leash = -1.0
			joins = true
		if joins:
			plan.append({"den": null, "members": [m], "pack": [], "from": m.global_position})
			total += 1
			kinds[m.enemy_kind] = int(kinds.get(m.enemy_kind, 0)) + 1
	var arrive := _plan_arrival(plan)
	Game.stats["waves"] = int(Game.stats.get("waves", 0)) + 1
	if total > 0:
		print("WAVE t=%d n=%d lairs=%d %s arrive=%d" % [int(Game.elapsed), total, sides, kinds, int(arrive)])
	return total


# --- Coordinated arrival (Config.WAVE_ARRIVAL_*) -------------------------------------------

## Gives every group of a wave a departure time so all reach the town together: travel time =
## real path length (lair to the castle entrance) / the group's speed (its slowest member); the
## farthest group leaves now, the others later by the difference. A lair's group only appears
## when it leaves (scripted bands wait where they are). Returns the arrival.
func _plan_arrival(plan: Array) -> float:
	if plan.is_empty() or not is_instance_valid(castle):
		return Game.elapsed
	var goal := castle.entrance()
	var longest := 0.0
	for e: Dictionary in plan:
		var speed := WaveTable.group_speed(e["pack"], e["members"])
		var from: Vector2 = e["from"]
		var path_len := _path_length(from, goal)
		e["speed"] = maxf(1.0, speed)
		e["factor"] = maxf(1.0, path_len / maxf(1.0, from.distance_to(goal)))
		e["travel"] = path_len / e["speed"]
		longest = maxf(longest, float(e["travel"]))
	var arrive := Game.elapsed + longest
	_plan_arrive = arrive
	for gi in plan.size():
		var e: Dictionary = plan[gi]
		var march := {"depart_at": arrive - float(e["travel"]), "arrive_at": arrive, "speed": e["speed"], "factor": e["factor"], "group": gi}
		for m: Monster in e["members"]:
			m.set_meta("march", march.duplicate())
			if not _waiting.has(m):
				_waiting.append(m)
		if not (e["pack"] as Array).is_empty():
			_pending_packs.append({"den": e["den"], "units": e["pack"], "march": march, "wave": _wave_serial})
	_launch_due()
	return arrive


## Path length from `a` to `b` along the nav grid (straight line if no path).
func _path_length(a: Vector2, b: Vector2) -> float:
	var path := Game.find_path(a, b)
	if path.size() < 2:
		return a.distance_to(b)
	var length := a.distance_to(path[0])
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## Sends every waiting group (members and extra raiders) whose departure time has come.
func _launch_due() -> void:
	var now := Game.elapsed
	var keep: Array[Monster] = []
	for m in _waiting:
		if not is_instance_valid(m) or not m.is_alive() or not m.has_meta("march"):
			continue
		var march: Dictionary = m.get_meta("march")
		if now + 0.25 >= float(march["depart_at"]):
			_set_marching(m, march)
		else:
			keep.append(m)
	_waiting = keep
	var still: Array = []
	for p: Dictionary in _pending_packs:
		var march: Dictionary = p["march"]
		if now + 0.25 < float(march["depart_at"]):
			still.append(p)
			continue
		var den: Building = p["den"] if is_instance_valid(p["den"]) else null
		if den == null or not den.is_alive():
			_drop_group(p)  # its lair fell meanwhile: those raiders never set out
			continue
		for u: Array in p["units"]:
			var m := den.spawn_monster(int(u[1]), str(u[0]))
			m.den = null  # a raider, not the lair's
			_set_marching(m, march)
	_pending_packs = still


## A wave group that will never come: off the wave's count and sides; nothing left = no "RAID!".
func _drop_group(p: Dictionary) -> void:
	if int(p.get("wave", -2)) != _timed_serial:
		return  # (a scripted wave's group: the timed wave's count is not its)
	var n := (p["units"] as Array).size()
	last_wave_size = maxi(0, last_wave_size - n)
	_arrival_note["n"] = last_wave_size
	for i in range(_wave_from.size() - 1, -1, -1):
		var e: Dictionary = _wave_from[i]
		if e["den"] == p["den"]:
			_wave_from.remove_at(i)
			break
	if last_wave_size <= 0:
		_arrival_at = -1.0


func _set_marching(m: Monster, march: Dictionary) -> void:
	_make_raider(m, float(march["speed"]))
	m.set_meta("march", march)
	m.set_meta("wave", _raids_sent)


## Turns `m` into a raider marching on the town at `speed` (waves, quest raids, lair bursts).
func _make_raider(m: Monster, speed: float) -> void:
	m.remove_meta("join_wave")
	m.guardian = false
	m.raider = true
	m.speed = speed
	m.set_meta("wave_sent", Game.elapsed)


## On the way: a group ahead of plan slows down a little (Config.WAVE_ARRIVAL_*); delays from
## fights are not made up. Near the town the plan ends.
func _pace_marchers(delta: float) -> void:
	_pace_left -= delta
	if _pace_left > 0.0:
		return
	_pace_left = 1.0
	if not is_instance_valid(castle):
		return
	var goal := castle.entrance()
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if not m.raider or not m.has_meta("march") or not m.is_alive():
			continue
		var march: Dictionary = m.get_meta("march")
		var full := float(march["speed"])
		var dist := m.global_position.distance_to(goal)
		if dist < Config.WAVE_ARRIVAL_DONE:
			m.speed = full
			m.remove_meta("march")
			print("ARRIVE plan=%d group=%d t=%d" % [int(march["arrive_at"]), int(march.get("group", -1)), int(Game.elapsed)])
			continue
		var need := dist * float(march["factor"]) / full
		var left := float(march["arrive_at"]) - Game.elapsed
		if left > need + Config.WAVE_ARRIVAL_SLACK:
			m.speed = full * clampf(need / left, Config.WAVE_ARRIVAL_MIN_PACE, 1.0)
		else:
			m.speed = full


## When the wave on its way reaches the town: the warning WAVE_ARRIVAL... RAID_WARNING s ahead
## and the "RAID!" call on arrival.
func _arrival_messages() -> void:
	if _arrival_at < 0.0:
		return
	if not _arrival_warned and Game.elapsed >= _arrival_at - RAID_WARNING:
		_arrival_warned = true
		_warn_wave(_arrival_note)
	if Game.elapsed >= _arrival_at:
		var what := "Wave %d: " % _raids_sent if last_wave_timed() else ""
		Game.say("RAID! %s%d monsters attack from %s!" % [what, last_wave_size, _sides_text()])
		_arrival_at = -1.0


## Estimated travel time of the next wave (for the clock before it leaves): the last wave's, or
## from the awake lairs at a wolf's pace before the first one.
func _travel_estimate() -> float:
	if _last_travel >= 0.0:
		return _last_travel
	if Game.elapsed < _estimate_at:
		return _estimate
	_estimate_at = Game.elapsed + 10.0
	_estimate = 0.0
	if is_instance_valid(castle):
		var goal := castle.entrance()
		for n in get_tree().get_nodes_in_group("lairs"):
			var b := n as Building
			if b.is_alive() and b.lair_state == "awake" and den_awake(b):
				var speed := WaveTable.group_speed(WaveTable.units(WaveTable.group_for(b, _raids_sent)))
				if speed == INF:
					continue
				_estimate = maxf(_estimate, _path_length(b.door(), goal) / speed)
	return _estimate


## "the north, the east and the south-west": where the lairs are, as seen from the castle.
func _sides_text() -> String:
	var sides: Array[String] = []
	var from: Array[Vector2] = []
	for e: Dictionary in _wave_from:
		from.append(e["pos"])
	if from.is_empty():
		# (No wave planned yet, e.g. an older save: the lairs that send the coming wave.)
		for n in wave_lairs():
			if not WaveTable.group_for(n, _raids_sent).is_empty():
				from.append((n as Node2D).global_position)
	for p in from:
		var d := _direction(p)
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
	# Asked by every hero every frame: scan the monsters once per frame (audit F2).
	var frame := Engine.get_process_frames()
	if frame != _raid_frame:
		_raid_frame = frame
		_raid_now = false
		for n in get_tree().get_nodes_in_group("monsters"):
			if (n as Monster).raider:
				_raid_now = true
				break
	return _raid_now


var _raid_frame: int = -1
var _raid_now: bool = false
var _attack_frame: int = -1
var _attackers: Array[Monster] = []


## The one source of "the town is under attack" (user 2026-12-01): a monster AT the town, within
## COOP "town_threat_radius" px of one of our buildings, that goes for a building, a worker or a
## hero there, or is a raider. Raiders far away on their march do not count (they target a
## building from the moment they set out: on Thornwood every hero walked 4 km out to "defend the
## town"); lairs never count. Computed once per frame; read by every rest / drink / idle decision
## of the heroes and by the HUD.
func town_attackers() -> Array[Monster]:
	var frame := Engine.get_process_frames()
	if frame != _attack_frame:
		_attack_frame = frame
		_attackers.clear()
		var reach := float(Config.COOP["town_threat_radius"])
		var ours: Array[Node2D] = []
		for n in get_tree().get_nodes_in_group("buildings"):
			if (n as Building).is_alive():
				ours.append(n as Node2D)
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if not m.is_alive() or not m.is_targetable():
				continue
			var t := m.target
			var hostile := m.raider or (is_instance_valid(t) and (t is Worker or t is Hero or (t is Building and not (t as Building).is_den())))
			if not hostile:
				continue
			for b in ours:
				if b.global_position.distance_to(m.global_position) <= reach + (b as Building).radius:
					_attackers.append(m)
					break
	return _attackers


func town_under_attack() -> bool:
	return not town_attackers().is_empty()


## The town attacker nearest to `p` within `max_dist` (INF: anywhere), or null.
func nearest_town_attacker(p: Vector2, max_dist: float = INF) -> Monster:
	var best: Monster = null
	var best_d := max_dist
	for m in town_attackers():
		var d := m.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			best = m
	return best


## Seconds until the next raid wave (INF when this map has none).
func seconds_to_raid() -> float:
	var clock := WaveTable.timing()
	# Only lairs that send waves count (not sleeping, sealed or boss-only lairs).
	if clock.is_empty() or not _any_sender():
		return INF
	var t := _next_raid if _next_raid >= 0.0 else float(clock["first"])
	if raids_paused_until > t:
		# Wave times inside the pause are skipped: the next one on the grid after it.
		t = _grid_next(float(clock["first"]), float(clock["interval"]), raids_paused_until - 0.01) if not is_inf(raids_paused_until) else INF
	# The clock shows when the attack reaches the town.
	if _arrival_at >= 0.0 and _arrival_at > Game.elapsed:
		return _arrival_at - Game.elapsed
	return maxf(0.0, t + _travel_estimate() - Game.elapsed)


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
	# Heroes the castle started with don't take guild slots (orphans of a fallen guild, who also
	# live in the castle, are not room: BUG-AUDIT #25).
	if is_instance_valid(castle):
		for n in get_tree().get_nodes_in_group("heroes"):
			if (n as Hero).home == castle and not (n as Hero).orphan:
				total += 1
	return total


# --- Fog of war --------------------------------------------------------------------------

func update_fog() -> void:
	var sources: Array = []
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		sources.append([b.global_position, Config.building_sight(b)])
	var first_hero := sources.size()
	var fog_heroes: Array[Hero] = []
	for n in get_tree().get_nodes_in_group("heroes"):
		sources.append([(n as Node2D).global_position, (n as Hero).sight()])
		fog_heroes.append(n as Hero)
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
	var fresh := Game.fog.update(sources)
	for hi in fog_heroes.size():
		var cells := fresh[first_hero + hi]
		if cells > 0 and is_instance_valid(fog_heroes[hi]):
			fog_heroes[hi].on_explored(cells)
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
		# (From the lair and from its door, where its monsters come out: BUG-AUDIT #24.)
		if den.is_alive() and minf(den.global_position.distance_to(pos), den.entrance().distance_to(pos)) < Config.BUILD_DEN_CLEARANCE:
			return "Too close to a monster lair"
	if not Game.is_area_free(pos, Building.footprint(kind) + Vector2(10, 10)):
		return "You can't build there"
	# Keep buildings apart (Kingdom.spacing_conflict): drawn bases Config.BUILD_GAP apart, doors free.
	for group in ["buildings", "lairs"]:
		for n in get_tree().get_nodes_in_group(group):
			var b := n as Building
			match spacing_conflict(kind, pos, b.kind, b.global_position):
				"ground":
					return "Too close to the %s" % b.display_name()
				"door":
					return "That would block the %s's door" % b.display_name()
	return ""


## Why buildings of kinds `ka` at `pa` and `kb` at `pb` may not stand together ("" = they may).
## One rule for the player's placement, the bot and tools/check_spacing.gd. Each kind's BASE
## (Building.base_of: the drawn ground outline incl. props, at every look it can reach):
## - "ground": the bases come closer than Config.BUILD_GAP (the one spacing knob). Side by side
##   the sprites then stay apart; in depth the front one's roof may cover the back one's base;
## - "door": one base stands on the other's door.
static func spacing_conflict(ka: String, pa: Vector2, kb: String, pb: Vector2) -> String:
	var grown := Building.base_polygon(ka, pa, Config.BUILD_GAP)
	if not Geometry2D.intersect_polygons(grown, Building.base_polygon(kb, pb)).is_empty():
		return "ground"
	var near_a := Building.base_polygon(ka, pa, 6.0)
	for d: Vector2 in Building.door_offsets(kb):
		if Geometry2D.is_point_in_polygon(pb + d, near_a):
			return "door"
	var near_b := Building.base_polygon(kb, pb, 6.0)
	for d: Vector2 in Building.door_offsets(ka):
		if Geometry2D.is_point_in_polygon(pa + d, near_b):
			return "door"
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
## Test hook: extra exclusive pairs (kind -> [kinds]) on top of Config "exclusive_with".
var exclusive_override: Dictionary = {}


## A fog-frontier spot for a scouting hero (Hero._scout): unexplored, open, next to explored
## land, within `max_dist` of the castle, not in a dormant zone or one deeper than `max_tier`,
## clear of known lairs (leash + Config.SCOUT "lair_margin") and of other scouts' spots, and
## reachable. Nearer the castle first. INF if none.
func scout_spot(hero: Hero, max_dist: float, max_tier: int) -> Vector2:
	if not is_instance_valid(castle):
		return Vector2.INF
	var sc: Dictionary = Config.SCOUT
	var step := float(sc["step"])
	var c := castle.global_position
	var r := Game.world_rect.grow(-80.0).intersection(Rect2(c - Vector2(max_dist, max_dist), Vector2(max_dist, max_dist) * 2.0))
	var keep_off := Config.MONSTER_LEASH + float(sc["lair_margin"])
	var lairs: Array[Vector2] = []
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.is_alive() and b.discovered:
			lairs.append(b.global_position)
	var taken: Array[Vector2] = []
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		if o != hero and o._scout_spot != Vector2.INF:
			taken.append(o._scout_spot)
	var cands: Array = []
	for p in Game.frontier_points(r, step):
		if p.distance_to(c) <= max_dist:
			if zones != null and zones.active():
				var zi := zones.zone_at(p)
				if zi >= 0 and (zones.state[zi] == ZoneState.DORMANT or int(zones.layout.zones[zi].get("tier", 1)) > max_tier):
					continue
			var bad := false
			for l in lairs:
				if l.distance_to(p) < keep_off:
					bad = true
					break
			for t in taken:
				if t.distance_to(p) < 400.0:
					bad = true
					break
			if not bad:
				cands.append([p.distance_to(c) + 0.5 * p.distance_to(hero.global_position), p])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i in mini(cands.size(), int(sc["tries"])):
		var q: Vector2 = cands[i][1]
		var path := Game.find_path(hero.global_position, q)
		if path.size() > 0 and path[path.size() - 1].distance_to(q) < 120.0:
			return q
	return Vector2.INF


# --- Lair burst ---------------------------------------------------------------------------

## What pours out of `den` when it is destroyed: its group of the coming wave (WaveTable).
func burst_group(den: Building) -> Array:
	return WaveTable.group_for(den, _raids_sent)


## The lair collapses: its group of the coming wave pours out of the ruin in 2-3 quick bursts and
## marches on the town at once as one group (slowest member's speed, raiders). A standalone
## attack: the timed waves go on without this lair.
func _lair_burst(den: Building) -> void:
	_pour_out(den, burst_group(den), "The lair collapses: %d monsters pour out of the %s and march on your town!")


## A sleeping lair is attacked (Building.take_damage): it wakes and its next wave group (its
## "after_wake" row 0, else its row of the coming wave) pours out at once and marches like a
## burst, through the heroes at the lair. That row is used up: the next timed wave skips it
## (after_wake rows go on from row 1).
func wake_lair(den: Building) -> void:
	var group := WaveTable.group_for(den, _raids_sent)
	if not den.has_meta("first_wave"):
		den.set_meta("first_wave", _raids_sent - 1)  # after_wake: the next wave is row 1
	den.set_meta("skip_wave", _raids_sent)  # the main table: this row came out now
	_pour_out(den, group, den.display_name() + " wakes! %d of its brood pour out of the %s!")


## A lair's group comes out now in 2-3 quick bursts and marches on the town as one group.
## `message` has %d (how many) and %s (the side).
func _pour_out(den: Building, group: Array, message: String) -> void:
	var units := WaveTable.units(group)
	if units.is_empty():
		return
	var ruin := den.door()
	var slowest := WaveTable.group_speed(units)
	Game.say(message % [units.size(), _direction(ruin)])
	print("BURST t=%d %s: %s" % [int(Game.elapsed), den.display_name(), WaveTable.describe(group)])
	# It comes out in 2-3 batches 1.5 s apart (queued, so a save in between keeps the rest).
	var n := units.size()
	var bursts := 3 if n >= 6 else 2
	var at := 0
	for b in bursts:
		var count := n / bursts + (1 if b < n % bursts else 0)
		var batch: Array = []
		for i in count:
			batch.append(units[at])
			at += 1
		if not batch.is_empty():
			_burst_queue.append({"at": Game.elapsed + 1.5 * b, "pos": ruin, "units": batch, "speed": slowest})
	_update_bursts()


## Lets out the burst batches that are due.
func _update_bursts() -> void:
	if _burst_queue.is_empty() or Game.over:
		return
	var left: Array = []
	for e: Dictionary in _burst_queue:
		if Game.elapsed < float(e["at"]):
			left.append(e)
			continue
		for u: Array in e["units"]:
			var m := Monster.new().setup(str(u[0]), int(u[1]), null)
			m.position = Game.nearest_open_point((e["pos"] as Vector2) + Vector2(randf_range(-50, 50), randf_range(-30, 30)))
			world.add_child(m)
			_make_raider(m, minf(m.speed, float(e["speed"])))
			m.set_meta("burst", true)
	_burst_queue = left


func _order_has_heroes() -> bool:
	for n in get_tree().get_nodes_in_group("heroes"):
		if (n as Hero).hero_class == monastery_order:
			return true
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.stats.has("orders") and not b.train_queue.is_empty():
			return true
	return false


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
	b.build_paid = cost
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
	# Refused, not placed and later cancelled: no gold is ever locked in a flag nobody can claim
	# (the walkable land only grows during a map: gates open; buildings close only their own lots).
	if is_instance_valid(castle) and not Game.is_reachable(castle.entrance(), pos):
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
		"cancel_train", "cancel_upgrade", "cancel_build":
			return 0
	return -1


## Why an action can't be used right now regardless of gold (shown on the button), or "".
func action_blocked(target: Entity, action: String) -> String:
	var b := target as Building
	if b != null and b.constructing and action != "cancel_build":
		return "Building..."
	match action:
		"recruit", "recruit_alt":
			if b.hero_count() + b.train_queue.size() + orphans_of(b.recruit_class(action)).size() >= b.hero_capacity():
				return "Guild full"
			if b.train_queue.size() >= 1 + Config.RECRUIT_QUEUE_MAX:
				return "Queue full"
		"cancel_train", "cancel_upgrade", "cancel_build":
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
			# The Monastery's first recruit cancelled before any hero came: both orders are open again.
			if b.stats.has("orders") and b.train_queue.is_empty() and not _order_has_heroes():
				monastery_order = ""
			return "Training cancelled (refunded %dg)" % int(Config.HEROES[cls]["cost"])
		"cancel_upgrade":
			var b := target as Building
			if not b.upgrading:
				return "No upgrade in progress"
			var refund := b.cancel_upgrade()
			Game.add_gold(refund)
			return "Upgrade cancelled (refunded %dg)" % refund
		"cancel_build":
			var b := target as Building
			if not b.constructing or b.kind == "castle":
				return "Nothing to cancel"
			var refund := cancel_construction(b)
			return "%s cancelled (refunded %dg)" % [b.display_name(), refund]
		"bounty":
			# A new bounty (from none) is announced again when its first hero takes it.
			if target.bounty <= 0:
				target.remove_meta("bounty_taken")
				if target is Building and (target as Building).living_boss() != null:
					(target as Building).living_boss().remove_meta("bounty_taken")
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
	Game.collect_tax(spend, tavern.tax_rate())
	hero.hp = minf(hero.max_hp, hero.hp + float(tavern.stats["heal_rate"]) * delta)


## The hero buys every gear upgrade it can afford; the kingdom keeps the shop's tax (Building.tax_rate).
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
			Game.collect_tax(int(p["cost"]), smith.tax_rate())
			Game.stats["potion_spent"] = int(Game.stats.get("potion_spent", 0)) + int(p["cost"])
			Game.float_text(hero.global_position + Vector2(0, -64), p["name"], Color(0.75, 1.0, 0.8))
		return
	for slot: String in ["weapon", "armor"]:
		var item := hero.next_gear(slot, int(smith.stats["gear_tier"]))
		if item.is_empty():
			continue
		hero.gold -= int(item["cost"])
		spent += int(item["cost"])
		hero.equip(slot, item)
	if spent > 0:
		Game.collect_tax(spent, smith.tax_rate())


## A Monk (no gold of its own) gets the next items for monks the Blacksmith sells for free
## (user 2026-12-01).
func treasury_equip(hero: Hero, smith: Building) -> void:
	if smith.kind != "blacksmith" or not smith.is_ready():
		return
	for slot: String in ["weapon", "armor"]:
		var item := hero.next_gear(slot, int(smith.stats["gear_tier"]), INF)
		if item.is_empty():
			continue
		hero.equip(slot, item)
		Game.say("%s equipped: %s (free)" % [hero.class_label(), item["name"]])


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
		elif target is Monster and killer is Building and is_instance_valid(killer) and bool((killer as Building).stats.get("tower", false)):
			_tower_kill_xp(target as Monster)
		if target is Building:
			# A den is a big deal: every hero close by learns from it.
			for n in get_tree().get_nodes_in_group("heroes"):
				var h := n as Hero
				if h.is_alive() and h.global_position.distance_to(target.global_position) < Config.XP_SHARE_RADIUS:
					h.gain_xp(_den_xp(target as Building))
			if target.bounty > 0:
				if hero != null and is_instance_valid(hero) and hero.is_alive():
					Game.say("%s claimed a %dg bounty!" % [hero.hero_name, target.bounty])
				else:
					Game.add_gold(target.bounty)  # nobody to claim it: back to the treasury
		# A slain boss: every hero close by learns from it (its lair can now be destroyed).
		if target is Monster and (target as Monster).is_boss():
			var boss := target as Monster
			for n in get_tree().get_nodes_in_group("heroes"):
				var h := n as Hero
				if h.is_alive() and h.global_position.distance_to(boss.global_position) < Config.XP_SHARE_RADIUS:
					h.gain_xp(float(boss.get_meta("boss_xp", boss.def.get("xp", 0))))
			# (A boss with no lair standing, e.g. the Wolf Queen from a ruin: no lair line.)
			var home_lair := false
			for n2 in get_tree().get_nodes_in_group("lairs"):
				if (n2 as Building).is_alive() and str((n2 as Building).stats.get("boss", "")) == boss.enemy_kind:
					home_lair = true
			Game.say(("The %s is slain! Its lair can be destroyed now." if home_lair else "The %s is slain!") % boss.title())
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
			if hero != null and str((target as Building).stats.get("boss", "")) == "":
				_lair_burst(target as Building)
	elif target is Caravan:
		# A fallen caravan pays nobody: its guard bounty goes back to the treasury (BUG-AUDIT #5).
		if target.bounty > 0:
			Game.add_gold(target.bounty)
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
		# A boss that raises the fallen (BossAbilities "raise").
		for n in get_tree().get_nodes_in_group("monsters"):
			var bm := n as Monster
			if bm.abil != null and bm.is_alive():
				bm.abil.on_hero_died(fallen.global_position, fallen.level)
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
	var lv := int(den.stats.get("max_level", 1))
	return Config.XP_DEN * int(den.stats.get("lair_level", 1)) * (1.0 + maxi(0, lv - 2) / 5.0)


## Shared payout: participants are heroes who damaged `target` in the last BOUNTY_SHARE_WINDOW s
## (or healed one of them) and are within BOUNTY_SHARE_RADIUS; BOUNTY_SHARE_EQUAL of the pot is
## split equally, the rest by contribution (healing x HEAL_CREDIT). The killer counts a kill and
## full XP, the others SHARE_XP of it.
func _pay_participants(target: Entity, killer: Hero, pot: int) -> void:
	var contrib := _participants(target, killer)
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


## A tower killed `target`: the heroes who fought it (same rule as a hero's kill) learn SHARE_XP
## of its XP, like helpers of a hero's kill (user 2026-12-01). No gold: the kill pays nobody.
func _tower_kill_xp(target: Monster) -> void:
	if target.is_boss():
		return
	for h: Hero in _participants(target, null):
		h.gain_xp(h.xp_for_kill(target.level) * Config.SHARE_XP)


## Who took part in a kill, with their share weight: heroes within BOUNTY_SHARE_RADIUS whose hits
## on `target` are at most BOUNTY_SHARE_WINDOW s old, the killer (if a hero), and healers who kept
## one of them up lately (healing x HEAL_CREDIT). One rule for gold, bounties and XP.
func _participants(target: Entity, killer: Hero) -> Dictionary:
	var now := Game.elapsed
	var contrib := {}
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if not h.is_alive() or h.global_position.distance_to(target.global_position) > Config.BOUNTY_SHARE_RADIUS:
			continue
		var rec: Array = target.hits.get(h.get_instance_id(), [])
		if not rec.is_empty() and now - float(rec[1]) <= Config.BOUNTY_SHARE_WINDOW:
			contrib[h] = float(rec[0])
	if killer != null and not contrib.has(killer):
		contrib[killer] = maxf(1.0, killer.damage)
	# Healers who kept a participant up lately.
	for n in get_tree().get_nodes_in_group("heroes"):
		var p := n as Hero
		if contrib.has(p) or not p.is_alive() or p.global_position.distance_to(target.global_position) > Config.BOUNTY_SHARE_RADIUS:
			continue
		var healed := p.healed_recently(contrib.keys(), Config.BOUNTY_SHARE_WINDOW)
		if healed > 0.0:
			contrib[p] = healed * Config.HEAL_CREDIT
	return contrib


## Services and consumables this building offers that the hero wants (Config.SERVICES).
func _buy_services(hero: Hero, b: Building) -> void:
	for id: String in Config.SERVICES:
		var s: Dictionary = Config.SERVICES[id]
		var here: bool = (s["where"] == "home" and b == hero.home) or s["where"] == b.kind
		if not here or b.level < int(s.get("min_level", 1)) or not hero.wants_service(id):
			continue
		var cost := hero.service_cost(id)
		hero.gold -= cost
		Game.collect_tax(cost, b.tax_rate())
		Game.stats["services"] = int(Game.stats.get("services", 0)) + 1
		hero.use_service(id)


## Heroes inside a destroyed building stumble out of the door, a little hurt.
## The target panel's answer to "who takes my bounty": "Taken by: Godric, Rowan (2/3)", or with
## nobody on it up to 3 short reasons of the nearest heroes ("Edmund ignores rewards under 100g
## · Aldric resting (40%)"). Read from the same rules the heroes use (Hero._find_bounty).
func bounty_takers_text(e: Entity) -> String:
	var reward := e.bounty
	var aim: Entity = e
	if e is Building and (e as Building).guarded() and (e as Building).living_boss() != null:
		aim = (e as Building).living_boss()  # a guarded lair's bounty sends heroes to its boss
	var group := "flags" if e is ExploreFlag else ("caravans" if e is Caravan else ("lairs" if e is Building else "monsters"))
	if aim is Monster and (aim as Monster).is_boss():
		group = "lairs"
	var cap := int(Config.MAX_PURSUERS[group])
	var takers: Array[String] = []
	var heroes: Array = get_tree().get_nodes_in_group("heroes")
	heroes.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_to(e.global_position) < b.global_position.distance_to(e.global_position))
	for n in heroes:
		var h := n as Hero
		if h.goal == aim or h.goal == e:
			takers.append(h.hero_name)
	if not takers.is_empty():
		return "Taken by: %s (%d/%d)" % [", ".join(takers), takers.size(), cap]
	var why: Array[String] = []
	for n in heroes:
		var h := n as Hero
		if why.size() >= 3:
			break
		if h.def.get("support", false) or h.def.get("town_guard", false):
			continue  # they never take bounties
		if h.state == Hero.State.DRINK:
			why.append("%s drinking" % h.hero_name)
		elif h.inside != null or h.state == Hero.State.REST or h.state == Hero.State.RETREAT:
			why.append("%s resting (%d%%)" % [h.hero_name, int(h.hp / h.max_hp * 100.0)])
		elif reward < h.min_bounty():
			why.append("%s ignores rewards under %dg" % [h.hero_name, h.min_bounty()])
		elif aim is Monster and h.danger_odds(aim) < float(Config.DANGER["odds"]) / h.risk_appetite(reward):
			why.append("%s finds it too strong" % h.hero_name)
		elif h.valid(h.goal) and h.goal != aim:
			why.append("%s busy with %s" % [h.hero_name, HeroCard.the(h.goal)])
	if why.is_empty():
		return "Nobody has taken it yet" if not heroes.is_empty() else "No heroes to take it"
	return "[color=#bfb3a0]No taker yet: %s[/color]" % "  ·  ".join(why)


## Gold a cancel gives back right now: a construction or an upgrade in progress (0 if neither).
func cancel_refund(b: Building) -> int:
	if b.constructing:
		return int(b.build_paid * Config.BUILD_CANCEL_REFUND)
	if b.upgrading:
		return int(b.upgrade_paid * Config.UPGRADE_CANCEL_REFUND)
	return 0


## Tears down a building site: refunds BUILD_CANCEL_REFUND of its price and removes it through
## the one clean path (Building.dismantle: nav cells, groups, lights). Heroes, workers, monsters,
## the selection, counts and unlocks all read the groups, so they forget it at once.
func cancel_construction(b: Building) -> int:
	var refund := cancel_refund(b)
	Game.add_gold(refund)
	eject_heroes(b)
	rehome_heroes(b)
	if Game.selected == b:
		Game.selected = null
	b.dismantle()
	update_fog()
	return refund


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
		# Everything the new castle level opens (it used to name only the new buildings).
		var news: Array[String] = []
		var unl := Config.castle_unlocks(b.level)
		if not unl.is_empty():
			news.append("New buildings: " + ", ".join(unl))
		news.append("buildings can now reach Lv%d" % b.level)
		if b.level == Config.SECOND_GUILD_CASTLE_LEVEL:
			news.append("a second guild of each kind")
		news.append("+1 worker")
		Game.say("The Castle is now a %s (level %d)! %s." % [Config.CASTLE_NAMES[b.level - 1], b.level, ", ".join(news)])
		return
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.home == b:
			h.refresh_abilities()
	if b.stats.has("ability"):
		Game.say("%s upgraded! New ability: %s" % [b.display_name(), Config.ABILITIES[b.stats["ability"]]["name"]])
	else:
		Game.say("%s upgraded to level %d!" % [b.display_name(), b.level])


## The castle's next level just became allowed (the map rule is met: Config "requires_buildings")
## and the map allows it: told once per level (a message and a note over the castle).
var _castle_ready_said: Array = []
var _castle_check_left: float = 0.0


func _check_castle_ready(delta: float) -> void:
	_castle_check_left -= delta
	if _castle_check_left > 0.0 or not is_instance_valid(castle) or castle.upgrading or not castle.is_ready():
		return
	_castle_check_left = 1.0
	var nxt := castle.level + 1
	if nxt > max_castle_level() or _castle_ready_said.has(nxt) or castle_requirement(nxt) != "":
		return
	_castle_ready_said.append(nxt)
	var cost := Config.upgrade_cost("castle", castle.level)
	Game.say("Your castle can now be upgraded to level %d (%dg)." % [nxt, cost])
	Game.float_text(castle.global_position + Vector2(0, -castle.bar_height - 20.0), "Upgrade ready!", Color(1.0, 0.85, 0.35))


## Returns true when it already told the player (so the building skips its own message).
## A hero died: loot bag and grave marker; it still counts for the map's strongest hero.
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
	var entry := hero_entry(h)
	entry["fallen"] = true
	var best: Dictionary = Game.stats.get("best_fallen", {})
	if best.is_empty() or _stronger(entry, best):
		Game.stats["best_fallen"] = entry


## A hero for the result card: name, class, level, kills, portrait.
static func hero_entry(h: Hero) -> Dictionary:
	var pic := h.portrait_path()
	return {"name": h.hero_name, "class": h.class_label(), "hero_class": h.hero_class, "level": h.level, "kills": h.kills,
		"portrait": pic if pic != "" else "res://assets/ui/portrait_%s.png" % h.hero_class, "fallen": false}


## Highest level first, then most kills.
static func _stronger(a: Dictionary, b: Dictionary) -> bool:
	if int(a["level"]) != int(b["level"]):
		return int(a["level"]) > int(b["level"])
	return int(a["kills"]) > int(b["kills"])


## The strongest hero of the map (highest level, ties by kills), alive or fallen; {} if none.
func strongest_hero() -> Dictionary:
	var best: Dictionary = Game.stats.get("best_fallen", {})
	for n in get_tree().get_nodes_in_group("heroes"):
		var e := hero_entry(n as Hero)
		if best.is_empty() or _stronger(e, best):
			best = e
	return best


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


# --- Read-only views for the HUD, quests and saves ---------------------------------------------

## How many waves came so far.
func waves_sent() -> int:
	return _raids_sent


## True while a planned wave is on its way and has not reached the town yet.
## True when the last wave sent was a timed one from the wave table (its number is waves_sent()),
## not a scripted raid (events) that has no number.
func last_wave_timed() -> bool:
	return _timed_serial == _wave_serial


func raid_arriving() -> bool:
	return _arrival_at > Game.elapsed


## "north-east" etc.: where `p` lies as seen from the castle.
func direction_of(p: Vector2) -> String:
	return _direction(p)


## A restored monster that waits for its wave group's departure (SaveGame).
func add_waiting(m: Monster) -> void:
	if not _waiting.has(m):
		_waiting.append(m)


# --- Save / load (SaveGame) ------------------------------------------------------------------

## The kingdom's state for a save; times relative to `now`, buildings as indexes into
## `buildings` (the save's building list).
func save_state(buildings: Array, now: float) -> Dictionary:
	return {"income": _income, "was_peaceful": _was_peaceful,
		"next_raid": _next_raid, "raids_sent": _raids_sent,
		"monastery_order": monastery_order, "last_wave_size": last_wave_size,
		"pending_packs": _pending_packs.map(func(p: Dictionary) -> Dictionary: return {"den": buildings.find(p["den"]) if is_instance_valid(p["den"]) else -1,
			"units": p["units"], "march": SaveGame._march_save(p["march"], now), "wave": int(p.get("wave", -2))}),
		"arrival_left": _arrival_at - now if _arrival_at >= 0.0 else -1.0, "arrival_warned": _arrival_warned,
		"arrival_note": _arrival_note, "last_travel": _last_travel,
		"paused_left": raids_paused_until - now if raids_paused_until >= 0.0 else -1.0,
		"worker_ready_at": _worker_ready_at, "guild_tip": has_meta("guild_tip"),
		"wave_serial": _wave_serial, "timed_serial": _timed_serial, "castle_ready_said": _castle_ready_said.duplicate(),
		"wave_from": _wave_from.map(func(e: Dictionary) -> Dictionary: return {"den": buildings.find(e["den"]) if is_instance_valid(e["den"]) else -1,
			"pos": e["pos"], "n": e["n"]}),
		"bursts": _burst_queue.map(func(e: Dictionary) -> Dictionary: return {"left": float(e["at"]) - now, "pos": e["pos"],
			"units": e["units"], "speed": e["speed"]}),
		"zones": zones.save() if zones != null else {}}


## Restores save_state's dictionary; `at` maps a building index to the restored Building.
func load_state(kd: Dictionary, at: Callable, now: float) -> void:
	_income = float(kd["income"])
	_was_peaceful = bool(kd["was_peaceful"])
	_next_raid = float(kd["next_raid"])
	_raids_sent = int(kd["raids_sent"])
	# (Older saves also carry "tier_next" / "tier_waves" / "raid_warned" / "growth_timer": gone.)
	last_wave_size = int(kd.get("last_wave_size", -1))
	for p: Dictionary in kd.get("pending_packs", []):
		var den: Building = at.call(int(p["den"]))
		if den != null:
			var units: Array = p.get("units", [])
			if p.has("kinds"):  # older saves: one level for the group
				units = (p["kinds"] as Array).map(func(x: String) -> Array: return [x, int(p["lvl"])])
			_pending_packs.append({"den": den, "units": units, "march": SaveGame._march_load(p["march"], now),
				"wave": int(p.get("wave", -2))})
	_castle_ready_said = (kd.get("castle_ready_said", []) as Array).duplicate()
	_wave_serial = int(kd.get("wave_serial", 0))
	_timed_serial = int(kd.get("timed_serial", -1))
	for e: Dictionary in kd.get("wave_from", []):
		_wave_from.append({"den": at.call(int(e["den"])), "pos": e["pos"], "n": int(e["n"])})
	for e: Dictionary in kd.get("bursts", []):
		_burst_queue.append({"at": now + float(e["left"]), "pos": e["pos"], "units": e["units"], "speed": float(e["speed"])})
	_arrival_at = now + float(kd["arrival_left"]) if float(kd.get("arrival_left", -1.0)) >= 0.0 else -1.0
	_arrival_warned = bool(kd.get("arrival_warned", false))
	_arrival_note = (kd.get("arrival_note", {}) as Dictionary).duplicate()
	_last_travel = float(kd.get("last_travel", -1.0))
	# A wave pause (caravans) survives Save & Quit; INF ("until an event") stays INF.
	var paused := float(kd.get("paused_left", -1.0))
	raids_paused_until = (INF if is_inf(paused) else now + paused) if paused >= 0.0 else -1.0
	if str(kd.get("monastery_order", "")) != "":
		monastery_order = str(kd["monastery_order"])
	_worker_ready_at = float(kd["worker_ready_at"])
	if bool(kd["guild_tip"]):
		set_meta("guild_tip", true)
	if zones != null and kd.has("zones"):
		zones.restore(kd["zones"])
