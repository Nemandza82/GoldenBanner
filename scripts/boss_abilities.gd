class_name BossAbilities
extends RefCounted
## A boss's special abilities (Config.ENEMIES[kind]["abilities"], user 2026-12-01): one schema and
## one executor for every boss, no per-boss code.
##
## An ability: {id, name, every (s; first use after "first", default "every"; "after_hp": only
## after its first HP threshold), at_hp: [fractions] (also fires when the boss drops below each,
## picking by "pick_hp" if given), tell (s of visible wind-up: a ring on the ground),
## color, pick: {kind, ...} (who / where), and effects}. Picks: "classes" (heroes of those classes
## between "min" and "max" px, nearest or "farthest"), "group" (the point with the most heroes
## within "radius" inside "range", at least "min"), "far_group" (the same, at least "min_dist"
## away), "crowd" (at least "min" heroes within "radius" of the boss), "self", "melee" (a hero
## fighting it up close), "nearest" (within "range"), "greedy_poor" (greed >= "greed", gold
## below "gold_below"), "top_damager" (the melee hero that has dealt it the most damage, within
## "reach" px of its reach). Effects (any mix): "leap" (the boss jumps there), "damage" (flat) or
## "hit_mult" (x the boss's hit) to every hero within "radius" (or the target), "waves" /
## "wave_gap", "slow" {mult, time}, "stun" s, "dot" {dps, time}, "pull" px toward the boss,
## "knockback" px, "fear" {dmg, time, flee_below, flee_time} (immune within a Knight's Rally),
## "pack_buff" {radius, kinds, dmg, speed, time} (monsters of those kinds near the boss hit
## harder and run faster for a while), "vanish" {time, move, next_hit_mult}, "bribe" {gold, time} (knights / no-gold heroes and
## heroes whose bounty on the boss beats it refuse), "drain" {dps, time, heal_mult,
## break_damage}, "area" {radius, time, dps, slow} (a HazardArea). Passive: "pool" {radius, pct}
## (heals pct of max HP per s near home). Event: "raise" {radius, delay, kind, life} (a hero
## falling near the boss rises as its servant). Breath heads: "heads" [{id, name, area | dot |
## slow}] take turns on each breath; one is lost at each head-losing phase (data order).
## State (cooldowns, pending casts, vanish, drain, heads) is saved with the match.

var m: Monster
var next: Dictionary = {}  # ability id -> time of its next use
var hp_done: Dictionary = {}  # "id:fraction" -> true
var casts: Array = []  # [{"id", "at", "pos", "target": Hero or null}]
var vanish_until: float = -1.0
var airborne_until: float = -1.0
var next_hit_mult: float = 1.0
var drain: Dictionary = {}  # {"target": Hero, "until", "taken", "tick"}
var head: int = 0
var dealt: Dictionary = {}  # hero instance id -> damage it dealt the boss ("top_damager")
var heads_lost: int = 0


func _init(owner: Monster) -> void:
	m = owner
	for a: Dictionary in list():
		if a.has("every"):
			# ("after_hp": the first use is its HP threshold, the repeats come after it)
			next[str(a["id"])] = INF if a.get("after_hp", false) else Game.elapsed + float(a.get("first", a["every"]))


func list() -> Array:
	return m.def.get("abilities", [])


func _ab(id: String) -> Dictionary:
	for a: Dictionary in list():
		if str(a["id"]) == id:
			return a
	return {}


