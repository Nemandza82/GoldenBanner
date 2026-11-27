class_name Terrain
extends RefCounted
## Runtime terrain engine (1 px art standard, docs/ART-STANDARD.md).
## Turns a MapLayout into:
##  - a ground layer: coarse material id map (CELL px per cell) rendered by terrain.gdshader
##    with seamless 256x256 material tiles,
##  - props: trees, cliffs, rocks, ruins (y-sorted with units, CastShadow shadows), bridges and
##    decals (ground level),
##  - the navigation mask (nav_mask(), WorldMap feeds it to Game), built from the same data.
## Everything is deterministic for a given layout.seed.
## Rules (user decisions): no paved town square (trampled earth + worn grass + small paths);
## no visible roads or trails to dens (dens are found by exploring); den clearings, the town
## area, roads and bridges stay free of tall props.

## Material ids = tile order in assets/terrain/tiles/atlas.png (tools/art/export_tiles.py).
enum Mat { GRASS, FLOWERS, FOREST, DIRT, COBBLE, MUD, WATER, COBBLE_RIM, COBBLE_WORN, WORN_LIGHT, WORN_HEAVY }

const CELL := 4
## Ground chunk size in cells (64 cells = 256 world px) and the id border each chunk keeps
## around itself for the shader's jittered lookup (max jitter ~18 px < APRON * CELL).
const CHUNK_CELLS := 64
const APRON := 8
const NAV_CELL := 16
const ATLAS := preload("res://assets/terrain/tiles/atlas.png")
const SHADER := preload("res://scripts/terrain.gdshader")
const PROPS_DIR := "res://assets/terrain/props/"
## Z layers (units are at 0, y-sorted; CastShadow layer is at -13).
const Z_GROUND := -20
const Z_DECAL := -15
const Z_BRIDGE := -14
## Forest ring depth along the map edges (world px) and its noisy variation.
const BORDER_DEPTH := 150.0
const BORDER_VAR := 110.0
## Clearing around every den (den sprite + approach): no forest, no tall props.
const DEN_CLEAR := Vector2(230, 150)
## Shadow settings for props (see CastShadow).
const PROP_SHADOW := {"static": true}

var layout: MapLayout
var rect: Rect2
var w: int = 0
var h: int = 0
var ids := PackedByteArray()
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
## category -> Array of Texture2D (from assets/terrain/props/props.json)
var catalog: Dictionary = {}
## Nav footprints of solid props: {pos: Vector2, half: Vector2}
var solids: Array[Dictionary] = []
var _decals: Node2D
## Ground chunks: {"own": Rect2i cells drawn, "box": Rect2i cells in its id texture, "tex"}.
var _chunks: Array[Dictionary] = []


func _init(l: MapLayout) -> void:
	layout = l
	rect = l.rect()
	w = int(ceilf(rect.size.x / CELL))
	h = int(ceilf(rect.size.y / CELL))
	rng.seed = l.seed
	noise.seed = l.seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.008
	_load_catalog()


func build(root: Node2D) -> void:
	_rasterize()
	root.add_child(_ground())
	_decals = Node2D.new()
	_decals.name = "TerrainDecals"
	_decals.z_index = Z_DECAL
	root.add_child(_decals)
	CastShadow.set_root(root)
	_place_props(root)


## Runtime: tramples the ground around `pos` (e.g. when a building is placed there).
func wear_ground(pos: Vector2, radius: float) -> void:
	var center := pos + Vector2(0, radius * 0.15)
	var radii := Vector2(radius, radius * 0.6)
	_paint_trampled(center, radii)
	_refresh_chunks(_cells_in(Rect2(center - radii * 1.1, radii * 2.2)))


# --- Material id map --------------------------------------------------------------

func mat_at(p: Vector2) -> int:
	var c := Vector2i(((p - rect.position) / CELL).floor())
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
		return Mat.FOREST
	return ids[c.y * w + c.x]


func _cell_center(x: int, y: int) -> Vector2:
	return rect.position + Vector2(x + 0.5, y + 0.5) * CELL


