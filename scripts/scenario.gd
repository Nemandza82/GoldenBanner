class_name Scenario
extends Node
## Map quests: objectives, events (trigger -> actions) and lair states, all as data in the map's
## info(): "objectives", "events", "lair_states", "story" (docs/CAMPAIGN-DESIGN.md 0 and 3).
## Places come from markers (layout.data.markers {name: Vector2 or PackedVector2Array route})
## and lair tags (den spec "tag"), so the zone generator can attach the same events later.
##
## Objectives: {id, kind, text, hidden, bonus, ...}
##   destroy_lairs {tag|id, count ("all" or n)}, kill {target: monster kind or unit id},
##   survive {time}, gold {amount}, caravan {runs, need, max_lost}, any_of / all_of {of: [ids]}.
##   The map is won when every non-bonus objective is done, lost when one fails or the castle falls.
## Events: {id, when: {trigger: params}, if: {lair_alive, flag, not: {...}}, not_before, once, do: [actions]}
##   Triggers: time {at, every}, lairs_destroyed {tag|id, count}, killed {id}, hp_below {id, frac},
##   revealed {marker|id}, hero_near {marker, radius, min_heroes, or_bounty_on}, arrived {id},
##   gold_reached {amount}.
##   Actions: say, reveal, spawn, raid_now, set_lair, spawn_boss, objective, reward, caravan,
##   pause_raids, fx, set (see _act).
## State (fired events, timers, flags, objectives, caravans, pending raids) is saved with the game.

signal objectives_changed

const TICK := 0.25
const NARRATOR := "Reeve Aldwin"

var objectives: Array = []  # [{def..., "state": "open"|"done"|"failed", "shown": bool}]
var events: Array = []
var fired: Dictionary = {}  # event id -> times fired
var next_time: Dictionary = {}  # event id -> next "every" time
var flags: Dictionary = {}
var kills: Dictionary = {}  # monster kind / unit id -> count
var destroyed: Array = []  # [{tag, den_index}]
var arrived_ids: Dictionary = {}  # npc id -> count
var caravan_stats := {"sent": 0, "arrived": 0, "lost": 0}
var pending: Array = []
var sorties: Array = []  # [{"id": boss kind, "until": t}]: bosses out of their lair (boss_sortie)  # [{"at": t, "do": [actions], "id": event id}] (delayed actions: raid warnings)
var lair_total: Dictionary = {}  # tag -> lairs with that tag at the start
var _tick := 0.0
var _started := false


func setup() -> Scenario:
	name = "Scenario"
	objectives.clear()
	var defs: Array = Game.map_value("objectives", [])
	# A map without objectives is won by destroying every lair (the one victory path is here).
	if defs.is_empty():
		defs = [{"id": "lairs", "kind": "destroy_lairs", "tag": "*", "text": "Destroy the lairs"}]
	for o: Dictionary in defs:
		var e := o.duplicate(true)
		e["state"] = "open"
		e["shown"] = not bool(o.get("hidden", false))
		objectives.append(e)
	events = (Game.map_value("events", []) as Array).duplicate(true)
	for o: Dictionary in objectives:
		if str(o.get("kind", "")) in ["any_of", "all_of"]:
			for sub: String in o.get("of", []):
				var so := _obj(sub)
				if not so.is_empty():
					so["part"] = true
	return self


func has_objectives() -> bool:
	return not objectives.is_empty()


## Called once the lairs exist (fresh start, not on resume): initial lair states and tag counts.
func apply_start_states() -> void:
	# Map balance: lair HP multiplier (info "lair_hp_mult"), e.g. a longer tutorial.
	var mult := float(Game.map_value("lair_hp_mult", 1.0))
	if mult != 1.0:
		for n in get_tree().get_nodes_in_group("lairs"):
			var b := n as Building
			b.max_hp *= mult
			b.hp = b.max_hp
	var states: Dictionary = Game.map_value("lair_states", {})
	for key: String in states:
		for b in lairs(key):
			b.set_lair_state(str(states[key]))
	_count_tags()