## Each frame from Monster.think (not while it hides in its lair).
func tick(delta: float) -> void:
	_tick_drain(delta)
	for a: Dictionary in list():
		if a.has("pool"):
			var p: Dictionary = a["pool"]
			if m.global_position.distance_to(m.home) <= float(p["radius"]) and m.hp < m.max_hp:
				m.hp = minf(m.max_hp, m.hp + m.max_hp * float(p["pct"]) * delta)
	# Pending casts land after their wind-up.
	var keep: Array = []
	for c: Dictionary in casts:
		if Game.elapsed >= float(c["at"]):
			_land(_ab(str(c["id"])), c)
		else:
			keep.append(c)
	casts = keep
	if not casts.is_empty() or Game.elapsed < vanish_until or not drain.is_empty():
		return  # one thing at a time
	for a: Dictionary in list():
		var id := str(a["id"])
		var due := a.has("every") and Game.elapsed >= float(next.get(id, INF))
		var by_hp := false
		for f: Variant in a.get("at_hp", []):
			var key := "%s:%s" % [id, str(f)]
			if not hp_done.has(key) and m.hp <= m.max_hp * float(f):
				hp_done[key] = true
				by_hp = true
		if not due and not by_hp:
			continue
		# An HP threshold fires whatever the usual condition ("pick_hp", e.g. the boss itself).
		var pick := _pick(a.get("pick_hp", a.get("pick", {"kind": "self"})) if by_hp else a.get("pick", {"kind": "self"}))
		if pick.is_empty():
			continue  # nobody fits: try again soon
		if a.has("every"):
			next[id] = Game.elapsed + float(a["every"])
		_start(a, pick)
		return


## {"pos", "target"} for an ability's pick, or {} if nobody fits now.
func _pick(p: Dictionary) -> Dictionary:
	var heroes: Array[Hero] = []
	for n in m.get_tree().get_nodes_in_group("heroes"):
		if (n as Hero).is_targetable():
			heroes.append(n as Hero)
	var here := m.global_position
	match str(p.get("kind", "self")):
		"self":
			return {"pos": here, "target": null}
		"classes":
			var best: Hero = null
			var best_d := -1.0 if p.get("farthest", false) else INF
			for h in heroes:
				var d := h.global_position.distance_to(here)
				if not (p.get("classes", []) as Array).has(h.hero_class) or d < float(p.get("min", 0.0)) or d > float(p.get("max", INF)):
					continue
				if (p.get("farthest", false) and d > best_d) or (not p.get("farthest", false) and d < best_d):
					best_d = d
					best = h
			return {"pos": best.global_position, "target": best} if best != null else {}
		"group", "far_group":
			var best_pos := Vector2.INF
			var best_n := int(p.get("min", 1)) - 1
			for h in heroes:
				var d := h.global_position.distance_to(here)
				if d > float(p.get("range", INF)) or d < float(p.get("min_dist", 0.0)):
					continue
				var cnt := 0
				for o in heroes:
					if o.global_position.distance_to(h.global_position) <= float(p.get("radius", 80.0)):
						cnt += 1
				if cnt > best_n:
					best_n = cnt
					best_pos = h.global_position
			return {"pos": best_pos, "target": null} if best_pos != Vector2.INF else {}
		"crowd":
			var cnt := 0
			for h in heroes:
				if h.global_position.distance_to(here) <= float(p.get("radius", 80.0)):
					cnt += 1
			return {"pos": here, "target": null} if cnt >= int(p.get("min", 3)) else {}
		"melee":
			for h in heroes:
				if not h.ranged and h.target == m and h.global_position.distance_to(here) <= m.radius + float(p.get("reach", 40.0)):
					return {"pos": h.global_position, "target": h}
			return {}
		"nearest":
			var near: Hero = null
			for h in heroes:
				var d := h.global_position.distance_to(here)
				if d <= float(p.get("range", 120.0)) and (near == null or d < near.global_position.distance_to(here)):
					near = h
			return {"pos": near.global_position, "target": near} if near != null else {}
		"top_damager":
			var top: Hero = null
			var most := 0.0
			for h in heroes:
				var hurt := float(dealt.get(h.get_instance_id(), 0.0))
				if not h.ranged and hurt > most and h.global_position.distance_to(here) <= m.radius + float(p.get("reach", 60.0)):
					most = hurt
					top = h
			return {"pos": top.global_position, "target": top} if top != null else {}
		"greedy_poor":
			for h in heroes:
				if h.greed >= float(p.get("greed", 1.6)) and h.gold < float(p.get("gold_below", 100.0)) \
						and h.global_position.distance_to(here) <= float(p.get("range", 400.0)):
					return {"pos": h.global_position, "target": h}
			return {}
	return {}