func _cells_in(r: Rect2) -> Rect2i:
	var a := Vector2i(((r.position - rect.position) / CELL).floor()).clamp(Vector2i.ZERO, Vector2i(w, h))
	var b := Vector2i(((r.end - rect.position) / CELL).ceil()).clamp(Vector2i.ZERO, Vector2i(w, h))
	return Rect2i(a, b - a)


## Paints `m` into every cell whose center lies inside an ellipse with a noisy edge.
func _paint_ellipse(center: Vector2, radii: Vector2, m: int, wobble: float = 0.22, only: int = -1) -> void:
	var box := _cells_in(Rect2(center - radii * (1.0 + wobble), radii * 2.0 * (1.0 + wobble)))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var p := _cell_center(x, y)
			var d := ((p - center) / radii).length()
			if d < 1.0 + noise.get_noise_2dv(p) * wobble:
				var i := y * w + x
				if only < 0 or ids[i] == only:
					ids[i] = m


## Paints `m` along a polyline of the given width (noisy edge of +-`wobble` px).
func _paint_line(points: PackedVector2Array, width: float, m: int, wobble: float = 4.0, only: int = -1, freq: float = 3.0) -> void:
	var half := width * 0.5
	for k in range(points.size() - 1):
		var a := points[k]
		var b := points[k + 1]
		var box := _cells_in(Rect2(a, Vector2.ZERO).expand(b).grow(half + wobble))
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var p := _cell_center(x, y)
				var q := Geometry2D.get_closest_point_to_segment(p, a, b)
				if p.distance_to(q) < half + noise.get_noise_2dv(p * freq) * wobble:
					var i := y * w + x
					if only < 0 or ids[i] == only:
						ids[i] = m


## Worn ground around a building / the town: one soft ellipse grading from worn grass at the
## rim through heavily worn grass to packed dirt at the core (dithered mix tiles, no blobs).
## Only upgrades the wear (grass -> worn -> dirt), never paints over water, mud or forest.
func _paint_trampled(center: Vector2, radii: Vector2) -> void:
	var box := _cells_in(Rect2(center - radii * 1.1, radii * 2.2))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var p := _cell_center(x, y)
			var d := ((p - center) / radii).length() + noise.get_noise_2dv(p * 0.8) * 0.08
			if d >= 1.0:
				continue
			var want := Mat.WORN_LIGHT
			if d < 0.5:
				want = Mat.DIRT
			elif d < 0.75:
				want = Mat.WORN_HEAVY
			var i := y * w + x
			var cur := ids[i]
			if _wear_rank(cur) >= 0 and _wear_rank(want) > _wear_rank(cur):
				ids[i] = want


## Wear order for _paint_trampled; -1 = never overwritten.
func _wear_rank(m: int) -> int:
	match m:
		Mat.GRASS, Mat.FLOWERS:
			return 0
		Mat.WORN_LIGHT:
			return 1
		Mat.WORN_HEAVY:
			return 2
		Mat.DIRT:
			return 3
	return -1


## A gently winding polyline from a to b (deterministic per layout seed).
func _wobbly(a: Vector2, b: Vector2, amount: float = 40.0) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var n := (b - a).orthogonal().normalized()
	var segs := maxi(2, int(a.distance_to(b) / 90.0))
	for i in range(1, segs):
		var t := float(i) / segs
		pts.append(a.lerp(b, t) + n * noise.get_noise_2dv(a.lerp(b, t) * 0.5) * amount)
	pts.append(b)
	return pts


func _town_clear() -> Vector2:
	var r := layout.build_radius + 60.0
	return Vector2(r, r * Config.BUILD_ELLIPSE_Y)