func _count_tags() -> void:
	lair_total.clear()
	for n in get_tree().get_nodes_in_group("lairs"):
		var t := str((n as Building).stats.get("tag", ""))
		if t != "":
			lair_total[t] = int(lair_total.get(t, 0)) + 1


# --- Places ---------------------------------------------------------------------------------

func markers() -> Dictionary:
	return LairSelector.markers()


## World position of a marker (or a lair id), INF if unknown.
func marker_pos(name: String) -> Vector2:
	var m: Variant = markers().get(name)
	if m is Vector2:
		return m
	if m is PackedVector2Array and (m as PackedVector2Array).size() > 0:
		return (m as PackedVector2Array)[0]
	var ls := lairs(name)
	if not ls.is_empty():
		return ls[0].global_position
	if name == "castle" and is_instance_valid(Game.kingdom.castle):
		return Game.kingdom.castle.global_position
	return Vector2.INF


## Lairs selected by tag ("graveyard"), tagged index ("graveyard_2"), "lair:<i>" or a marker
## standing on a lair. Includes every state (sealed too).
## The lairs `sel` names (LairSelector: "*", "a|b", id, tag, "lair:<i>", marker).
func lairs(sel: String) -> Array[Building]:
	return LairSelector.lairs(sel, get_tree())


func _alive_lairs(sel: String) -> int:
	var n := 0
	for b in lairs(sel):
		if b.is_alive():
			n += 1
	return n


# --- Tick ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if Game.over or not is_instance_valid(Game.kingdom) or not Game.kingdom.started:
		return
	if not _started:
		_started = true
		_story("intro")
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	# Delayed actions (raid warnings).
	var due: Array = []
	for p: Dictionary in pending:
		if Game.elapsed >= float(p["at"]):
			due.append(p)
	for p: Dictionary in due:
		pending.erase(p)
		_run(p["do"], str(p.get("id", "")))
	# Bosses on a sortie go home when it is over.
	for so: Dictionary in sorties.duplicate():
		if Game.elapsed >= float(so["until"]):
			sorties.erase(so)
			var u := unit_by_id(str(so["id"]))
			if u is Monster:
				(u as Monster).raider = false
				(u as Monster).target = null
	for ev: Dictionary in events:
		_check_event(ev)
	_update_objectives()


func _check_event(ev: Dictionary) -> void:
	var id := str(ev.get("id", ""))
	var once := bool(ev.get("once", true))
	var when: Dictionary = ev.get("when", {})
	if once and fired.has(id) and not when.has("time"):
		return
	if Game.elapsed < float(ev.get("not_before", 0.0)):
		return
	if not _trigger(id, when, once):
		return
	if not _cond(ev.get("if", {})):
		return
	fired[id] = int(fired.get(id, 0)) + 1
	if int(fired[id]) == 1:
		print("EVENT %s at %ds" % [id, int(Game.elapsed)])
	_run(ev.get("do", []), id)


## Is the trigger true now? ("time" with "every" repeats even for once events.)
func _trigger(id: String, when: Dictionary, once: bool) -> bool:
	# Several keys in one "when": all of them must hold.
	for t: String in when:
		if not _trigger_one(id, t, when[t], once):
			return false
	return not when.is_empty()


