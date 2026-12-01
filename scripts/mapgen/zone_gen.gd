class_name ZoneGen
extends RefCounted
## Zone-based map generator (Phase 3, docs/MAPGEN-PLAN.md). A template (ZoneTemplate) is a
## graph of zones joined by gates; the generator lays the zones out on the map, shapes them,
## walls them off from each other (forest belts, open only at the gates), puts the castle in the
## start zone, fills every zone with lairs by its biome and tier, routes the paths and roads
## through the gates and dresses each zone by its biome. The result is a plain MapLayout (plus
## `zones`, `links`, `sites` and `data.zone_grid`), so the terrain and the game read it as any
## other map.
##
## Pipeline (each step has its own derived seed, so a retry of one step leaves the rest alone):
##   expand -> place zones (anchors + forces) -> shapes (power Voronoi on a CELL grid, warped)
##   -> distance field -> gates -> walls -> castle -> lairs (must first) -> routes -> decor
##   -> validate (ZoneCheck); a failed attempt starts over with the next attempt number.
##
##   var layout := ZoneGen.generate(ZoneTemplate.load_template("m_crossroads"), seed, size)

const VERSION := 1
## Grid cell (world px) for zone shapes, the distance field and routing.
const CELL := 64.0
## Placement attempts (positions + shapes) inside one generation attempt, and whole attempts.
const PLACE_TRIES := 6
const ATTEMPTS := 6
## Zone centers keep at least this far from the playable edge (links between edge zones need
## room for their gate).
const EDGE_KEEP := 450.0
## Forest ring along the map edge (terrain BORDER_DEPTH) kept out of zone interiors.
const EDGE_MARGIN := 150.0
## Wall blobs (forest ellipses on zone borders): radius range; spacing comes from the grid.
const WALL_R := [100.0, 125.0]
## Default gate widths (world px).
const GATE_WIDTH := {"open": 250.0, "guard": 190.0, "bridge": 170.0, "ford": 260.0, "sealed": 170.0, "toll": 190.0}
## Free space around the castle (obstacles) and the least distance of a lair from it.
const TOWN_CLEAR := 560.0
const DEN_FROM_TOWN := 1000.0
const DEN_FROM_DEN := 480.0
const DEN_FROM_GATE := 360.0
## A lair sits at least this far inside its zone (distance field, px).
const DEN_DEPTH := [300.0, 240.0, 180.0, 140.0]
## Hidden lairs (zone "hidden", or a must item's "hidden"; campaign lairs that start dormant or
## sealed get it from the map's "lair_states"): a pocket off the beaten track. Its gates are at
## most HIDDEN_GATE wide and carry no road, its border belts are HIDDEN_WALL x thicker, the lair
## sits at the far end of the zone, and ZoneCheck makes sure it is about as far from the castle as
## the farthest other lair (HIDDEN_FAR) and at least HIDDEN_OFF_PATH px from every route to them.
const HIDDEN_GATE := 150.0
const HIDDEN_WALL := 1.35
const HIDDEN_OFF_PATH := 480.0
## A hidden lair is at least this share of the farthest other (non-boss) lair's distance.
const HIDDEN_FAR := 0.95
## A short belt (a screen) this far inside a hidden zone's gate, across the way in: the path
## bends round it, so the lair is not in sight straight through the gap.
const HIDDEN_SCREEN := 400.0
## Per tier (Normal): final monster levels, lair art level range, max alive, den HP.
## T1-T5 follow docs/MAPGEN-PLAN.md 4.1 (T1 kept low: random maps start fresh).
const TIERS: Array[Dictionary] = [
	{"levels": [1, 1], "lair_level": [1, 1], "max_alive": 1, "den_hp": 300.0},
	{"levels": [1, 2], "lair_level": [1, 1], "max_alive": 1, "den_hp": 400.0},
	{"levels": [3, 5], "lair_level": [1, 2], "max_alive": 2, "den_hp": 550.0},
	{"levels": [7, 10], "lair_level": [2, 2], "max_alive": 2, "den_hp": 800.0},
	{"levels": [12, 16], "lair_level": [2, 3], "max_alive": 3, "den_hp": 1100.0},
	{"levels": [18, 23], "lair_level": [3, 3], "max_alive": 3, "den_hp": 1500.0},
]
## Lair families: the den entry they make (Building.setup fields). "min_tier": not shallower.
const FAMILIES := {
	"lair": {"lair": "lair", "kind": "wolf", "spawn_interval": 24.0},
	"dire_den": {"lair": "lair", "kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"],
		"spawn_interval": 30.0, "min_tier": 1},
	"sacred_grove": {"lair": "sacred_grove", "kind": "wolf", "spawn_interval": 40.0, "min_tier": 2},
	"cave": {"lair": "cave", "kind": "bandit", "name": "Bandit Cave", "enemies": ["bandit", "bandit_archer", "bandit"],
		"spawn_interval": 28.0},
	"troll_cave": {"lair": "cave", "kind": "troll", "name": "Troll Cave", "enemies": ["cave_troll", "bandit", "bandit"],
		"spawn_interval": 32.0, "hp_mult": 1.25, "min_tier": 2},
	"graveyard": {"lair": "graveyard", "kind": "graveyard", "enemies": ["skeleton", "ghoul", "wraith"], "spawn_interval": 40.0},
	"swamp_lair": {"lair": "swamp_lair", "kind": "swamp", "spawn_interval": 40.0},
	"wyvern_roost": {"lair": "wyvern_roost", "kind": "wyvern", "spawn_interval": 70.0, "min_tier": 3, "max_alive": 1},
}
## Biome -> lair family weights.
const BIOME_FAMILIES := {
	"meadow": {"lair": 3.0, "dire_den": 1.0, "sacred_grove": 1.0},
	"forest": {"sacred_grove": 3.0, "lair": 2.0, "dire_den": 1.0},
	"mountain": {"cave": 3.0, "troll_cave": 2.0, "wyvern_roost": 1.0},
	"graveyard": {"graveyard": 1.0},
	"swamp": {"swamp_lair": 1.0},
}
## Terrain biome (Terrain.BIOME_NAMES) of a zone biome; meadow and forest have none.
const TERRAIN_BIOME := {"mountain": "mountain", "graveyard": "graveyard", "swamp": "swamp"}
## Lairs per zone area (px^2) for wild zones, and the cap.
const LAIR_AREA := 1100000.0
const LAIR_CAP := 3

var tpl: Dictionary = {}
var seed_value: int = 0
var attempt: int = 0
var size := Vector2.ZERO
var rect := Rect2()
var gw: int = 0
var gh: int = 0
var kit: MapGen
var layout: MapLayout
var difficulty: int = Difficulty.NORMAL
## Expanded zones: {id, group, type, tier, biome, size, anchor, pos, r, depth, parent, area,
##  dens: [den indices], gates: [link indices], ...template fields}
var zones: Array[Dictionary] = []
## Zone-to-zone links: {a, b, gate, width, road, pos, dir (a -> b), rally}
var links: Array[Dictionary] = []
## Zone index per grid cell; distance (px) to the nearest zone border / map edge per cell.
var cell_zone := PackedInt32Array()
## Cells of every zone (after shaping).
var zone_cells: Array[PackedInt32Array] = []
var edge_d := PackedFloat32Array()
var start: int = 0
var astar := AStarGrid2D.new()
## Wall blobs {center, radius} (layout.data.walls).
var walls: Array[Dictionary] = []
## Why this attempt failed (validation), empty when fine.
var errors: Array[String] = []
## Timing per step (ms) and counters, for the batch tool.
var stats: Dictionary = {}
## The authored wave table this generator writes for the map (layout.data.info.waves; _wave_table).
var wave_table: Dictionary = {}


## Builds a layout from a template; retries whole attempts (next attempt number) until the
## validators pass. Never returns null: after ATTEMPTS the last layout is returned with its
## errors in data.gen.errors.
static func generate(template: Dictionary, seed_in: int, map_size: Vector2, opts: Dictionary = {}) -> MapLayout:
	var last: ZoneGen = null
	# Curated seeds: a hand-picked list replaces the random seed (template "seeds").
	var curated: Array = template.get("seeds", [])
	if not curated.is_empty():
		seed_in = int(curated[absi(seed_in) % curated.size()])
	for a in ATTEMPTS:
		var g := ZoneGen.new()
		g.build(template, seed_in, map_size, opts, a)
		last = g
		if g.errors.is_empty():
			break
		print("[ZoneGen] %s seed %d attempt %d failed: %s" % [template.get("id", "?"), seed_in, a, "; ".join(g.errors)])
	return last.layout


## Map sizes: THE one table of size names, world px and labels (user decision 2026-12-01: a
## ladder where every size has twice the area of the one before). Everything else (menus,
## Session, saves, MapFacts, Config boss tables, tools) reads these.
## Tiles (one tile = one zone cell, 64 px): XS 53 x 30, S 75 x 42, M 106 x 60, L 150 x 85, XL 212 x 120.
const SIZE_ORDER: Array[String] = ["XS", "S", "M", "L", "XL"]
const SIZES := {"XS": Vector2(3392, 1920), "S": Vector2(4800, 2688), "M": Vector2(6784, 3840), "L": Vector2(9600, 5440), "XL": Vector2(13568, 7680)}
const SIZE_LABELS := {"XS": "Tiny", "S": "Small", "M": "Medium", "L": "Large", "XL": "Huge"}
## The random map menu's default size.
const DEFAULT_SIZE := "S"
## Saves keep a map's world size in px. Sizes of the ladder before 2026-12-01 that are not on this
## one still resolve to the name they had (same templates, same per-size tables), so a suspended
## game regenerates the same layout. (The old S and M are today's XS and S: the same px.)
const LEGACY_SIZES := {"L": Vector2(9600, 5376), "XL": Vector2(14400, 8096)}
## Per-size tables (here and in Config) keep their values on the sizes whose px did not change
## (XS = old S, S = old M, L, XL); the new M takes the midpoint of S and L, rounded half up.


## Map sizes are told to the player in tiles: one tile = one zone cell (64 world px).
static func tiles_text(size: Vector2) -> String:
	return "%d × %d tiles" % [int(size.x / CELL), int(size.y / CELL)]


## Place of a size name on the ladder (XS 0 .. XL 4; -1 for none). Each step doubles the area.
static func size_step(name: String) -> int:
	return SIZE_ORDER.find(name)


## "Small" for "S" (the name itself if it is not a size).
static func size_label(name: String) -> String:
	return str(SIZE_LABELS.get(name, name))


## The world size of a campaign map built by this generator (its template's size), else ZERO.
static func campaign_size(map_id: String) -> Vector2:
	var path := CAMPAIGN_DIR + map_id + ".gd"
	if not ResourceLoader.exists(path):
		return Vector2.ZERO
	return default_size((load(path) as GDScript).call("template"))


static func default_size(template: Dictionary) -> Vector2:
	var names: Array = template.get("sizes", [DEFAULT_SIZE])
	return SIZES.get(str(names[0]) if not names.is_empty() else DEFAULT_SIZE, SIZES[DEFAULT_SIZE])


## Size name of a world size: one of SIZES, or of LEGACY_SIZES (old saves); "" if neither.
static func size_name(size: Vector2) -> String:
	for table: Dictionary in [SIZES, LEGACY_SIZES]:
		for k: String in table:
			if table[k] == size:
				return k
	return ""


## Campaign layouts made by this generator: scripts/mapgen/campaign/<map id>.gd with
## `static func template() -> Dictionary` (its "sizes"[0] is the map size) and optionally
## `static func touch(layout: MapLayout) -> void` (hand touches after generation). Null when the
## map has no such script (the map script's own generate() is used).
const CAMPAIGN_DIR := "res://scripts/mapgen/campaign/"


static func campaign_layout(map_id: String, seed_in: int, size_override: Vector2 = Vector2.ZERO) -> MapLayout:
	var path := CAMPAIGN_DIR + map_id + ".gd"
	if not ResourceLoader.exists(path):
		return null
	var script := load(path) as GDScript
	var tpl: Dictionary = (script.call("template") as Dictionary).duplicate(true)
	tpl["id"] = map_id
	var info: Dictionary = MapGen.map_info(map_id)
	# Lairs that start dormant or sealed are hidden (far, off the roads, behind cover).
	var states: Dictionary = info.get("lair_states", {})
	for m: Dictionary in tpl.get("must", []):
		for key: String in [str(m.get("tag", "")), str(m.get("id", ""))]:
			if key != "" and str(states.get(key, "")) in ["dormant", "sealed"]:
				m["hidden"] = true
	var size := size_override if size_override != Vector2.ZERO else default_size(tpl)
	var layout := generate(tpl, seed_in, size, {"map_id": map_id})
	layout.map_id = map_id
	if not info.get("themes", []).is_empty() and not (info["themes"] as Array).has(layout.theme):
		layout.theme = str((info["themes"] as Array)[absi(seed_in) % (info["themes"] as Array).size()])
	for m in script.get_script_method_list():
		if m["name"] == "touch":
			script.call("touch", layout)
	return layout


## A template for a random map of this size (by seed), or "" if none fits.
static func pick_template(size: Vector2, seed_in: int) -> String:
	var ids := ZoneTemplate.for_size(size_name(size))
	if ids.is_empty():
		return ""
	return ids[seed_in % ids.size()]


## Map info (Game.map_info) for a random zone map: the template's "info" over these defaults.
## Raids and unlocks are set by main.gd for random maps; the raid pack comes from the layout
## (layout.data.info, raids of the monsters that live near the castle).
static func random_info(template: Dictionary) -> Dictionary:
	var info := {
		"name": str(template.get("name", "Random Map")),
		"description": str(template.get("description", "")),
		"victory_text": "The land is safe again.",
		"starting_gold": Config.STARTING_GOLD,
		"max_castle_level": 3,
		"grace_period": 60.0,  # never past the first wave (Game.grace_remaining)
		"buildings": Config.BUILD_ORDER.duplicate(),
		"new": [],
	}
	info.merge(template.get("info", {}), true)
	return info