func _rasterize() -> void:
	ids.resize(w * h)
	ids.fill(Mat.GRASS)
	if layout.forest_border:
		var reach := BORDER_DEPTH + BORDER_VAR
		for y in h:
			for x in w:
				var p := _cell_center(x, y)
				var d := minf(minf(p.x - rect.position.x, rect.end.x - p.x), minf(p.y - rect.position.y, rect.end.y - p.y))
				if d > reach:
					continue
				var n := noise.get_noise_2d(p.x * 0.6, p.y * 0.6) * 0.7 + noise.get_noise_2d(p.x * 2.5, p.y * 2.5) * 0.3
				if d < BORDER_DEPTH + n * BORDER_VAR:
					ids[y * w + x] = Mat.FOREST
	for f in layout.forests:
		var r: float = f.radius
		_paint_ellipse(f.center, Vector2(r, r * 0.8), Mat.FOREST, 0.3)
	# Clearings: dens and the build area never sit in forest. (Corridors to dens stay forest
	# visually; they are opened in the nav mask only, so dens are not given away.)
	for den in layout.dens:
		_paint_ellipse(den.pos, DEN_CLEAR, Mat.GRASS, 0.2, Mat.FOREST)
	_paint_ellipse(layout.town, _town_clear(), Mat.GRASS, 0.1, Mat.FOREST)
	for pt in layout.patches:
		var pr: float = pt.radius
		match String(pt.material):
			"dirt":
				# Worn ground fading out (grass -> worn grass -> packed dirt), never a flat plate.
				_paint_trampled(pt.center, Vector2(pr, pr * 0.62))
			"mud":
				_paint_ellipse(pt.center, Vector2(pr, pr * 0.7), Mat.MUD, 0.3)
			_:
				_paint_ellipse(pt.center, Vector2(pr, pr * 0.7), Mat.GRASS, 0.3)
	# Small bare-earth spots break up big meadows (not near town: that reads as mess).
	for i in int(rect.size.x * rect.size.y / 380000.0) + 3:
		var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if ((c - layout.town) / (_town_clear() * 1.4)).length() < 1.0:
			continue
		var r := rng.randf_range(24.0, 52.0)
		_paint_trampled(c, Vector2(r, r * 0.65))
	for road in layout.roads:
		_paint_line(road.points, float(road.width), Mat.DIRT, 4.0)
	# Roads run onto both bridge ends.
	for b in layout.bridges:
		var bd: Vector2 = (b.dir as Vector2).normalized()
		_paint_line(PackedVector2Array([b.pos - bd * 125.0, b.pos + bd * 125.0]), 36.0, Mat.DIRT, 3.0)
	# Town: worn ground around the castle (more in front of its door) and clean narrow paths
	# out to where the roads start. Buildings placed later wear their own spot (wear_ground).
	_paint_trampled(layout.town + Vector2(0, 28), Vector2(185, 112))
	for road in layout.roads:
		var pts: PackedVector2Array = road.points
		if pts.size() > 0 and pts[0].distance_to(layout.town) < layout.build_radius * 1.6:
			_paint_line(_wobbly(layout.town + Vector2(0, 60), pts[0], 10.0), 10.0, Mat.DIRT, 1.5, -1, 2.0)
	for den in layout.dens:
		_paint_ellipse(den.pos, Vector2(125, 80), Mat.MUD, 0.25)
	# Wet earth banks first, then the water inside them (low-frequency wobble = irregular banks).
	for wt in layout.water:
		if wt.kind == "river":
			_paint_line(wt.points, float(wt.width) + 24.0, Mat.MUD, 10.0, -1, 1.2)
		else:
			var br: float = float(wt.radius) + 14.0
			_paint_ellipse(wt.center, Vector2(br, br * 0.7), Mat.MUD, 0.18)
	for wt in layout.water:
		if wt.kind == "river":
			_paint_line(wt.points, float(wt.width), Mat.WATER, 9.0, -1, 1.2)
		else:
			var wr: float = wt.radius
			_paint_ellipse(wt.center, Vector2(wr, wr * 0.7), Mat.WATER, 0.18)