func _trigger_one(id: String, t: String, p: Variant, once: bool) -> bool:
	match t:
		"any":
			for sub: Dictionary in p:
				if _trigger(id + ":" + str(sub.keys()), sub, once):
					return true
			return false
		"seen":
			for n in get_tree().get_nodes_in_group("monsters"):
				var m := n as Monster
				if m.visible and m.is_alive() and (str(p) == "" or m.enemy_kind == str((p as Dictionary).get("kind", p) if p is Dictionary else p)):
					return true
			return false
		"time":
			var at := float((p as Dictionary).get("at", 0.0))
			var every := float((p as Dictionary).get("every", 0.0))
			var nt := float(next_time.get(id, at))
			if Game.elapsed < nt:
				return false
			if every > 0.0:
				next_time[id] = nt + every
			elif fired.has(id):
				return false
			return true
		"lairs_destroyed":
			var sel := str((p as Dictionary).get("tag", (p as Dictionary).get("id", "")))
			var cnt: Variant = (p as Dictionary).get("count", "all")
			var gone := _destroyed_count(sel)
			if str(cnt) == "all":
				return gone > 0 and _alive_lairs(sel) == 0
			return gone >= int(cnt)
		"killed":
			return int(kills.get(str((p as Dictionary).get("id", p)), 0)) > 0
		"hp_below":
			var m := unit_by_id(str((p as Dictionary)["id"]))
			return m != null and m.hp < m.max_hp * float((p as Dictionary)["frac"])
		"revealed":
			var key := str((p as Dictionary).get("marker", (p as Dictionary).get("id", p))) if p is Dictionary else str(p)
			var pos := marker_pos(key)
			return pos != Vector2.INF and Game.fog.is_explored(pos)
		"hero_near":
			return _hero_near(p as Dictionary)
		"arrived":
			return int(arrived_ids.get(str((p as Dictionary).get("id", p)), 0)) > 0
		"gold_reached":
			return Game.gold >= int((p as Dictionary).get("amount", p))
	return false


func _destroyed_count(sel: String) -> int:
	# The lairs that fell, matched like living ones (LairSelector: id, tag, lair:<i>, marker).
	var entries: Array = []
	for d: Dictionary in destroyed:
		entries.append({"id": str(d.get("id", "")), "tag": str(d.get("tag", "")), "index": int(d.get("den_index", -1)),
			"pos": d.get("pos", Vector2.INF)})
	return LairSelector.select(sel, entries, markers()).size()


func _hero_near(p: Dictionary) -> bool:
	if p.has("or_bounty_on"):
		var u := unit_by_id(str(p["or_bounty_on"]))
		if u != null and u.bounty > 0:
			return true
	var pos := marker_pos(str(p.get("marker", "")))
	if pos == Vector2.INF:
		return false
	var r := float(p.get("radius", 300.0))
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		if (h as Hero).is_targetable() and (h as Node2D).global_position.distance_to(pos) < r:
			n += 1
	return n >= int(p.get("min_heroes", 1))


func _cond(c: Dictionary) -> bool:
	for k: String in c:
		match k:
			"lair_alive":
				if _alive_lairs(str(c[k])) == 0:
					return false
			# A living lair of the selection still sleeps (dormant): e.g. a timed "it wakes" event
			# that an attack may have made moot.
			# The unit (Scenario "id") or kind has not been killed yet.
			"not_killed":
				if int(kills.get(str(c[k]), 0)) > 0:
					return false
			"lair_dormant":
				var any := false
				for b in lairs(str(c[k])):
					if b.is_alive() and b.lair_state == "dormant":
						any = true
				if not any:
					return false
			"flag":
				if not flags.get(str(c[k]), false):
					return false
			"not":
				if _cond(c[k]):
					return false
			"missing_building":
				if Game.kingdom.count_of(str(c[k])) > 0:
					return false
	return true


## A boss or named unit: by monster kind ("bone_abbot") or by "unit_id" meta.
func unit_by_id(id: String) -> Unit:
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and (m.enemy_kind == id or str(m.get_meta("unit_id", "")) == id):
			return m
	for n in get_tree().get_nodes_in_group("caravans"):
		var c := n as Unit
		if c.is_alive() and str(c.get_meta("unit_id", "")) == id:
			return c
	return null


# --- Actions -------------------------------------------------------------------------------

func _run(actions: Array, ev_id: String) -> void:
	for a: Dictionary in actions:
		# "delay": s runs the rest of this action later (saved with the game).
		if a.has("delay"):
			var later := a.duplicate(true)
			later.erase("delay")
			pending.append({"at": Game.elapsed + float(a["delay"]), "do": [later], "id": ev_id})
			continue
		_act(a, ev_id)


