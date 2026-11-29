class_name SaveGame
extends RefCounted
## Suspend / resume of a match in progress (roguelike style: one slot, deleted when resumed).
## The map itself is not stored: it is regenerated from map id + seed + size + difficulty
## (MapGen is deterministic). Everything that changes during play is stored: buildings (levels,
## HP, construction / upgrade / training timers and queues), dens, heroes (stats, level, XP,
## features, gear, gold, potions, home, state), monsters, workers, flags, loot bags, graves,
## gold, time, kingdom timers (income, den growth, raids, workers), fog and the camera.
## Files: user://campaign_<slot>_suspend.save, user://random_suspend.save (Session.suspend_path).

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
			"kind": b.kind, "pos": b.global_position, "level": b.level, "hp": b.hp,
			"constructing": b.constructing, "build_progress": b.build_progress,
			"upgrading": b.upgrading, "upgrade_left": b.upgrade_left, "upgrade_total": b.upgrade_total,
			"upgrade_paid": b.upgrade_paid, "train_queue": b.train_queue.duplicate(), "train_left": b.train_left,
			"bounty": b.bounty, "discovered": b.discovered, "spawn_timer": b.spawn_timer,
			"den_index": int(b.get_meta("den_index", -1)), "castle": b == k.castle,
		})
	var h_data: Array = []
	for n in tree.get_nodes_in_group("heroes"):
		var h := n as Hero
		h_data.append({
			"class": h.hero_class, "name": h.hero_name, "pos": h.global_position, "hp": h.hp,
			"max_hp": h.max_hp, "damage": h.damage, "attack_cooldown": h.attack_cooldown,
			"level": h.level, "xp": h.xp, "kills": h.kills, "gold": h.gold, "gear": h.gear.duplicate(),
			"potions": h.potions, "potion_heal": h.potion_heal, "greed": h.greed,
			"retreat_at": h.retreat_at, "rest_until": h.rest_until, "features": h.features.keys(),
			"home": buildings.find(h.home), "orphan": h.orphan, "inside": buildings.find(h.inside),
			"state": int(h.state), "drink_left": maxf(0.0, h._drink_until - Game.elapsed), "bounty": h.bounty,
		})
	var m_data: Array = []
	for n in tree.get_nodes_in_group("monsters"):
		var m := n as Monster
		m_data.append({
			"kind": m.enemy_kind, "level": m.level, "pos": m.global_position, "hp": m.hp,
			"den": buildings.find(m.den), "raider": m.raider, "carried_gold": m.carried_gold, "bounty": m.bounty,
		})
	var w_data: Array = []
	for n in tree.get_nodes_in_group("workers"):
		w_data.append({"pos": (n as Node2D).global_position, "hp": (n as Entity).hp})
	var f_data: Array = []
	for n in tree.get_nodes_in_group("flags"):
		f_data.append({"pos": (n as Node2D).global_position, "bounty": (n as Entity).bounty})
	var l_data: Array = []
	for n in tree.get_nodes_in_group("loot"):
		var bag := n as LootBag
		l_data.append({"pos": bag.global_position, "gold": bag.gold, "potions": bag.potions,
			"potion_heal": bag.potion_heal, "owner": bag.owner_name, "age": bag._age, "bounty": bag.bounty})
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
		},
		"game": {"gold": Game.gold, "elapsed": Game.elapsed, "den_growth": Game.den_growth,
			"stats": Game.stats.duplicate(true), "tax_buffer": Game._tax_buffer},
		"kingdom": {"income": k._income, "growth_timer": k._growth_timer, "was_peaceful": k._was_peaceful,
			"next_raid": k._next_raid, "raids_sent": k._raids_sent, "raid_warned": k._raid_warned,
			"worker_ready_at": k._worker_ready_at, "guild_tip": k.has_meta("guild_tip")},
		"fog": Game.fog.explored,
		"camera": (main.get("camera") as Camera2D).position,
		"buildings": b_data, "heroes": h_data, "monsters": m_data, "workers": w_data,
		"flags": f_data, "loot": l_data, "graves": g_data,
	}


# --- Restore -------------------------------------------------------------------------------

