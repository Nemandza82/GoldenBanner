class_name Campaign
extends RefCounted
## The campaign graph (data/campaign.json) and the player's progress on it.
##
## Rules: the "start" nodes are unlocked from the beginning; winning a node unlocks its "next"
## nodes, except nodes with "requires" (all-of: every listed node must be won first); every
## unlocked or completed node can be played again. Nodes whose map script does not exist yet
## are shown as "Coming soon". A node's display name is its "name", else its map's name.
## Regions ("regions" in the data, node "region"): each has its own painted map, so expansions
## can add new regions with their own nodes; the world map shows one region at a time.
##
## Profiles: up to MAX_PROFILES campaigns, one file each (user://campaign_<slot>.cfg) with
## [profile] name / created / last_played (unix time) and [nodes]: node id -> {"completed": bool,
## "best_time": seconds of the fastest win (-1 = unknown), "wins": int, "plays": int}.
## user://profiles.cfg remembers the last used slot. The first time, the old user://progress.cfg
## is copied into profile 1 (it stays in place for direct command-line starts).
## Old saves only had [campaign] unlocked (index into MapGen.CAMPAIGN) and completed (map ids);
## those are merged in on every load (a node counts as completed when its map was).
## Without any profile (direct test starts) progress goes to user://progress.cfg as before.

const DATA_PATH := "res://data/campaign.json"
const DEFAULT_PROGRESS_PATH := "user://progress.cfg"
const PROFILE_FILE := "campaign_%d.cfg"
const PROFILES_INDEX_FILE := "profiles.cfg"
const MAX_PROFILES := 5

static var progress_path: String = DEFAULT_PROGRESS_PATH
## Test mode: progress is not written back (screenshots with fake progress).
static var read_only: bool = false
## Active profile slot (1..MAX_PROFILES), 0 = none (legacy progress.cfg).
static var slot: int = 0
static var _resolved: bool = false
## Folder of the profile files (tests point it elsewhere with use_profile_dir).
static var _dir: String = "user://"
static var _legacy_path: String = DEFAULT_PROGRESS_PATH
static var _data: Dictionary = {}
static var _nodes: Array[Dictionary] = []
static var _progress: Dictionary = {}
static var _loaded: bool = false


static func data() -> Dictionary:
	_ensure()
	return _data


static func nodes() -> Array[Dictionary]:
	_ensure()
	return _nodes


static func node(id: String) -> Dictionary:
	for n in nodes():
		if str(n["id"]) == id:
			return n
	return {}


## Region id shown on the world map (the first region by default).
static var current_region: String = ""


static func regions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Variant in data().get("regions", []):
		if r is Dictionary:
			out.append(r as Dictionary)
	return out


static func region() -> Dictionary:
	var list := regions()
	for r in list:
		if str(r.get("id", "")) == current_region:
			return r
	return list[0] if not list.is_empty() else {}


static func region_of(n: Dictionary) -> String:
	var list := regions()
	return str(n.get("region", list[0].get("id", "") if not list.is_empty() else ""))


## Nodes of the region shown on the world map.
static func region_nodes() -> Array[Dictionary]:
	var rid := str(region().get("id", ""))
	var out: Array[Dictionary] = []
	for n in nodes():
		if rid == "" or region_of(n) == rid:
			out.append(n)
	return out


static func world_map_texture_path() -> String:
	return str(region().get("world_map", data().get("world_map", "res://assets/ui/menu/world_map.png")))


static func map_zoom() -> float:
	return float(region().get("map_zoom", data().get("map_zoom", 1.0)))


## Node position as a fraction of the world map image.
static func node_pos(n: Dictionary) -> Vector2:
	var p: Array = n.get("pos", [0.5, 0.5])
	return Vector2(float(p[0]), float(p[1]))


## The node's map script exists (a planned map is "Coming soon" until it does).
static func is_playable(n: Dictionary) -> bool:
	var m := str(n.get("map", ""))
	return m != "" and ResourceLoader.exists("res://scripts/maps/%s.gd" % m)


## Nodes that count as realms ("Realms freed a of b"): every node with a map id.
static func is_realm(n: Dictionary) -> bool:
	return str(n.get("map", "")) != ""