## Derived seed for a step (and an optional index), stable across retries of other steps.
func sub(step: String, extra: int = 0) -> int:
	return hash([seed_value, step, attempt, extra, VERSION]) & 0x7fffffff


func _rng(step: String, extra: int = 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = sub(step, extra)
	return r


func build(template: Dictionary, seed_in: int, map_size: Vector2, opts: Dictionary, attempt_no: int) -> void:
	var t0 := Time.get_ticks_msec()
	tpl = template
	seed_value = seed_in
	attempt = attempt_no
	size = map_size
	rect = Rect2(-size / 2.0, size)
	difficulty = int(opts.get("difficulty", Difficulty.NORMAL))
	gw = int(ceilf(size.x / CELL))
	gh = int(ceilf(size.y / CELL))
	kit = MapGen.new(sub("kit"), size, tpl.get("info", {}).get("themes", []))
	layout = kit.layout
	layout.seed = seed_in
	layout.map_id = str(opts.get("map_id", tpl.get("id", "")))
	for e in ZoneTemplate.check(tpl):
		errors.append("template: " + e)
	if not errors.is_empty():
		_finish(t0)
		return
	var ex := ZoneTemplate.expand(tpl, _rng("expand"))
	zones.assign(ex["zones"])
	links.assign(ex["links"])
	for i in zones.size():
		zones[i]["dens"] = []
		zones[i]["gates"] = []
		if zones[i]["type"] == "start":
			start = i
	# A hidden must item hides its whole zone (the zone is the pocket).
	for m: Dictionary in tpl.get("must", []):
		if bool(m.get("hidden", false)) and m.get("zone") is String:
			for z in zones:
				if str(z["id"]) == str(m["zone"]):
					z["hidden"] = true
	for li in links.size():
		(zones[links[li]["a"]]["gates"] as Array).append(li)
		(zones[links[li]["b"]]["gates"] as Array).append(li)
	_depths()
	if bool(tpl.get("mirror", false)):
		var fr := _rng("mirror")
		_flip = Vector2(-1.0 if fr.randf() < 0.5 else 1.0, -1.0 if fr.randf() < 0.5 else 1.0)
	var ok := false
	var t := Time.get_ticks_msec()
	for p in PLACE_TRIES:
		_place_zones(_rng("place", p))
		_shape(_rng("shape", p))
		var bad := _missing_adjacency()
		if bad.is_empty():
			ok = true
			stats["place_tries"] = p + 1
			break
		stats["place_tries"] = p + 1
		if p == PLACE_TRIES - 1:
			errors.append("zones not adjacent: " + ", ".join(bad))
	stats["ms_layout"] = Time.get_ticks_msec() - t
	if not ok:
		_finish(t0)
		return
	t = Time.get_ticks_msec()
	_distance_field()
	_gates()
	_walls(_rng("walls"))
	_router()
	_screens()
	stats["ms_borders"] = Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	_castle()
	_lairs(_rng("lairs"))
	_budget(_rng("budget"))
	_camps(_rng("camps"))
	_sites(_rng("sites"))
	_markers(_rng("markers"))
	_names(_rng("names"))
	_wave_table()
	stats["ms_lairs"] = Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	_routes()
	stats["ms_routes"] = Time.get_ticks_msec() - t
	t = Time.get_ticks_msec()
	kit.rng.seed = sub("decor")
	_decor()
	stats["ms_decor"] = Time.get_ticks_msec() - t
	errors.append_array(ZoneCheck.validate(self))
	_finish(t0)


func _finish(t0: int) -> void:
	layout = kit.finish()
	var out_zones: Array[Dictionary] = []
	for z in zones:
		var e := {}
		for k: String in ["id", "group", "type", "tier", "biome", "depth", "area", "dens", "gates", "name", "region", "wake_after", "wake", "threat"]:
			if z.has(k):
				e[k] = z[k]
		e["center"] = z.get("core", z.get("pos", Vector2.ZERO))
		e["level"] = _level_range(int(z.get("tier", 1)))
		out_zones.append(e)
	layout.zones = out_zones
	var out_links: Array[Dictionary] = []
	for l in links:
		var e := {}
		for k: String in ["a", "b", "gate", "width", "road", "pos", "dir", "rally", "camp"]:
			if l.has(k):
				e[k] = l[k]
		out_links.append(e)
	layout.links = out_links
	layout.data["walls"] = walls
	# Zone dormancy (ZoneState): templates may turn it off (campaign maps: only "wake": "event"
	# zones sleep, the map's events wake them).
	layout.data["dormancy"] = bool(tpl.get("dormancy", true))
	layout.data["zone_grid"] = {"cell": CELL, "w": gw, "h": gh, "zone": cell_zone, "depth": edge_d}
	stats["ms_total"] = Time.get_ticks_msec() - t0
	layout.data["gen"] = {"generator": "zones", "template": str(tpl.get("id", "")), "version": VERSION,
		"attempt": attempt, "errors": errors.duplicate(), "stats": stats.duplicate()}
	# Terrain biome regions come from the zones (terrain.gd); the map's dominant biome is the
	# biome covering most of the land, if any covers a third.
	var cover := {}
	var total := 0.0
	for z in zones:
		total += float(z.get("area", 0.0))
		var b: String = TERRAIN_BIOME.get(str(z.get("biome", "")), "")
		if b != "":
			cover[b] = float(cover.get(b, 0.0)) + float(z.get("area", 0.0))
	var zinfo := {}
	if not wave_table.is_empty():
		zinfo["waves"] = wave_table
	if not zinfo.is_empty():
		layout.data["info"] = zinfo
	layout.data["biome"] = "none"
	for b: String in cover:
		if float(cover[b]) > total / 3.0:
			layout.data["biome"] = b


# --- Grid helpers ---------------------------------------------------------------------------

## Least distance of a lair from the castle (smaller on small maps, like the campaign's S maps).
func den_from_town() -> float:
	return minf(DEN_FROM_TOWN, size.x * 0.3)


func cell_center(i: int) -> Vector2:
	return rect.position + Vector2(i % gw + 0.5, i / gw + 0.5) * CELL


func cell_of(p: Vector2) -> int:
	var c := Vector2i(((p - rect.position) / CELL).floor())
	c = c.clamp(Vector2i.ZERO, Vector2i(gw - 1, gh - 1))
	return c.y * gw + c.x


func zone_at(p: Vector2) -> int:
	return cell_zone[cell_of(p)]


func depth_at(p: Vector2) -> float:
	return edge_d[cell_of(p)]


## Monster levels (Normal) of a tier on this map size: shorter games (XS, S, M) climb less, the
## TIERS table (docs/MAPGEN-PLAN.md 4.1) is the L/XL curve (M: the midpoint of S and TIERS).
## Difficulty adds its levels later (Difficulty.apply on the dens).
const SHORT_LEVELS := {
	"XS": [[1, 1], [1, 2], [2, 3], [3, 5], [5, 7], [7, 9]],
	"S": [[1, 1], [1, 2], [2, 4], [4, 7], [7, 10], [10, 13]],
	"M": [[1, 1], [1, 2], [3, 5], [6, 9], [10, 13], [14, 18]],
}


func _level_range(tier: int) -> Array:
	tier = clampi(tier, 0, TIERS.size() - 1)
	var sn := size_name(size)
	if SHORT_LEVELS.has(sn):
		return (SHORT_LEVELS[sn] as Array)[tier]
	return TIERS[tier]["levels"]


# --- Zone graph ----------------------------------------------------------------------------

## BFS depth from the start zone and the parent on the shortest path.
func _depths() -> void:
	for z in zones:
		z["depth"] = -1
		z["parent"] = -1
	zones[start]["depth"] = 0
	var queue: Array[int] = [start]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for n in _neighbors(i):
			if int(zones[n]["depth"]) < 0:
				zones[n]["depth"] = int(zones[i]["depth"]) + 1
				zones[n]["parent"] = i
				queue.append(n)
	for z in zones:
		if int(z["depth"]) < 0:
			errors.append("zone %s is not linked to the start" % z["id"])
			z["depth"] = 1


func _neighbors(i: int) -> Array[int]:
	var out: Array[int] = []
	for l in links:
		if int(l["a"]) == i:
			out.append(int(l["b"]))
		elif int(l["b"]) == i:
			out.append(int(l["a"]))
	return out


# --- Placement: anchors, radial tree layout, forces ----------------------------------------

func _usable() -> Rect2:
	return rect.grow(-EDGE_MARGIN)


## Lays the zones out a few times (different arcs and orders) and keeps the untangled one with
## the shortest links.
const PLACE_VARIANTS := 6


func _place_zones(r: RandomNumberGenerator) -> void:
	var best := INF
	var keep: Array[Vector2] = []
	var keep_targets: Array = []
	for v in (PLACE_VARIANTS if zones.size() > 6 else 1):
		_place_once(r)
		var e := _layout_energy()
		if _crossings() == 0 and e < best:
			best = e
			keep.clear()
			keep_targets.clear()
			for z in zones:
				keep.append(z["pos"])
				keep_targets.append(z.get("target"))
			break
		if e < best:
			best = e
			keep.clear()
			keep_targets.clear()
			for z in zones:
				keep.append(z["pos"])
				keep_targets.append(z.get("target"))
	for i in zones.size():
		zones[i]["pos"] = keep[i]
		zones[i]["target"] = keep_targets[i]
	stats["crossings"] = _crossings()


func _place_once(r: RandomNumberGenerator) -> void:
	var u := _usable()
	var total := 0.0
	for z in zones:
		total += float(z["size"])
	for z in zones:
		z["area_goal"] = u.get_area() * float(z["size"]) / total
		z["r"] = sqrt(float(z["area_goal"]) / PI)
	# The start zone at its anchor.
	var sa := str((tpl.get("start", {}) as Dictionary).get("anchor", zones[start].get("anchor", "center")))
	var rs: float = zones[start]["r"]
	var sp := Vector2.ZERO
	var arc_mid := r.randf_range(0.0, TAU)
	var arc := TAU
	match sa:
		"edge":
			# Long sides first on a wide map: left or right.
			var side := r.randi_range(0, 3) if r.randf() < 0.3 else (0 if r.randf() < 0.5 else 1)
			var nrm: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][side]
			var inset := minf(rs * 0.8, (u.size.x if side < 2 else u.size.y) * 0.25)
			sp = -nrm * ((u.size.x if side < 2 else u.size.y) / 2.0 - inset)
			if side < 2:
				sp.y = r.randf_range(-0.25, 0.25) * u.size.y
			else:
				sp.x = r.randf_range(-0.3, 0.3) * u.size.x
			arc_mid = nrm.angle()
			arc = PI * 1.1
		"corner":
			var c := Vector2(1.0 if r.randf() < 0.5 else -1.0, 1.0 if r.randf() < 0.5 else -1.0)
			sp = Vector2(c.x * (u.size.x / 2.0 - minf(rs * 0.75, u.size.x * 0.2)), c.y * (u.size.y / 2.0 - minf(rs * 0.75, u.size.y * 0.25)))
			arc_mid = (-c).angle()
			arc = PI * 0.6
		_:
			sp = Vector2(r.randf_range(-0.06, 0.06) * u.size.x, r.randf_range(-0.06, 0.06) * u.size.y)
	if zones[start].has("at"):
		sp = _frac_pos(zones[start]["at"], u)
	zones[start]["pos"] = sp
	# Radial tree layout from the start: every subtree gets an arc in proportion to its weight.
	var kids := {}
	for i in zones.size():
		kids[i] = []
	for i in zones.size():
		var p := int(zones[i]["parent"])
		if p >= 0:
			(kids[p] as Array).append(i)
	# Children keep the template order (group members side by side, so links between groups
	# pair neighbours), reversed at random for variety.
	for i in zones.size():
		if r.randf() < 0.5:
			(kids[i] as Array).reverse()
	var weight := {}
	_subtree_weight(start, kids, weight)
	_lay_arc(start, arc_mid - arc / 2.0, arc, 0.0, kids, weight, sp)
	# Zones reached from several shallower zones (cycles) sit between them, one step further out.
	var by_depth: Array[int] = []
	for i in zones.size():
		by_depth.append(i)
	by_depth.sort_custom(func(x: int, y: int) -> bool: return int(zones[x]["depth"]) < int(zones[y]["depth"]))
	for i in by_depth:
		var ups: Array[int] = []
		for n in _neighbors(i):
			if int(zones[n]["depth"]) < int(zones[i]["depth"]):
				ups.append(n)
		if ups.size() < 2:
			continue
		var avg := Vector2.ZERO
		var far := 0.0
		for n in ups:
			avg += zones[n]["pos"]
			far = maxf(far, (zones[n]["pos"] as Vector2).distance_to(sp) + float(zones[n]["r"]))
		avg /= ups.size()
		var dir := (avg - sp).normalized() if avg.distance_to(sp) > 1.0 else Vector2.from_angle(arc_mid)
		zones[i]["pos"] = sp + dir * (far + float(zones[i]["r"]) * 0.8)
	# Anchor targets.
	for i in zones.size():
		var z := zones[i]
		z["target"] = null
		var rz: float = z["r"]
		match str(z["anchor"]):
			"corner":
				var best := Vector2.ZERO
				var bd := -INF
				for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
					var cp := Vector2(c.x * (u.size.x / 2.0 - rz * 0.7), c.y * (u.size.y / 2.0 - rz * 0.7))
					var score := cp.distance_to(sp) - cp.distance_to(z["pos"]) * 0.8
					for o in zones:
						if o != z and o.get("target") != null and (o["target"] as Vector2).distance_to(cp) < 10.0:
							score -= 100000.0
					if score > bd:
						bd = score
						best = cp
				z["target"] = best
			"edge":
				var p: Vector2 = z["pos"]
				var dx := u.size.x / 2.0 - absf(p.x)
				var dy := u.size.y / 2.0 - absf(p.y)
				z["target"] = Vector2(signf(p.x) * (u.size.x / 2.0 - rz * 0.7), p.y) if dx < dy else Vector2(p.x, signf(p.y) * (u.size.y / 2.0 - rz * 0.7))
			"far":
				# Opposite the start through the middle of the map (toward its own side when the
				# start is central), as far as the map allows.
				var dir := -sp if sp.length() > u.size.y * 0.1 else (z["pos"] as Vector2)
				dir = dir.normalized() if dir.length() > 1.0 else Vector2.RIGHT
				var hx := u.size.x / 2.0 - rz * 0.8
				var hy := u.size.y / 2.0 - rz * 0.8
				var t := minf(hx / maxf(absf(dir.x), 0.001), hy / maxf(absf(dir.y), 0.001))
				z["target"] = dir * t
			"near_start":
				z["target"] = sp + (z["pos"] - sp).normalized() * (rs + rz) * 0.9
	# Pinned zones ("at": fractions of the playable area) stay where the template puts them;
	# hinted ones ("hint") start there and are pulled there, but may give way. Templates with
	# "mirror" flip all of these at random per seed (one design, four orientations).
	for z in zones:
		if z.has("at"):
			z["pos"] = _frac_pos(z["at"], u)
			z["fixed"] = true
		elif z.has("hint"):
			z["pos"] = _frac_pos(z["hint"], u) + Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * float(z["r"]) * 0.15
			z["target"] = _frac_pos(z["hint"], u)
	_swap_pass()
	_forces(240, u)
	_swap_pass()
	_forces(120, u)