## Creates the buildings and dens from the save (instead of the fresh-map castle and dens).
## Returns them in save order (index = the ids used by heroes/monsters); the castle is the one
## with "castle": true.
static func restore_buildings(main: Node2D, data: Dictionary, layout: MapLayout) -> Array[Building]:
	var out: Array[Building] = []
	for d: Dictionary in data["buildings"]:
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
		b.hp = float(d["hp"])
		b.constructing = bool(d["constructing"])
		b.build_progress = float(d["build_progress"])
		if b.constructing:
			b._set_lights(false)
		b.upgrading = bool(d["upgrading"])
		b.upgrade_left = float(d["upgrade_left"])
		b.upgrade_total = float(d["upgrade_total"])
		b.upgrade_paid = int(d["upgrade_paid"])
		for c: String in d["train_queue"]:
			b.train_queue.append(c)
		b.train_left = float(d["train_left"])
		b.bounty = int(d["bounty"])
		b.discovered = bool(d["discovered"])
		b.spawn_timer = float(d["spawn_timer"])
		out.append(b)
	return out


## Everything else, after the kingdom, HUD and camera exist.
static func restore_rest(main: Node2D, data: Dictionary, buildings: Array[Building]) -> void:
	var k: Kingdom = Game.kingdom
	var at := func(i: int) -> Building: return buildings[i] if i >= 0 and i < buildings.size() else null
	for d: Dictionary in data["heroes"]:
		var home: Building = at.call(int(d["home"]))
		var h := Hero.new().setup(d["class"], home if home != null else k.castle)
		h.position = d["pos"]
		main.add_child(h)
		h.hero_name = d["name"]
		h.max_hp = float(d["max_hp"])
		h.hp = float(d["hp"])
		h.damage = float(d["damage"])
		h.attack_cooldown = float(d["attack_cooldown"])
		h.level = int(d["level"])
		h.xp = float(d["xp"])
		h.kills = int(d["kills"])
		h.gold = float(d["gold"])
		h.gear = (d["gear"] as Dictionary).duplicate()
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
		h._drink_until = float(data["game"]["elapsed"]) + float(d["drink_left"])
		var inside: Building = at.call(int(d["inside"]))
		if inside != null:
			h._enter(inside)
			h.door_transitions = 0
	for d: Dictionary in data["monsters"]:
		var m := Monster.new().setup(d["kind"], int(d["level"]), at.call(int(d["den"])))
		m.position = d["pos"]
		m.visible = false
		main.add_child(m)
		m.hp = float(d["hp"])
		m.raider = bool(d["raider"])
		m.carried_gold = int(d["carried_gold"])
		m.bounty = int(d["bounty"])
	for d: Dictionary in data["workers"]:
		var w := Worker.new()
		w.position = d["pos"]
		main.add_child(w)
		w.hp = float(d["hp"])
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
	for d: Dictionary in data["graves"]:
		var g := GraveMarker.new()
		g.position = d["pos"]
		g.hero_name = d["name"]
		main.add_child(g)
	# Treasury, clock and kingdom timers.
	var g: Dictionary = data["game"]
	Game.gold = int(g["gold"])
	Game.elapsed = float(g["elapsed"])
	Game.den_growth = int(g["den_growth"])
	Game.stats = (g["stats"] as Dictionary).duplicate(true)
	Game._tax_buffer = float(g["tax_buffer"])
	Game.gold_changed.emit(Game.gold)
	var kd: Dictionary = data["kingdom"]
	k._income = float(kd["income"])
	k._growth_timer = float(kd["growth_timer"])
	k._was_peaceful = bool(kd["was_peaceful"])
	k._next_raid = float(kd["next_raid"])
	k._raids_sent = int(kd["raids_sent"])
	k._raid_warned = bool(kd["raid_warned"])
	k._worker_ready_at = float(kd["worker_ready_at"])
	if bool(kd["guild_tip"]):
		k.set_meta("guild_tip", true)
	var explored: PackedByteArray = data["fog"]
	if explored.size() == Game.fog.explored.size():
		Game.fog.explored = explored
		Game.fog.version += 1
	(main.get("camera") as CameraController).look_at_point(data["camera"])