func _act(a: Dictionary, ev_id: String) -> void:
	if a.has("say"):
		say(str(a["say"]), str(a.get("style", "message")), str(a.get("from", "")))
	if a.has("reveal"):
		var r: Variant = a["reveal"]
		var key := str((r as Dictionary).get("marker", "")) if r is Dictionary else str(r)
		var pos := marker_pos(key)
		if pos != Vector2.INF:
			var rad := float((r as Dictionary).get("radius", 320.0)) if r is Dictionary else 320.0
			Game.fog.update([[pos, rad]])
			Game.kingdom.update_fog()
			# Lairs in the revealed area are found (the fog update above is only for a moment).
			for n in get_tree().get_nodes_in_group("lairs"):
				var b := n as Building
				if b.global_position.distance_to(pos) < rad + 80.0 and not b.discovered:
					b.discovered = true
					b.visible = true
	if a.has("spawn"):
		_spawn(a["spawn"])
	if a.has("raid_now"):
		var rn: Dictionary = a["raid_now"]
		var warn := float(rn.get("warn", Game.kingdom.RAID_WARNING))
		if warn > 0.0:
			Game.say("The monsters are gathering! An attack comes in %d s." % int(warn))
			var later := rn.duplicate()
			later["warn"] = -1.0
			pending.append({"at": Game.elapsed + warn, "do": [{"raid_now": later}], "id": ev_id})
		else:
			# Each selected lair sends its group of the coming wave (WaveTable), or "group".
			Game.kingdom.wave_from(str(rn.get("from", "all")), rn.get("group", []))
	if a.has("next_wave_now"):
		Game.kingdom.next_wave_now()
	if a.has("set_lair"):
		var sl: Dictionary = a["set_lair"]
		for b in lairs(str(sl.get("id", sl.get("tag", "")))):
			# (A lair already in that state, e.g. woken early by an attack, stays as it is.)
			if b.lair_state != str(sl.get("state", "awake")):
				b.set_lair_state(str(sl.get("state", "awake")))
	if a.has("spawn_boss"):
		_spawn_boss(a["spawn_boss"])
	if a.has("objective"):
		var o: Dictionary = a["objective"]
		for verb: String in ["add", "done", "fail"]:
			if o.has(verb):
				_objective_set(str(o[verb]), verb)
	if a.has("reward"):
		_reward(a["reward"])
	if a.has("caravan"):
		_caravan(a["caravan"])
	if a.has("pause_raids"):
		var u: Variant = (a["pause_raids"] as Dictionary).get("until", 60.0) if a["pause_raids"] is Dictionary else a["pause_raids"]
		Game.kingdom.raids_paused_until = INF if str(u) == "event" else Game.elapsed + float(u)
	if a.has("resume_raids"):
		Game.kingdom.raids_paused_until = -1.0
	if a.has("fx"):
		_fx(str(a["fx"]))
	if a.has("rally"):
		# Monsters of these kinds drop what they do and defend a place (Wolfvale: the pack answers
		# its king).
		var rl: Dictionary = a["rally"]
		var to := marker_pos(str(rl.get("to", "")))
		if to != Vector2.INF:
			for n in get_tree().get_nodes_in_group("monsters"):
				var m := n as Monster
				# (Gate guards hold their pass: the gate opens only when its camp falls.)
				if m.is_alive() and not m.is_boss() and m.camp < 0 and (rl.get("kinds", []) as Array).has(m.enemy_kind):
					m.raider = false
					m.guardian = true
					m.home = to
					m.target = null
					m.process_mode = Node.PROCESS_MODE_INHERIT
	if a.has("boss_sortie"):
		# A boss leaves its lair for the town for `time` s, then goes home (Scenario tick).
		var bs: Dictionary = a["boss_sortie"]
		var u := unit_by_id(str(bs.get("id", "")))
		if u is Monster:
			(u as Monster).raider = true
			(u as Monster).target = null
			sorties.append({"id": str(bs["id"]), "until": Game.elapsed + float(bs.get("time", 90.0))})
	if a.has("set"):
		var s: Variant = a["set"]
		flags[str((s as Dictionary).get("flag", "")) if s is Dictionary else str(s)] = true


## Narrator lines: "banner" (big card by Reeve Aldwin), "hint" (tutorial tip) or a message.
func say(text: String, style: String = "message", from_marker: String = "") -> void:
	if from_marker != "":
		var pos := marker_pos(from_marker)
		if pos != Vector2.INF:
			text = text.replace("{dir}", Game.kingdom.direction_of(pos))
	var hud: Node = Game.world.get("hud") if is_instance_valid(Game.world) else null
	if style == "banner" and hud != null and hud.has_method("banner"):
		hud.call("banner", text, NARRATOR)
	Game.say(("Tip: " if style == "hint" else "") + text)


