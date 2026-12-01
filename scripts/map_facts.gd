class_name MapFacts
extends RefCounted
## The one source of truth for what a map holds, read by every player-facing place that names it:
## the world map card, the campaign intro ("NEW HERE"), and the map check (tools/check_maps.gd).
## Nothing that shows a map's enemies, lairs, bosses, size or unlocks may keep its own list.
##
## Facts come from the real data: the generated layout (lairs as den_enemies spawns
## them, boss lairs as apply_boss_lairs places them, guard camps), the map info (raid pack,
## quest spawns, unlocks, castle cap) and the campaign graph (what is NEW on a map: things that
## no map surely won before it had).
##
## Map info "new" items keep only flavor: {icon, caption, text, "about": [enemy / building /
## hero ids or MECHANICS]}. Every item names what it announces; it is shown when one of those
## things is new here. New enemies, buildings and heroes no item covers get a plain generated
## line, so nothing new goes unannounced and nothing old is announced as new.

static var _cache: Dictionary = {}


## Facts of a map (cached): {name, size, tiles: Vector2i, size_name, castle_cap, guild_lv4,
## buildings, heroes, enemies (weak, medium, strong, then bosses), tier: {kind: tier},
## bosses, elites: [{kind, name}], lairs: [{name, lair, enemies, boss}]}.
static func of(map_id: String) -> Dictionary:
	if _cache.has(map_id):
		return _cache[map_id]
	var info: Dictionary = MapGen.map_info(map_id)
	var layout := MapGen.generate_map(map_id, _seed_of(map_id))
	apply_boss_lairs(layout, info, map_id.begins_with("zone:"), int(info.get("difficulty", Difficulty.NORMAL)))
	var tier_of: Dictionary = {}
	var found: Array[String] = []
	var add := func(k: String) -> void:
		var kind := k if Config.ENEMIES.has(k) else Config.FALLBACK_ENEMY
		if not found.has(kind):
			found.append(kind)
	var lairs: Array[Dictionary] = []
	var table: Array = (info.get("waves", {}) as Dictionary).get("list", [])
	for d: Dictionary in layout.dens:
		var lk := str(d.get("lair", "lair"))
		var spawns := den_enemies(lk, d)
		# Lairs only send what the wave table says (maps without one: the TEMPORARY generator
		# takes the lair's own list).
		if table.is_empty():
			for k in spawns:
				add.call(k)
		var boss := str((Config.LAIRS.get(lk, {}) as Dictionary).get("boss", ""))
		if boss != "":
			add.call(boss)
		lairs.append({"name": str(d.get("name", Config.LAIRS.get(lk, {}).get("name", "Lair"))), "lair": lk,
			"enemies": spawns, "boss": boss})
	for s: Dictionary in layout.sites:
		if str(s.get("kind", "")) == "camp":
			for k: String in s.get("monsters", []):
				add.call(k)
	var rows: Array = table.duplicate()
	for wake_rows: Array in ((info.get("waves", {}) as Dictionary).get("after_wake", {}) as Dictionary).values():
		for r: Variant in wake_rows:
			rows.append({"after_wake": r})
	for w: Dictionary in rows:
		for key: String in w:
			if key != "say":
				for e: Array in w[key]:
					add.call(str(e[0]))
	var elites: Array[Dictionary] = []
	_scan_spawns(info.get("events", []), add, elites)
	# Order: weak, medium, strong, bosses (as the guide and the card show them).
	var tier := {}
	for k in found:
		tier[k] = tier_of_kind(k, tier_of)
	var order := ["weak", "medium", "strong", "elite"]
	var enemies: Array[String] = []
	for t: String in order:
		for k in found:
			if tier[k] == t:
				enemies.append(k)
	var bosses: Array[String] = []
	for k in enemies:
		if tier[k] == "elite":
			bosses.append(k)
	var buildings: Array[String] = []
	for b: String in info.get("buildings", Config.BUILD_ORDER):
		buildings.append(b)
	var size: Vector2 = layout.size
	var f := {
		"name": str(info.get("name", map_id)), "size": size,
		"tiles": Vector2i(int(size.x / ZoneGen.CELL), int(size.y / ZoneGen.CELL)),
		"size_name": ZoneGen.size_name(size), "castle_cap": int(info.get("max_castle_level", Config.MAX_CASTLE_LEVEL)),
		"guild_lv4": bool(info.get("guild_lv4", false)), "buildings": buildings, "heroes": heroes_of(buildings),
		"enemies": enemies, "tier": tier, "bosses": bosses, "elites": elites, "lairs": lairs,
	}
	_cache[map_id] = f
	return f


