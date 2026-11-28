class_name Campaign
extends RefCounted
## The campaign graph (data/campaign.json) and the player's progress on it.
##
## Rules: the "start" nodes are unlocked from the beginning; winning a node unlocks its "next"
## nodes; every unlocked or completed node can be played again. Nodes without a map are shown
## as "Coming soon".
##
## Progress lives in user://progress.cfg, section [nodes]: node id -> {"completed": bool,
## "best_time": seconds of the fastest win (-1 = unknown), "wins": int, "plays": int}.
## Older saves only had [campaign] unlocked (index into MapGen.CAMPAIGN) and completed (map
## ids); those are merged in on every load (a node counts as completed when its map was), so no
## progress is lost and the old keys keep working for direct command-line starts.

const DATA_PATH := "res://data/campaign.json"
const DEFAULT_PROGRESS_PATH := "user://progress.cfg"

static var progress_path: String = DEFAULT_PROGRESS_PATH
## Test mode: progress is not written back (screenshots with fake progress).
static var read_only: bool = false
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


static func world_map_texture_path() -> String:
	return str(data().get("world_map", "res://assets/ui/menu/world_map.png"))


## Node position as a fraction of the world map image.
static func node_pos(n: Dictionary) -> Vector2:
	var p: Array = n.get("pos", [0.5, 0.5])
	return Vector2(float(p[0]), float(p[1]))


static func is_playable(n: Dictionary) -> bool:
	return str(n.get("map", "")) != ""


static func is_completed(id: String) -> bool:
	_ensure()
	return bool((_progress.get(id, {}) as Dictionary).get("completed", false))


static func is_unlocked(id: String) -> bool:
	_ensure()
	if (_data.get("start", []) as Array).has(id) or is_completed(id):
		return true
	for p in parents(id):
		if is_completed(str(p["id"])):
			return true
	return false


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


## What the node introduces: its own "new" list, else the map's info "new" texts.
static func new_items(n: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for s in n.get("new", []):
		out.append(str(s))
	if out.is_empty() and is_playable(n):
		for item: Dictionary in MapGen.map_info(str(n["map"])).get("new", []):
			out.append("%s: %s" % [str(item.get("caption", "New")).capitalize(), str(item.get("text", ""))])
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


## Test hook: read and write progress in another file.
static func use_progress_path(path: String) -> void:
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


# --- Loading -------------------------------------------------------------------------------

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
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
	if cfg.has_section("nodes"):
		for id in cfg.get_section_keys("nodes"):
			var v: Variant = cfg.get_value("nodes", id, {})
			if v is Dictionary:
				_progress[id] = (v as Dictionary).duplicate()
	# Migration / merge of the old linear progress: maps before the "unlocked" index were won,
	# and so were the maps in "completed".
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
			if str(n.get("map", "")) == m and not is_completed_raw(id):
				var p: Dictionary = (_progress.get(id, {}) as Dictionary).duplicate()
				p["completed"] = true
				p["wins"] = maxi(1, int(p.get("wins", 0)))
				if not p.has("best_time"):
					p["best_time"] = -1.0
				_progress[id] = p
				break


## Chronicle of the fallen (all maps): [{name, class, level, kills, map, time}], newest last.
static func fallen() -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(progress_path) != OK:
		return []
	return cfg.get_value("chronicle", "fallen", [])


static func add_fallen(entry: Dictionary) -> void:
	if read_only:
		return
	var cfg := ConfigFile.new()
	cfg.load(progress_path)
	var list: Array = cfg.get_value("chronicle", "fallen", [])
	list.append(entry)
	cfg.set_value("chronicle", "fallen", list)
	cfg.save(progress_path)


static func is_completed_raw(id: String) -> bool:
	return bool((_progress.get(id, {}) as Dictionary).get("completed", false))
