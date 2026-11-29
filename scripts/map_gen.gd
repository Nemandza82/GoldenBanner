class_name MapGen
extends RefCounted
## Builds map layouts (port of the Roblox prototype's MapKit). A map script's
## generate(kit) creates a fresh random layout every start from a seed.
##
## Generation order matters: place the castle and dens first, protect the build area and the
## paths to the dens (keep_clear / keep_path_open), then add features, forests and decoration.
## Everything placed later respects the protected zones, so the map is always playable.
##
##   static func generate(kit: MapGen) -> void:
##       kit.keep_clear(Vector2.ZERO, kit.u(78))
##       kit.place_dens([{"kind": "wolf", "max_hp": 300}], {"min_from_castle": kit.u(110)})
##       kit.random_forests([3, 5], [kit.u(22), kit.u(42)])
##       kit.scatter("bush", 40)
##
## Ranges like [2, 4] mean "a random whole number from 2 to 4". Map scripts keep the
## prototype's numbers in studs and convert them with u() (1 stud = STUD world pixels).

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
const DEN_NAMES := {
	"wolf": "Wolf Den", "goblin": "Goblin Den", "spider": "Spider Nest", "bandit": "Bandit Camp",
	"goblin_shaman": "Shaman Hut", "troll": "Troll Cave",
}
## Reference map size: counts, den distances and road lengths in map scripts are written for
## this size and scaled to the actual map (counts by area, distances by width).
const BASE_SIZE := Vector2(2752, 1536)
## Skirmish maps pick a random size between these (16:9-ish, multiples of 32).
const SKIRMISH_MIN := Vector2(2752, 1536)
const SKIRMISH_MAX := Vector2(3840, 2160)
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
	if zl != null:
		return zl
	var script := map_script(map_id)
	var info: Dictionary = script.call("info")
	if size == Vector2.ZERO:
		size = info.get("size", BASE_SIZE)
	var kit := MapGen.new(seed_value, size, info.get("themes", []))
	kit.layout.map_id = map_id
	script.call("generate", kit)
	return kit.finish()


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


## A random skirmish size (16:9-ish, multiple of 32) for a seed.
static func skirmish_size(seed_value: int) -> Vector2:
	var t := float(seed_value % 1000) / 999.0
	var s := SKIRMISH_MIN.lerp(SKIRMISH_MAX, t)
	return (s / 32.0).round() * 32.0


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


## Picks a spot for a den (or anything important) under constraints. opts:
##   region "corner" (a not-yet-used corner) | "edge" | "ring" | "any" (default "any")
##   min_from_castle / max_from_castle, min_from_dens (default u(120)),
##   margin from the map edge (default u(30)), spread from the exact corner (default u(40)).
func pick_spot(opts: Dictionary) -> Vector2:
	var region: String = opts.get("region", "any")
	var margin: float = opts.get("margin", u(30))
	var min_castle: float = opts.get("min_from_castle", 0.0)
	var max_castle: float = opts.get("max_from_castle", INF)
	var min_dens: float = opts.get("min_from_dens", u(120))
	var spread: float = opts.get("spread", u(40))
	var hx := _half.x - margin
	var hy := _half.y - margin
	var corners := [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]
	var best := Vector2.ZERO
	var best_score := -INF
	# Try the full constraints first, then relax them a little at a time.
	for attempt in 180:
		if attempt == 60 or attempt == 120:
			min_castle *= 0.85
			min_dens *= 0.85
		var pos: Vector2
		var corner := -1
		if region == "corner":
			var free: Array = []
			for c in 4:
				if not _used_corners.has(c):
					free.append(c)
			corner = pick(free) if not free.is_empty() else rng.randi_range(0, 3)
			var cv: Vector2 = corners[corner]
			pos = Vector2(cv.x * (hx - rng.randf_range(0, spread)), cv.y * (hy - rng.randf_range(0, spread)))
		elif region == "edge":
			var t := rng.randf_range(-1, 1)
			match rng.randi_range(1, 4):
				1: pos = Vector2(t * hx, -hy)
				2: pos = Vector2(t * hx, hy)
				3: pos = Vector2(-hx, t * hy)
				_: pos = Vector2(hx, t * hy)
		elif region == "ring":
			var angle := rng.randf_range(0, TAU)
			# Our world is wider than tall (the prototype's maps were square): allow the long axis.
			var dist := rng.randf_range(min_castle, maxf(min_castle, minf(max_castle, maxf(hx, hy))))
			pos = _castle + Vector2(cos(angle), sin(angle)) * dist
			pos = pos.clamp(-Vector2(hx, hy), Vector2(hx, hy))
		else:
			pos = random_point(margin)

		var from_castle := pos.distance_to(_castle)
		var nearest_den := INF
		for d in layout.dens:
			nearest_den = minf(nearest_den, pos.distance_to(d["pos"]))
		if from_castle >= min_castle and from_castle <= max_castle and nearest_den >= min_dens:
			if corner >= 0:
				_used_corners[corner] = true
			return pos
		# Keep the least-bad candidate in case nothing satisfies every rule.
		var score := minf(from_castle - min_castle, nearest_den - min_dens)
		if score > best_score:
			best = pos
			best_score = score
	push_warning("[MapGen] pick_spot couldn't satisfy all constraints, using the closest match")
	return best


## Adds a den at `pos` (overrides: any den fields, e.g. kind, max_hp) and keeps it clear.
func den(pos: Vector2, overrides: Dictionary) -> Dictionary:
	var entry := overrides.duplicate()
	entry["pos"] = pos
	if not entry.has("kind"):
		entry["kind"] = "goblin"
	layout.dens.append(entry)
	keep_clear(pos, DEN_CLEARANCE)
	return entry