## What a lair of type `lair_kind` built from the layout den entry `spec` spawns (the one rule: Building.setup
## spawns by it, and every player-facing enemy list reads it): the lair type's list; a wolf den
## entry may name a single kind; a den entry may give its own list ("enemies"). Kinds without a
## definition fall back to Config.FALLBACK_ENEMY.
static func den_enemies(lair_kind: String, spec: Dictionary) -> Array[String]:
	var enemies: Array[String] = []
	var lair: Dictionary = Config.LAIRS.get(lair_kind, Config.LAIRS["lair"])
	var single: String = spec.get("kind", "")
	if lair_kind == "lair" and single != "" and not spec.has("enemies"):
		enemies.append(single if Config.ENEMIES.has(single) else Config.FALLBACK_ENEMY)
	else:
		for e: String in spec.get("enemies", lair["enemies"]):
			enemies.append(e if Config.ENEMIES.has(e) else Config.FALLBACK_ENEMY)
	return enemies


## A kind's tier (Config.CREEP_TIER, `tier_of` may override); bosses "elite".
static func tier_of_kind(kind: String, tier_of: Dictionary = {}) -> String:
	if bool((Config.ENEMIES.get(kind, {}) as Dictionary).get("boss", false)):
		return "elite"
	if tier_of.has(kind):
		return str(tier_of[kind])
	return str(Config.CREEP_TIER.get(kind, "weak"))


## Heroes recruited by these buildings (the Monastery's orders count both).
static func heroes_of(buildings: Array) -> Array[String]:
	var out: Array[String] = []
	for b: String in buildings:
		var def: Dictionary = Config.BUILDINGS.get(b, {})
		var list: Array = def.get("orders", [def["recruits"]] if def.has("recruits") else [])
		for h: String in list:
			if not out.has(h):
				out.append(h)
	return out


## Enemy kinds a map's quest events spawn ("spawn" kinds, "rally" kinds) and their elite names.
static func _scan_spawns(v: Variant, add: Callable, elites: Array[Dictionary]) -> void:
	if v is Array:
		for x: Variant in v:
			_scan_spawns(x, add, elites)
	elif v is Dictionary:
		var d: Dictionary = v
		if d.get("spawn") is Dictionary:
			var sp: Dictionary = d["spawn"]
			add.call(str(sp.get("kind", "")))
			if sp.get("elite") is Dictionary and (sp["elite"] as Dictionary).has("name"):
				elites.append({"kind": str(sp["kind"]), "name": str(sp["elite"]["name"])})
		if d.get("rally") is Dictionary:
			for k: String in (d["rally"] as Dictionary).get("kinds", []):
				add.call(k)
		for key: String in d:
			if key != "spawn" and key != "rally":
				_scan_spawns(d[key], add, elites)


## The seed a campaign layout is curated with (its template's first "seeds"), else 1.
static func _seed_of(map_id: String) -> int:
	var path := ZoneGen.CAMPAIGN_DIR + map_id + ".gd"
	if ResourceLoader.exists(path):
		var seeds: Array = ((load(path) as GDScript).call("template") as Dictionary).get("seeds", [])
		if not seeds.is_empty():
			return int(seeds[0])
	return 1


