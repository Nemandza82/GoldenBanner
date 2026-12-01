class_name MapGen
extends RefCounted
## The map list and entry points (CAMPAIGN, map_info, generate_map: every layout comes from the
## zone generator, ZoneGen) plus the layout kit ZoneGen builds with: protected zones
## (keep_clear, keep_path_open), obstacles (add, cluster, scatter), rivers, patches, dens and
## finish() (port of the Roblox prototype's MapKit; the old per-map generate(kit) scripts are
## gone, the map scripts in scripts/maps/ keep only info()).

## World pixels per Roblox stud (a hero is ~5.5 studs / ~58 px tall; ~7 keeps map
## proportions: a 380-stud map is about as wide as our 2752 px world).
const STUD := 7.0
const OBSTACLE_GAP := 1.5 * STUD
## Free radius around each den.
const DEN_CLEARANCE := 26.0 * STUD
## Footprint radius per obstacle kind.
const OBSTACLE_RADIUS := {
	"tree": 3.0 * STUD, "pine": 3.0 * STUD, "rock": 4.0 * STUD, "cliff": 6.0 * STUD,
	"ruins": 7.0 * STUD, "pond": 11.0 * STUD,
}
const THEME_NAMES: Array[String] = ["spring", "autumn", "summer", "winter"]
## Flower density per theme (none in winter).
const THEME_FLOWERS := {"spring": 1.0, "autumn": 0.3, "summer": 0.5, "winter": 0.0}
## Reference map size: counts, den distances and road lengths in map scripts are written for
## this size and scaled to the actual map (counts by area, distances by width).
const BASE_SIZE := Vector2(2752, 1536)
## The campaign: map ids in order (scripts/maps/<id>.gd).
const CAMPAIGN: Array[String] = ["green_valley", "howling_hills", "spider_woods", "troll_bridge",
	"gallows_hill", "wolfvale", "stonebridge", "kings_rest"]

var rng := RandomNumberGenerator.new()
var layout := MapLayout.new()
## Anything the map wants to keep (copied to layout.data).
var data: Dictionary = {}
var _half: Vector2
## Map area / BASE_SIZE area (scales feature counts) and width / BASE_SIZE width (distances).
var area_scale: float = 1.0
var length_scale: float = 1.0
var _castle: Vector2 = Vector2.ZERO
var _used_corners: Dictionary = {}
var _clear_circles: Array[Dictionary] = []
var _clear_lines: Array[Dictionary] = []
## Everything that blocks placement: {pos, radius} (obstacles and ponds).
var _blockers: Array[Dictionary] = []
## Spatial hash over _blockers (big maps place tens of thousands; a linear scan per placement
## made layout generation quadratic): bucket -> Array of _blockers indices.
const _BUCKET := 128.0
var _bgrid: Dictionary = {}
var _bmax_r: float = 0.0


## themes: allowed theme names (empty = any).
func _init(seed_value: int, map_size: Vector2, themes: Array = []) -> void:
	rng.seed = seed_value
	layout.seed = seed_value
	layout.size = map_size
	_half = map_size / 2.0
	area_scale = (map_size.x * map_size.y) / (BASE_SIZE.x * BASE_SIZE.y)
	length_scale = map_size.x / BASE_SIZE.x
	var names: Array = themes if not themes.is_empty() else THEME_NAMES
	layout.theme = pick(names)
	data["decor"] = []
	data["paths"] = []


## Builds the layout of map `map_id` with `seed_value`. size: override (skirmish), or the
## map's own info "size", or BASE_SIZE.
static func generate_map(map_id: String, seed_value: int, size: Vector2 = Vector2.ZERO) -> MapLayout:
	# Zone maps (Phase 3): "zone:<template id>" (scripts/mapgen/templates/).
	if map_id.begins_with("zone:"):
		var tpl := ZoneTemplate.load_template(map_id.trim_prefix("zone:"))
		if size == Vector2.ZERO:
			size = ZoneGen.default_size(tpl)
		return ZoneGen.generate(tpl, seed_value, size, {"map_id": map_id})
	# Campaign maps built by the zone generator (Phase 3): scripts/mapgen/campaign/<map id>.gd
	# holds the layout side (template(), optional touch(layout)); the map script keeps info().
	var zl := ZoneGen.campaign_layout(map_id, seed_value, size)
	if zl == null:
		push_error("MapGen: no zone layout for %s (scripts/mapgen/campaign/%s.gd)" % [map_id, map_id])
	return zl


