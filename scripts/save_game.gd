class_name SaveGame
extends RefCounted
## Suspend / resume of a match in progress (Save & Quit and the autosave).
## The map itself is not stored: it is regenerated from map id + seed + size + difficulty
## (MapGen is deterministic). Everything that changes during play is stored: buildings (levels,
## HP, construction / upgrade / training timers and queues), dens, heroes (stats, level, XP,
## features, gear, gold, potions, home, state), monsters, workers, flags, loot bags, graves,
## gold, time, kingdom timers (income, den growth, raids, workers), fog and the camera.
## Files (Session.suspend_path): one per game, user://campaign_<slot>_suspend_<node>.save and
## user://random_auto/<tag>.save;
## random map save slots: user://random_saves/slot_<n>.save (RandomSaves, kept when loaded).

const VERSION := 1


static func save(main: Node2D, path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveGame: can't write " + path)
		return false
	f.store_var(capture(main))
	return true


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var v: Variant = f.get_var() if f != null else null
	return v if v is Dictionary and int((v as Dictionary).get("version", 0)) == VERSION else {}


# --- Capture -------------------------------------------------------------------------------

static func capture(main: Node2D) -> Dictionary:
	var tree := main.get_tree()
	var k: Kingdom = Game.kingdom
	var buildings: Array[Building] = []
	for n in tree.get_nodes_in_group("buildings"):
		buildings.append(n as Building)
	for n in tree.get_nodes_in_group("lairs"):
		buildings.append(n as Building)
	var b_data: Array = []
	for b in buildings:
		b_data.append({
			"kind": b.kind, "pos": b.global_position, "level": b.level, "hp": b.hp, "max_hp": b.max_hp,
			"constructing": b.constructing, "build_progress": b.build_progress, "build_paid": b.build_paid,
			"upgrading": b.upgrading, "upgrade_left": b.upgrade_left, "upgrade_total": b.upgrade_total,
			"work_units": 1,
			"upgrade_paid": b.upgrade_paid, "train_queue": b.train_queue.duplicate(), "train_left": b.train_left,
			"bounty": b.bounty, "discovered": b.discovered,
			"den_index": int(b.get_meta("den_index", -1)), "castle": b == k.castle,
			"boss_spawned": b.boss_spawned, "lair_state": b.lair_state, "first_wave": int(b.get_meta("first_wave", -999)),
			"skip_wave": int(b.get_meta("skip_wave", -1)),
		})
	var h_data: Array = []
	for n in tree.get_nodes_in_group("heroes"):
		var h := n as Hero
		h_data.append({
			"class": h.hero_class, "name": h.hero_name, "pos": h.global_position, "hp": h.hp,
			"max_hp": h.max_hp, "damage": h.damage, "attack_cooldown": h.attack_cooldown,
			"level": h.level, "xp": h.xp, "kills": h.kills, "gold": h.gold, "gear": h.gear.duplicate(), "gear_pct": true,
			"potions": h.potions, "potion_heal": h.potion_heal, "greed": h.greed,
			"retreat_at": h.retreat_at, "rest_until": h.rest_until, "features": h.features.keys(),
			"home": buildings.find(h.home), "orphan": h.orphan, "inside": buildings.find(h.inside),
			"state": int(h.state), "drink_left": maxf(0.0, h._drink_until - Game.elapsed), "bounty": h.bounty,
			"portrait": h.get_meta("portrait", ""),
			# Buffs and service cooldowns, Martyr / Vanish timers (relative to now).
			"buffs": _rel_buffs(h.buffs, Game.elapsed), "service_used": _rel_times(h.service_used, Game.elapsed),
			"revive_left": h.revive_ready_at - Game.elapsed, "vanished_left": h._vanished_until - Game.elapsed,
			"vanish_ready_left": h._vanish_ready_at - Game.elapsed,
			# Boss abilities on it: stunned / held, scared off (Fear Howl).
			"stun_left": h.stunned_until - Game.elapsed, "scared_left": h._scared_until - Game.elapsed, "scared_from": h._scared_from,
		})
	var heroes: Array = tree.get_nodes_in_group("heroes")
	var workers: Array = tree.get_nodes_in_group("workers")
	# A reference to a hero / worker / building as [group, index] (["", -1] = none).
	var ref := func(e: Variant) -> Array:
		if not is_instance_valid(e):
			return ["", -1]
		if e is Hero:
			return ["hero", heroes.find(e)]
		if e is Worker:
			return ["worker", workers.find(e)]
		if e is Building:
			return ["building", buildings.find(e)]
		return ["", -1]
	var now := Game.elapsed
	var m_data: Array = []
	var mons: Array = tree.get_nodes_in_group("monsters")
	for n in mons:
		var m := n as Monster
		var summoner := -1
		if m.has_meta("summoner"):
			var boss := instance_from_id(int(m.get_meta("summoner")))
			summoner = mons.find(boss) if boss != null else -1
		m_data.append({
			# Quest identity (Scenario "id", "hunt:<id>", elites) and boss brood.
			"unit_id": str(m.get_meta("unit_id", "")), "hunt": str(m.get_meta("hunt", "")),
			"elite_name": str(m.get_meta("elite_name", "")), "elite_scale": float(m.get_meta("elite_scale", 1.0)),
			"summoner": summoner, "last_phase_left": m._last_phase_at - now,
			# Boss abilities mid-fight (BossAbilities.save) and a raised servant's time left.
			"abil": m.abil.save(now) if m.abil != null else {},
			"expire_left": float(m.get_meta("expire_at")) - now if m.has_meta("expire_at") else -1.0,
			"pack_buff": [m.buff_until - now, m.buff_dmg, m.buff_speed] if m.buff_until > now else [],
			"kind": m.enemy_kind, "level": m.level, "pos": m.global_position, "hp": m.hp,
			"den": buildings.find(m.den), "raider": m.raider, "carried_gold": m.carried_gold, "bounty": m.bounty,
			# Monster AI (natural) and boss state.
			"home": m.home, "returning": m.returning, "target": ref.call(m.target),
			"target_age": now - m._target_since, "target_score": m._target_score,
			"avenge": ref.call(m._avenge), "avenge_age": now - m._avenge_at,
			"charge_ready": m._charge_ready,
			"phases_done": m._phases_done.duplicate(), "hidden_left": m._hidden_until - now if m._hidden_until >= 0.0 else -1.0,
			"in_lair": m.in_lair, "return_with": m.get_meta("return_with", []), "guardian": m.guardian, "camp": m.camp,
			"join_wave": m.has_meta("join_wave"), "leash": m.leash,
			"max_hp": m.max_hp, "damage": m.damage, "boss_xp": int(m.get_meta("boss_xp", -1)),
			"summon_level": int(m.get_meta("summon_level", -1)),
			"march": _march_save(m.get_meta("march"), now) if m.has_meta("march") else {},
			"burst_join_left": float(m.get_meta("burst_join_at")) - now if m.has_meta("burst_join_at") else -1.0,
		})
	var w_data: Array = []
	for n in workers:
		w_data.append({"pos": (n as Node2D).global_position, "hp": (n as Entity).hp,
			"sheltered": (n as Worker).sheltered, "fleeing": (n as Worker).fleeing})
	var f_data: Array = []
	for n in tree.get_nodes_in_group("flags"):
		f_data.append({"pos": (n as Node2D).global_position, "bounty": (n as Entity).bounty})
	var l_data: Array = []
	for n in tree.get_nodes_in_group("loot"):
		var bag := n as LootBag
		if bag is Treasure:
			continue
		l_data.append({"pos": bag.global_position, "gold": bag.gold, "potions": bag.potions,
			"potion_heal": bag.potion_heal, "owner": bag.owner_name, "age": bag._age, "bounty": bag.bounty})
	# Zone map places still standing (rebuilt from layout.sites on restore).
	var t_data: Array = []
	for n in tree.get_nodes_in_group("treasures"):
		var tr := n as Treasure
		if tr.is_alive():
			t_data.append({"site": tr.site, "discovered": tr.discovered, "bounty": tr.bounty})
	var g_data: Array = []
	for n in main.get_children():
		if n is GraveMarker:
			g_data.append({"pos": (n as Node2D).global_position, "name": (n as GraveMarker).hero_name})
	var layout: MapLayout = Game.layout
	return {
		"version": VERSION,
		"meta": {
			"map_id": layout.map_id, "seed": layout.seed, "size": layout.size, "skirmish": Game.skirmish,
			"campaign_index": Game.campaign_index, "difficulty": int(Game.map_value("difficulty", Difficulty.NORMAL)),
			"session_mode": Session.mode, "node_id": Session.node_id, "session_map": Session.map_id,
			"random_settings": Session.random_settings.duplicate(),
			"map_name": str(Game.map_value("name", "")), "elapsed": Game.elapsed,
			"suspend_tag": Session.suspend_tag,
		},
		"game": {"gold": Game.gold, "elapsed": Game.elapsed,
			"stats": Game.stats.duplicate(true), "tax_buffer": Game._tax_buffer,
			"ai_stats": Monster.ai_stats.duplicate()},
		"scenario": k.scenario.save() if k.scenario != null else {},
		"kingdom": k.save_state(buildings, now),
		"fog": Game.fog.explored,
		"camera": (main.get("camera") as Camera2D).position,
		"buildings": b_data, "heroes": h_data, "monsters": m_data, "workers": w_data,
		"flags": f_data, "loot": l_data, "graves": g_data, "treasures": t_data,
		"hazards": tree.get_nodes_in_group("hazards").map(func(n: Node) -> Dictionary: return (n as HazardArea).save(now)),
	}


# --- Restore -------------------------------------------------------------------------------

## Creates the buildings and dens from the save (instead of the fresh-map castle and dens).
## Returns them in save order (index = the ids used by heroes/monsters); the castle is the one
## with "castle": true.
static func restore_buildings(main: Node2D, data: Dictionary, layout: MapLayout) -> Array[Building]:
	var out: Array[Building] = []
	for d: Dictionary in data["buildings"]:
		# Saves from before the Temple merged into the Monastery: a Temple becomes a Monastery of
		# priestesses.
		if str(d["kind"]) == "temple":
			d["kind"] = "monastery"
			if Game.kingdom != null and Game.kingdom.monastery_order == "":
				Game.kingdom.monastery_order = "priestess"
		var b := Building.new()
		var di := int(d["den_index"])
		if di >= 0 and di < layout.dens.size():
			b.setup(d["kind"], layout.dens[di])
			b.set_meta("den_index", di)
		else:
			b.setup(d["kind"])
		b.position = d["pos"]
		main.add_child(b)
		if int(d["level"]) > 1:
			b.level = int(d["level"])
			b.apply_level()
		# (Lairs: map "lair_hp_mult" and difficulty changed their max HP; it comes back as saved.)
		if d.has("max_hp"):
			b.max_hp = float(d["max_hp"])
		b.hp = float(d["hp"])
		b.clamp_hp()
		b.constructing = bool(d["constructing"])
		b.build_progress = float(d["build_progress"])
		if d.has("build_paid"):
			b.build_paid = int(d["build_paid"])
		elif b.constructing:
			b.build_paid = int(Config.BUILDINGS[b.kind]["cost"])  # (older saves: its base price)
		if b.constructing:
			b._set_lights(false)
		b.upgrading = bool(d["upgrading"])
		b.upgrade_left = float(d["upgrade_left"])
		b.upgrade_total = float(d["upgrade_total"])
		# Saves from before the worker-time cleanup counted upgrades in half-speed seconds
		# (WORK_RATE[0] was 2.0): the same remaining time is half the number now.
		if not d.has("work_units"):
			b.upgrade_left *= 0.5
			b.upgrade_total *= 0.5
		b.upgrade_paid = int(d["upgrade_paid"])
		for c: String in d["train_queue"]:
			b.train_queue.append(c)
		b.train_left = float(d["train_left"])
		b.bounty = int(d["bounty"])
		b.discovered = bool(d["discovered"])
		b.boss_spawned = bool(d.get("boss_spawned", false))
		if str(d.get("lair_state", "awake")) != "awake":
			b.set_lair_state(str(d["lair_state"]))
		if int(d.get("first_wave", -999)) != -999 and not (int(d["first_wave"]) == -1 and not d.has("skip_wave")):
			b.set_meta("first_wave", int(d["first_wave"]))
		if int(d.get("skip_wave", -1)) >= 0:
			b.set_meta("skip_wave", int(d["skip_wave"]))
		out.append(b)
	return out


## Flat gear bonuses of saves from before percent gear (2026-12-01): taken out of damage and
## max HP, then the armor's percent goes on (HeroStats.gear_hp_mult).
const OLD_FLAT_DAMAGE := [0.0, 3.0, 6.0, 10.0, 16.0, 26.0, 40.0]
const OLD_FLAT_HEALTH := [0.0, 15.0, 35.0, 60.0, 110.0, 200.0, 350.0]


static func _migrate_flat_gear(h: Hero) -> void:
	var w := Config.gear_item(h.hero_class, "weapon", int(h.gear["weapon"]))
	if str(w.get("effect", "")) == "damage":
		h.damage -= OLD_FLAT_DAMAGE[clampi(int(h.gear["weapon"]), 0, 6)]
	var frac := h.hp / maxf(h.max_hp, 1.0)
	h.max_hp = (h.max_hp - OLD_FLAT_HEALTH[clampi(int(h.gear["armor"]), 0, 6)]) * h.gear_hp_mult()
	h.hp = h.max_hp * frac


## Buffs {id: {"until": t, ...}} and service times {id: t} relative to `now` (saves) and back.
static func _rel_buffs(b: Dictionary, now: float) -> Dictionary:
	var out := {}
	for k: String in b:
		var e: Dictionary = (b[k] as Dictionary).duplicate()
		e["until"] = float(e.get("until", 0.0)) - now
		out[k] = e
	return out


static func _abs_buffs(b: Dictionary, now: float) -> Dictionary:
	var out := {}
	for k: String in b:
		var e: Dictionary = (b[k] as Dictionary).duplicate()
		e["until"] = float(e.get("until", 0.0)) + now
		out[k] = e
	return out


static func _rel_times(t: Dictionary, now: float) -> Dictionary:
	var out := {}
	for k: String in t:
		out[k] = float(t[k]) - now
	return out


static func _abs_times(t: Dictionary, now: float) -> Dictionary:
	var out := {}
	for k: String in t:
		out[k] = float(t[k]) + now
	return out


## A wave group's march plan with times relative to `now` (saves) and back.
static func _march_save(m: Dictionary, now: float) -> Dictionary:
	return {"depart_in": float(m["depart_at"]) - now, "arrive_in": float(m["arrive_at"]) - now, "speed": m["speed"], "factor": m["factor"], "group": m.get("group", -1)}


static func _march_load(m: Dictionary, now: float) -> Dictionary:
	return {"depart_at": now + float(m["depart_in"]), "arrive_at": now + float(m["arrive_in"]), "speed": m["speed"], "factor": m["factor"], "group": m.get("group", -1)}


## Everything else, after the kingdom, HUD and camera exist.
static func restore_rest(main: Node2D, data: Dictionary, buildings: Array[Building]) -> void:
	var k: Kingdom = Game.kingdom
	var at := func(i: int) -> Building: return buildings[i] if i >= 0 and i < buildings.size() else null
	var now := float(data["game"]["elapsed"])
	var heroes: Array[Hero] = []
	var workers: Array[Worker] = []
	for d: Dictionary in data["heroes"]:
		var home: Building = at.call(int(d["home"]))
		var h := Hero.new().setup(d["class"], home if home != null else k.castle)
		h.position = d["pos"]
		main.add_child(h)
		heroes.append(h)
		h.hero_name = d["name"]
		h.max_hp = float(d["max_hp"])
		h.hp = float(d["hp"])
		h.clamp_hp()
		h.damage = float(d["damage"])
		h.attack_cooldown = float(d["attack_cooldown"])
		h.level = int(d["level"])
		h.xp = float(d["xp"])
		h.kills = int(d["kills"])
		h.gold = float(d["gold"])
		h.gear = (d["gear"] as Dictionary).duplicate()
		if not bool(d.get("gear_pct", false)):
			_migrate_flat_gear(h)
		h.potions = int(d["potions"])
		h.potion_heal = float(d["potion_heal"])
		h.greed = float(d["greed"])
		h.retreat_at = float(d["retreat_at"])
		h.rest_until = float(d["rest_until"])
		h.orphan = bool(d["orphan"])
		h.bounty = int(d["bounty"])
		var feats: Dictionary = Config.HERO_FEATURES.get(h.hero_class, {})
		for lvl: int in feats:
			if (d["features"] as Array).has(feats[lvl]["id"]):
				h.features[feats[lvl]["id"]] = feats[lvl]
		h.refresh_abilities()
		h.refresh_combat_stats()
		h.state = int(d["state"]) as Hero.State
		if str(d.get("portrait", "")) != "":
			h.set_meta("portrait", str(d["portrait"]))
		h.buffs = _abs_buffs(d.get("buffs", {}), now)
		h.service_used = _abs_times(d.get("service_used", {}), now)
		h.revive_ready_at = now + float(d.get("revive_left", 0.0))
		if float(d.get("vanished_left", -1.0)) > 0.0:
			h._vanished_until = now + float(d["vanished_left"])
		h._vanish_ready_at = now + float(d.get("vanish_ready_left", 0.0))
		h.stunned_until = now + float(d.get("stun_left", -1.0))
		h._scared_until = now + float(d.get("scared_left", -1.0))
		h._scared_from = d.get("scared_from", Vector2.ZERO)
		h._drink_until = float(data["game"]["elapsed"]) + float(d["drink_left"])
		var inside: Building = at.call(int(d["inside"]))
		if inside != null:
			h._enter(inside)
			h.door_transitions = 0
	for d: Dictionary in data["workers"]:
		var w := Worker.new()
		w.position = d["pos"]
		main.add_child(w)
		w.hp = float(d["hp"])
		# Hiding in the castle / running for it comes back as it was.
		w.fleeing = bool(d.get("fleeing", false))
		if bool(d.get("sheltered", false)):
			w._hide()
		workers.append(w)
	var deref := func(r: Variant) -> Entity:
		if not (r is Array) or (r as Array).size() < 2:
			return null
		var i := int(r[1])
		match str(r[0]):
			"hero":
				return heroes[i] if i >= 0 and i < heroes.size() else null
			"worker":
				return workers[i] if i >= 0 and i < workers.size() else null
			"building":
				return at.call(i)
		return null
	var restored_mons: Array[Monster] = []
	for d: Dictionary in data["monsters"]:
		var m := Monster.new().setup(d["kind"], int(d["level"]), at.call(int(d["den"])))
		m.position = d["pos"]
		if d.has("home"):
			m.home = d["home"]
		m.visible = false
		if str(d.get("unit_id", "")) != "":
			m.set_meta("unit_id", str(d["unit_id"]))
		if str(d.get("hunt", "")) != "":
			m.set_meta("hunt", str(d["hunt"]))
		# An elite (Scenario spawn "elite"): its name and size come back with it.
		var es := float(d.get("elite_scale", 1.0))
		if str(d.get("elite_name", "")) != "":
			m.set_meta("elite_name", str(d["elite_name"]))
		if es != 1.0:
			m.set_meta("elite_scale", es)
			m.shadow_scale *= es
			m.ring_radii *= es
		main.add_child(m)
		if es != 1.0:
			m.scale *= es
		m._last_phase_at = now + float(d.get("last_phase_left", -1000.0))
		if m.abil != null and not (d.get("abil", {}) as Dictionary).is_empty():
			m.abil.restore(d["abil"], now)
		if float(d.get("expire_left", -1.0)) > 0.0:
			m.set_meta("expire_at", now + float(d["expire_left"]))
		var pbuf: Array = d.get("pack_buff", [])
		if not pbuf.is_empty():
			m.pack_buff(float(pbuf[1]), float(pbuf[2]), float(pbuf[0]))
		restored_mons.append(m)
		m.hp = float(d["hp"])
		m.clamp_hp()
		m.raider = bool(d["raider"])
		m.carried_gold = int(d["carried_gold"])
		m.bounty = int(d["bounty"])
		m.returning = bool(d.get("returning", false))
		m.target = deref.call(d.get("target", []))
		m._target_since = now - float(d.get("target_age", 100.0))
		m._target_score = float(d.get("target_score", 0.0))
		m._avenge = deref.call(d.get("avenge", []))
		m._avenge_at = now - float(d.get("avenge_age", 100.0))
		m._charge_ready = bool(d.get("charge_ready", false))
		for i: int in d.get("phases_done", []):
			m._phases_done.append(i)
		var hidden := float(d.get("hidden_left", -1.0))
		m._hidden_until = now + hidden if hidden >= 0.0 else -1.0
		m.in_lair = bool(d.get("in_lair", false))
		m.guardian = bool(d.get("guardian", false))
		if bool(d.get("join_wave", false)):
			m.set_meta("join_wave", true)
		m.leash = float(d.get("leash", -1.0))
		# A random map's boss block (and any other custom numbers) survive Save & Quit.
		if d.has("max_hp"):
			m.max_hp = float(d["max_hp"])
			m.damage = float(d["damage"])
		if int(d.get("boss_xp", -1)) >= 0:
			m.set_meta("boss_xp", int(d["boss_xp"]))
		if int(d.get("summon_level", -1)) >= 0:
			m.set_meta("summon_level", int(d["summon_level"]))
		if not (d.get("march", {}) as Dictionary).is_empty():
			m.set_meta("march", _march_load(d["march"], now))
			if not m.raider:
				Game.kingdom.add_waiting(m)
			else:
				m.speed = float(d["march"]["speed"])
		if float(d.get("burst_join_left", -1.0)) >= 0.0:
			m.set_meta("burst_join_at", now + float(d["burst_join_left"]))
		m.camp = int(d.get("camp", -1))
		if not (d.get("return_with", []) as Array).is_empty():
			m.set_meta("return_with", d["return_with"])
	# A boss's brood points at its boss again (summon caps, Monster._brood_alive).
	for i in restored_mons.size():
		var si := int((data["monsters"][i] as Dictionary).get("summoner", -1))
		if si >= 0 and si < restored_mons.size():
			restored_mons[i].set_meta("summoner", restored_mons[si].get_instance_id())
	for d: Dictionary in data.get("hazards", []):
		HazardArea.restore(main, d, now)
	for d: Dictionary in data["flags"]:
		var f := ExploreFlag.new()
		f.position = d["pos"]
		f.bounty = int(d["bounty"])
		main.add_child(f)
	for d: Dictionary in data["loot"]:
		var bag := LootBag.new()
		bag.position = d["pos"]
		bag.gold = int(d["gold"])
		bag.potions = int(d["potions"])
		bag.potion_heal = float(d["potion_heal"])
		bag.owner_name = d["owner"]
		bag._age = float(d["age"])
		bag.bounty = int(d["bounty"])
		main.add_child(bag)
	for d: Dictionary in data.get("treasures", []):
		var si := int(d["site"])
		if si < 0 or si >= Game.layout.sites.size():
			continue
		var tr := Treasure.new().setup_site(si, Game.layout.sites[si])
		tr.discovered = bool(d["discovered"])
		tr.bounty = int(d["bounty"])
		main.add_child(tr)
	for d: Dictionary in data["graves"]:
		var g := GraveMarker.new()
		g.position = d["pos"]
		g.hero_name = d["name"]
		main.add_child(g)
	# Treasury, clock and kingdom timers.
	var g: Dictionary = data["game"]
	Game.gold = int(g["gold"])
	Game.elapsed = float(g["elapsed"])
	# (Older saves also carry "den_growth": lairs no longer grow, ignored.)
	Game.stats = (g["stats"] as Dictionary).duplicate(true)
	Game._tax_buffer = float(g["tax_buffer"])
	# (Older saves also carry "monster_ai": ignored.)
	if g.has("ai_stats"):
		Monster.ai_stats = (g["ai_stats"] as Dictionary).duplicate()
	Game.gold_changed.emit(Game.gold)
	k.load_state(data["kingdom"], at, now)
	var explored: PackedByteArray = data["fog"]
	if explored.size() == Game.fog.explored.size():
		Game.fog.explored = explored
		Game.fog.version += 1
	(main.get("camera") as CameraController).look_at_point(data["camera"])
	# Quest state (objectives, fired events, timers, caravans): after everything else exists.
	if k.scenario != null and data.has("scenario"):
		k.scenario.load_state(data["scenario"], float(data["game"]["elapsed"]))