## Boss lairs (the one rule, used by main.gd when a map starts and by the facts): zone maps mark
## their boss lairs ("boss_slot": a kind or "auto"); other maps replace the farthest dens by the
## map info's "boss" (a kind, "auto" or a list). Info "boss_den" overrides fields of each boss
## den, "boss_dens" ({lair kind: overrides}) of one kind. Returns the boss den entries.
static func apply_boss_lairs(layout: MapLayout, info: Dictionary, skirmish: bool, diff: int) -> Array[Dictionary]:
	var picks: Array = []
	for d: Dictionary in layout.dens:
		if d.has("boss_slot"):
			picks.append([d, str(d["boss_slot"])])
	if picks.is_empty():
		var boss: Variant = info.get("boss", "")
		# Random maps have a boss at every difficulty (user decision 2026-12-01; difficulty only
		# scales its numbers, Config.BOSS_DIFFICULTY_MULT).
		if str(boss) == "" and skirmish:
			boss = "auto"
		var kinds: Array = boss if boss is Array else ([] if str(boss) == "" else [str(boss)])
		var used: Array[Dictionary] = []
		for k: Variant in kinds:
			var far: Dictionary = {}
			for d: Dictionary in layout.dens:
				if used.has(d):
					continue
				if far.is_empty() or (d["pos"] as Vector2).distance_to(layout.town) > (far["pos"] as Vector2).distance_to(layout.town):
					far = d
			if far.is_empty():
				break
			used.append(far)
			picks.append([far, str(k)])
	var out: Array[Dictionary] = []
	var bosses_used: Array[String] = []
	for p: Array in picks:
		var far: Dictionary = p[0]
		var kind := str(p[1])
		if kind == "auto":
			kind = Config.BOSS_LAIR_FOR.get(far.get("lair", "lair"), "wolf_king_den")
		if not Config.LAIRS.has(kind):
			continue
		# Random maps: a boss only on the sizes it is made for (Config ENEMIES "sizes"); else the
		# first boss lair that fits this size.
		if skirmish:
			var size_name := ZoneGen.size_name(layout.size)
			if not _boss_fits(kind, size_name):
				var alt := ""
				for k2: String in Config.BOSS_LAIR_FOR.values():
					if alt == "" and _boss_fits(k2, size_name):
						alt = k2
				if alt == "":
					continue
				kind = alt
			# One of each unique boss per map: a slot whose boss is already there stays a lair.
			if bosses_used.has(kind):
				continue
		bosses_used.append(kind)
		far["lair"] = kind
		far.erase("kind")
		far.erase("enemies")
		far.erase("name")  # (the regular lair's name it replaces)
		far.merge(info.get("boss_den", {}), true)
		far.merge((info.get("boss_dens", {}) as Dictionary).get(kind, {}), true)
		if not far.has("name"):
			far["name"] = Config.LAIRS[kind]["name"]  # the map may name its boss lair
		out.append(far)
	return out


static func _boss_fits(lair_kind: String, size_name: String) -> bool:
	var boss := str((Config.LAIRS.get(lair_kind, {}) as Dictionary).get("boss", ""))
	return boss != "" and (Config.ENEMIES[boss].get("sizes", []) as Array).has(size_name)


# --- What is new on a campaign map ---------------------------------------------------------

## Campaign maps surely won before `map_id`: a node with "requires" needs all of them (and what
## they needed); otherwise only what every parent path has in common.
static func surely_before(map_id: String) -> Array[String]:
	var memo := {}
	var out: Array[String] = []
	for m: String in _before(_node_id_of(map_id), memo):
		var n := Campaign.node(m)
		if n.has("map") and not out.has(str(n["map"])):
			out.append(str(n["map"]))
	return out


static func _node_id_of(map_id: String) -> String:
	for n in Campaign.nodes():
		if str(n.get("map", "")) == map_id:
			return str(n["id"])
	return map_id


static func _before(id: String, memo: Dictionary) -> Array:
	if memo.has(id):
		return memo[id]
	memo[id] = []
	var n := Campaign.node(id)
	var res: Array = []
	if n.has("requires"):
		for r: String in n["requires"]:
			for x: String in [r] + _before(r, memo):
				if not res.has(x):
					res.append(x)
	else:
		var first := true
		for p in Campaign.parents(id):
			var pid := str(p["id"])
			var path: Array = [pid] + _before(pid, memo)
			if first:
				res = path
				first = false
			else:
				res = res.filter(func(x: String) -> bool: return path.has(x))
	memo[id] = res
	return res


## Campaign nodes reachable from node `id` (its "next", recursively).
static func _after(id: String) -> Array[String]:
	var out: Array[String] = []
	var todo: Array = (Campaign.node(id).get("next", []) as Array).duplicate()
	while not todo.is_empty():
		var x := str(todo.pop_back())
		if out.has(x):
			continue
		out.append(x)
		todo.append_array(Campaign.node(x).get("next", []))
	return out


## Mechanics a map can introduce (ids for info "new" items' "about"), see mechanics_of(); plus
## "map_<size>" for every map size above the smallest (ZoneGen.SIZE_ORDER), see is_mechanic().
const MECHANICS := ["castle_lv2", "castle_lv3", "second_guild", "guild_lv4", "raids", "explore_flags",
	"workers"]


## True for a mechanic id (MECHANICS, or "map_<size>" of a size above the smallest).
static func is_mechanic(id: String) -> bool:
	return MECHANICS.has(id) or (id.begins_with("map_") and ZoneGen.size_step(id.trim_prefix("map_")) > 0)