## Places several dens and keeps an open path from the castle to each. Dens go into free
## corners first, the rest on a ring far enough from the castle and each other.
##   specs: den overrides, e.g. [{"kind": "wolf", "max_level": 2}]
##   opts: min_from_castle (default u(120)), min_from_dens (default u(90)),
##         path_width (default u(20)), first_spawn (default 10 s after the peaceful time)
func place_dens(specs: Array, opts: Dictionary = {}) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for spec: Dictionary in specs:
		var pos := pick_spot({
			"region": "corner" if _used_corners.size() < 4 else "ring",
			"min_from_castle": float(opts.get("min_from_castle", u(120))) * length_scale,
			"min_from_dens": float(opts.get("min_from_dens", u(90))) * length_scale,
		})
		var o := spec.duplicate()
		var kind: String = o.get("kind", "goblin")
		o["kind"] = kind
		if not o.has("name"):
			# A lair type's own name (Sacred Grove, Swamp, ...), else the den kind's.
			var lair := str(o.get("lair", "lair"))
			o["name"] = Config.LAIRS[lair]["name"] if lair != "lair" and Config.LAIRS.has(lair) else DEN_NAMES.get(kind, "Monster Lair")
		# Staggered by a few seconds only, so pressure comes from several sides at once.
		if not o.has("first_spawn_delay"):
			o["first_spawn_delay"] = float(opts.get("first_spawn", 10.0)) + rng.randf_range(0, 8)
		den(pos, o)
		keep_path_open(_castle, pos, opts.get("path_width", u(20)))
		out.append(pos)
	return out


## Gives the first `count` den entries (in the order they were listed) the spots farthest
## from the castle, e.g. the den a boss lair will replace (main.gd replaces the farthest) or a
## lair that should guard a far corner. Only the entries move; spots and paths stay.
func farthest_to_first(count: int) -> void:
	var spots: Array[Vector2] = []
	for d: Dictionary in layout.dens:
		spots.append(d["pos"])
	var sorted := spots.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(_castle) > b.distance_to(_castle))
	var far: Array = sorted.slice(0, count)
	var rest: Array[Vector2] = []
	for p in spots:
		if not far.has(p):
			rest.append(p)
	for i in layout.dens.size():
		layout.dens[i]["pos"] = far[i] if i < far.size() else rest[i - far.size()]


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


func forest(center: Vector2, radius: float, count: int) -> void:
	layout.forests.append({"center": center, "radius": radius})
	cluster(center, radius, count, ["tree", "tree", "pine"])
	# Undergrowth around the edge of the forest.
	for _i in count / 2:
		var angle := rng.randf_range(0, TAU)
		var dist := radius + rng.randf_range(-u(4), u(8))
		decorate("bush", center + Vector2(cos(angle), sin(angle)) * dist)


## Evenly spaced obstacles from `a` to `b` (e.g. a tree line), skipping blocked spots.
func line(kind: String, a: Vector2, b: Vector2, count: int) -> void:
	for i in count:
		var t := float(i) / (count - 1) if count > 1 else 0.0
		add(kind, a.lerp(b, t))


## `count` forests of random size at random free spots.
func random_forests(count_range: Variant, radius_range: Array) -> void:
	for _i in area_range(count_range):
		for _try in 20:
			var radius := rng.randf_range(radius_range[0], radius_range[1])
			var center := random_point(radius * 0.6)
			# The forest's middle must be free; its trees still avoid protected zones individually.
			if is_clear(center, radius * 0.4):
				forest(center, radius, int(radius / STUD * 0.8))
				break


## `count` single obstacles of `kind` at random free spots.
func scatter_obstacles(kind: String, count_range: Variant) -> void:
	for _i in area_range(count_range):
		for _try in 30:
			if add(kind, random_point(u(20))):
				break


## `cluster_range` clusters of `per_cluster` obstacles of `kind` (e.g. rock fields).
func scatter_clusters(kind: String, cluster_range: Variant, per_cluster: Variant) -> void:
	for _i in area_range(cluster_range):
		cluster(random_point(u(25)), u(16), range_i(per_cluster), [kind])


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

## A dirt road (also keeps the road clear of obstacles).
func road(a: Vector2, b: Vector2, width: float = 6.0 * STUD) -> void:
	layout.roads.append({"points": PackedVector2Array([a, b]), "width": width})
	keep_clear_line(a, b, width + u(4))


## Roads leading out of the castle in random directions (they don't give away the dens).
func random_roads(count_range: Variant) -> void:
	var count := range_i(count_range)
	var start := rng.randf_range(0, TAU)
	for i in count:
		var angle := start + i * (TAU / count) + rng.randf_range(-0.4, 0.4)
		var dir := Vector2(cos(angle), sin(angle))
		var length := rng.randf_range(u(60), u(110)) * length_scale
		road(_castle + dir * u(15), _castle + dir * length, pick([u(5), u(6)]))


## A flat patch of ground: "meadow", "dirt" or "mud".
func patch(center: Vector2, size: Vector2, material: String) -> void:
	layout.patches.append({"center": center, "radius": (size.x + size.y) / 4.0, "material": material})


func random_patches(count_range: Variant) -> void:
	for _i in area_range(count_range):
		var size := Vector2(rng.randf_range(u(35), u(70)), rng.randf_range(u(35), u(70)))
		var material := "dirt" if rng.randf() < 0.25 else "meadow"
		patch(random_point(u(30)), size, material)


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