## The ground is split into chunks (CHUNK_CELLS x CHUNK_CELLS cells, one Sprite2D each) so
## every chunk is its own canvas item: the GL Compatibility renderer lights one item with at
## most 8 lights (rendering/limits/opengl/max_lights_per_object), and a single map-wide sprite
## would leave town lights out. Each chunk has its own id texture with an APRON of cells
## around it, so the shader's jittered lookups never fall off the chunk (no seams); the
## shader works in global world pixels, so the look is identical to one big sprite.
func _ground() -> Node2D:
	var nz := FastNoiseLite.new()
	nz.seed = layout.seed + 11
	nz.frequency = 0.03
	var noise_tex := ImageTexture.create_from_image(nz.get_seamless_image(256, 256))
	var root := Node2D.new()
	root.name = "TerrainGround"
	root.z_index = Z_GROUND
	var full := Image.create_from_data(w, h, false, Image.FORMAT_R8, ids)
	_chunks.clear()
	for cy in range(0, h, CHUNK_CELLS):
		for cx in range(0, w, CHUNK_CELLS):
			var own := Rect2i(cx, cy, mini(CHUNK_CELLS, w - cx), mini(CHUNK_CELLS, h - cy))
			var box := own.grow(APRON).intersection(Rect2i(0, 0, w, h))
			var tex := ImageTexture.create_from_image(full.get_region(box))
			var mat := ShaderMaterial.new()
			mat.shader = SHADER
			mat.set_shader_parameter("ids", tex)
			mat.set_shader_parameter("atlas", ATLAS)
			mat.set_shader_parameter("noise", noise_tex)
			mat.set_shader_parameter("ids_origin", Vector2(box.position * CELL))
			mat.set_shader_parameter("ids_px", Vector2(box.size * CELL))
			mat.set_shader_parameter("n_mat", float(Mat.size()))
			var s := Sprite2D.new()
			s.name = "Chunk_%d_%d" % [cx / CHUNK_CELLS, cy / CHUNK_CELLS]
			s.texture = tex
			s.region_enabled = true
			s.region_rect = Rect2(own.position - box.position, own.size)
			s.centered = false
			s.position = rect.position + Vector2(own.position * CELL)
			s.scale = Vector2(CELL, CELL)
			s.material = mat
			root.add_child(s)
			_chunks.append({"own": own, "box": box, "tex": tex})
	return root


## Re-uploads the id textures of the chunks whose (apron) box overlaps `cells`.
func _refresh_chunks(cells: Rect2i) -> void:
	var full: Image = null
	for c: Dictionary in _chunks:
		var box: Rect2i = c.box
		if not box.intersects(cells):
			continue
		if full == null:
			full = Image.create_from_data(w, h, false, Image.FORMAT_R8, ids)
		(c.tex as ImageTexture).update(full.get_region(box))


# --- Props ------------------------------------------------------------------------

func _load_catalog() -> void:
	var f := FileAccess.open(PROPS_DIR + "props.json", FileAccess.READ)
	if f == null:
		push_error("Terrain: missing props.json")
		return
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	for cat: String in data:
		var list: Array[Texture2D] = []
		for n: String in data[cat]:
			list.append(load(PROPS_DIR + n + ".png") as Texture2D)
		catalog[cat] = list


func _pick(cat: String) -> Texture2D:
	var list: Array = catalog.get(cat, [])
	return null if list.is_empty() else list[rng.randi() % list.size()]


## The texture of `cat` whose width is closest to `width`.
func _pick_width(cat: String, width: float) -> Texture2D:
	var best: Texture2D = null
	for t: Texture2D in catalog.get(cat, []):
		if best == null or absf(t.get_width() - width) < absf(best.get_width() - width):
			best = t
	return best


## Sprite with its bottom-center at `pos` (y-sort anchor). Tall props get a CastShadow.
## `ground_y`: px from the sprite bottom up to the middle of its ground footprint (objects
## standing on a base plate: cliffs, ruins); the shadow is mirrored there and kept shorter.
func _sprite(parent: Node, tex: Texture2D, pos: Vector2, flip: bool = false, shadow: bool = false, ground_y: float = 0.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	s.position = pos.round()
	s.flip_h = flip
	parent.add_child(s)
	if shadow:
		var o := PROP_SHADOW.duplicate()
		if ground_y > 0.0:
			o["base_y"] = -ground_y
			o["length"] = 0.45
		CastShadow.attach(s, o)
	return s


## False inside the zones kept free of tall props: den clearings, the town area, along roads
## and around bridges.
func _is_clear(p: Vector2, margin: float = 0.0) -> bool:
	for den in layout.dens:
		if ((p - (den.pos as Vector2)) / (DEN_CLEAR + Vector2(margin, margin))).length() < 1.0:
			return false
	if ((p - layout.town) / (_town_clear() + Vector2(margin, margin))).length() < 1.0:
		return false
	for road in layout.roads:
		var pts: PackedVector2Array = road.points
		var keep := float(road.width) * 0.5 + 24.0 + margin
		for k in range(pts.size() - 1):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1])) < keep:
				return false
	for b in layout.bridges:
		if p.distance_to(b.pos) < 130.0 + margin:
			return false
	return true