## The mechanics of a map: castle levels up to its cap, a second guild (castle Lv3), guild Lv4,
## raid waves, explore flags and workers (every map), and its map size class (above the smallest).
static func mechanics_of(map_id: String) -> Array[String]:
	var f := of(map_id)
	var info: Dictionary = MapGen.map_info(map_id)
	var out: Array[String] = ["explore_flags", "workers"]
	for lv in range(2, int(f["castle_cap"]) + 1):
		out.append("castle_lv%d" % lv)
	if int(f["castle_cap"]) >= Config.SECOND_GUILD_CASTLE_LEVEL:
		out.append("second_guild")
	if bool(f["guild_lv4"]):
		out.append("guild_lv4")
	if not (info.get("waves", {}) as Dictionary).is_empty():
		out.append("raids")
	if ZoneGen.size_step(str(f["size_name"])) > 0:
		out.append("map_" + str(f["size_name"]))
	return out


## Every enemy, building, hero and mechanic id a map has (for "seen" sets and what is new).
static func things(map_id: String) -> Array[String]:
	var f := of(map_id)
	var out: Array[String] = []
	for key: String in ["enemies", "buildings", "heroes"]:
		for x: String in f[key]:
			if not out.has(x):
				out.append(x)
	for x in mechanics_of(map_id):
		if not out.has(x):
			out.append(x)
	return out


## Ids new on a campaign map: not on any map surely won before it, nor in `seen` (things of maps
## the player won on another branch).
static func new_things(map_id: String, seen: Array = []) -> Array[String]:
	var old := {}
	for m in surely_before(map_id):
		for x in things(m):
			old[x] = true
	for x: String in seen:
		old[x] = true
	var out: Array[String] = []
	for x in things(map_id):
		if not old.has(x):
			out.append(x)
	return out


## Things of the completed campaign maps on another branch than `map_id` (neither before nor after
## it, e.g. Thornwood for Troll Bridge): the branch-aware intro leaves out what they introduced.
static func seen_things(map_id: String) -> Array[String]:
	var out: Array[String] = []
	var id := _node_id_of(map_id)
	var related := {id: true}
	for m: String in _before(id, {}):
		related[m] = true
	for m: String in _after(id):
		related[m] = true
	for n in Campaign.nodes():
		if Campaign.is_playable(n) and Campaign.is_completed(str(n["id"])) and not related.has(str(n["id"])):
			for x in things(str(n["map"])):
				if not out.has(x):
					out.append(x)
	return out


## The "NEW HERE" items of a map: {icon, caption, text}. Info "new" flavor items whose "about"
## names something new here (or that have no "about"), then a plain line for each new thing no
## item covers.
static func new_lines(map_id: String, seen: Array = []) -> Array[Dictionary]:
	var fresh := new_things(map_id, seen)
	var covered := {}
	var out: Array[Dictionary] = []
	for item: Dictionary in MapGen.map_info(map_id).get("new", []):
		var about: Array = item.get("about", [])
		var hit := about.is_empty()
		for x: String in about:
			if fresh.has(x):
				hit = true
			covered[x] = true
		if hit:
			out.append({"icon": str(item.get("icon", "")), "caption": str(item.get("caption", "NEW")), "text": str(item.get("text", ""))})
	var heroes_here: Array[String] = []
	for x in fresh:
		if covered.has(x):
			continue
		if Config.ENEMIES.has(x):
			var boss := bool(Config.ENEMIES[x].get("boss", false))
			out.append({"icon": _first(["res://assets/ui/portrait_%s.png" % x]), "caption": "BOSS" if boss else "NEW ENEMY",
				"text": str(Config.ENEMIES[x]["name"])})
		elif Config.BUILDINGS.has(x):
			var def: Dictionary = Config.BUILDINGS[x]
			var who: Array = def.get("orders", [def["recruits"]] if def.has("recruits") else [])
			var names: Array[String] = []
			for h: String in who:
				names.append(str(Config.HEROES[h]["name"]))
				covered[h] = true
			var text := str(def["name"]) + ((": recruits " + " or ".join(PackedStringArray(names))) if not names.is_empty() else "")
			out.append({"icon": _first(["res://assets/ui/icon_%s.png" % x, "res://assets/buildings/%s.png" % x]),
				"caption": "BUILD", "text": text})
		elif Config.HEROES.has(x):
			heroes_here.append(x)
	for h in heroes_here:
		if not covered.has(h):
			out.append({"icon": _first(["res://assets/ui/portrait_%s.png" % h]), "caption": "NEW HERO",
				"text": str(Config.HEROES[h]["name"])})
	return out


static func _first(paths: Array) -> String:
	for p: String in paths:
		if ResourceLoader.exists(p):
			return p
	return ""