func _start(a: Dictionary, pick: Dictionary) -> void:
	var tell := float(a.get("tell", 0.0))
	var col: Color = a.get("color", Color(1.0, 0.45, 0.2))
	var world: Node = Game.world if is_instance_valid(Game.world) else m.get_parent()
	var r := float(a.get("radius", 40.0))
	Game.float_text(m.global_position + Vector2(0, -m.bar_height - 14.0), str(a["name"]) + "!", Color(1.0, 0.82, 0.45))
	if tell > 0.0:
		AbilityTell.show_at(world, pick["pos"], r, tell, col)
	if a.has("leap") and tell > 0.0:
		m.special_anim = "howl"
		m.special_left = tell
	if a.get("airborne", false):
		airborne_until = Game.elapsed + tell  # (rising: melee can't reach it)
	casts.append({"id": str(a["id"]), "at": Game.elapsed + tell, "pos": pick["pos"], "target": pick["target"]})
	Monster.note("ability_" + str(a["id"]))


## The wind-up is over: the effects land (each wave after "wave_gap" s).
func _land(a: Dictionary, c: Dictionary) -> void:
	if a.is_empty() or not m.is_alive():
		return
	var tgt: Hero = c["target"] if c["target"] != null and is_instance_valid(c["target"]) and (c["target"] as Hero).is_alive() else null
	var pos: Vector2 = tgt.global_position if tgt != null and a.has("leap") else c["pos"]
	if a.get("leap", false):
		m.global_position = Game.nearest_open_point(pos + (m.global_position - pos).normalized() * (m.radius + 8.0))
		m._path = PackedVector2Array()
	if a.has("vanish"):
		var v: Dictionary = a["vanish"]
		vanish_until = Game.elapsed + float(v["time"])
		next_hit_mult = float(v.get("next_hit_mult", 1.0))
		var away := Vector2.from_angle(randf() * TAU) * float(v.get("move", 0.0))
		m.global_position = Game.nearest_open_point(m.global_position + away)
		m.target = null
		for n in m.get_tree().get_nodes_in_group("heroes"):
			if (n as Hero).target == m:
				(n as Hero).target = null  # they lose it in the smoke
	if a.has("bribe"):
		_bribe(a["bribe"], tgt)
	if a.has("drain") and tgt != null:
		drain = {"target": tgt, "until": Game.elapsed + float(a["drain"]["time"]), "taken": 0.0, "tick": 0.0}
	if a.has("area"):
		var world: Node = Game.world if is_instance_valid(Game.world) else m.get_parent()
		HazardArea.spawn(world, pos, a["area"], a.get("color", Color(0.5, 0.9, 0.3)))
	if a.has("fear"):
		_fear(a["fear"], float(a.get("radius", 150.0)))
	if a.has("pack_buff"):
		var pb: Dictionary = a["pack_buff"]
		for n in m.get_tree().get_nodes_in_group("monsters"):
			var o := n as Monster
			if o != m and o.is_alive() and (pb.get("kinds", []) as Array).has(o.enemy_kind) \
					and o.global_position.distance_to(m.global_position) <= float(pb["radius"]):
				o.pack_buff(float(pb.get("dmg", 0.0)), float(pb.get("speed", 0.0)), float(pb["time"]))
	if a.has("damage") or a.has("hit_mult") or a.has("pull") or a.has("stun") or a.has("slow"):
		var waves := int(a.get("waves", 1))
		for w in waves:
			if w > 0:
				await m.get_tree().create_timer(float(a.get("wave_gap", 0.5)), false).timeout
				if not is_instance_valid(m) or not m.is_alive():
					return
			_hit_heroes(a, pos, tgt)


func _victims(a: Dictionary, pos: Vector2, tgt: Hero) -> Array[Hero]:
	var out: Array[Hero] = []
	if not a.has("radius") and tgt != null:
		out.append(tgt)
		return out
	for n in m.get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.is_targetable() and h.global_position.distance_to(pos) <= float(a.get("radius", 40.0)) + h.radius:
			out.append(h)
	return out