func _tree_category() -> String:
	# Concept: mostly dark pines/spruces, rare autumn accents, a few dead trees.
	var r := rng.randf()
	var autumn := 0.09 if layout.theme == "autumn" else 0.04
	if r < autumn:
		return "autumn"
	if r < autumn + 0.05:
		return "dead"
	if r < autumn + 0.09:
		return "leafy"
	return "conifer"


func _place_props(root: Node2D) -> void:
	_place_forest(root)
	_place_obstacles(root)
	_place_bridges()
	_place_banks()
	_place_dens()
	_place_meadow(root)


func _place_forest(root: Node2D) -> void:
	var sx := 30.0
	var sy := 21.0
	var y := rect.position.y + sy * 0.5
	var row := 0
	while y < rect.end.y + 40.0:
		var x := rect.position.x + (sx * 0.5 if row % 2 == 1 else 0.0)
		while x < rect.end.x + sx:
			var p := Vector2(x + rng.randf_range(-11, 11), y + rng.randf_range(-7, 7))
			if mat_at(p) == Mat.FOREST and rng.randf() < 0.93 and _is_clear(p):
				var tex := _pick(_tree_category())
				# Thinner trees right at the forest edge so units read in front of them.
				var edge := mat_at(p + Vector2(0, 26)) != Mat.FOREST
				if not (edge and rng.randf() < 0.35):
					_sprite(root, tex, p, rng.randf() < 0.5, true)
			x += sx
		y += sy
		row += 1


func _place_obstacles(root: Node2D) -> void:
	for o in layout.obstacles:
		var pos: Vector2 = o.pos
		var r: float = o.radius
		if not _is_clear(pos, r * 0.5):
			continue
		var tex: Texture2D = null
		var kind := String(o.kind)
		match kind:
			"cliff":
				tex = _pick_width("cliff", r * 2.0)
			"rock":
				tex = _pick_width("cliff", r * 2.0) if r >= 48.0 else _pick_width("boulder", r * 2.0)
			"ruins":
				tex = _pick_width("ruins", r * 2.0)
			"tree":
				tex = _pick("conifer" if rng.randf() < 0.6 else _tree_category())
			"pine":
				tex = _pick("conifer")
			_:
				tex = _pick_width("boulder", r * 2.0)
		if tex == null:
			continue
		var tw := float(tex.get_width())
		if kind == "tree" or kind == "pine":
			_sprite(root, tex, pos, rng.randf() < 0.5, true)
			solids.append({"pos": pos, "half": Vector2(12, 8)})
			continue
		# Iso footprint: a diamond of the sprite's width, its bottom corner at the sprite bottom.
		var half := Vector2(tw * 0.5, tw * 0.25)
		if kind == "ruins":
			half = Vector2(tw * 0.42, tw * 0.2)
		_sprite(root, tex, pos + Vector2(0, half.y), rng.randf() < 0.5, true, half.y)
		solids.append({"pos": pos, "half": half * 0.9})


## Bridge sprite for a crossing direction: straight across (bridge_h), steep (bridge_v,
## drawn rising to the right) or diagonal (bridge_d, rising to the right); mirrored for the
## other lean.
func _place_bridges() -> void:
	for b in layout.bridges:
		var dir: Vector2 = (b.dir as Vector2).normalized()
		if dir.x < 0.0:
			dir = -dir
		var ang := rad_to_deg(atan2(dir.y, dir.x))  # -90 (up) .. 90 (down), right-pointing
		var cat := "bridge_d"
		if absf(ang) < 20.0:
			cat = "bridge_h"
		elif absf(ang) > 62.0:
			cat = "bridge_v"
		var tex := _pick(cat)
		if tex == null:
			tex = _pick("bridge_d")
		if tex == null:
			return
		var s := Sprite2D.new()
		s.texture = tex
		s.position = (b.pos as Vector2).round()
		s.flip_h = cat != "bridge_h" and ang > 0.0
		s.z_index = Z_BRIDGE - Z_DECAL
		_decals.add_child(s)