## Display name: the map's name (an optional "name" in the data overrides it).
static func display_name(n: Dictionary) -> String:
	if n.has("name"):
		return str(n["name"])
	if is_playable(n):
		return str(MapGen.map_info(str(n["map"])).get("name", n["id"]))
	return str(n.get("id", ""))


static func playable_count() -> int:
	var total := 0
	for n in nodes():
		if is_realm(n):
			total += 1
	return total


static func completed_count() -> int:
	var done := 0
	for n in nodes():
		if is_realm(n) and is_completed(str(n["id"])):
			done += 1
	return done


static func is_completed(id: String) -> bool:
	_ensure()
	return bool((_progress.get(id, {}) as Dictionary).get("completed", false))


static func is_unlocked(id: String) -> bool:
	_ensure()
	if (_data.get("start", []) as Array).has(id) or is_completed(id):
		return true
	if not missing_requirements(id).is_empty():
		return false
	if node(id).has("requires"):
		return true
	for p in parents(id):
		if is_completed(str(p["id"])):
			return true
	return false


## Required nodes ("requires", all-of) that are not won yet.
static func missing_requirements(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Variant in node(id).get("requires", []):
		if not is_completed(str(r)) and not node(str(r)).is_empty():
			out.append(node(str(r)))
	return out


## Nodes whose "next" contains `id`.
static func parents(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in nodes():
		if (n.get("next", []) as Array).has(id):
			out.append(n)
	return out


static func progress_of(id: String) -> Dictionary:
	_ensure()
	return _progress.get(id, {}) as Dictionary


## What the node introduces (MapFacts.new_lines): new enemies, buildings and heroes, minus what a
## map won on the other branch ([3 | 4], [6 | 7]) already introduced.
static func new_items(n: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if is_playable(n):
		var map_id := str(n["map"])
		for item: Dictionary in MapFacts.new_lines(map_id, MapFacts.seen_things(map_id)):
			out.append("%s: %s" % [str(item["caption"]).capitalize(), str(item["text"])])
	return out


## The node to select when the world map opens: the first unlocked, playable, not completed
## node (in data order), else the first node.
static func suggested_node() -> String:
	for n in nodes():
		var id := str(n["id"])
		if is_playable(n) and is_unlocked(id) and not is_completed(id):
			return id
	return str(nodes()[0]["id"]) if not nodes().is_empty() else ""


static func record_result(id: String, won: bool, seconds: float) -> void:
	_ensure()
	if node(id).is_empty():
		return
	var p: Dictionary = (_progress.get(id, {}) as Dictionary).duplicate()
	p["plays"] = int(p.get("plays", 0)) + 1
	if won:
		p["completed"] = true
		p["wins"] = int(p.get("wins", 0)) + 1
		var best := float(p.get("best_time", -1.0))
		p["best_time"] = seconds if best < 0.0 else minf(best, seconds)
	_progress[id] = p
	save()


## Test hook: replace progress in memory (not saved) with these completed nodes.
static func set_test_progress(completed: Array[String]) -> void:
	_ensure()
	read_only = true
	_progress = {}
	for id in completed:
		_progress[id] = {"completed": true, "best_time": 300.0 + 97.0 * _progress.size(), "wins": 1, "plays": 2}


## Test hook: results are not written back.
static func disable_saving() -> void:
	read_only = true


## Test hook: read and write progress in another file (no profile).
static func use_progress_path(path: String) -> void:
	_resolved = true
	slot = 0
	progress_path = path
	reload()


static func reload() -> void:
	_loaded = false
	_ensure()


static func save() -> void:
	if read_only:
		return
	var cfg := ConfigFile.new()
	cfg.load(progress_path) # keep other sections (and the legacy [campaign] keys)
	if slot > 0:
		cfg.set_value("profile", "last_played", int(Time.get_unix_time_from_system()))
	if cfg.has_section("nodes"):
		cfg.erase_section("nodes")
	for id: String in _progress:
		cfg.set_value("nodes", id, _progress[id])
	# Legacy "completed" map list stays in sync ("unlocked" is left alone: in a branching
	# campaign it would wrongly imply that every earlier map was won).
	var completed_maps: Array[String] = []
	for v in cfg.get_value("campaign", "completed", []):
		completed_maps.append(str(v))
	for id: String in _progress:
		var m := str(node(id).get("map", ""))
		if m != "" and bool((_progress[id] as Dictionary).get("completed", false)) and not completed_maps.has(m):
			completed_maps.append(m)
	cfg.set_value("campaign", "completed", completed_maps)
	cfg.save(progress_path)


# --- Profiles --------------------------------------------------------------------------------

static func profile_path(s: int) -> String:
	return _dir.path_join(PROFILE_FILE % s)


static func _index_path() -> String:
	return _dir.path_join(PROFILES_INDEX_FILE)


## Test hook: keep profiles (and the legacy progress.cfg to migrate) in another folder.
static func use_profile_dir(dir: String) -> void:
	_dir = dir
	_legacy_path = dir.path_join("progress.cfg")
	_resolved = false
	_loaded = false


static func profile_exists(s: int) -> bool:
	return FileAccess.file_exists(profile_path(s))


## All slots: {slot, exists, name, done, total, last_played (unix, 0 = never)}.
static func list_profiles() -> Array[Dictionary]:
	_ensure()
	var out: Array[Dictionary] = []
	var total := playable_count()
	for s in range(1, MAX_PROFILES + 1):
		var info := {"slot": s, "exists": false, "name": "", "done": 0, "total": total, "last_played": 0}
		var cfg := ConfigFile.new()
		if cfg.load(profile_path(s)) == OK:
			info["exists"] = true
			info["name"] = str(cfg.get_value("profile", "name", "Profile %d" % s))
			info["last_played"] = int(cfg.get_value("profile", "last_played", 0))
			var prog := _read_progress(cfg)
			var done := 0
			for id: String in prog:
				var n := node(id)
				if not n.is_empty() and is_realm(n) and bool((prog[id] as Dictionary).get("completed", false)):
					done += 1
			info["done"] = done
		out.append(info)
	return out


## The most recently used existing profile slot, 0 = none.
static func last_slot() -> int:
	_resolve()
	var cfg := ConfigFile.new()
	cfg.load(_index_path())
	var s := int(cfg.get_value("profiles", "last", 0))
	if s > 0 and profile_exists(s):
		return s
	var best := 0
	var best_t := -1
	for i in range(1, MAX_PROFILES + 1):
		var c := ConfigFile.new()
		if c.load(profile_path(i)) == OK and int(c.get_value("profile", "last_played", 0)) > best_t:
			best_t = int(c.get_value("profile", "last_played", 0))
			best = i
	return best


## First empty slot, 0 = all full.
static func free_slot() -> int:
	for i in range(1, MAX_PROFILES + 1):
		if not profile_exists(i):
			return i
	return 0


static func select_profile(s: int) -> void:
	_resolved = true
	slot = s
	progress_path = profile_path(s)
	read_only = false
	var cfg := ConfigFile.new()
	cfg.load(_index_path())
	cfg.set_value("profiles", "last", s)
	cfg.save(_index_path())
	reload()


## Erases the profile in slot `s` (the campaign menu's Delete). If it was the active one, the
## next access picks the most recent remaining profile.
static func delete_profile(s: int) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path(s)))
	if s == slot:
		slot = 0
		_resolved = false
		_loaded = false


## A new, empty campaign in slot `s` (replaces whatever was there) and makes it active.
static func create_profile(s: int, profile_name: String) -> void:
	var cfg := ConfigFile.new()
	var now := int(Time.get_unix_time_from_system())
	cfg.set_value("profile", "name", profile_name)
	cfg.set_value("profile", "created", now)
	cfg.set_value("profile", "last_played", now)
	cfg.save(profile_path(s))
	select_profile(s)


static func active_profile_name() -> String:
	_ensure()
	if slot <= 0:
		return ""
	var cfg := ConfigFile.new()
	cfg.load(progress_path)
	return str(cfg.get_value("profile", "name", "Profile %d" % slot))


## Marks the active profile as just played.
static func touch() -> void:
	_ensure()
	if slot <= 0 or read_only:
		return
	var cfg := ConfigFile.new()
	cfg.load(progress_path)
	cfg.set_value("profile", "last_played", int(Time.get_unix_time_from_system()))
	cfg.save(progress_path)


## "Nov 29, 2026  14:05" in local time (0 -> "never").
static func format_time(unix: int) -> String:
	if unix <= 0:
		return "never"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	var months: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%s %d, %d  %02d:%02d" % [months[int(d["month"]) - 1], int(d["day"]), int(d["year"]), int(d["hour"]), int(d["minute"])]


## Picks the progress file once: the last used profile (after the one-time migration of
## progress.cfg into profile 1), else progress.cfg.
static func _resolve() -> void:
	if _resolved:
		return
	_resolved = true
	_migrate_legacy()
	var s := last_slot()
	if s > 0:
		slot = s
		progress_path = profile_path(s)
	else:
		slot = 0
		progress_path = _legacy_path


static func _migrate_legacy() -> void:
	var index := ConfigFile.new()
	index.load(_index_path())
	if bool(index.get_value("profiles", "migrated", false)):
		return
	index.set_value("profiles", "migrated", true)
	var legacy := ConfigFile.new()
	if free_slot() == 1 and legacy.load(_legacy_path) == OK:
		var now := int(Time.get_unix_time_from_system())
		legacy.set_value("profile", "name", "My Kingdom")
		legacy.set_value("profile", "created", now)
		legacy.set_value("profile", "last_played", now)
		legacy.save(profile_path(1))
		index.set_value("profiles", "last", 1)
	index.save(_index_path())


# --- Loading -------------------------------------------------------------------------------

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_resolve()
	_data = {}
	_nodes.clear()
	var text := FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_data = parsed
		for n: Variant in _data.get("nodes", []):
			if n is Dictionary:
				_nodes.append(n as Dictionary)
	else:
		push_error("Campaign: could not parse %s" % DATA_PATH)
	_load_progress()


static func _load_progress() -> void:
	_progress = {}
	var cfg := ConfigFile.new()
	if cfg.load(progress_path) != OK:
		return
	_progress = _read_progress(cfg)


## Node progress stored in `cfg`, with the old linear progress merged in: maps before the
## "unlocked" index were won, and so were the maps in "completed".
static func _read_progress(cfg: ConfigFile) -> Dictionary:
	var progress := {}
	if cfg.has_section("nodes"):
		for id in cfg.get_section_keys("nodes"):
			var v: Variant = cfg.get_value("nodes", id, {})
			if v is Dictionary:
				progress[id] = (v as Dictionary).duplicate()
	var won_maps: Array[String] = []
	for v in cfg.get_value("campaign", "completed", []):
		won_maps.append(str(v))
	var unlocked := clampi(int(cfg.get_value("campaign", "unlocked", 1)), 1, MapGen.CAMPAIGN.size())
	for i in unlocked - 1:
		if not won_maps.has(MapGen.CAMPAIGN[i]):
			won_maps.append(MapGen.CAMPAIGN[i])
	for m in won_maps:
		for n in _nodes:
			var id := str(n["id"])
			if str(n.get("map", "")) == m and not bool((progress.get(id, {}) as Dictionary).get("completed", false)):
				var p: Dictionary = (progress.get(id, {}) as Dictionary).duplicate()
				p["completed"] = true
				p["wins"] = maxi(1, int(p.get("wins", 0)))
				if not p.has("best_time"):
					p["best_time"] = -1.0
				progress[id] = p
				break
	return progress


## Chronicle of the fallen (all maps): [{name, class, level, kills, map, time}], newest last.
static func fallen() -> Array:
	_ensure()
	var cfg := ConfigFile.new()
	if cfg.load(progress_path) != OK:
		return []
	return cfg.get_value("chronicle", "fallen", [])


## The fallen sorted for display: highest level first, then most kills (one rule for every list
## that shows fallen heroes: the world map chronicle and the result card).
static func sort_fallen(list: Array) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("level", 1)) != int(b.get("level", 1)):
			return int(a.get("level", 1)) > int(b.get("level", 1))
		return int(a.get("kills", 0)) > int(b.get("kills", 0)))
	return out


static func add_fallen(entry: Dictionary) -> void:
	_ensure()
	if read_only:
		return
	var cfg := ConfigFile.new()
	cfg.load(progress_path)
	var list: Array = cfg.get_value("chronicle", "fallen", [])
	list.append(entry)
	# Bounded: keep the newest CHRONICLE_KEEP (the list shows them sorted by level). Keeping the
	# "most notable" instead silently dropped every new low-level hero once the list was full.
	if list.size() > Config.CHRONICLE_KEEP:
		list = list.slice(list.size() - Config.CHRONICLE_KEEP)
	cfg.set_value("chronicle", "fallen", list)
	cfg.save(progress_path)