## Template fractions of the playable area (-0.5..0.5) to world, mirrored per seed ("mirror").
var _flip := Vector2.ONE


func _frac_pos(at: Array, u: Rect2) -> Vector2:
	return Vector2(float(at[0]) * _flip.x * u.size.x, float(at[1]) * _flip.y * u.size.y) + u.get_center()


func _subtree_weight(i: int, kids: Dictionary, out: Dictionary) -> float:
	var w: float = zones[i]["r"]
	for k: int in kids[i]:
		w += _subtree_weight(k, kids, out)
	out[i] = w
	return w


func _lay_arc(i: int, a0: float, span: float, radial: float, kids: Dictionary, weight: Dictionary, sp: Vector2) -> void:
	var list: Array = kids[i]
	if list.is_empty():
		return
	var total := 0.0
	for k: int in list:
		total += float(weight[k])
	var a := a0
	for k: int in list:
		var s := span * float(weight[k]) / total
		var rad: float = radial + float(zones[i]["r"]) + float(zones[k]["r"])
		var mid := a + s / 2.0
		zones[k]["pos"] = sp + Vector2(cos(mid), sin(mid)) * rad
		_lay_arc(k, a, s, rad, kids, weight, sp)
		a += s


## Spring layout: links pull to touching distance, zones push apart, the map edge holds them,
## anchors pull to their target. The start zone stays where it is.
func _forces(iters: int, u: Rect2) -> void:
	var n := zones.size()
	var linked := {}
	for l in links:
		linked[Vector2i(mini(l["a"], l["b"]), maxi(l["a"], l["b"]))] = true
	for it in iters:
		var t := 1.0 - float(it) / iters
		var f: Array[Vector2] = []
		f.resize(n)
		f.fill(Vector2.ZERO)
		for l in links:
			var a: int = l["a"]
			var b: int = l["b"]
			var d: Vector2 = zones[b]["pos"] - zones[a]["pos"]
			var dist := maxf(d.length(), 1.0)
			var ideal: float = (float(zones[a]["r"]) + float(zones[b]["r"])) * 0.95
			if dist > ideal:
				var k := (dist - ideal) / dist * 0.35
				f[a] += d * k
				f[b] -= d * k
		for a in n:
			for b in range(a + 1, n):
				var d: Vector2 = zones[b]["pos"] - zones[a]["pos"]
				var dist := maxf(d.length(), 1.0)
				var min_d: float = (float(zones[a]["r"]) + float(zones[b]["r"])) * (0.92 if linked.has(Vector2i(a, b)) else 1.02)
				if dist < min_d:
					var k := (min_d - dist) / dist * 0.5
					f[a] -= d * k
					f[b] += d * k
		for i in n:
			if zones[i].get("target") != null:
				f[i] += ((zones[i]["target"] as Vector2) - (zones[i]["pos"] as Vector2)) * 0.12
		for i in n:
			if i == start or zones[i].get("fixed", false):
				continue
			var rz: float = zones[i]["r"]
			var step := f[i] * (0.2 + 0.8 * t)
			var cap := rz * 0.3
			if step.length() > cap:
				step = step.normalized() * cap
			var p: Vector2 = zones[i]["pos"] + step
			var hx := maxf(u.size.x / 2.0 - maxf(rz * 0.55, EDGE_KEEP), 0.0)
			var hy := maxf(u.size.y / 2.0 - maxf(rz * 0.55, EDGE_KEEP), 0.0)
			zones[i]["pos"] = Vector2(clampf(p.x, -hx, hx), clampf(p.y, -hy, hy))


## Swaps two zones' positions when that untangles the graph (fewer crossing links) or shortens
## the links (VCMI-style), a few passes. Crossing links can never both be borders.
func _swap_pass() -> void:
	for pass_no in 4:
		var improved := false
		for a in zones.size():
			for b in range(a + 1, zones.size()):
				if a == start or b == start or zones[a].get("fixed", false) or zones[b].get("fixed", false):
					continue
				if zones[a].get("target") != null or zones[b].get("target") != null:
					continue
				var before := _local_energy(a, b)
				var pa: Vector2 = zones[a]["pos"]
				zones[a]["pos"] = zones[b]["pos"]
				zones[b]["pos"] = pa
				if _local_energy(a, b) < before * 0.97:
					improved = true
				else:
					zones[b]["pos"] = zones[a]["pos"]
					zones[a]["pos"] = pa
		if not improved:
			break


## Energy of the links touching zone a or b: their length plus a heavy price per crossing.
func _local_energy(a: int, b: int) -> float:
	var e := 0.0
	var unit := size.length() * 0.25
	for l in links:
		var la: int = l["a"]
		var lb: int = l["b"]
		if la != a and lb != a and la != b and lb != b:
			continue
		var p1: Vector2 = zones[la]["pos"]
		var p2: Vector2 = zones[lb]["pos"]
		e += p1.distance_to(p2)
		for o in links:
			var oa: int = o["a"]
			var ob: int = o["b"]
			if oa == la or oa == lb or ob == la or ob == lb:
				continue
			if Geometry2D.segment_intersects_segment(p1, p2, zones[oa]["pos"], zones[ob]["pos"]) != null:
				e += unit
		# A zone sitting on a link it is not part of blocks it just like a crossing.
		for zi in zones.size():
			if zi != la and zi != lb and _on_link(zi, p1, p2):
				e += unit
	if a >= 0:
		for zi: int in [a, b]:
			for l in links:
				if int(l["a"]) != zi and int(l["b"]) != zi and _on_link(zi, zones[l["a"]]["pos"], zones[l["b"]]["pos"]):
					e += unit
	return e


func _on_link(zi: int, p1: Vector2, p2: Vector2) -> bool:
	var p: Vector2 = zones[zi]["pos"]
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, p1, p2)) < float(zones[zi]["r"]) * 0.6


## Link length plus a heavy price per pair of crossing links.
func _layout_energy() -> float:
	return _link_energy() + size.length() * 0.25 * _crossings()


func _crossings() -> int:
	var n := 0
	for i in links.size():
		for j in range(i + 1, links.size()):
			var li := links[i]
			var lj := links[j]
			if li["a"] == lj["a"] or li["a"] == lj["b"] or li["b"] == lj["a"] or li["b"] == lj["b"]:
				continue
			if Geometry2D.segment_intersects_segment(zones[li["a"]]["pos"], zones[li["b"]]["pos"], zones[lj["a"]]["pos"], zones[lj["b"]]["pos"]) != null:
				n += 1
	for l in links:
		for zi in zones.size():
			if zi != int(l["a"]) and zi != int(l["b"]) and _on_link(zi, zones[l["a"]]["pos"], zones[l["b"]]["pos"]):
				n += 1
	return n


func _link_energy() -> float:
	var e := 0.0
	for l in links:
		e += (zones[l["a"]]["pos"] as Vector2).distance_to(zones[l["b"]]["pos"])
	return e


# --- Shapes ---------------------------------------------------------------------------------

## Zone shapes: every cell goes to the zone whose skeleton is nearest (the skeleton of a zone is
## its center plus half of each of its links, so two linked zones always meet at the link's
## middle), measured on warped coordinates (organic borders) and scaled by a per-zone weight
## that a few rounds of area correction tune to the zone's size. Then every zone is made one
## connected piece.
func _shape(r: RandomNumberGenerator) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = r.randi()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.0016
	var amp := clampf(minf(size.x, size.y) * 0.07, 90.0, 260.0)
	# Big maps shape on a coarser grid (k x k cells), then every cell takes its block's zone.
	var k := 2 if size.x > SIZES["M"].x else 1  # L and up
	var sw := int(ceilf(float(gw) / k))
	var sh := int(ceilf(float(gh) / k))
	var warped := PackedVector2Array()
	warped.resize(sw * sh)
	for i in sw * sh:
		var c := rect.position + Vector2(i % sw + 0.5, i / sw + 0.5) * CELL * k
		warped[i] = c + Vector2(nz.get_noise_2d(c.x, c.y), nz.get_noise_2d(c.x + 9137.0, c.y - 5113.0)) * amp
	var n := zones.size()
	# Skeleton segments per zone: [from, to] pairs (a single point is a zero-length segment).
	var seg_a: Array[PackedVector2Array] = []
	var seg_b: Array[PackedVector2Array] = []
	for z in n:
		seg_a.append(PackedVector2Array([zones[z]["pos"]]))
		seg_b.append(PackedVector2Array([zones[z]["pos"]]))
	for l in links:
		var a: int = l["a"]
		var b: int = l["b"]
		var mid: Vector2 = ((zones[a]["pos"] as Vector2) + (zones[b]["pos"] as Vector2)) / 2.0
		seg_a[a].append(zones[a]["pos"])
		seg_b[a].append(mid)
		seg_a[b].append(zones[b]["pos"])
		seg_b[b].append(mid)
	var w := PackedFloat32Array()
	w.resize(n)
	for z in n:
		w[z] = sqrt(float(zones[z]["size"]))
	var coarse := PackedInt32Array()
	coarse.resize(sw * sh)
	var cell_area := CELL * CELL * k * k
	const BLOCK := 8
	var bw := int(ceilf(float(sw) / BLOCK))
	var bh := int(ceilf(float(sh) / BLOCK))
	var reach := CELL * k * BLOCK * 0.7072 + amp * 1.5
	var sum_goal := 0.0
	for z in n:
		sum_goal += float(zones[z]["area_goal"])
	var goal_scale := (sw * sh * cell_area) / sum_goal
	for round_no in 4:
		var area := PackedFloat32Array()
		area.resize(n)
		for by in bh:
			for bx in bw:
				var bc := rect.position + Vector2((bx + 0.5) * BLOCK, (by + 0.5) * BLOCK) * CELL * k
				var dc := PackedFloat32Array()
				dc.resize(n)
				var worst_best := INF
				for z in n:
					dc[z] = _skel_dist(bc, seg_a[z], seg_b[z])
					worst_best = minf(worst_best, (dc[z] + reach) / w[z])
				var cands := PackedInt32Array()
				for z in n:
					if maxf(0.0, dc[z] - reach) / w[z] <= worst_best:
						cands.append(z)
				for cy in range(by * BLOCK, mini(sh, (by + 1) * BLOCK)):
					for cx in range(bx * BLOCK, mini(sw, (bx + 1) * BLOCK)):
						var i := cy * sw + cx
						var p := warped[i]
						var best := 0
						var bd := INF
						for z in cands:
							var d := _skel_dist(p, seg_a[z], seg_b[z]) / w[z]
							if d < bd:
								bd = d
								best = z
						coarse[i] = best
						area[best] += cell_area
		if round_no == 3:
			break
		for z in n:
			var goal := float(zones[z]["area_goal"]) * goal_scale
			w[z] *= clampf(pow(goal / maxf(area[z], cell_area), 0.35), 0.75, 1.35)
	cell_zone.resize(gw * gh)
	for i in gw * gh:
		cell_zone[i] = coarse[(i / gw / k) * sw + (i % gw) / k]
	_connect_pieces()
	zone_cells.clear()
	for z in n:
		zones[z]["area"] = 0.0
		zone_cells.append(PackedInt32Array())
	for i in gw * gh:
		zones[cell_zone[i]]["area"] = float(zones[cell_zone[i]]["area"]) + CELL * CELL
		zone_cells[cell_zone[i]].append(i)


static func _skel_dist(p: Vector2, sa: PackedVector2Array, sb: PackedVector2Array) -> float:
	var best := INF
	for k in sa.size():
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, sa[k], sb[k])))
	return best