func _hit_heroes(a: Dictionary, pos: Vector2, tgt: Hero) -> void:
	for h in _victims(a, pos, tgt):
		if a.has("hit_mult"):
			h.take_damage(m.damage * float(a["hit_mult"]), m)
		elif a.has("damage"):
			h.take_damage(float(a["damage"]), m)
		if not is_instance_valid(h) or not h.is_alive():
			continue
		if a.has("slow"):
			h.apply_slow(float(a["slow"]["mult"]), float(a["slow"]["time"]))
		if a.has("dot"):
			h.apply_dot(float(a["dot"]["dps"]), float(a["dot"]["time"]), m)
		if a.has("pull"):
			h.pull_toward(m.global_position, float(a["pull"]))
		if a.has("knockback"):
			h.pull_toward(h.global_position * 2.0 - pos, float(a["knockback"]))
		if a.has("stun"):
			h.stun(float(a["stun"]))


func _fear(f: Dictionary, r: float) -> void:
	for n in m.get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if not h.is_targetable() or h.global_position.distance_to(m.global_position) > r or _rallied(h):
			continue
		h.buffs["fear"] = {"until": Game.elapsed + float(f["time"]), "dmg": float(f["dmg"]), "name": "Fear"}
		if h.hp < h.max_hp * float(f.get("flee_below", 0.0)):
			h.scare(m.global_position, float(f.get("flee_time", 3.0)))


## Inside a Knight's Rally (feature "rally"): immune to fear.
func _rallied(h: Hero) -> bool:
	for n in m.get_tree().get_nodes_in_group("heroes"):
		var k := n as Hero
		var rally: Dictionary = k.features.get("rally", {}).get("rally", {})
		if not rally.is_empty() and k.is_alive() and k.global_position.distance_to(h.global_position) <= float(rally["radius"]):
			return true
	return false


func _bribe(b: Dictionary, h: Hero) -> void:
	if h == null or h.def.get("no_gold", false) or h.hero_class == "knight":
		return
	var gold := int(b.get("gold", 50))
	var bounty := maxi(m.bounty, int(m.get_meta("lair_bounty", 0)))
	if bounty > gold or h.gold >= 100.0:
		h.quip("No deal.")
		return
	h.take_bribe(gold, float(b.get("time", 8.0)))


func _tick_drain(delta: float) -> void:
	if drain.is_empty():
		return
	var h: Hero = drain["target"] if is_instance_valid(drain["target"]) else null
	var a := _drain_ability()
	if h == null or not h.is_alive() or Game.elapsed >= float(drain["until"]) or a.is_empty() \
			or h.global_position.distance_to(m.global_position) > float(a.get("pick", {}).get("range", 120.0)) * 1.5:
		drain = {}
		return
	drain["tick"] = float(drain["tick"]) + delta
	if float(drain["tick"]) >= 0.5:
		drain["tick"] = 0.0
		var dmg := float(a["drain"]["dps"]) * 0.5
		var before := h.hp
		h.take_damage(dmg, m)  # (the Abbot ignores armor)
		m.hp = minf(m.max_hp, m.hp + maxf(0.0, before - h.hp) * float(a["drain"]["heal_mult"]))


func _drain_ability() -> Dictionary:
	for a: Dictionary in list():
		if a.has("drain"):
			return a
	return {}


## Damage the boss takes: who dealt it ("top_damager"); breaks a drain past its "break_damage".
func on_damaged(amount: float, attacker: Entity = null) -> void:
	if attacker is Hero and is_instance_valid(attacker):
		var id := attacker.get_instance_id()
		dealt[id] = float(dealt.get(id, 0.0)) + amount
	if drain.is_empty():
		return
	drain["taken"] = float(drain["taken"]) + amount
	var a := _drain_ability()
	if not a.is_empty() and float(drain["taken"]) >= float(a["drain"].get("break_damage", INF)):
		drain = {}
		Game.float_text(m.global_position + Vector2(0, -m.bar_height - 14.0), "Broken!", Color(0.8, 0.9, 1.0))