static func map_script(map_id: String) -> GDScript:
	return load("res://scripts/maps/%s.gd" % map_id) as GDScript


## Map info (name, description, objective, starting gold, ...) of a map script.
static func map_info(map_id: String) -> Dictionary:
	if map_id.begins_with("zone:"):
		return ZoneGen.random_info(ZoneTemplate.load_template(map_id.trim_prefix("zone:")))
	return map_script(map_id).call("info")


## Studs to world pixels.
func u(studs: float) -> float:
	return studs * STUD


## A count range scaled by the map area (more land, more forests and rocks).
func area_range(r: Variant) -> int:
	return maxi(0, int(round(range_i(r) * area_scale)))


## Random whole number within [min, max] (or a plain number).
func range_i(r: Variant) -> int:
	if r is Array:
		return rng.randi_range(int(r[0]), int(r[1]))
	return int(r)


func pick(list: Array) -> Variant:
	return list[rng.randi_range(0, list.size() - 1)]


## A random point inside the map, at least `margin` from the edge.
func random_point(margin: float) -> Vector2:
	return Vector2(rng.randf_range(-_half.x + margin, _half.x - margin),
		rng.randf_range(-_half.y + margin, _half.y - margin))


# --- Castle and dens ---------------------------------------------------------------------

func castle(pos: Vector2) -> void:
	_castle = pos
	layout.town = pos


## Adds a den at `pos` (overrides: any den fields, e.g. kind, max_hp) and keeps it clear.
func den(pos: Vector2, overrides: Dictionary) -> Dictionary:
	var entry := overrides.duplicate()
	entry["pos"] = pos
	if not entry.has("kind"):
		entry["kind"] = "goblin"
	layout.dens.append(entry)
	keep_clear(pos, DEN_CLEARANCE)
	return entry


# --- Protected zones -------------------------------------------------------------------------

## Nothing is placed within `radius` of `center`.
func keep_clear(center: Vector2, radius: float) -> void:
	_clear_circles.append({"center": center, "radius": radius})


## Nothing is placed within width/2 of the segment a -> b.
func keep_clear_line(a: Vector2, b: Vector2, width: float) -> void:
	_clear_lines.append({"from": a, "to": b, "half": width / 2.0})


## An open corridor so heroes can always walk from `a` to `b`.
func keep_path_open(a: Vector2, b: Vector2, width: float) -> void:
	keep_clear_line(a, b, width)
	data["paths"].append({"from": a, "to": b, "width": width})


func is_clear(pos: Vector2, radius: float) -> bool:
	if absf(pos.x) > _half.x - radius - 3.0 or absf(pos.y) > _half.y - radius - 3.0:
		return false
	for z in _clear_circles:
		if pos.distance_to(z["center"]) < float(z["radius"]) + radius:
			return false
	for l in _clear_lines:
		if _distance_to_segment(pos, l["from"], l["to"]) < float(l["half"]) + radius:
			return false
	return not _blocked_near(pos, radius + OBSTACLE_GAP)


## Adds a placement blocker (and indexes it in the spatial hash).
func _add_blocker(pos: Vector2, radius: float) -> void:
	_blockers.append({"pos": pos, "radius": radius})
	_bmax_r = maxf(_bmax_r, radius)
	var key := Vector2i((pos / _BUCKET).floor())
	if not _bgrid.has(key):
		_bgrid[key] = []
	(_bgrid[key] as Array).append(_blockers.size() - 1)