func _story(key: String) -> void:
	var st: Dictionary = Game.map_value("story", {})
	if st.has(key):
		say(str(st[key]), "banner")


## spawn {kind, count, level, at (marker / "lair:<id|tag>" / "edge"), behavior (raid / guard /
## hunt:<unit id>), elite {hp, damage, scale, name}, id}
func _spawn(sp: Dictionary) -> void:
	var at := str(sp.get("at", "edge"))
	var pos := Vector2.INF
	var home_lair: Building = null
	if at.begins_with("lair:"):
		for b in lairs(at.trim_prefix("lair:")):
			if b.is_alive():
				home_lair = b
				pos = b.door()
				break
	elif at == "last_ruin":
		# Where the last lair fell (a boss rising from the ruins).
		if not destroyed.is_empty():
			pos = (destroyed.back() as Dictionary).get("pos", Vector2.INF)
	elif at != "edge":
		pos = marker_pos(at)
	if pos == Vector2.INF:
		pos = _edge_spot()
	var lvl := int(sp.get("level", 1))
	var behavior := str(sp.get("behavior", "raid"))
	for i in int(sp.get("count", 1)):
		var m := Monster.new().setup(str(sp["kind"]), lvl, null)
		m.position = Game.nearest_open_point(pos + Vector2(randf_range(-40, 40), randf_range(-24, 24)))
		var el: Dictionary = sp.get("elite", {})
		if not el.is_empty():
			m.max_hp *= float(el.get("hp", 1.5))
			m.damage *= float(el.get("damage", 1.3))
			m.shadow_scale *= float(el.get("scale", 1.3))
			m.ring_radii *= float(el.get("scale", 1.3))
			m.set_meta("elite_name", str(el.get("name", "")))
			m.set_meta("elite_scale", float(el.get("scale", 1.3)))
		if sp.has("id"):
			m.set_meta("unit_id", str(sp["id"]))
		m.raider = behavior.begins_with("hunt:") or (behavior == "raid" and bool(sp.get("now", false)))
		if behavior == "guard" and home_lair != null:
			m.guardian = true
		# "raid": they wait where they appear and march with the next wave (Kingdom._wave), so
		# scripted bands arrive with the synchronized waves, never one by one ("now": go at once).
		if behavior == "raid" and not m.raider:
			m.guardian = true
			m.set_meta("join_wave", true)
		if behavior.begins_with("hunt:"):
			m.set_meta("hunt", behavior.trim_prefix("hunt:"))
		Game.world.add_child(m)
		if not el.is_empty():
			m.hp = m.max_hp
			m.scale *= float(el.get("scale", 1.3))
		m.process_mode = Node.PROCESS_MODE_INHERIT  # SimLod: always awake when scripted


func _edge_spot() -> Vector2:
	var r := Game.world_rect.grow(-80.0)
	var c := Game.kingdom.castle.global_position
	var far := c
	for p: Vector2 in [Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), Vector2(c.x, r.position.y), Vector2(c.x, r.end.y)]:
		if p.distance_to(c) > far.distance_to(c):
			far = p
	return Game.nearest_open_point(far)


## spawn_boss {lair (lair id / marker), kind (lair kind when a new lair is raised at
## a marker), boss (monster kind override)}: wakes the lair and sends its boss out now.
func _spawn_boss(sb: Dictionary) -> void:
	var key := str(sb.get("lair", ""))
	var ls := lairs(key)
	var b: Building = null
	for x in ls:
		if x.is_alive():
			b = x
	if b == null and sb.has("kind"):
		# A new lair at the marker (e.g. a boss that was not on the map before).
		var pos := marker_pos(key)
		if pos == Vector2.INF:
			pos = _edge_spot()
		var spec := {"pos": pos, "lair": str(sb["kind"]), "tag": key}
		b = Building.new().setup(str(sb["kind"]), spec)
		b.position = Game.nearest_open_point(pos)
		b.set_meta("den_index", -1)
		b.discovered = true
		Game.world.add_child(b)
		_count_tags()
	if b == null:
		return
	b.set_lair_state("awake")
	if sb.has("boss"):
		b.stats["boss"] = str(sb["boss"])
	b.boss_spawned = false
	b.spawn_boss_now()