func is_vanished() -> bool:
	return Game.elapsed < vanish_until


func is_airborne() -> bool:
	return Game.elapsed < airborne_until


## Its next blow's multiplier (after a vanish), used up by that blow.
func take_hit_mult() -> float:
	var k := next_hit_mult
	next_hit_mult = 1.0
	return k


## A hero fell `at` (Kingdom.on_killed): a "raise" ability brings it back as the boss's servant.
func on_hero_died(at: Vector2, hero_level: int) -> void:
	for a: Dictionary in list():
		if not a.has("raise") or m.global_position.distance_to(at) > float(a["raise"]["radius"]):
			continue
		var r: Dictionary = a["raise"]
		Game.float_text(at + Vector2(0, -40), str(a["name"]) + "!", Color(0.8, 0.85, 1.0))
		await m.get_tree().create_timer(float(r.get("delay", 2.0)), false).timeout
		if not is_instance_valid(m) or not m.is_alive():
			return
		var s := m._spawn_ally(str(r.get("kind", "skeleton")), at, false, hero_level)
		s.guardian = true
		s.set_meta("summoner", m.get_instance_id())
		s.set_meta("expire_at", Game.elapsed + float(r.get("life", 30.0)))


## Breath heads (dragon): the head that breathes now, or {} with none.
func breath_head() -> Dictionary:
	for a: Dictionary in list():
		if a.has("heads"):
			var hs: Array = (a["heads"] as Array).slice(heads_lost)
			if hs.is_empty():
				return {}
			var h: Dictionary = hs[head % hs.size()]
			head += 1
			return h
	return {}


## A head-losing phase (Monster._check_phases with "damage_mult"): its breath goes with it.
func lose_head() -> void:
	heads_lost += 1


func save(now: float) -> Dictionary:
	var nx := {}
	for k: String in next:
		nx[k] = float(next[k]) - now
	var cs: Array = []
	for c: Dictionary in casts:
		cs.append({"id": c["id"], "left": float(c["at"]) - now, "pos": c["pos"],
			"target_pos": (c["target"] as Hero).global_position if c["target"] != null and is_instance_valid(c["target"]) else Vector2.INF})
	return {"next": nx, "hp_done": hp_done.duplicate(), "casts": cs, "vanish_left": vanish_until - now,
		"airborne_left": airborne_until - now, "next_hit_mult": next_hit_mult, "head": head, "heads_lost": heads_lost,
		"drain_left": float(drain["until"]) - now if not drain.is_empty() else -1.0,
		"drain_target": (drain["target"] as Hero).global_position if not drain.is_empty() and is_instance_valid(drain["target"]) else Vector2.INF}


## Restores save(); heroes are matched by where they stood (the nearest hero to that spot).
func restore(d: Dictionary, now: float) -> void:
	for k: String in d.get("next", {}):
		next[k] = now + float(d["next"][k])
	hp_done = (d.get("hp_done", {}) as Dictionary).duplicate()
	vanish_until = now + float(d.get("vanish_left", -1.0))
	airborne_until = now + float(d.get("airborne_left", -1.0))
	next_hit_mult = float(d.get("next_hit_mult", 1.0))
	head = int(d.get("head", 0))
	heads_lost = int(d.get("heads_lost", 0))
	for c: Dictionary in d.get("casts", []):
		casts.append({"id": c["id"], "at": now + float(c["left"]), "pos": c["pos"], "target": _hero_at(c.get("target_pos", Vector2.INF))})
	if float(d.get("drain_left", -1.0)) > 0.0:
		var h := _hero_at(d.get("drain_target", Vector2.INF))
		if h != null:
			drain = {"target": h, "until": now + float(d["drain_left"]), "taken": 0.0, "tick": 0.0}


func _hero_at(p: Vector2) -> Hero:
	if p == Vector2.INF:
		return null
	var best: Hero = null
	for n in m.get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if best == null or h.global_position.distance_to(p) < best.global_position.distance_to(p):
			best = h
	return best