## True if a blocker overlaps the circle `pos` with radius `extra` (+ the blocker's radius).
func _blocked_near(pos: Vector2, extra: float) -> bool:
	var reach := extra + _bmax_r
	var c0 := Vector2i(((pos - Vector2(reach, reach)) / _BUCKET).floor())
	var c1 := Vector2i(((pos + Vector2(reach, reach)) / _BUCKET).floor())
	for by in range(c0.y, c1.y + 1):
		for bx in range(c0.x, c1.x + 1):
			var bucket: Variant = _bgrid.get(Vector2i(bx, by))
			if bucket == null:
				continue
			for i: int in bucket:
				var o: Dictionary = _blockers[i]
				if pos.distance_to(o["pos"]) < float(o["radius"]) + extra:
					return true
	return false


static func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


# --- Obstacles ---------------------------------------------------------------------------------

## Adds one obstacle if the spot is free. "pond" becomes water.
func add(kind: String, pos: Vector2) -> bool:
	var r: float = OBSTACLE_RADIUS.get(kind, u(4))
	if not is_clear(pos, r):
		return false
	_add_blocker(pos, r)
	if kind == "pond":
		layout.water.append({"kind": "pond", "center": pos, "radius": r})
	else:
		layout.obstacles.append({"kind": kind, "pos": pos, "radius": r})
	return true


## Places up to `count` obstacles at random points within `radius` of `center`.
func cluster(center: Vector2, radius: float, count: int, kinds: Array = ["tree", "pine"]) -> int:
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 8:
		attempts += 1
		var angle := rng.randf_range(0, TAU)
		var dist := sqrt(rng.randf()) * radius # uniform over the disc
		if add(pick(kinds), center + Vector2(cos(angle), sin(angle)) * dist):
			placed += 1
	return placed


# --- Water (extension: the prototype faked rivers with a line of ponds) ---------------------

## A river along `points`; bridges are added where roads and den paths cross it.
func river(points: PackedVector2Array, width: float) -> void:
	layout.water.append({"kind": "river", "points": points, "width": width})
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var steps := int(a.distance_to(b) / (width * 0.5)) + 1
		for s in steps + 1:
			_add_blocker(a.lerp(b, float(s) / steps), width * 0.5)


# --- Decoration --------------------------------------------------------------------------------


## A flat patch of ground: "meadow", "dirt" or "mud".
func patch(center: Vector2, size: Vector2, material: String) -> void:
	layout.patches.append({"center": center, "radius": (size.x + size.y) / 4.0, "material": material})


## Visual-only decoration (layout.data["decor"]): "bush", "flowers", ...
func decorate(kind: String, pos: Vector2, scale: float = 1.0) -> void:
	data["decor"].append({"kind": kind, "pos": pos, "scale": scale})


## Scatters decorations of `kind` across the map, avoiding obstacles. Flowers scale with the theme.
func scatter(kind: String, count: int) -> void:
	count = int(round(count * area_scale))
	if kind == "flowers":
		count = int(count * float(THEME_FLOWERS.get(layout.theme, 1.0)))
	for _i in count:
		var pos := random_point(u(6))
		if not _blocked_near(pos, u(1)):
			decorate(kind, pos, rng.randf_range(0.7, 1.3))


# --- Result ---------------------------------------------------------------------------------------

## Finishes the layout: bridges where roads / den paths cross rivers, protected build radius.
func finish() -> MapLayout:
	var crossings: Array[Dictionary] = []
	for r in layout.roads:
		var pts: PackedVector2Array = r["points"]
		for i in pts.size() - 1:
			crossings.append({"from": pts[i], "to": pts[i + 1]})
	for p in data["paths"]:
		crossings.append({"from": p["from"], "to": p["to"]})
	for w in layout.water:
		if w["kind"] != "river":
			continue
		var pts: PackedVector2Array = w["points"]
		for i in pts.size() - 1:
			for c in crossings:
				var hit: Variant = Geometry2D.segment_intersects_segment(pts[i], pts[i + 1], c["from"], c["to"])
				if hit == null:
					continue
				var pos: Vector2 = hit
				var dup := false
				for b in layout.bridges:
					if pos.distance_to(b["pos"]) < float(w["width"]) * 1.5:
						dup = true
				if not dup:
					var dir: Vector2 = (c["to"] - c["from"]).normalized()
					layout.bridges.append({"pos": pos, "dir": dir})
	layout.data = data
	return layout