func _place_banks() -> void:
	for wt in layout.water:
		if wt.kind != "river":
			continue
		var pts: PackedVector2Array = wt.points
		var half: float = float(wt.width) * 0.5
		for k in range(pts.size() - 1):
			var a := pts[k]
			var b := pts[k + 1]
			var n := (b - a).normalized().orthogonal()
			var steps := int(a.distance_to(b) / 26.0)
			for i in steps:
				var c := a.lerp(b, (i + 0.5) / steps)
				for side in [-1.0, 1.0]:
					if rng.randf() > 0.4:
						continue
					var p: Vector2 = c + n * side * (half + rng.randf_range(8, 16))
					if _near_bridge(p, 80.0) or mat_at(p) == Mat.WATER:
						continue
					var r := rng.randf()
					if r < 0.3:
						_sprite(_decals, _pick("reeds"), p, rng.randf() < 0.5)
					elif r < 0.85:
						_sprite(_decals, _pick("bankrock" if r < 0.7 else "rock"), p, rng.randf() < 0.5)
					else:
						_sprite(root_of(_decals), _pick_width("boulder", 30.0), p, rng.randf() < 0.5, true)


func root_of(n: Node) -> Node:
	return n.get_parent()


func _near_bridge(p: Vector2, dist: float) -> bool:
	for b in layout.bridges:
		if p.distance_to(b.pos) < dist:
			return true
	return false


func _place_dens() -> void:
	for den in layout.dens:
		var c: Vector2 = den.pos
		for i in 9:
			var p := c + Vector2(rng.randf_range(-115, 115), rng.randf_range(-70, 70))
			if mat_at(p) != Mat.MUD or p.distance_to(c) < 55.0:
				continue
			var cat := "bones" if i < 4 else ("skull" if i < 7 else "rock")
			_sprite(_decals, _pick(cat), p, rng.randf() < 0.5)


func _free_meadow(p: Vector2, margin: float) -> bool:
	if mat_at(p) != Mat.GRASS:
		return false
	for d in [Vector2(margin, 0), Vector2(-margin, 0), Vector2(0, margin * 0.6), Vector2(0, -margin * 0.6)]:
		if mat_at(p + d) != Mat.GRASS:
			return false
	return true


## Meadow dressing in small groups (like the concept), not a uniform scatter.
const CLUSTERS := [
	["tuft", "tuft", "tuft", "flowers", "flowers"],
	["flowers", "flowers", "tuft", "mushrooms"],
	["rock", "rock", "flatstone", "tuft"],
	["bush", "tuft", "tuft", "flowers"],
	["bush", "bush", "rock", "tuft"],
	["stump", "mushrooms", "tuft", "branch"],
	["log", "mushrooms", "tuft"],
	["boulder", "rock", "rock", "tuft"],
]
const TALL := ["bush", "stump", "boulder"]


func _place_meadow(root: Node2D) -> void:
	# Map-provided decor first (visual only).
	for d in layout.data.get("decor", []):
		var k := String(d.get("kind", "bush"))
		var cat := "bush"
		if k.begins_with("flower"):
			cat = "flowers"
		elif catalog.has(k):
			cat = k
		var tex := _pick(cat)
		if tex and (not (cat in TALL) or _is_clear(d.pos)):
			_sprite(root if cat in TALL else _decals, tex, d.pos, rng.randf() < 0.5, cat in TALL)
	var area := rect.size.x * rect.size.y
	# Sparse single tufts/flowers everywhere...
	for i in int(area / 30000.0):
		var p := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if _free_meadow(p, 10.0):
			_sprite(_decals, _pick("tuft" if rng.randf() < 0.6 else "flowers"), p, rng.randf() < 0.5)
	# ...and groups.
	for i in int(area / 55000.0):
		var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if not _free_meadow(c, 30.0):
			continue
		var group: Array = CLUSTERS[rng.randi() % CLUSTERS.size()]
		for cat: String in group:
			var p := c + Vector2(rng.randf_range(-34, 34), rng.randf_range(-20, 20))
			if not _free_meadow(p, 8.0):
				continue
			var tall := cat in TALL
			if tall and not _is_clear(p):
				continue
			var tex := _pick_width("boulder", 30.0) if cat == "boulder" else _pick(cat)
			if tex:
				_sprite(root if tall else _decals, tex, p, rng.randf() < 0.5, tall)