func _objective_set(id: String, verb: String) -> void:
	for o: Dictionary in objectives:
		if str(o["id"]) != id:
			continue
		match verb:
			"add":
				o["shown"] = true
			"done":
				o["state"] = "done"
				o["shown"] = true
			"fail":
				o["state"] = "failed"
				o["shown"] = true
	objectives_changed.emit()


## reward {gold, hero: {kind, name, level, portrait, at}, chronicle}
func _reward(r: Dictionary) -> void:
	if r.has("gold"):
		Game.add_gold(int(r["gold"]))
		if not bool(r.get("quiet", false)):
			Game.say("+%dg for the treasury." % int(r["gold"]))
	if r.has("hero"):
		var hd: Dictionary = r["hero"]
		var at := marker_pos(str(hd.get("at", "castle")))
		var h := Game.kingdom.spawn_hero(str(hd.get("kind", "warrior")), Game.kingdom.castle)
		if at != Vector2.INF:
			h.global_position = Game.nearest_open_point(at)
		if hd.has("name"):
			h.hero_name = str(hd["name"])
		if hd.has("portrait"):
			h.set_meta("portrait", str(hd["portrait"]))
		while h.level < int(hd.get("level", 1)):
			h._level_up()
		Game.say("%s joins your kingdom!" % h.hero_name)


## caravan {run, route (marker with a route or a list of route names: one is picked), reward,
## hp, id}
func _caravan(c: Dictionary) -> void:
	var routes: Array = c.get("routes", [c.get("route", "route_a")])
	var name: String = routes.pick_random()
	var m: Variant = markers().get(name)
	var pts := PackedVector2Array()
	if m is PackedVector2Array:
		pts = m
	else:
		var a := marker_pos(str(c.get("from", "caravan_in")))
		var b := marker_pos(str(c.get("to", "caravan_out")))
		if a != Vector2.INF and b != Vector2.INF:
			pts = Game.find_path(a, b)
	if pts.size() < 2:
		push_warning("Scenario: caravan route %s missing" % name)
		return
	var cv := Caravan.new().setup(pts, int(c.get("reward", 150)), float(c.get("hp", Config.CARAVAN["max_hp"])))
	cv.set_meta("unit_id", str(c.get("id", "caravan")))
	cv.set_meta("kingdom_gold", int(c.get("kingdom_gold", 0)))
	cv.set_meta("route", name)
	Game.world.add_child(cv)
	caravan_stats["sent"] += 1
	say(str(c.get("text", "A merchant caravan reaches the {dir} road. It needs an escort: put a guard bounty on it!")), "banner", str(c.get("from", "caravan_in")))


func on_caravan_end(cv: Unit, arrived: bool) -> void:
	if arrived:
		caravan_stats["arrived"] += 1
		var id := str(cv.get_meta("unit_id", "caravan"))
		arrived_ids[id] = int(arrived_ids.get(id, 0)) + 1
		arrived_ids["caravan"] = int(arrived_ids.get("caravan", 0)) + 1
		var kg := int(cv.get_meta("kingdom_gold", 0))
		if kg > 0:
			Game.add_gold(kg)
		say("The caravan is through! The guards are paid%s." % (" and Bertha pays you %dg" % kg if kg > 0 else ""), "message")
	else:
		caravan_stats["lost"] += 1
		var spare := 99
		for o: Dictionary in objectives:
			if str(o.get("kind", "")) == "caravan" and o.has("max_lost"):
				spare = int(o["max_lost"]) - int(caravan_stats["lost"])
		if spare == 0:
			say("A caravan was lost. One more loss and the road is closed!", "banner")
		elif spare < 0:
			say("Another caravan has fallen. The road is closed.", "banner")
		else:
			say("The caravan has fallen!", "banner")