## Keeps the biggest connected piece of every zone; other pieces join the neighbour they touch most.
func _connect_pieces() -> void:
	for round_no in 4:
		var seen := PackedInt32Array()
		seen.resize(gw * gh)
		seen.fill(-1)
		var pieces: Array = [] # [zone, cells PackedInt32Array]
		for i in gw * gh:
			if seen[i] >= 0:
				continue
			var z := cell_zone[i]
			var cells := PackedInt32Array([i])
			seen[i] = pieces.size()
			var k := 0
			while k < cells.size():
				var c := cells[k]
				k += 1
				for nb in _nb4(c):
					if seen[nb] < 0 and cell_zone[nb] == z:
						seen[nb] = pieces.size()
						cells.append(nb)
			pieces.append([z, cells])
		var biggest := {}
		for pi in pieces.size():
			var z: int = pieces[pi][0]
			if not biggest.has(z) or (pieces[pi][1] as PackedInt32Array).size() > (pieces[biggest[z]][1] as PackedInt32Array).size():
				biggest[z] = pi
		var changed := false
		for pi in pieces.size():
			var z: int = pieces[pi][0]
			if biggest[z] == pi:
				continue
			var touch := {}
			for c: int in pieces[pi][1]:
				for nb in _nb4(c):
					if cell_zone[nb] != z:
						touch[cell_zone[nb]] = int(touch.get(cell_zone[nb], 0)) + 1
			var to := z
			var most := 0
			for o: int in touch:
				if int(touch[o]) > most:
					most = touch[o]
					to = o
			for c: int in pieces[pi][1]:
				cell_zone[c] = to
			changed = true
		if not changed:
			return