# --- Navigation -------------------------------------------------------------------

## 1 px per NAV_CELL world cell, white = walkable, covering `rect` from its top-left corner.
func nav_mask() -> Image:
	var nw := int(ceilf(rect.size.x / NAV_CELL))
	var nh := int(ceilf(rect.size.y / NAV_CELL))
	var k := NAV_CELL / CELL
	var blocked := PackedByteArray()
	blocked.resize(nw * nh)
	for ny in nh:
		for nx in nw:
			var bad := 0
			for sy in k:
				for sx in k:
					var x := nx * k + sx
					var y := ny * k + sy
					if x >= w or y >= h:
						bad += 1
						continue
					var m := ids[y * w + x]
					if m == Mat.FOREST or m == Mat.WATER:
						bad += 1
			blocked[ny * nw + nx] = 1 if bad * 2 >= k * k else 0
	var origin := rect.position
	for s in solids:
		var c: Vector2 = s.pos
		var hf: Vector2 = s.half
		for ny in range(int((c.y - hf.y - origin.y) / NAV_CELL), int((c.y + hf.y - origin.y) / NAV_CELL) + 1):
			for nx in range(int((c.x - hf.x - origin.x) / NAV_CELL), int((c.x + hf.x - origin.x) / NAV_CELL) + 1):
				if nx < 0 or ny < 0 or nx >= nw or ny >= nh:
					continue
				var p := origin + Vector2(nx + 0.5, ny + 0.5) * NAV_CELL - c
				if absf(p.x) / hf.x + absf(p.y) / hf.y <= 1.0:
					blocked[ny * nw + nx] = 1
	var open_line := func(a: Vector2, b: Vector2, half_w: float) -> void:
		var d := (b - a).normalized()
		var n := d.orthogonal()
		var steps := int(a.distance_to(b) / 4.0) + 1
		for i in steps + 1:
			var c := a.lerp(b, float(i) / steps)
			var o := -half_w
			while o <= half_w:
				var p := c + n * o
				var nx := int((p.x - origin.x) / NAV_CELL)
				var ny := int((p.y - origin.y) / NAV_CELL)
				if nx >= 0 and ny >= 0 and nx < nw and ny < nh:
					blocked[ny * nw + nx] = 0
				o += 6.0
	# Bridge decks are walkable across the water.
	for b in layout.bridges:
		var bd: Vector2 = (b.dir as Vector2).normalized()
		open_line.call(b.pos - bd * 110.0, b.pos + bd * 110.0, 18.0)
	# Corridors to dens: walkable but invisible (no trail is drawn, dens stay hidden).
	for path in layout.data.get("paths", []):
		open_line.call(path.from, path.to, float(path.get("width", 60.0)) * 0.35)
	_keep_reachable(blocked, nw, nh)
	var img := Image.create(nw, nh, false, Image.FORMAT_L8)
	for ny in nh:
		for nx in nw:
			img.set_pixel(nx, ny, Color.BLACK if blocked[ny * nw + nx] else Color.WHITE)
	return img


## Blocks every walkable cell that cannot be reached from the town.
func _keep_reachable(blocked: PackedByteArray, nw: int, nh: int) -> void:
	var start := Vector2i(((layout.town - rect.position) / NAV_CELL).floor())
	var seen := PackedByteArray()
	seen.resize(nw * nh)
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		if c.x < 0 or c.y < 0 or c.x >= nw or c.y >= nh:
			continue
		var i := c.y * nw + c.x
		if seen[i] or blocked[i]:
			continue
		seen[i] = 1
		stack.append(c + Vector2i(1, 0))
		stack.append(c + Vector2i(-1, 0))
		stack.append(c + Vector2i(0, 1))
		stack.append(c + Vector2i(0, -1))
	for i in nw * nh:
		if not seen[i]:
			blocked[i] = 1