func _fx(kind: String) -> void:
	match kind:
		"bells":
			Game.say("Bells toll in the distance...")
		"dragon_shadow":
			Game.say("A vast shadow sweeps over the land.")


# --- Kills and lairs (called by Kingdom.on_killed) ------------------------------------------

func on_killed(target: Entity) -> void:
	if target is Monster:
		var m := target as Monster
		kills[m.enemy_kind] = int(kills.get(m.enemy_kind, 0)) + 1
		if m.has_meta("unit_id"):
			kills[str(m.get_meta("unit_id"))] = int(kills.get(str(m.get_meta("unit_id")), 0)) + 1
	elif target is Building and (target as Building).is_den():
		var b := target as Building
		destroyed.append({"tag": str(b.stats.get("tag", "")), "id": str(b.stats.get("id", "")),
			"den_index": int(b.get_meta("den_index", -1)), "pos": b.global_position})


# --- Objectives --------------------------------------------------------------------------------

func _obj(id: String) -> Dictionary:
	for o: Dictionary in objectives:
		if str(o["id"]) == id:
			return o
	return {}


## [done, progress text] of an objective right now.
func progress(o: Dictionary) -> Array:
	match str(o.get("kind", "")):
		"destroy_lairs":
			var sel := str(o.get("tag", o.get("id_lair", "")))
			var total: int = int(lair_total.get(sel, 0))
			var gone := _destroyed_count(sel)
			var alive := _alive_lairs(sel)
			# How many of them the heroes have found (destroyed ones were found too).
			var found := gone
			for b in lairs(sel):
				if b.is_alive() and b.discovered:
					found += 1
			var seen := "  ·  %d found" % found
			if str(o.get("count", "all")) == "all":
				return [gone > 0 and alive == 0, "%d/%d%s" % [gone, maxi(total, gone + alive), seen]]
			return [gone >= int(o["count"]), "%d/%d%s" % [gone, int(o["count"]), seen]]
		"kill":
			# One target, or several ("targets": every one must fall; shows n/total).
			if o.has("targets"):
				# Per instance: two of the same kind need two kills.
				var need := {}
				for t: String in o["targets"]:
					need[t] = int(need.get(t, 0)) + 1
				var dead := 0
				for t: String in need:
					dead += mini(int(kills.get(t, 0)), int(need[t]))
				return [dead >= (o["targets"] as Array).size(), "%d/%d" % [dead, (o["targets"] as Array).size()]]
			var n := int(kills.get(str(o["target"]), 0))
			return [n > 0, ""]
		"survive":
			var left := maxf(0.0, float(o["time"]) - Game.elapsed)
			return [left <= 0.0, Config.mmss(left)]
		"gold":
			return [Game.gold >= int(o["amount"]), "%d/%d" % [mini(Game.gold, int(o["amount"])), int(o["amount"])]]
		"caravan":
			var done: bool = caravan_stats["arrived"] + caravan_stats["lost"] >= int(o["runs"]) and caravan_stats["arrived"] >= int(o["need"])
			return [done, "%d/%d through, %d lost" % [caravan_stats["arrived"], int(o["runs"]), caravan_stats["lost"]]]
		"any_of":
			for sub: String in o.get("of", []):
				if str(_obj(sub).get("state", "")) == "done":
					return [true, ""]
			return [false, ""]
		"all_of":
			for sub: String in o.get("of", []):
				if str(_obj(sub).get("state", "")) != "done":
					return [false, ""]
			return [true, ""]
	return [false, ""]


func _failed(o: Dictionary) -> bool:
	if str(o.get("kind", "")) == "caravan":
		return caravan_stats["lost"] > int(o.get("max_lost", 99))
	return false