func _nb4(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := i % gw
	if x > 0:
		out.append(i - 1)
	if x < gw - 1:
		out.append(i + 1)
	if i >= gw:
		out.append(i - gw)
	if i < gw * (gh - 1):
		out.append(i + gw)
	return out


## Linked zone pairs that do not share enough border for a gate.
func _missing_adjacency() -> Array[String]:
	var shared := _shared_edges()
	var out: Array[String] = []
	for l in links:
		var key := Vector2i(mini(l["a"], l["b"]), maxi(l["a"], l["b"]))
		if (shared.get(key, []) as Array).size() < 4:
			out.append("%s-%s" % [zones[l["a"]]["id"], zones[l["b"]]["id"]])
	return out


## Border edges between zone pairs: Vector2i(lo, hi) -> [[midpoint, normal lo -> hi], ...].
## With `inner`, edges near the map edge are left out (no gate there: the border forest is).
func _shared_edges(inner: bool = true) -> Dictionary:
	var out := {}
	for i in gw * gh:
		var x := i % gw
		for nb: int in ([i + 1] if x < gw - 1 else []) + ([i + gw] if i < gw * (gh - 1) else []):
			var a := cell_zone[i]
			var b := cell_zone[nb]
			if a == b:
				continue
			var m := (cell_center(i) + cell_center(nb)) / 2.0
			if inner and not rect.grow(-EDGE_MARGIN - 40.0).has_point(m):
				continue
			var key := Vector2i(mini(a, b), maxi(a, b))
			var nrm := (cell_center(nb) - cell_center(i)).normalized()
			if a > b:
				nrm = -nrm
			if not out.has(key):
				out[key] = []
			(out[key] as Array).append([m, nrm])
	return out


# --- Distance field, gates, walls ----------------------------------------------------------

## Chamfer distance (px) from every cell to the nearest zone border cell or map edge.
func _distance_field() -> void:
	edge_d.resize(gw * gh)
	var big := 1e9
	var edge_cells := int(ceilf(EDGE_MARGIN / CELL))
	for i in gw * gh:
		var x := i % gw
		var y := i / gw
		var border := x < edge_cells or y < edge_cells or x >= gw - edge_cells or y >= gh - edge_cells
		if not border:
			for nb in _nb4(i):
				if cell_zone[nb] != cell_zone[i]:
					border = true
					break
		edge_d[i] = 0.0 if border else big
	var d1 := CELL
	var d2 := CELL * 1.4142
	for y in gh:
		for x in gw:
			var i := y * gw + x
			var v := edge_d[i]
			if x > 0: v = minf(v, edge_d[i - 1] + d1)
			if y > 0:
				v = minf(v, edge_d[i - gw] + d1)
				if x > 0: v = minf(v, edge_d[i - gw - 1] + d2)
				if x < gw - 1: v = minf(v, edge_d[i - gw + 1] + d2)
			edge_d[i] = v
	for y in range(gh - 1, -1, -1):
		for x in range(gw - 1, -1, -1):
			var i := y * gw + x
			var v := edge_d[i]
			if x < gw - 1: v = minf(v, edge_d[i + 1] + d1)
			if y < gh - 1:
				v = minf(v, edge_d[i + gw] + d1)
				if x < gw - 1: v = minf(v, edge_d[i + gw + 1] + d2)
				if x > 0: v = minf(v, edge_d[i + gw - 1] + d2)
			edge_d[i] = v
	# Zone core: the deepest cell of every zone (the castle and labels use it).
	var best := {}
	for i in gw * gh:
		var z := cell_zone[i]
		if not best.has(z) or edge_d[i] > edge_d[best[z]]:
			best[z] = i
	for z: int in best:
		zones[z]["core"] = cell_center(best[z])
		zones[z]["core_depth"] = edge_d[best[z]]


## One gate per link, on the shared border: near the middle between the zones, away from the
## map edge and from third zones (so the gap never opens a border it is not part of).
func _gates() -> void:
	var shared := _shared_edges()
	for l in links:
		var a: int = l["a"]
		var b: int = l["b"]
		var key := Vector2i(mini(a, b), maxi(a, b))
		var edges: Array = shared.get(key, [])
		# Narrower on small maps (short borders).
		var width: float = float(l.get("width", minf(GATE_WIDTH.get(str(l["gate"]), 260.0), size.y * 0.12)))
		var hidden := bool(zones[a].get("hidden", false)) or bool(zones[b].get("hidden", false))
		if hidden:
			width = minf(width, HIDDEN_GATE)  # a narrow way into a hidden pocket
		l["width"] = width
		var mid: Vector2 = ((zones[a]["core"] as Vector2) + (zones[b]["core"] as Vector2)) / 2.0
		var best_score := INF
		var best: Array = []
		var keep_off := width / 2.0 + 220.0
		for e: Array in edges:
			var m: Vector2 = e[0]
			var score := m.distance_to(mid)
			if _third_zone_near(m, keep_off, a, b):
				score += 100000.0
			# Keep the gap (and the belt ends beside it) clear of the map-edge forest.
			if not rect.grow(-(EDGE_MARGIN + width / 2.0 + 120.0)).has_point(m):
				score += 50000.0
			# Gates of the same zone keep apart.
			for o in links:
				if o != l and o.has("pos") and (o["pos"] as Vector2).distance_to(m) < 500.0:
					score += 20000.0
			if score < best_score:
				best_score = score
				best = e
		if best.is_empty():
			continue
		var pos: Vector2 = best[0]
		# Normal: average over the nearby edges of this border (smoother than one grid edge).
		var nrm := Vector2.ZERO
		for e: Array in edges:
			if (e[0] as Vector2).distance_to(pos) < 200.0:
				nrm += e[1]
		nrm = nrm.normalized() if nrm != Vector2.ZERO else (best[1] as Vector2)
		if a > b:
			nrm = -nrm  # edges point lo -> hi; the link's dir points a -> b
		l["pos"] = pos
		l["dir"] = nrm
		# The rally spot: the shallow side of the gate (heroes gather there before going in).
		var shallow := a if int(zones[a]["depth"]) <= int(zones[b]["depth"]) else b
		l["rally"] = pos + (-nrm if shallow == a else nrm) * 260.0
		l["road"] = bool(l.get("road", a == start or b == start)) and not hidden
		kit.keep_clear_line(pos - nrm * 330.0, pos + nrm * 330.0, width)
		if best_score >= 100000.0:
			push_warning("[ZoneGen] gate %s-%s is near a third zone" % [zones[a]["id"], zones[b]["id"]])


func _third_zone_near(p: Vector2, radius: float, a: int, b: int) -> bool:
	var c := Vector2i(((p - rect.position) / CELL).floor())
	var k := int(ceilf(radius / CELL))
	for y in range(c.y - k, c.y + k + 1):
		for x in range(c.x - k, c.x + k + 1):
			if x < 0 or y < 0 or x >= gw or y >= gh:
				continue
			var i := y * gw + x
			if cell_zone[i] != a and cell_zone[i] != b and cell_center(i).distance_to(p) < radius:
				return true
	return false


## Forest belts on every zone border except at the gates. Blobs next to a gate shrink so the
## belt runs right up to the gap (a gate is a gap of its width, not a missing stretch of wall).
func _walls(r: RandomNumberGenerator) -> void:
	var shared := _shared_edges(false)
	# Borders crossed by a bridge or ford are rivers, not forest.
	var river_pairs := {}
	for l in links:
		if str(l["gate"]) in ["bridge", "ford"]:
			river_pairs[Vector2i(mini(l["a"], l["b"]), maxi(l["a"], l["b"]))] = true
	# Template "rivers": [[zone ids of one bank], [zone ids of the other]]: the whole border
	# between the two banks is one river (crossed only at its "bridge" gates).
	for banks: Array in tpl.get("rivers", []):
		var ia := {}
		var ib := {}
		for i in zones.size():
			if (banks[0] as Array).has(zones[i]["id"]):
				ia[i] = true
			if (banks[1] as Array).has(zones[i]["id"]):
				ib[i] = true
		var edges: Array = []
		for key: Vector2i in shared:
			if (ia.has(key.x) and ib.has(key.y)) or (ia.has(key.y) and ib.has(key.x)):
				edges.append_array(shared[key])
				river_pairs[key] = "done"
		if not edges.is_empty():
			_river_border(edges)
	for key: Vector2i in shared:
		if river_pairs.has(key):
			if str(river_pairs[key]) != "done":
				_river_border(shared[key])
			continue
		for e: Array in shared[key]:
			var m: Vector2 = e[0] + Vector2(r.randf_range(-8, 8), r.randf_range(-8, 8))
			var rad := r.randf_range(WALL_R[0], WALL_R[1])
			if bool(zones[key.x].get("hidden", false)) or bool(zones[key.y].get("hidden", false)):
				rad *= HIDDEN_WALL  # thick cover around a hidden pocket
			var gap := _gate_gap(m, key)
			if gap < INF:
				rad = minf(rad, gap / 1.15)
				if rad < 55.0:
					continue
			elif _wall_near(m, WALL_SPACING):
				continue  # thinned: one blob per ~WALL_SPACING px of border is enough
			_wall_index(m)
			walls.append({"center": m, "radius": rad})
			kit._add_blocker(m, rad * 0.8)
			# Near the map edge the belt is tied into the border forest (which may be thin).
			var inner := rect.grow(-260.0)
			if not inner.has_point(m):
				var tie := m.clamp(rect.position + Vector2(30, 30), rect.end - Vector2(30, 30))
				var dx := minf(m.x - rect.position.x, rect.end.x - m.x)
				var dy := minf(m.y - rect.position.y, rect.end.y - m.y)
				if dx < dy:
					tie.x = rect.position.x + 30.0 if m.x < 0.0 else rect.end.x - 30.0
				else:
					tie.y = rect.position.y + 30.0 if m.y < 0.0 else rect.end.y - 30.0
				var steps := int(m.distance_to(tie) / 60.0)
				for k in range(1, steps + 1):
					walls.append({"center": m.lerp(tie, float(k) / steps), "radius": rad})
	stats["walls"] = walls.size()


## Least distance between two wall blobs (the belt stays closed: blobs are >= 2x this wide).
const WALL_SPACING := 48.0
var _wall_grid: Dictionary = {}


func _wall_index(p: Vector2) -> void:
	var k := Vector2i((p / WALL_SPACING).floor())
	if not _wall_grid.has(k):
		_wall_grid[k] = []
	(_wall_grid[k] as Array).append(p)


func _wall_near(p: Vector2, d: float) -> bool:
	var k := Vector2i((p / WALL_SPACING).floor())
	for y in range(k.y - 1, k.y + 2):
		for x in range(k.x - 1, k.x + 2):
			for q: Vector2 in _wall_grid.get(Vector2i(x, y), []):
				if q.distance_to(p) < d:
					return true
	return false


## River width (world px) of a river border.
const RIVER_WIDTH := 112.0


## A river along a border (its edges ordered into a chain, smoothed, run out past the map edge
## when it ends there). The gate's path crosses it, and MapGen.finish puts a bridge there.
func _river_border(edges: Array) -> void:
	var pts: Array[Vector2] = []
	for e: Array in edges:
		pts.append(e[0])
	if pts.size() < 3:
		return
	# Chain: start at the point farthest from the centroid, then always the nearest unused.
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var cur := 0
	for i in pts.size():
		if pts[i].distance_to(c) > pts[cur].distance_to(c):
			cur = i
	var used := {cur: true}
	var chain: Array[Vector2] = [pts[cur]]
	while used.size() < pts.size():
		var best := -1
		var bd := INF
		for i in pts.size():
			if not used.has(i) and pts[i].distance_to(chain[-1]) < bd:
				bd = pts[i].distance_to(chain[-1])
				best = i
		if bd > CELL * 3.0:
			break  # a second piece of border: leave it as is (the first piece is the main one)
		used[best] = true
		chain.append(pts[best])
	# Thin out and smooth (Chaikin) into a gentle river line.
	var thin: Array[Vector2] = []
	for i in chain.size():
		if i % 3 == 0 or i == chain.size() - 1:
			thin.append(chain[i])
	for k in 2:
		var sm: Array[Vector2] = [thin[0]]
		for i in thin.size() - 1:
			sm.append(thin[i].lerp(thin[i + 1], 0.25))
			sm.append(thin[i].lerp(thin[i + 1], 0.75))
		sm.append(thin[-1])
		thin = sm
	# Ends near the map edge run out of the map.
	for end in [0, thin.size() - 1]:
		var p: Vector2 = thin[end]
		if not rect.grow(-EDGE_MARGIN - 200.0).has_point(p):
			var out := p
			var dx := minf(p.x - rect.position.x, rect.end.x - p.x)
			var dy := minf(p.y - rect.position.y, rect.end.y - p.y)
			if dx < dy:
				out.x = rect.position.x - 40.0 if p.x < 0.0 else rect.end.x + 40.0
			else:
				out.y = rect.position.y - 40.0 if p.y < 0.0 else rect.end.y + 40.0
			if end == 0:
				thin.insert(0, out)
			else:
				thin.append(out)
	kit.river(PackedVector2Array(thin), RIVER_WIDTH)
	stats["rivers"] = int(stats.get("rivers", 0)) + 1


## Distance from p to the edge of the nearest gate corridor (INF when far from every gate).
## With `pair`, only the gates between those two zones count (a gate never opens another border).
func _gate_gap(p: Vector2, pair: Vector2i = Vector2i(-1, -1)) -> float:
	var best := INF
	for l in links:
		if not l.has("pos"):
			continue
		if pair.x >= 0 and Vector2i(mini(l["a"], l["b"]), maxi(l["a"], l["b"])) != pair:
			continue
		var g: Vector2 = l["pos"]
		var d: Vector2 = l["dir"]
		# Only blobs of the belt the gate cuts through (not a bend of the border further along).
		if absf((p - g).dot(d)) > 170.0:
			continue
		var gap := absf((p - g).dot(d.orthogonal())) - float(l["width"]) / 2.0
		if gap < WALL_R[1] * 1.3:
			best = minf(best, gap)
	return best


## A screen behind the gate of every hidden zone (HIDDEN_SCREEN): three wall blobs across the
## way in, solid for the router too, so the route (and the path cut along it) bends round them.
func _screens() -> void:
	_screen_pts.clear()
	for l in links:
		if not l.has("pos"):
			continue
		var hz := int(l["b"]) if bool(zones[l["b"]].get("hidden", false)) else (int(l["a"]) if bool(zones[l["a"]].get("hidden", false)) else -1)
		if hz < 0:
			continue
		var into: Vector2 = (l["dir"] as Vector2) * (1.0 if hz == int(l["b"]) else -1.0)
		var c: Vector2 = (l["pos"] as Vector2) + into * HIDDEN_SCREEN
		var blobs: Array[Vector2] = []
		var cells: Array[Vector2i] = []
		for k: int in [-1, 0, 1]:
			var m: Vector2 = c + into.orthogonal() * (float(k) * 80.0)
			if not rect.has_point(m) or zone_at(m) != hz or depth_at(m) < 120.0:
				continue
			blobs.append(m)
			var cm := Vector2i(((m - rect.position) / CELL).floor())
			for y in range(cm.y - 2, cm.y + 3):
				for x in range(cm.x - 2, cm.x + 3):
					var cell := Vector2i(x, y)
					if x >= 0 and y >= 0 and x < gw and y < gh and cell_center(y * gw + x).distance_to(m) < 100.0 \
							and not astar.is_point_solid(cell) and not cells.has(cell):
						cells.append(cell)
		for cell in cells:
			astar.set_point_solid(cell, true)
		# In a narrow pocket the screen may close the way in (it joins the belt): then none.
		var inside: Vector2 = (l["pos"] as Vector2) + into * 280.0
		if route(zones[start]["core"], inside).is_empty() or route(inside, zones[hz]["core"]).is_empty():
			for cell in cells:
				astar.set_point_solid(cell, false)
			continue
		for m in blobs:
			walls.append({"center": m, "radius": 95.0})
			_screen_pts.append(m)
			kit._add_blocker(m, 76.0)
			_wall_index(m)
	stats["walls"] = walls.size()


var _screen_pts: Array[Vector2] = []


func _near_screen(p: Vector2, d: float) -> bool:
	for q in _screen_pts:
		if q.distance_to(p) < d:
			return true
	return false


## Router over the grid: zone border cells are solid except inside the gate corridors, so every
## route between zones goes through a gate; cells near borders cost more (routes keep central).
func _router() -> void:
	astar.region = Rect2i(0, 0, gw, gh)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.update()
	for i in gw * gh:
		var c := Vector2i(i % gw, i / gw)
		var p := cell_center(i)
		var solid := edge_d[i] < 1.0
		if solid and rect.grow(-EDGE_MARGIN).has_point(p):
			# Open only where this cell borders just the other zone of a gate next to it.
			var zs := {cell_zone[i]: true}
			for nb in _nb4(i):
				zs[cell_zone[nb]] = true
			if zs.size() == 2:
				for l in links:
					if not l.has("pos") or not zs.has(int(l["a"])) or not zs.has(int(l["b"])):
						continue
					var g: Vector2 = l["pos"]
					var d: Vector2 = l["dir"]
					# Only the gap itself (the belt the gate cuts), not the border further along.
					if absf((p - g).dot(d)) < 170.0 and absf((p - g).dot(d.orthogonal())) < float(l["width"]) / 2.0:
						solid = false
						break
		astar.set_point_solid(c, solid)
		if not solid:
			astar.set_point_weight_scale(c, 1.0 + 6.0 * maxf(0.0, 1.0 - edge_d[i] / 220.0))


## A route from a to b through the gates (world points, simplified), or empty if none.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ca := cell_of(a)
	var cb := cell_of(b)
	var ia := Vector2i(ca % gw, ca / gw)
	var ib := Vector2i(cb % gw, cb / gw)
	if astar.is_point_solid(ia) or astar.is_point_solid(ib):
		return PackedVector2Array()
	var ids := astar.get_id_path(ia, ib)
	if ids.is_empty():
		return PackedVector2Array()
	var pts := PackedVector2Array([a])
	for k in range(1, ids.size() - 1):
		pts.append(rect.position + (Vector2(ids[k]) + Vector2(0.5, 0.5)) * CELL)
	pts.append(b)
	return _simplify(pts)


## Drops points while the straight line stays on open cells.
func _simplify(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() <= 2:
		return pts
	var out := PackedVector2Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _line_open(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


func _line_open(a: Vector2, b: Vector2) -> bool:
	var steps := int(a.distance_to(b) / 16.0) + 1
	for s in steps + 1:
		var c := cell_of(a.lerp(b, float(s) / steps))
		if astar.is_point_solid(Vector2i(c % gw, c / gw)):
			return false
	return true


# --- Castle, lairs --------------------------------------------------------------------------

func _castle() -> void:
	var pos: Vector2 = zones[start]["core"]
	kit.castle(pos)
	kit.keep_clear(pos, TOWN_CLEAR)
	stats["town_depth"] = int(zones[start]["core_depth"])


## Lairs: "must" items first (in their zones), then every zone's own lairs by type and area.
func _lairs(r: RandomNumberGenerator) -> void:
	for m: Dictionary in tpl.get("must", []):
		if not m.has("lair") and not m.has("family"):
			continue
		var n := int(m.get("count", 1)) if not (m.get("count", 1) is Array) else r.randi_range(int(m["count"][0]), int(m["count"][1]))
		for k in n:
			var zi := _zone_for(m, r)
			if zi < 0:
				errors.append("must: no zone for %s" % m)
				continue
			var fam := str(m.get("family", m.get("lair", "")))
			var spec := m.duplicate(true)
			for key: String in ["count", "zone", "family", "lair"]:
				spec.erase(key)
			if _add_den(zi, fam, spec, r) < 0:
				errors.append("must: no spot for %s in %s" % [fam, zones[zi]["id"]])
	var order: Array[int] = []
	for i in zones.size():
		order.append(i)
	# Deep zones first: their far corners are the most important spots.
	order.sort_custom(func(x: int, y: int) -> bool: return int(zones[x]["depth"]) > int(zones[y]["depth"]))
	for zi in order:
		var z := zones[zi]
		var want := _lair_count(z, r) - (z["dens"] as Array).size()
		if str(z["type"]) == "boss" and not _has_boss_slot(zi):
			_add_den(zi, _family_for(z, r), {"boss_slot": str(z.get("boss", "auto"))}, r)
			want -= 1
		for k in maxi(0, want):
			if _add_den(zi, _family_for(z, r), {}, r) < 0:
				break


func _has_boss_slot(zi: int) -> bool:
	for di: int in zones[zi]["dens"]:
		if layout.dens[di].has("boss_slot"):
			return true
	return false


func _lair_count(z: Dictionary, r: RandomNumberGenerator) -> int:
	if z.has("lairs"):
		var l: Variant = z["lairs"]
		return r.randi_range(int(l[0]), int(l[1])) if l is Array else int(l)
	match str(z["type"]):
		"start", "junction", "treasure":
			return 0
		"boss":
			return 1 + (1 if float(z["area"]) > LAIR_AREA * 2.2 else 0)
		"outpost", "village":
			return 1
	# By area, capped by tier: the first wilds stay light (they raid from the start).
	var cap: int = [0, 1, 2, 3, 3, 3][clampi(int(z["tier"]), 0, 5)]
	return clampi(int(round(float(z["area"]) / LAIR_AREA)), 1, cap)


## The zone a "must" item goes to: "zone" names a zone or group id, or filters {type, biome,
## tier (">=2" | 2)}; without "zone", any wild zone. Fewest lairs first.
func _zone_for(m: Dictionary, r: RandomNumberGenerator) -> int:
	var cands: Array[int] = []
	var want: Variant = m.get("zone", {"type": "wild"})
	for i in zones.size():
		var z := zones[i]
		if want is String:
			if z["id"] != want and z["group"] != want:
				continue
		else:
			var f: Dictionary = want
			if f.has("type") and str(f["type"]) != str(z["type"]):
				continue
			if f.has("biome") and str(f["biome"]) != str(z["biome"]):
				continue
			if f.has("tier"):
				var tv := str(f["tier"])
				if tv.begins_with(">="):
					if int(z["tier"]) < int(tv.substr(2)):
						continue
				elif int(z["tier"]) != int(tv):
					continue
			if str(z["type"]) == "start":
				continue
		cands.append(i)
	if cands.is_empty():
		return -1
	var best := cands[0]
	for i in cands:
		if (zones[i]["dens"] as Array).size() < (zones[best]["dens"] as Array).size():
			best = i
		elif (zones[i]["dens"] as Array).size() == (zones[best]["dens"] as Array).size() and r.randf() < 0.5:
			best = i
	return best


func _family_for(z: Dictionary, r: RandomNumberGenerator) -> String:
	var fams: Dictionary = BIOME_FAMILIES.get(str(z["biome"]), BIOME_FAMILIES["meadow"])
	if z.has("families"):
		fams = {}
		for f: String in z["families"]:
			fams[f] = 1.0
	var total := 0.0
	var opts: Array = []
	for f: String in fams:
		if int((FAMILIES[f] as Dictionary).get("min_tier", 0)) > int(z["tier"]):
			continue
		# Variety: a family already in this zone is less likely again.
		var wgt := float(fams[f])
		for di: int in z["dens"]:
			if str(layout.dens[di].get("family", "")) == f:
				wgt *= 0.4
		opts.append([f, wgt])
		total += wgt
	if opts.is_empty():
		return fams.keys()[0]
	var roll := r.randf() * total
	for o: Array in opts:
		roll -= float(o[1])
		if roll <= 0.0:
			return o[0]
	return opts[0][0]


## Places one lair of `family` in zone zi (spot far from the zone's entry gate, away from other
## lairs and gates). Returns its index in layout.dens, or -1.
func _add_den(zi: int, family: String, overrides: Dictionary, r: RandomNumberGenerator) -> int:
	if not FAMILIES.has(family):
		push_warning("[ZoneGen] unknown lair family %s" % family)
		return -1
	var z := zones[zi]
	var entry := Vector2.INF
	for li: int in z["gates"]:
		var l := links[li]
		var other: int = l["b"] if int(l["a"]) == zi else l["a"]
		if int(zones[other]["depth"]) < int(z["depth"]) and l.has("pos"):
			entry = l["pos"]
	var spot := Vector2.INF
	var near_first := int(z["tier"]) <= 1 and size.x > SIZES["M"].x and not ResourceLoader.exists(CAMPAIGN_DIR + layout.map_id + ".gd")
	for need: float in DEN_DEPTH:
		var best := -INF
		for i in zone_cells[zi]:
			if edge_d[i] < need:
				continue
			var p := cell_center(i) + Vector2(r.randf_range(-20, 20), r.randf_range(-20, 20))
			if p.distance_to(layout.town) < float(overrides.get("min_town", den_from_town())):
				continue
			var ok := true
			var near_den := INF
			for d in layout.dens:
				var dd := p.distance_to(d["pos"])
				near_den = minf(near_den, dd)
				if dd < DEN_FROM_DEN:
					ok = false
					break
			if not ok:
				continue
			for l in links:
				if l.has("pos") and p.distance_to(l["pos"]) < DEN_FROM_GATE:
					ok = false
					break
			if not ok:
				continue
			var score := r.randf() * 250.0 + minf(near_den, 1500.0) * 0.4
			var hidden := bool(z.get("hidden", false)) or bool(overrides.get("hidden", false))
			if hidden and _near_screen(p, 220.0):
				continue  # not on the screen behind the gate
			if hidden:
				# The far end of the pocket: away from its way in and from the castle, deep in cover.
				score = p.distance_to(layout.town) + edge_d[i] * 1.5 					+ (p.distance_to(entry) if entry != Vector2.INF else 0.0)
			elif entry != Vector2.INF:
				# "near": "gate" (a must item): by the way in (toll caves at their bridge).
				if str(overrides.get("near", "")) == "gate":
					score -= p.distance_to(entry) * 2.0
				elif near_first:
					# Big random maps: the first lairs a short walk past the pass, not in the far corner.
					score -= absf(p.distance_to(entry) - 800.0) * 1.5
				else:
					score += p.distance_to(entry)
			if score > best:
				best = score
				spot = p
		if spot != Vector2.INF:
			break
	if spot == Vector2.INF:
		return -1
	var tier := clampi(int(z["tier"]), 1, TIERS.size() - 1)
	var td: Dictionary = TIERS[tier]
	var fam: Dictionary = FAMILIES[family]
	var spec := {}
	for k: String in fam:
		if not k in ["min_tier", "hp_mult"]:
			spec[k] = fam[k]
	var ll := r.randi_range(int(td["lair_level"][0]), int(td["lair_level"][1]))
	var lv := _level_range(tier)
	spec["lair_level"] = ll
	spec["min_level"] = maxi(1, int(lv[0]) - (ll - 1))
	spec["max_level"] = maxi(int(spec["min_level"]), int(lv[1]) - (ll - 1))
	spec["max_alive"] = int(fam.get("max_alive", td["max_alive"]))
	spec["max_hp"] = float(td["den_hp"]) * float(fam.get("hp_mult", 1.0))
	spec["first_spawn_delay"] = 10.0 + r.randf_range(0, 8)
	spec["family"] = family
	spec["zone"] = str(z["id"])
	spec["tier"] = tier
	if z.has("lair_tag"):
		spec["tag"] = str(z["lair_tag"])
	spec.merge(overrides, true)
	spec.erase("near")
	spec.erase("min_town")
	if spec.has("boss_slot"):
		spec["family"] = "boss"  # never counted with the regular lairs of its family
	if not spec.has("name"):
		var lair := str(spec["lair"])
		spec["name"] = Config.LAIRS[lair]["name"] if Config.LAIRS.has(lair) else "Monster Lair"
	kit.den(spot, spec)
	(z["dens"] as Array).append(layout.dens.size() - 1)
	return layout.dens.size() - 1


# --- Pressure budget (docs/MAPGEN-PLAN.md 4.3) ----------------------------------------------

## Strength of a monster (HP x damage per second, with level scaling), in wolves of level 1.
static func monster_power(kind: String, level: int) -> float:
	var d: Dictionary = Config.ENEMIES.get(kind, Config.ENEMIES[Config.FALLBACK_ENEMY])
	var ml: Dictionary = Config.MONSTER_LEVEL
	var bonus := mini(level, 10) - 1
	var epic := maxi(0, level - 10)
	var hp := float(d["max_hp"]) * (1.0 + float(ml["health"]) * bonus) * pow(float(ml["epic_health"]), epic)
	var dps := float(d["damage"]) * (1.0 + float(ml["damage"]) * bonus) * pow(float(ml["epic_damage"]), epic) / float(d["attack_cooldown"])
	var w: Dictionary = Config.ENEMIES["wolf"]
	return hp * dps / (float(w["max_hp"]) * float(w["damage"]) / float(w["attack_cooldown"]))


## Threat of a lair: monsters alive at once x the average strength of what it spawns.
static func den_threat(d: Dictionary) -> float:
	var lair: Dictionary = Config.LAIRS.get(str(d.get("lair", "lair")), {})
	var kinds: Array = d.get("enemies", lair.get("enemies", ["wolf"]))
	if str(d.get("lair", "lair")) == "lair" and not d.has("enemies"):
		kinds = [str(d.get("kind", "wolf"))]
	var ll := int(d.get("lair_level", 1)) - 1
	var lv := int(round((int(d.get("min_level", 1)) + int(d.get("max_level", 1))) / 2.0)) + ll
	var sum := 0.0
	for k: String in kinds:
		sum += monster_power(k, lv)
	return float(int(d.get("max_alive", 1)) + ll) * sum / maxf(1.0, kinds.size())


## Threat of the front awake from the start (tier 0-1 zones), in wolves of level 1, by size.
const FRONT_BUDGET := {"XS": 5.0, "S": 5.0, "M": 5.5, "L": 6.0, "XL": 7.0}


## Per-zone threat (zones[*].threat, for the batch and the docs). The front that raids from the
## start may not exceed FRONT_BUDGET: its strongest lairs become plain wolf dens until it fits.
func _budget(r: RandomNumberGenerator) -> void:
	if not bool(tpl.get("budget", true)):
		return
	var front: Array[int] = []
	for zi in zones.size():
		var t := 0.0
		for di: int in zones[zi]["dens"]:
			t += den_threat(layout.dens[di])
		zones[zi]["threat"] = t
		if int(zones[zi]["tier"]) <= 1:
			for di: int in zones[zi]["dens"]:
				if not layout.dens[di].has("boss_slot"):
					front.append(di)
	var budget: float = FRONT_BUDGET.get(size_name(size), 5.0)
	var total := 0.0
	for di in front:
		total += den_threat(layout.dens[di])
	var softened := 0
	while total > budget and softened < front.size():
		var worst := -1
		var wt := 0.0
		for di in front:
			var t := den_threat(layout.dens[di])
			if t > wt and str(layout.dens[di].get("family", "")) != "lair":
				wt = t
				worst = di
		if worst < 0:
			break
		var d: Dictionary = layout.dens[worst]
		for k: String in ["enemies", "name"]:
			d.erase(k)
		d["lair"] = "lair"
		d["kind"] = "wolf"
		d["family"] = "lair"
		d["name"] = Config.LAIRS["lair"]["name"]
		d["max_alive"] = 1
		total = 0.0
		for di in front:
			total += den_threat(layout.dens[di])
		softened += 1
	stats["front_threat"] = snappedf(total, 0.1)
	stats["front_softened"] = softened


# --- Wave table (authored waves, user rule 2026-11-30) ----------------------------------------
## Zone maps get a REAL wave table like the campaign maps (map info "waves": {"first",
## "interval", "repeat_level_every", "repeat_from", "list": [{"lair:<i>": [[kind, count, level],
## ...]}, ...]}): wave w sends, from every lair listed, exactly those monsters. Lairs have no
## guards; a destroyed lair releases its group of the next wave. The rules are data (WAVE_RULES;
## a template may override any key with "waves": {...}); difficulty scales the table at load
## (scale_waves, called by Difficulty.apply).
##   weak: [first wave size, +per wave, cap] by map size: the weak monsters of the whole wave,
##     split evenly over the lairs taking part (the remainder rotates), each lair cycling its own
##     weak kinds in their list order (so its list is also its mix);
##   medium / strong: {"from": wave, "every": waves, "count": [first, +1 per N appearances, cap]}:
##     those tiers come only from lairs that have them (none taking part: that tier is skipped);
##   deep: lairs of zones asleep by the timer get their own small group every wave (sent only
##     when heroes woke the zone early), until their timer wave puts them in the main split;
##   substitute: a tier no taking-part lair has turns into N weak monsters each, +1/+2 levels;
##   level_every: weak level +1 every N waves (from the zone's low level, at most its high + 1);
##     tier_level_every: the same for medium/strong (at most the zone's high level);
##   waves: table length; repeat_from: after the last wave the game cycles waves
##     repeat_from..end (1-based), +1 level every repeat_level_every waves.
## Wave timing (first 1:00, then every 1:30, like every map) is a fun rule, never a balance knob.
const WAVE_RULES := {
	"first": 60.0, "interval": 90.0, "waves": 19, "repeat_from": 14, "repeat_level_every": 2,
	"level_every": 4, "tier_level_every": 6,
	"weak": {"XS": [4, 1, 9], "S": [5, 1, 11], "M": [5, 1, 12], "L": [5, 1, 12], "XL": [6, 1, 13]},
	"medium": {"from": 4, "every": 3, "count": [2, 2, 4]},
	"strong": {"from": 10, "every": 6, "count": [1, 2, 3]},
	# A tier no lair taking part has: each of its monsters becomes this many weak ones a level
	# (medium) or two (strong) up, from the weak lairs.
	"substitute": {"medium": 2, "strong": 3},
	# A lair of a zone asleep by the timer (woken early by heroes or a broken camp): its own
	# group on top of the wave, weak [first, +1 every N waves, cap], plus one of its medium/strong
	# kinds on those tiers' waves.
	"deep": {"weak": [1, 3, 4]},
}


## Builds wave_table from the lairs (see WAVE_RULES). Boss-slot lairs and lairs of zones that only
## an event wakes are left out; a lair of a dormant zone joins from the first wave after its
## zone's wake timer (heroes may wake it earlier; the game skips lairs that are not awake).
func _wave_table() -> void:
	var rules: Dictionary = WAVE_RULES.duplicate(true)
	rules.merge(tpl.get("waves", {}), true)
	var weak_by: Variant = rules["weak"]
	var weak: Array = (weak_by as Dictionary).get(size_name(size), (weak_by as Dictionary)[DEFAULT_SIZE]) if weak_by is Dictionary else weak_by
	var first := float(rules["first"])
	var interval := float(rules["interval"])
	var n_waves := int(rules["waves"])
	var lairs: Array[Dictionary] = []
	for di in layout.dens.size():
		var d: Dictionary = layout.dens[di]
		if d.has("boss_slot"):
			continue
		var zi := -1
		for i in zones.size():
			if (zones[i]["dens"] as Array).has(di):
				zi = i
		if zi >= 0 and str(zones[zi].get("wake", "auto")) == "event":
			continue
		var by_tier := {"weak": [], "medium": [], "strong": []}
		for k: String in MapFacts.den_enemies(str(d.get("lair", "lair")), d):
			var t := MapFacts.tier_of_kind(k)
			if by_tier.has(t):
				(by_tier[t] as Array).append(k)
		var tier := int(zones[zi]["tier"]) if zi >= 0 else 1
		var wake := 0.0
		if zi >= 0:
			wake = float(zones[zi].get("wake_after", ZoneState.WAKE_AFTER[clampi(tier, 0, ZoneState.WAKE_AFTER.size() - 1)]))
		var lv: Array = _level_range(tier)
		lairs.append({"key": "lair:%d" % di, "by_tier": by_tier, "lo": int(lv[0]), "hi": int(lv[1]), "i": 0,
			"from": 1 + maxi(0, int(ceilf((wake - first) / interval)))})
	var list: Array = []
	var seen_tier := {"medium": 0, "strong": 0}
	for w in range(1, n_waves + 1):
		var wave := {}
		var active: Array[Dictionary] = []
		for l in lairs:
			if int(l["from"]) <= w:
				active.append(l)
		# Weak part: split evenly over the taking-part lairs that have weak kinds.
		var senders: Array[Dictionary] = []
		for l in active:
			if not (l["by_tier"]["weak"] as Array).is_empty():
				senders.append(l)
		var n_weak := mini(int(weak[0]) + int(weak[1]) * (w - 1), int(weak[2]))
		if not senders.is_empty():
			for k in n_weak:
				var l: Dictionary = senders[(k + w) % senders.size()]
				var kinds: Array = l["by_tier"]["weak"]
				var kind: String = kinds[int(l["i"]) % kinds.size()]
				l["i"] = int(l["i"]) + 1
				_wave_add(wave, str(l["key"]), kind, mini(int(l["lo"]) + (w - 1) / int(rules["level_every"]), int(l["hi"]) + 1))
		# Medium / strong: on their waves, from the lairs that have them.
		for tier_name: String in ["medium", "strong"]:
			var tr: Dictionary = rules[tier_name]
			if w < int(tr["from"]) or (w - int(tr["from"])) % maxi(1, int(tr["every"])) != 0:
				continue
			var from_tier: Array[Dictionary] = []
			for l in active:
				if not (l["by_tier"][tier_name] as Array).is_empty():
					from_tier.append(l)
			var c: Array = tr["count"]
			var n := mini(int(c[0]) + int(seen_tier[tier_name]) / maxi(1, int(c[1])), int(c[2]))
			seen_tier[tier_name] = int(seen_tier[tier_name]) + 1
			if from_tier.is_empty():
				# No lair taking part has that tier (e.g. only wolf dens and bandit caves near the
				# castle): its share comes as weak monsters one level up (medium) or two (strong),
				# so the pressure still grows on schedule instead of jumping when deep zones wake.
				var sub := int(rules.get("substitute", {}).get(tier_name, 0))
				for k in n * sub:
					if senders.is_empty():
						break
					var l: Dictionary = senders[(k + w + 1) % senders.size()]
					var kinds: Array = l["by_tier"]["weak"]
					var kind: String = kinds[int(l["i"]) % kinds.size()]
					l["i"] = int(l["i"]) + 1
					var up := 1 if tier_name == "medium" else 2
					# At most two levels over the zone's top (a substitute is a tougher weak one, not an epic).
					_wave_add(wave, str(l["key"]), kind, mini(mini(int(l["lo"]) + (w - 1) / int(rules["level_every"]), int(l["hi"]) + 1) + up, int(l["hi"]) + 2))
				continue
			for k in n:
				var l: Dictionary = from_tier[(k + w) % from_tier.size()]
				var kinds: Array = l["by_tier"][tier_name]
				var kind: String = kinds[(k + w) % kinds.size()]
				_wave_add(wave, str(l["key"]), kind, mini(int(l["lo"]) + (w - 1) / int(rules["tier_level_every"]), int(l["hi"])))
		# Lairs of zones still asleep by the timer: their own small group every wave, sent only
		# if heroes woke the zone early (the game skips lairs that are not awake). Waking a zone
		# so adds raiders on top; once its timer wave comes it shares the main split instead.
		var deep: Dictionary = rules["deep"]
		for l in lairs:
			if int(l["from"]) <= w:
				continue
			var dw: Array = deep["weak"]
			var kinds: Array = l["by_tier"]["weak"]
			if not kinds.is_empty():
				for k in mini(int(dw[0]) + (w - 1) / maxi(1, int(dw[1])), int(dw[2])):
					var kind: String = kinds[int(l["i"]) % kinds.size()]
					l["i"] = int(l["i"]) + 1
					_wave_add(wave, str(l["key"]), kind, mini(int(l["lo"]) + (w - 1) / int(rules["level_every"]), int(l["hi"]) + 1))
			for tier_name: String in ["medium", "strong"]:
				var tr: Dictionary = rules[tier_name]
				var tk: Array = l["by_tier"][tier_name]
				if tk.is_empty() or w < int(tr["from"]) or (w - int(tr["from"])) % maxi(1, int(tr["every"])) != 0:
					continue
				_wave_add(wave, str(l["key"]), str(tk[w % tk.size()]), mini(int(l["lo"]) + (w - 1) / int(rules["tier_level_every"]), int(l["hi"])))
		list.append(wave)
	# The campaign's curve rule decides how strong each wave is (Config.WAVE_CURVE, random_class);
	# the rules above only decide who sends what. Difficulty scales the fitted table at load.
	var joins := {}
	for l in lairs:
		joins[l["key"]] = int(l["from"])
	var cls := str(rules.get("curve", Config.WAVE_CURVE["random_class"]))
	WaveCurve.fit_table(list, cls, joins)
	wave_table = {"first": first, "interval": interval, "repeat_level_every": int(rules["repeat_level_every"]),
		"repeat_from": int(rules["repeat_from"]), "list": list, "generated": true, "curve": cls}
	# Batch summary: units and power (in wolves of level 1) per wave, of the lairs awake by the
	# timer (what comes if nobody wakes a zone early); "all" adds every early-woken zone's group.
	var from_of := {}
	for l in lairs:
		from_of[l["key"]] = int(l["from"])
	var units: Array = []
	var power: Array = []
	var units_all: Array = []
	for wi in list.size():
		var wave: Dictionary = list[wi]
		var u := 0
		var ua := 0
		var p := 0.0
		for key: String in wave:
			for e: Array in wave[key]:
				ua += int(e[1])
				if int(from_of.get(key, 1)) <= wi + 1:
					u += int(e[1])
					p += monster_power(str(e[0]), int(e[2])) * int(e[1])
		units.append(u)
		units_all.append(ua)
		power.append(snappedf(p, 0.1))
	stats["wave_units"] = units
	stats["wave_power"] = power
	stats["wave_units_all_awake"] = units_all


## Adds one monster to a lair's group of a wave ([kind, count, level] entries, merged).
static func _wave_add(wave: Dictionary, key: String, kind: String, lvl: int) -> void:
	if not wave.has(key):
		wave[key] = []
	for e: Array in wave[key]:
		if str(e[0]) == kind and int(e[2]) == lvl:
			e[1] = int(e[1]) + 1
			return
	(wave[key] as Array).append([kind, 1, lvl])


## Difficulty for an authored wave table (Difficulty.apply): counts x `size_mult` (a group never
## drops to nothing), levels + `levels`. Returns a scaled copy.
static func scale_waves(waves: Dictionary, size_mult: float, levels: int) -> Dictionary:
	var out := waves.duplicate(true)
	var groups: Array = (out.get("list", []) as Array).duplicate()
	if out.has("after_wake"):
		groups.append(out["after_wake"])  # the wake bursts scale like the waves
	for wave: Dictionary in groups:
		for key: String in wave:
			if not wave[key] is Array:
				continue  # ("say": the wave's banner line)
			for e: Array in wave[key]:
				e[1] = maxi(1, int(round(int(e[1]) * size_mult)))
				e[2] = int(e[2]) + levels
	return out


# --- Gate guards, names ---------------------------------------------------------------------

## Monsters per guard camp by the guarded zone's tier, and the kinds a camp of a biome uses.
const CAMP_SIZE := [2, 3, 4, 5, 6, 7]
const CAMP_KINDS := {
	"meadow": ["wolf", "wolf", "dire_wolf", "wild_boar"],
	"forest": ["wolf", "wild_boar", "forest_spirit", "wolf"],
	"mountain": ["bandit", "bandit_archer", "bandit", "cave_troll"],
	"graveyard": ["skeleton", "skeleton", "ghoul", "wraith"],
	"swamp": ["drowner", "giant_leech", "toad", "bog_hag"],
}


## A guard camp on the far side of every "guard" gate (layout.sites kind "camp"): a standing
## group that does not grow and holds the pass; killing it opens the gate (the zone wakes).
func _camps(r: RandomNumberGenerator) -> void:
	if not bool(tpl.get("camps", true)):
		return
	for li in links.size():
		var l := links[li]
		if str(l["gate"]) != "guard" or not l.has("pos"):
			continue
		var a: int = l["a"]
		var b: int = l["b"]
		var deep := b if int(zones[b]["depth"]) >= int(zones[a]["depth"]) else a
		var into: Vector2 = (l["dir"] as Vector2) * (1.0 if deep == b else -1.0)
		var pos: Vector2 = (l["pos"] as Vector2) + into * 200.0
		var z := zones[deep]
		var tier := clampi(int(z["tier"]), 1, CAMP_SIZE.size() - 1)
		var kinds: Array = CAMP_KINDS.get(str(z["biome"]), CAMP_KINDS["meadow"])
		var group: Array = []
		for k in CAMP_SIZE[tier]:
			var kind: String = kinds[k % kinds.size()] if k < kinds.size() else kinds[r.randi_range(0, kinds.size() - 1)]
			if Config.ENEMIES.has(kind):
				group.append(kind)
		var lv := _level_range(tier)
		# The guards are of the zone's entry level: opening the pass is the zone's entrance exam.
		layout.sites.append({"kind": "camp", "pos": pos, "zone": str(z["id"]), "link": li, "monsters": group,
			"level": int(lv[0]), "tier": tier})
		l["camp"] = layout.sites.size() - 1
		kit.keep_clear(pos, 140.0)


## Treasure by tier (docs/MAPGEN-PLAN.md 4.4): small chest and great chest / ruins gold ranges,
## and the XP of a shrine (ruins: x1.5). Easy maps scale gold up (Difficulty is applied later).
const CHEST_GOLD := [[30, 60], [50, 120], [120, 300], [300, 700], [700, 1500], [1500, 3000]]
const BIG_GOLD := [[100, 150], [150, 250], [300, 600], [700, 1500], [1500, 3000], [3000, 6000]]
const SHRINE_XP := [40.0, 80.0, 300.0, 700.0, 2000.0, 4000.0]


## Places worth a visit in every zone (layout.sites: chest, chest_big, shrine, ruins; ruins get
## a camp of guards). Counts by zone type and area; values by tier. Templates with
## "auto_sites": false (campaign maps, economy tuned by hand) get none.
func _sites(r: RandomNumberGenerator) -> void:
	if not bool(tpl.get("auto_sites", true)):
		return
	for zi in zones.size():
		var z := zones[zi]
		var tier := clampi(int(z["tier"]), 0, 5)
		var big_zone := float(z["area"]) / 2000000.0
		var want: Array[String] = []
		match str(z["type"]):
			"start":
				want.append("chest")
				if r.randf() < 0.5:
					want.append("chest")
			"treasure":
				want.append_array(["chest_big", "ruins", "shrine", "chest"])
			"boss":
				want.append_array(["chest_big", "chest"])
			"junction":
				pass
			_:
				for k in clampi(int(round(big_zone * r.randf_range(0.7, 1.3))), 1, 4):
					want.append("chest")
				if tier >= 1 and r.randf() < 0.35 + 0.1 * tier:
					want.append("shrine")
				if tier >= 2 and r.randf() < 0.25 * big_zone:
					want.append("ruins")
		for kind in want:
			var pos := _site_spot(zi, r)
			if pos == Vector2.INF:
				continue
			var s := {"kind": kind, "pos": pos, "zone": str(z["id"]), "tier": tier}
			match kind:
				"chest":
					s["value"] = r.randi_range(int(CHEST_GOLD[tier][0]), int(CHEST_GOLD[tier][1]))
				"chest_big":
					s["value"] = r.randi_range(int(BIG_GOLD[tier][0]), int(BIG_GOLD[tier][1]))
				"shrine":
					s["value"] = 0
					s["xp"] = SHRINE_XP[tier]
				"ruins":
					s["value"] = r.randi_range(int(BIG_GOLD[tier][0]), int(BIG_GOLD[tier][1]))
					s["xp"] = SHRINE_XP[tier] * 1.5
			layout.sites.append(s)
			kit.keep_clear(pos, 90.0)
			if kind == "ruins":
				# Old stones around it, and its guards.
				for k in 3:
					kit.add("ruins", pos + Vector2.from_angle(TAU * k / 3.0 + r.randf()) * r.randf_range(170.0, 220.0))
				var kinds: Array = CAMP_KINDS.get(str(z["biome"]), CAMP_KINDS["meadow"])
				var group: Array = []
				for k in clampi(tier + 1, 2, 5):
					group.append(kinds[k % kinds.size()])
				var lv := _level_range(tier)
				layout.sites.append({"kind": "camp", "pos": pos + Vector2(0, 70), "zone": str(z["id"]), "link": -1,
					"monsters": group, "level": int(lv[1]), "tier": tier})


## Named points for scripted events (docs/CAMPAIGN-DESIGN.md 3: "markers"), in
## layout.data.markers {name: Vector2}: every zone's center ("zone:<id>"), every gate
## ("gate:<a>-<b>", and its rally spot "rally:<a>-<b>"), plus the template's own markers per zone
## (zone "sites": [{"marker": "abbey"}, ...] get a free spot in that zone).
func _markers(r: RandomNumberGenerator) -> void:
	var m := {}
	for z in zones:
		m["zone:" + str(z["id"])] = z.get("core", z["pos"])
	for l in links:
		if l.has("pos"):
			var key := "%s-%s" % [zones[l["a"]]["id"], zones[l["b"]]["id"]]
			m["gate:" + key] = l["pos"]
			m["rally:" + key] = l["rally"]
	# Lairs: "lair:<index>", "<id>" for a lair with a fixed "id" (a must item's, e.g. the
	# campaign's "wolf_den_a": wave tables and events name it) and, for tagged ones,
	# "<tag>_<n>" (1-based, in placement order).
	var tag_n := {}
	for di in layout.dens.size():
		var d: Dictionary = layout.dens[di]
		m["lair:%d" % di] = d["pos"]
		if d.has("id"):
			m[str(d["id"])] = d["pos"]
		if d.has("tag"):
			tag_n[d["tag"]] = int(tag_n.get(d["tag"], 0)) + 1
			m["%s_%d" % [d["tag"], tag_n[d["tag"]]]] = d["pos"]
			if not m.has(str(d["tag"])):
				m[str(d["tag"])] = d["pos"]  # the first of a tag also under the plain tag
	for zi in zones.size():
		for st: Dictionary in zones[zi].get("sites", []):
			if not st.has("marker"):
				continue
			var pos := _marker_spot(zi, st, r)
			if pos == Vector2.INF:
				errors.append("no spot for marker %s in %s" % [st["marker"], zones[zi]["id"]])
				continue
			m[str(st["marker"])] = pos
			kit.keep_clear(pos, float(st.get("clear", 120.0)))
			layout.sites.append({"kind": "marker", "name": str(st["marker"]), "pos": pos, "zone": str(zones[zi]["id"])})
	# Map-edge points ("edge_markers": {name: {"zone": id, "edge": "east" | "west" | "north" |
	# "south"}}): on that edge, level with the zone's core, with an open way into the zone.
	var em: Dictionary = tpl.get("edge_markers", {})
	for name: String in em:
		var spec: Dictionary = em[name]
		var zi := -1
		for i in zones.size():
			if str(zones[i]["id"]) == str(spec.get("zone", "")):
				zi = i
		if zi < 0:
			errors.append("edge marker %s: no zone %s" % [name, spec.get("zone", "")])
			continue
		var core: Vector2 = zones[zi]["core"]
		var p := core
		match str(spec.get("edge", "east")):
			"east": p = Vector2(rect.end.x - 40.0, core.y)
			"west": p = Vector2(rect.position.x + 40.0, core.y)
			"north": p = Vector2(core.x, rect.position.y + 40.0)
			"south": p = Vector2(core.x, rect.end.y - 40.0)
		m[name] = p
		kit.keep_path_open(p, core, 130.0)
	# Aliases: "bridge_1": "gate:nw-ne" and the like.
	var al: Dictionary = tpl.get("alias", {})
	for name: String in al:
		if m.has(str(al[name])):
			m[name] = m[str(al[name])]
		else:
			errors.append("alias %s: no marker %s" % [name, al[name]])
	# Routes ("routes": {name: [marker, marker, ...]}): walkable lines through the gates, kept
	# open (caravans); the value is a PackedVector2Array.
	var rt: Dictionary = tpl.get("routes", {})
	for name: String in rt:
		var pts := PackedVector2Array()
		var ok := true
		var stops: Array = rt[name]
		for k in stops.size() - 1:
			var a: Variant = m.get(str(stops[k]))
			var b: Variant = m.get(str(stops[k + 1]))
			if a == null or b == null:
				ok = false
				break
			var leg := route(a, b)
			if leg.is_empty():
				# Edge points sit in the border forest: route from their zone's core.
				leg = route(_inside(a), _inside(b))
				if not leg.is_empty():
					leg.insert(0, a)
					leg.append(b)
			if leg.is_empty():
				ok = false
				break
			if not pts.is_empty():
				leg.remove_at(0)
			pts.append_array(leg)
		if not ok:
			errors.append("route %s: no way through" % name)
			continue
		m[name] = pts
		for k in pts.size() - 1:
			kit.keep_path_open(pts[k], pts[k + 1], 130.0)
	kit.data["markers"] = m


## A routable point near p (map-edge markers lie in the border forest).
func _inside(p: Vector2) -> Vector2:
	var c := cell_of(p)
	if not astar.is_point_solid(Vector2i(c % gw, c / gw)):
		return p
	var zi := cell_zone[c]
	return zones[zi].get("core", zones[zi]["pos"])


## A spot for a template marker in zone zi. st: "near": "gate" (by the way in, ~350 px inside),
## "den" (300-500 px from the zone's first lair), "far" (far side from the way in), else any;
## "depth" (least distance from the zone border, default 120).
func _marker_spot(zi: int, st: Dictionary, r: RandomNumberGenerator) -> Vector2:
	var z := zones[zi]
	var entry := Vector2.INF
	for li: int in z["gates"]:
		var l := links[li]
		var other: int = l["b"] if int(l["a"]) == zi else l["a"]
		if l.has("pos") and (entry == Vector2.INF or int(zones[other]["depth"]) < int(z["depth"])):
			entry = l["pos"]
	var den := Vector2.INF
	for di: int in z["dens"]:
		den = layout.dens[di]["pos"]
		break
	var near := str(st.get("near", ""))
	var best := Vector2.INF
	var best_score := INF
	for i in zone_cells[zi]:
		if edge_d[i] < float(st.get("depth", 120.0)):
			continue
		var p := cell_center(i)
		if p.distance_to(layout.town) < 450.0:
			continue
		var ok := true
		for d in layout.dens:
			if p.distance_to(d["pos"]) < 260.0:
				ok = false
				break
		for l in links:
			if ok and l.has("pos") and p.distance_to(l["pos"]) < 200.0:
				ok = false
		if not ok:
			continue
		var score := r.randf() * 100.0
		match near:
			"gate":
				if entry != Vector2.INF:
					score += absf(p.distance_to(entry) - 350.0)
			"den":
				if den != Vector2.INF:
					score += absf(p.distance_to(den) - 400.0)
			"far":
				if entry != Vector2.INF:
					score -= p.distance_to(entry)
		if score < best_score:
			best_score = score
			best = p
	return best


## A free spot for a site in zone zi (inside, away from lairs, gates, other sites and the town),
## preferring the far side of the zone from its entry.
func _site_spot(zi: int, r: RandomNumberGenerator) -> Vector2:
	var z := zones[zi]
	var entry := Vector2.INF
	for li: int in z["gates"]:
		var l := links[li]
		var other: int = l["b"] if int(l["a"]) == zi else l["a"]
		if int(zones[other]["depth"]) < int(z["depth"]) and l.has("pos"):
			entry = l["pos"]
	var best := Vector2.INF
	var best_score := -INF
	var cells := zone_cells[zi]
	for t in mini(cells.size(), 80):
		var i := cells[r.randi_range(0, cells.size() - 1)]
		if edge_d[i] < 170.0:
			continue
		var p := cell_center(i) + Vector2(r.randf_range(-24, 24), r.randf_range(-24, 24))
		var town_d := p.distance_to(layout.town)
		if town_d < (420.0 if zi == start else 700.0):
			continue
		if zi == start and town_d > 1100.0:
			continue
		var ok := true
		for d in layout.dens:
			if p.distance_to(d["pos"]) < 300.0:
				ok = false
				break
		for s in layout.sites:
			if ok and p.distance_to(s["pos"]) < 320.0:
				ok = false
		for l in links:
			if ok and l.has("pos") and p.distance_to(l["pos"]) < 300.0:
				ok = false
		if not ok:
			continue
		var score := r.randf() * 300.0 + (p.distance_to(entry) if entry != Vector2.INF else 0.0)
		if score > best_score:
			best_score = score
			best = p
	return best


const NAME_ADJ: Array[String] = ["Grey", "Hollow", "Black", "Raven", "Ash", "Thorn", "Mist", "Old", "Cold", "Red", "Wolf",
	"Crow", "Briar", "Iron", "Elder", "Sorrow", "Withered", "Silent", "Long", "Bitter", "Pale", "Gloom", "Rook", "Weeping"]
const NAME_NOUN := {
	"meadow": ["Fields", "Meadows", "Vale", "Downs", "Leas", "Commons"],
	"forest": ["Wood", "Weald", "Thicket", "Holt", "Forest", "Greenwood"],
	"mountain": ["Crags", "Heights", "Tors", "Peaks", "Scarps", "Ridge"],
	"graveyard": ["Barrows", "Graves", "Tombs", "Bonefield", "Cairns", "Gallows"],
	"swamp": ["Fen", "Mire", "Marsh", "Bog", "Sumps", "Mere"],
}


## Player-facing zone names ("the Ash Fen"), unique per map; the template may set its own.
func _names(r: RandomNumberGenerator) -> void:
	var used := {}
	for z in zones:
		if z.has("name"):
			used[z["name"]] = true
			continue
		if str(z["type"]) == "start":
			z["name"] = "Your Lands"
			continue
		var nouns: Array = NAME_NOUN.get(str(z["biome"]), NAME_NOUN["meadow"])
		for t in 20:
			var nm := "the %s %s" % [NAME_ADJ[r.randi_range(0, NAME_ADJ.size() - 1)], nouns[r.randi_range(0, nouns.size() - 1)]]
			if not used.has(nm):
				used[nm] = true
				z["name"] = nm
				break


# --- Routes ---------------------------------------------------------------------------------

## Invisible corridors (data.paths) from the castle to every lair and through every gate, and
## visible roads through the "road" gates (never to a lair).
func _routes() -> void:
	var width := 130.0
	var n_paths := 0
	for di in layout.dens.size():
		var d: Dictionary = layout.dens[di]
		var pts := route(layout.town, d["pos"])
		if pts.is_empty():
			errors.append("no route to lair %s in %s" % [d.get("name", ""), d.get("zone", "")])
			continue
		_add_path(pts, width)
		n_paths += 1
	# Every zone's heart is reachable too (zones without lairs: treasure lands, junctions).
	# Campaign layouts are left as they were tuned (their zones are reached through lairs).
	var campaign := ResourceLoader.exists(CAMPAIGN_DIR + layout.map_id + ".gd")
	for z in zones:
		if not campaign and (z["dens"] as Array).is_empty() and z.has("core") and z != zones[start]:
			var pts := route(layout.town, z["core"])
			if not pts.is_empty():
				_add_path(pts, width)
	for l in links:
		if not l.has("pos"):
			errors.append("no gate for %s-%s" % [zones[l["a"]]["id"], zones[l["b"]]["id"]])
			continue
		var g: Vector2 = l["pos"]
		var dir: Vector2 = l["dir"]
		# Into the deeper side of the gate.
		var deep := int(l["b"]) if int(zones[l["b"]]["depth"]) >= int(zones[l["a"]]["depth"]) else int(l["a"])
		var into := dir if deep == int(l["b"]) else -dir
		var far_side := g + into * 280.0
		var pts := route(layout.town, far_side)
		if pts.is_empty():
			errors.append("no route through gate %s-%s" % [zones[l["a"]]["id"], zones[l["b"]]["id"]])
			continue
		_add_path(pts, width)
		n_paths += 1
		if bool(l.get("road", false)):
			_add_road(pts)
	stats["paths"] = n_paths


func _add_path(pts: PackedVector2Array, width: float) -> void:
	for k in pts.size() - 1:
		kit.keep_path_open(pts[k], pts[k + 1], width)


## A road along a route, stopped well short of any lair.
func _add_road(pts: PackedVector2Array) -> void:
	var out := PackedVector2Array()
	var start_p := pts[0]
	for k in pts.size():
		var p := pts[k]
		var near_den := false
		for d in layout.dens:
			if p.distance_to(d["pos"]) < 520.0:
				near_den = true
		if near_den:
			break
		out.append(p)
	if out.size() < 2:
		return
	# Leave the castle from its yard edge, not its middle.
	var first := start_p + (out[1] - start_p).normalized() * 110.0
	out[0] = first
	layout.roads.append({"points": out, "width": 42.0})
	for k in out.size() - 1:
		kit.keep_clear_line(out[k], out[k + 1], 42.0 + 28.0)


# --- Decor by zone biome --------------------------------------------------------------------

## Per biome: forests per Mpx^2 [min, max] and radius range, rock clusters, cliffs, ponds, ruins,
## mud/dirt/meadow patches (per Mpx^2).
const DECOR := {
	"meadow": {"forests": [0.6, 1.1], "forest_r": [150.0, 260.0], "rocks": 0.35, "cliffs": 0.0, "ponds": 0.15, "ruins": 0.08, "patches": 1.0, "mud": 0.0},
	"forest": {"forests": [1.6, 2.4], "forest_r": [170.0, 300.0], "rocks": 0.25, "cliffs": 0.0, "ponds": 0.1, "ruins": 0.08, "patches": 0.4, "mud": 0.0},
	"mountain": {"forests": [0.35, 0.6], "forest_r": [130.0, 210.0], "rocks": 1.1, "cliffs": 0.9, "ponds": 0.0, "ruins": 0.12, "patches": 0.5, "mud": 0.0},
	"graveyard": {"forests": [0.5, 0.8], "forest_r": [130.0, 220.0], "rocks": 0.3, "cliffs": 0.0, "ponds": 0.05, "ruins": 0.35, "patches": 0.6, "mud": 0.0},
	"swamp": {"forests": [0.45, 0.8], "forest_r": [130.0, 220.0], "rocks": 0.1, "cliffs": 0.0, "ponds": 0.7, "ruins": 0.08, "patches": 0.3, "mud": 1.0},
}


func _decor() -> void:
	var r := kit.rng
	var n_forests := 0
	for zi in zones.size():
		var z := zones[zi]
		var dc: Dictionary = DECOR.get(str(z["biome"]), DECOR["meadow"])
		var mpx := float(z["area"]) / 1000000.0
		var cells := PackedInt32Array()
		for i in zone_cells[zi]:
			if edge_d[i] >= 120.0:
				cells.append(i)
		if cells.is_empty():
			continue
		var pick := func(min_depth: float) -> Vector2:
			for _t in 12:
				var c := cells[r.randi_range(0, cells.size() - 1)]
				if edge_d[c] >= min_depth:
					return cell_center(c) + Vector2(r.randf_range(-30, 30), r.randf_range(-30, 30))
			return Vector2.INF
		var nf := int(round(r.randf_range(float(dc["forests"][0]), float(dc["forests"][1])) * mpx))
		if zi == start:
			nf = int(nf * 0.6)
		for k in nf:
			for _try in 10:
				var rad := r.randf_range(float(dc["forest_r"][0]), float(dc["forest_r"][1]))
				var c: Vector2 = pick.call(rad * 0.5)
				if c != Vector2.INF and _area_free(c, rad * 1.3):
					layout.forests.append({"center": c, "radius": rad})
					kit._add_blocker(c, rad * 0.8)
					n_forests += 1
					break
		for k in int(round(float(dc["rocks"]) * mpx * r.randf_range(0.7, 1.3))):
			var c: Vector2 = pick.call(140.0)
			if c != Vector2.INF:
				kit.cluster(c, 110.0, r.randi_range(3, 6), ["rock"])
		for k in int(round(float(dc["cliffs"]) * mpx * r.randf_range(0.7, 1.3))):
			var c: Vector2 = pick.call(180.0)
			if c != Vector2.INF:
				kit.cluster(c, 150.0, r.randi_range(3, 6), ["cliff", "cliff", "rock"])
		for k in int(round(float(dc["ponds"]) * mpx * r.randf_range(0.6, 1.4))):
			var c: Vector2 = pick.call(160.0)
			if c != Vector2.INF:
				kit.add("pond", c)
		for k in int(round(float(dc["ruins"]) * mpx * r.randf_range(0.5, 1.5) + r.randf() * 0.5)):
			var c: Vector2 = pick.call(160.0)
			if c != Vector2.INF:
				kit.add("ruins", c)
		for k in int(round(float(dc["patches"]) * mpx * r.randf_range(0.6, 1.4))):
			var c: Vector2 = pick.call(120.0)
			if c != Vector2.INF:
				kit.patch(c, Vector2(r.randf_range(240, 480), r.randf_range(240, 480)), "dirt" if r.randf() < 0.25 else "meadow")
		for k in int(round(float(dc["mud"]) * mpx * r.randf_range(0.6, 1.4))):
			var c: Vector2 = pick.call(140.0)
			if c != Vector2.INF:
				kit.patch(c, Vector2(r.randf_range(300, 520), r.randf_range(240, 420)), "mud")
		# Swamp lairs sit in mud with a pool or two (like the campaign swamps).
		for di: int in z["dens"]:
			var d: Dictionary = layout.dens[di]
			if str(d.get("lair", "")) == "swamp_lair":
				kit.patch(d["pos"], Vector2(560, 420), "mud")
			elif str(d.get("lair", "")) == "wyvern_roost":
				kit.cluster(d["pos"], 420.0, 8, ["cliff", "cliff", "rock"])
	stats["forests"] = n_forests
	kit.scatter("bush", 60)
	kit.scatter("flowers", 35)


## True if a circle is clear of the protected zones (castle, lairs, paths, roads, gates).
func _area_free(c: Vector2, radius: float) -> bool:
	for zc in kit._clear_circles:
		if c.distance_to(zc["center"]) < float(zc["radius"]) + radius:
			return false
	for l in kit._clear_lines:
		if MapGen._distance_to_segment(c, l["from"], l["to"]) < float(l["half"]) + radius:
			return false
	return true


## A random map's objectives (info "objectives", Scenario), from its lairs once the boss lairs
## are placed (MapFacts.apply_boss_lairs): XS/S destroy every lair; M and up destroy most of them
## (ceil(RANDOM_LAIR_SHARE x all)) and slay every boss.
const RANDOM_LAIR_SHARE := 0.8

static func random_objectives(layout: MapLayout) -> Array:
	var size := size_name(layout.size)
	var bosses: Array[String] = []
	for d: Dictionary in layout.dens:
		var boss := str((Config.LAIRS.get(str(d.get("lair", "lair")), {}) as Dictionary).get("boss", ""))
		if boss != "":
			bosses.append(boss)
	if size_step(size) < size_step("M"):
		return [{"id": "lairs", "kind": "destroy_lairs", "tag": "*", "text": "Destroy the lairs"}]
	var out: Array = [{"id": "lairs", "kind": "destroy_lairs", "tag": "*",
		"count": ceili(RANDOM_LAIR_SHARE * layout.dens.size()), "text": "Destroy most lairs"}]
	if not bosses.is_empty():
		out.append({"id": "bosses", "kind": "kill", "targets": bosses, "text": "Slay the bosses"})
	return out