func _update_objectives() -> void:
	if objectives.is_empty():
		return
	var changed := false
	for o: Dictionary in objectives:
		if o["state"] != "open":
			continue
		if _failed(o):
			o["state"] = "failed"
			changed = true
			continue
		if progress(o)[0]:
			o["state"] = "done"
			o["shown"] = true
			changed = true
			if not bool(o.get("bonus", false)):
				say("Objective complete: %s" % o.get("text", o["id"]), "message")
	if changed:
		objectives_changed.emit()
	for o: Dictionary in objectives:
		if o["state"] == "failed" and not bool(o.get("bonus", false)):
			Game.kingdom.finish(false)
			return
	var all_done := true
	for o: Dictionary in objectives:
		if not bool(o.get("bonus", false)) and not bool(o.get("part", false)) and o["state"] != "done":
			all_done = false
	if all_done:
		_story("outro")
		Game.kingdom.finish(true)


## HUD lines: [text, state ("open"/"done"/"failed"), progress text].
## The visible main objectives in one line ("Destroy the lairs · Slay the bosses"): the start toast
## and the intro / result cards (one source of the objective texts).
func summary() -> String:
	var parts: Array[String] = []
	for o: Dictionary in objectives:
		if o["shown"] and not bool(o.get("bonus", false)) and not bool(o.get("part", false)) and bool(o.get("hud", true)):
			parts.append(str(o.get("text", o["id"])))
	return "  ·  ".join(parts)


func hud_lines() -> Array:
	var out: Array = []
	for o: Dictionary in objectives:
		if not bool(o.get("hud", true)):
			continue
		var text := str(o.get("text", o["id"])) if o["shown"] else "???"
		var pr: Array = progress(o) if o["state"] == "open" and o["shown"] else [false, ""]
		out.append([text + (" (bonus)" if bool(o.get("bonus", false)) else ""), o["state"], pr[1]])
	return out


# --- Save / load ---------------------------------------------------------------------------

func save() -> Dictionary:
	var objs := {}
	for o: Dictionary in objectives:
		objs[str(o["id"])] = [o["state"], o["shown"]]
	var cvs: Array = []
	for n in get_tree().get_nodes_in_group("caravans"):
		var c := n as Caravan
		if c.is_alive():
			cvs.append(c.save())
	var pend: Array = []
	for p: Dictionary in pending:
		pend.append({"left": float(p["at"]) - Game.elapsed, "do": p["do"], "id": p.get("id", "")})
	var nt := {}
	for k: String in next_time:
		nt[k] = float(next_time[k]) - Game.elapsed
	return {"objectives": objs, "fired": fired.duplicate(), "next_time_left": nt, "flags": flags.duplicate(),
		"kills": kills.duplicate(), "destroyed": destroyed.duplicate(true), "arrived": arrived_ids.duplicate(),
		"caravan_stats": caravan_stats.duplicate(), "caravans": cvs, "pending": pend, "lair_total": lair_total.duplicate(),
		"started": _started, "sorties": _rel(sorties)}


func _rel(list: Array) -> Array:
	var out: Array = []
	for so: Dictionary in list:
		out.append({"id": so["id"], "left": float(so["until"]) - Game.elapsed})
	return out


func load_state(d: Dictionary, now: float) -> void:
	var objs: Dictionary = d.get("objectives", {})
	for o: Dictionary in objectives:
		if objs.has(str(o["id"])):
			o["state"] = objs[o["id"]][0]
			o["shown"] = objs[o["id"]][1]
	fired = d.get("fired", {}).duplicate()
	next_time.clear()
	var nt: Dictionary = d.get("next_time_left", {})
	for k: String in nt:
		next_time[k] = now + float(nt[k])
	flags = d.get("flags", {}).duplicate()
	kills = d.get("kills", {}).duplicate()
	destroyed = (d.get("destroyed", []) as Array).duplicate(true)
	arrived_ids = d.get("arrived", {}).duplicate()
	caravan_stats = d.get("caravan_stats", caravan_stats).duplicate()
	lair_total = d.get("lair_total", {}).duplicate()
	_started = bool(d.get("started", true))
	sorties.clear()
	for so: Dictionary in d.get("sorties", []):
		sorties.append({"id": so["id"], "until": now + float(so["left"])})
	pending.clear()
	for p: Dictionary in d.get("pending", []):
		pending.append({"at": now + float(p["left"]), "do": p["do"], "id": p.get("id", "")})
	for cd: Dictionary in d.get("caravans", []):
		var cv := Caravan.restore(cd)
		Game.world.add_child(cv)
