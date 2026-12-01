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
## MOSS and GRASS_DRY are drawn by the shader only (meadow zones, forest/water edges); RUT =
## wheel ruts painted along roads. DEAD_GRASS .. BOG_WATER are the biome grounds (graveyard,
## mountain, swamp; see _paint_biomes). BOG_WATER blocks navigation, SHALLOWS is walkable.
enum Mat { GRASS, FLOWERS, FOREST, DIRT, COBBLE, MUD, WATER, COBBLE_RIM, COBBLE_WORN, WORN_LIGHT, WORN_HEAVY, MOSS, GRASS_DRY, RUT,
	DEAD_GRASS, GRAVE_SOIL, ROCK, GRAVEL, BOG, SHALLOWS, BOG_WATER }
## Terrain biomes: regions around lairs of a family (and around cliffs), plus an optional
## dominant biome per map (docs/ART-STANDARD.md, "Biomi").
enum Biome { NONE, GRAVEYARD, MOUNTAIN, SWAMP }
const BIOME_NAMES := {"none": Biome.NONE, "graveyard": Biome.GRAVEYARD, "mountain": Biome.MOUNTAIN, "swamp": Biome.SWAMP}
## Lair kind (den "lair") -> biome; dens without a lair kind use BIOME_OF_KIND (den "kind").
const BIOME_OF_LAIR := {
	"graveyard": Biome.GRAVEYARD, "bone_abbot_abbey": Biome.GRAVEYARD,
	"cave": Biome.MOUNTAIN, "bandit_lord_hold": Biome.MOUNTAIN, "wyvern_roost": Biome.MOUNTAIN, "dragon_lair": Biome.MOUNTAIN,
	"swamp_lair": Biome.SWAMP, "bog_mother_lair": Biome.SWAMP,
}
const BIOME_OF_KIND := {"graveyard": Biome.GRAVEYARD, "troll": Biome.MOUNTAIN, "swamp": Biome.SWAMP}
## Region radius around a lair (world px along x; y radius is * BIOME_Y) and its growth on a
## map whose dominant biome it is.
const BIOME_RADIUS := {Biome.GRAVEYARD: 430.0, Biome.MOUNTAIN: 420.0, Biome.SWAMP: 460.0}
const BIOME_Y := 0.72
const DOMINANT_SCALE := 1.3
## Biome strength grid: BIO_CELL px per cell (ground cells look it up, dithered at the rim).
const BIO_CELL := 16

const CELL := 4
## Ground chunk size in cells (64 cells = 256 world px) and the id border each chunk keeps
## around itself for the shader's lookups (jitter ~22 px + the 44 px neighbour ring of the
## edge blending < APRON * CELL).
const CHUNK_CELLS := 64
const APRON := 18
const NAV_CELL := Config.NAV_CELL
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
## Flat decals are batched: one DecalBatch canvas item per DECAL_CHUNK px square.
var _batches: Dictionary = {}
## Clumping noise for vegetation (where dressing gathers and where meadows stay open).
var clump := FastNoiseLite.new()
## Town outskirts vignettes planned in _rasterize: {"pos": Vector2, "kind": String}.
var _vignettes: Array[Dictionary] = []
## Counters for tools/benchmarks: decals, tall props (y-sorted sprites).
var stats := {"decals": 0, "tall": 0}
## Big maps (width >= STREAM_MIN_W): tall props under the world root are streamed around the
## camera by this node instead of all existing at once (scripts/terrain_streamer.gd).
const STREAM_MIN_W := 6000.0
const Streamer := preload("res://scripts/terrain_streamer.gd")
var streamer: Streamer = null
## Connectivity passes that had to drop terrain-dressing solids (nav_mask).
var dropped_solids := 0
## Biome regions {pos, radius, biome, power} and the map's dominant biome (Biome).
var sites: Array[Dictionary] = []
var dominant: int = Biome.NONE
## Coarse biome grid: biome id and strength (0..1) per BIO_CELL square.
var _bio_w := 0
var _bio_h := 0
var _bio_b := PackedByteArray()
var _bio_s := PackedFloat32Array()


func _init(l: MapLayout) -> void:
	layout = l
	rect = l.rect()
	w = int(ceilf(rect.size.x / CELL))
	h = int(ceilf(rect.size.y / CELL))
	rng.seed = l.seed
	noise.seed = l.seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.008
	clump.seed = l.seed + 5
	clump.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	clump.frequency = 0.0045
	_load_catalog()


func build(root: Node2D) -> void:
	_rasterize()
	_add_ground(root)
	_place_props(root)


## The same build in slices for the loading screen: long loops yield a frame every SLICE_MS and
## report progress (0..1) to `progress`. The result is identical to build() (same calls, same
## random draws, in the same order; only frames pass in between).
func build_async(root: Node2D, progress: Callable = Callable()) -> void:
	_async = true
	_progress_cb = progress
	_slice_t = Time.get_ticks_msec()
	await _rasterize()
	_stage(0.56, 0.0)
	_add_ground(root)
	await _place_props(root)
	_async = false
	if _progress_cb.is_valid():
		_progress_cb.call(1.0)


# --- Incremental build (build_async) ---------------------------------------------------------
const SLICE_MS := 40
var _async := false
var _slice_t := 0
var _progress_cb := Callable()
var _stage_base := 0.0
var _stage_span := 0.0


## --terrain-profile: prints how long each build stage took (load time work on big maps).
var _profile := OS.get_cmdline_user_args().has("--terrain-profile")
var _profile_t := 0


## Starts a build stage covering [base, base + span] of the progress.
func _stage(base: float, span: float) -> void:
	if _profile:
		var now := Time.get_ticks_msec()
		if _profile_t > 0:
			print("TERRAIN stage %.2f..: %d ms" % [_stage_base, now - _profile_t])
		_profile_t = now
	_stage_base = base
	_stage_span = span
	if _async and _progress_cb.is_valid():
		_progress_cb.call(base)


## In build_async: yields a frame once SLICE_MS have passed (local = progress inside the stage,
## 0..1, or -1). In build() it returns at once, so the plain build never waits.
func _slice(local: float = -1.0) -> void:
	if not _async or Time.get_ticks_msec() - _slice_t < SLICE_MS:
		return
	if _progress_cb.is_valid():
		_progress_cb.call(_stage_base + _stage_span * (clampf(local, 0.0, 1.0) if local >= 0.0 else 0.0))
	await (Engine.get_main_loop() as SceneTree).process_frame
	_slice_t = Time.get_ticks_msec()


## Ground layer, decals and (big maps) the prop streamer.
func _add_ground(root: Node2D) -> void:
	root.add_child(_ground())
	_decals = Node2D.new()
	_decals.name = "TerrainDecals"
	_decals.z_index = Z_DECAL
	root.add_child(_decals)
	CastShadow.set_root(root)
	if rect.size.x >= STREAM_MIN_W:
		streamer = Streamer.new()
		streamer.name = "TerrainStreamer"
		streamer.root = root
		root.add_child(streamer)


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
	var lo := 1.0 - wobble
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * w + x
			# Cheap checks first (overlapping forest blobs and border belts repaint a lot).
			if ids[i] == m or (only >= 0 and ids[i] != only):
				continue
			var p := _cell_center(x, y)
			var d := ((p - center) / radii).length()
			if d > 1.0 + wobble:
				continue
			if d < lo or d < 1.0 + noise.get_noise_2dv(p) * wobble:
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
		Mat.GRASS, Mat.FLOWERS, Mat.MOSS, Mat.GRASS_DRY, Mat.DEAD_GRASS:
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
	_stage(0.0, 0.3)
	ids.resize(w * h)
	ids.fill(Mat.GRASS)
	_plan_biomes()
	if layout.forest_border:
		var reach := BORDER_DEPTH + BORDER_VAR
		# Only the edge bands can be within `reach` (big maps: a full scan took seconds).
		var band := int(ceilf(reach / CELL)) + 1
		var all_cols := PackedInt32Array()
		var edge_cols := PackedInt32Array()
		for x in w:
			all_cols.append(x)
			if x < band or x >= w - band:
				edge_cols.append(x)
		for y in h:
			for x in (all_cols if y < band or y >= h - band else edge_cols):
				var p := _cell_center(x, y)
				var d := minf(minf(p.x - rect.position.x, rect.end.x - p.x), minf(p.y - rect.position.y, rect.end.y - p.y))
				if d > reach:
					continue
				var n := noise.get_noise_2d(p.x * 0.6, p.y * 0.6) * 0.7 + noise.get_noise_2d(p.x * 2.5, p.y * 2.5) * 0.3
				if d < BORDER_DEPTH + n * BORDER_VAR:
					ids[y * w + x] = Mat.FOREST
			await _slice(float(y) / h)
	_stage(0.3, 0.07)
	var fi := 0
	for f in layout.forests:
		var r: float = f.radius
		_paint_ellipse(f.center, Vector2(r, r * 0.8), Mat.FOREST, 0.3)
		fi += 1
		await _slice(float(fi) / layout.forests.size())
	# Clearings: dens and the build area never sit in forest. (Corridors to dens stay forest
	# visually; they are opened in the nav mask only, so dens are not given away.)
	for den in layout.dens:
		_paint_ellipse(den.pos, DEN_CLEAR, Mat.GRASS, 0.2, Mat.FOREST)
	_paint_ellipse(layout.town, _town_clear(), Mat.GRASS, 0.1, Mat.FOREST)
	# Zone maps (ZoneGen): the forest belts between zones go on after the clearings, so a
	# clearing never opens a border (they are walls: open only at the gates).
	for wl: Dictionary in layout.data.get("walls", []):
		var wr: float = wl.radius
		_paint_ellipse(wl.center, Vector2(wr, wr * 0.8), Mat.FOREST, 0.18)
	_stage(0.37, 0.05)
	for pt in layout.patches:
		await _slice()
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
	_stage(0.42, 0.04)
	var spots := int(rect.size.x * rect.size.y / 380000.0) + 3
	for i in spots:
		await _slice(float(i) / spots)
		var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if ((c - layout.town) / (_town_clear() * 1.4)).length() < 1.0:
			continue
		var r := rng.randf_range(24.0, 52.0)
		_paint_trampled(c, Vector2(r, r * 0.65))
	_stage(0.46, 0.06)
	for road in layout.roads:
		_paint_line(road.points, float(road.width), Mat.DIRT, 4.0)
		await _slice()
	await _paint_trails()
	# Roads run onto both bridge ends.
	for b in layout.bridges:
		var bd: Vector2 = bridge_deck(b)["axis"]  # along the drawn deck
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
	_paint_ruts()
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
	_stage(0.52, 0.04)
	var _tp := Time.get_ticks_msec()
	await _paint_biomes()
	if _profile:
		print("TERRAIN   paint_biomes %d ms (swamp ring incl.), cache %d" % [Time.get_ticks_msec() - _tp, _pool_cache.size()])
	_plan_vignettes()


# --- Biomes -----------------------------------------------------------------------

## Biome of a den: by its lair kind, else by its enemy kind.
func _den_biome(den: Dictionary) -> int:
	var lair := str(den.get("lair", ""))
	if BIOME_OF_LAIR.has(lair):
		return BIOME_OF_LAIR[lair]
	return BIOME_OF_KIND.get(str(den.get("kind", "")), Biome.NONE)


## Biome regions: one around every lair of a biome family, smaller mountain ones around cliffs
## and big rocks, and for the map's dominant biome bigger lair regions plus a few patches in the
## wild. The dominant biome is layout.data["biome"] ("graveyard" | "mountain" | "swamp" | "none")
## or, without that key, the family of more than half of the lairs. The town never gets one.
func _plan_biomes() -> void:
	var count := {}
	for den in layout.dens:
		var b := _den_biome(den)
		if b != Biome.NONE:
			count[b] = int(count.get(b, 0)) + 1
	if layout.data.has("biome"):
		dominant = BIOME_NAMES.get(str(layout.data["biome"]), Biome.NONE)
	else:
		for b: int in count:
			if int(count[b]) * 2 > layout.dens.size():
				dominant = b
	var zoned := not layout.zones.is_empty()
	for den in layout.dens:
		var b := _den_biome(den)
		if b != Biome.NONE:
			var r: float = BIOME_RADIUS[b] * (DOMINANT_SCALE if b == dominant else 1.0)
			if zoned:
				r *= 0.7  # zone maps: the zone carries the biome; the lair only marks its own ground
			sites.append({"pos": den.pos, "radius": r, "biome": b, "power": 1.0})
	for o in layout.obstacles:
		if String(o.kind) == "cliff" or (String(o.kind) == "rock" and float(o.radius) >= 48.0):
			sites.append({"pos": o.pos, "radius": float(o.radius) * 2.6 + 60.0, "biome": Biome.MOUNTAIN, "power": 0.8})
	if dominant != Biome.NONE and not zoned:
		var r := RandomNumberGenerator.new()
		r.seed = layout.seed + 71
		var want := int(rect.size.x * rect.size.y / 2200000.0) + 2
		for i in 80:
			if want <= 0:
				break
			var c := Vector2(r.randf_range(rect.position.x + 200.0, rect.end.x - 200.0), r.randf_range(rect.position.y + 150.0, rect.end.y - 150.0))
			if ((c - layout.town) / (_town_clear() * 1.7)).length() < 1.0 or _near_den(c, 380.0):
				continue
			var free := true
			for s in sites:
				if c.distance_to(s.pos) < float(s.radius) * 0.9:
					free = false
			if free:
				sites.append({"pos": c, "radius": r.randf_range(240.0, 340.0), "biome": dominant, "power": 0.75})
				want -= 1
	_bio_w = int(ceilf(rect.size.x / BIO_CELL))
	_bio_h = int(ceilf(rect.size.y / BIO_CELL))
	_bio_b.resize(_bio_w * _bio_h)
	_bio_b.fill(Biome.NONE)
	_bio_s.resize(_bio_w * _bio_h)
	_bio_s.fill(0.0)
	var tc := _town_clear()
	if zoned:
		_plan_zone_biomes(tc)
	for s in sites:
		var c: Vector2 = s.pos
		var rad: float = s.radius
		var ext := Vector2(rad, rad * BIOME_Y) * 1.45
		var lo := Vector2i(((c - ext - rect.position) / BIO_CELL).floor()).clamp(Vector2i.ZERO, Vector2i(_bio_w, _bio_h))
		var hi := Vector2i(((c + ext - rect.position) / BIO_CELL).ceil()).clamp(Vector2i.ZERO, Vector2i(_bio_w, _bio_h))
		for gy in range(lo.y, hi.y):
			for gx in range(lo.x, hi.x):
				var p := rect.position + Vector2(gx + 0.5, gy + 0.5) * BIO_CELL
				# Organic outline: the distance is warped by low-frequency noise.
				var d := Vector2(p.x - c.x, (p.y - c.y) / BIOME_Y).length() / rad
				d *= 1.0 + noise.get_noise_2dv(p * 0.45) * 0.4
				var v := clampf((1.0 - d) * 1.7, 0.0, 1.0) * float(s.power)
				if v <= 0.0:
					continue
				v *= clampf((((p - layout.town) / tc).length() - 1.05) / 0.45, 0.0, 1.0)
				var i := gy * _bio_w + gx
				if v > _bio_s[i]:
					_bio_s[i] = v
					_bio_b[i] = s.biome


## Zone maps: every zone of a biome (layout.zones[*].biome mountain / graveyard / swamp) is
## that biome; the strength grows from the zone border inwards (soft dithered rim under the
## border forest), as layout.data.zone_grid gives it.
const ZONE_BIOME := {"mountain": Biome.MOUNTAIN, "graveyard": Biome.GRAVEYARD, "swamp": Biome.SWAMP}


func _plan_zone_biomes(tc: Vector2) -> void:
	var grid: Dictionary = layout.data.get("zone_grid", {})
	if grid.is_empty():
		return
	var gcell: float = grid["cell"]
	var gw: int = grid["w"]
	var zone_of: PackedInt32Array = grid["zone"]
	var depth: PackedFloat32Array = grid["depth"]
	if depth.size() != zone_of.size():
		return
	var zb := PackedInt32Array()
	for z in layout.zones:
		zb.append(ZONE_BIOME.get(str(z.get("biome", "")), Biome.NONE))
	var k := int(gcell / BIO_CELL)
	for gi in zone_of.size():
		var b := zb[zone_of[gi]]
		if b == Biome.NONE:
			continue
		var gx := gi % gw
		var gy := gi / gw
		for sy in k:
			for sx in k:
				var bx := gx * k + sx
				var by := gy * k + sy
				if bx >= _bio_w or by >= _bio_h:
					continue
				var p := rect.position + Vector2(bx + 0.5, by + 0.5) * BIO_CELL
				var v := clampf((depth[gi] + 50.0 + noise.get_noise_2dv(p * 0.6) * 60.0) / 230.0, 0.0, 1.0)
				v *= clampf((((p - layout.town) / tc).length() - 1.05) / 0.45, 0.0, 1.0)
				var i := by * _bio_w + bx
				if v > _bio_s[i]:
					_bio_s[i] = v
					_bio_b[i] = b


## Biome at a world point (Biome.NONE outside every region).
func biome_at(p: Vector2) -> int:
	var g := Vector2i(((p - rect.position) / BIO_CELL).floor())
	if g.x < 0 or g.y < 0 or g.x >= _bio_w or g.y >= _bio_h:
		return Biome.NONE
	return _bio_b[g.y * _bio_w + g.x]


## Biome strength at a world point: 0 outside, rising to 1 toward a region's core (bilinear).
func biome_power(p: Vector2) -> float:
	if _bio_w == 0:
		return 0.0
	var q := (p - rect.position) / BIO_CELL - Vector2(0.5, 0.5)
	var x0 := clampi(int(floorf(q.x)), 0, _bio_w - 1)
	var y0 := clampi(int(floorf(q.y)), 0, _bio_h - 1)
	var x1 := mini(x0 + 1, _bio_w - 1)
	var y1 := mini(y0 + 1, _bio_h - 1)
	var fx := clampf(q.x - x0, 0.0, 1.0)
	var fy := clampf(q.y - y0, 0.0, 1.0)
	var a := lerpf(_bio_s[y0 * _bio_w + x0], _bio_s[y0 * _bio_w + x1], fx)
	var b := lerpf(_bio_s[y1 * _bio_w + x0], _bio_s[y1 * _bio_w + x1], fx)
	return lerpf(a, b, fy)


static func _hash(x: int, y: int) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)


## Turns the ground inside biome regions into the biome's materials. The rim (strength < 0.35)
## is dithered per cell, so with the shader's jittered lookup the edge dissolves organically
## into the base meadow. Roads, town, forests and rivers keep their ground; swamps get pools of
## walkable shallows around deep bog water (deep water never near den clearings, den paths,
## roads or bridges, so it never cuts anything off).
func _paint_biomes() -> void:
	if sites.is_empty() and layout.zones.is_empty():
		return
	_bstep = (4 if rect.size.x >= 12000.0 else 2) if rect.size.x >= STREAM_MIN_W else 1
	var k := BIO_CELL / CELL
	var pools := FastNoiseLite.new()
	pools.seed = layout.seed + 23
	pools.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	pools.frequency = 0.011
	var swamp := false
	var deep := PackedInt32Array()
	# Walk bio blocks (k x k cells share one bio cell) and skip empty blocks whole. Each cell only
	# reads and writes itself, so the visiting order does not change the result.
	for gy in _bio_h:
		await _slice(float(gy) / _bio_h)
		var gy2 := mini(gy + 1, _bio_h - 1)
		for gx in _bio_w:
			var gx2 := mini(gx + 1, _bio_w - 1)
			var gi := gy * _bio_w + gx
			if _bio_s[gi] <= 0.0 and _bio_s[gy * _bio_w + gx2] <= 0.0 and _bio_s[gy2 * _bio_w + gx] <= 0.0 and _bio_s[gy2 * _bio_w + gx2] <= 0.0:
				continue
			# Big maps decide per 2x2 cells (one noise sample, 4x fewer): load time.
			var y := gy * k
			while y < mini(gy * k + k, h):
				var x := gx * k
				while x < mini(gx * k + k, w):
					var p := _cell_center(x, y) + Vector2(_bstep - 1, _bstep - 1) * (CELL * 0.5)
					var v := biome_power(p)
					if v <= 0.0 or (v < 0.35 and _hash(x, y) * 0.35 > v):
						x += _bstep
						continue
					var b := _bio_b[gi]
					if b == Biome.NONE:
						b = maxi(maxi(_bio_b[gy * _bio_w + gx2], _bio_b[gy2 * _bio_w + gx]), _bio_b[gy2 * _bio_w + gx2])
					if b == Biome.SWAMP:
						swamp = true
					# Noise samples, taken once for the group (lazily: not every biome needs each).
					var n1 := INF
					var n2 := INF
					for sy in _bstep:
						for sx in _bstep:
							if x + sx >= w or y + sy >= h:
								continue
							var i := (y + sy) * w + (x + sx)
							var m := ids[i]
							var grassy := m == Mat.GRASS or m == Mat.FLOWERS or m == Mat.MOSS or m == Mat.GRASS_DRY
							match b:
								Biome.GRAVEYARD:
									if grassy:
										if n1 == INF:
											n1 = noise.get_noise_2dv(p * 1.7)
										ids[i] = Mat.GRAVE_SOIL if v > 0.45 and n1 > 0.28 else Mat.DEAD_GRASS
									elif m == Mat.MUD:
										ids[i] = Mat.GRAVE_SOIL
								Biome.MOUNTAIN:
									if grassy:
										if n1 == INF:
											n1 = noise.get_noise_2dv(p * 1.3 + Vector2(310, 170))
										if v < 0.45:
											ids[i] = Mat.GRAVEL if n1 > -0.15 else Mat.GRASS_DRY
										else:
											ids[i] = Mat.ROCK if n1 > 0.14 else (Mat.GRAVEL if n1 > -0.3 else Mat.GRASS_DRY)
									elif m == Mat.MUD:
										ids[i] = Mat.GRAVEL
								Biome.SWAMP:
									if grassy or m == Mat.MUD:
										if n1 == INF:
											n1 = pools.get_noise_2dv(p)
										if v > 0.3 and n1 > 0.2 and _pool_ok(p, 0.0):
											ids[i] = Mat.BOG_WATER if n1 > 0.4 and _pool_ok(p, 1.0) else Mat.SHALLOWS
											if ids[i] == Mat.BOG_WATER:
												deep.append(i)
										else:
											if n2 == INF:
												n2 = noise.get_noise_2dv(p * 1.6)
											ids[i] = Mat.MOSS if n2 < -0.38 else Mat.BOG
									elif m == Mat.FOREST:
										# Flooded swamp woods: pools between the trees (both block navigation).
										if n1 == INF:
											n1 = pools.get_noise_2dv(p)
										if v > 0.45 and n1 > 0.3 and _pool_ok(p, 1.0):
											ids[i] = Mat.BOG_WATER
											deep.append(i)
									elif m == Mat.WATER and v > 0.12 and not _in_river(p):
										ids[i] = Mat.BOG_WATER
										deep.append(i)
					x += _bstep
				y += _bstep
	if swamp:
		_ring_shallows(deep)


## Where a swamp pool may go: `deep` 0 = shallows (clear of den cores, roads and bridges),
## 1 = deep bog water (also clear of whole den clearings and den paths).
func _pool_ok(p: Vector2, deep: float) -> bool:
	# Cached per biome cell (16 px) and depth: the checks below scan lairs, roads and corridors.
	var key := Vector2i(((p - rect.position) / BIO_CELL).floor()) * 2 + Vector2i(int(deep >= 0.5), 0)
	if _pool_cache.has(key):
		return _pool_cache[key]
	var c := rect.position + (Vector2((p - rect.position) / BIO_CELL).floor() + Vector2(0.5, 0.5)) * BIO_CELL
	var ok := _pool_ok_at(c, deep)
	_pool_cache[key] = ok
	return ok


var _pool_cache: Dictionary = {}
## Biome painting group size in cells (2 on big maps, see _paint_biomes).
var _bstep := 1


func _pool_ok_at(p: Vector2, deep: float) -> bool:
	var dc := DEN_CLEAR * (0.75 + deep * 0.45)
	for den in layout.dens:
		var dp: Vector2 = den.pos
		if absf(p.x - dp.x) < dc.x and absf(p.y - dp.y) < dc.y and ((p - dp) / dc).length() < 1.0:
			return false
	if _road_dist(p) < 10.0 + deep * 40.0 or _near_bridge(p, 140.0):
		return false
	return deep < 0.5 or not _near_path(p, 46.0)


func _in_river(p: Vector2) -> bool:
	for wt in layout.water:
		if wt.kind != "river":
			continue
		var pts: PackedVector2Array = wt.points
		for k in range(pts.size() - 1):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1])) < float(wt.width) * 0.5 + 16.0:
				return true
	return false


## A walkable rim of shallows (2 cells) around every patch of deep bog water (`deep`: indices
## of all BOG_WATER cells, collected while painting).
func _ring_shallows(deep: PackedInt32Array) -> void:
	for i in deep:
		var cx := i % w
		var cy := i / w
		# Inside a pool (all four neighbours deep): nothing to ring (big swamps are mostly this).
		if cx > 0 and cy > 0 and cx < w - 1 and cy < h - 1 and ids[i - 1] == Mat.BOG_WATER and ids[i + 1] == Mat.BOG_WATER 				and ids[i - w] == Mat.BOG_WATER and ids[i + w] == Mat.BOG_WATER:
			continue
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var x := cx + dx
				var y := cy + dy
				if x < 0 or y < 0 or x >= w or y >= h:
					continue
				var j := y * w + x
				match ids[j]:
					Mat.BOG, Mat.MOSS, Mat.MUD, Mat.GRASS, Mat.FLOWERS, Mat.GRASS_DRY:
						ids[j] = Mat.SHALLOWS


## Two broken wheel ruts along every road (dark dented earth, only on the road's dirt).
func _paint_ruts() -> void:
	for road in layout.roads:
		var pts: PackedVector2Array = road.points
		var off := float(road.width) * 0.2
		for k in range(pts.size() - 1):
			var a := pts[k]
			var b := pts[k + 1]
			var n := (b - a).normalized().orthogonal()
			var steps := maxi(1, int(a.distance_to(b) / 22.0))
			for i in steps:
				var p0 := a.lerp(b, float(i) / steps)
				var p1 := a.lerp(b, float(i + 1) / steps)
				if noise.get_noise_2dv(p0 * 2.3) < -0.3 or p0.distance_to(layout.town) < layout.build_radius * 0.6:
					continue
				for side in [-1.0, 1.0]:
					var o: Vector2 = n * side * off
					_paint_line(PackedVector2Array([p0 + o, p1 + o]), 6.0, Mat.RUT, 1.0, Mat.DIRT, 4.0)


## A few faint foot trails branching off the roads into the meadows. They end in the open and
## never lead toward a den (dens are found by exploring).
func _paint_trails() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout.seed + 31
	var want := int(rect.size.x * rect.size.y / 1500000.0) + 1
	for road in layout.roads:
		await _slice()
		if want <= 0:
			break
		var pts: PackedVector2Array = road.points
		if pts.size() < 2:
			continue
		var t := r.randf_range(0.35, 0.8)
		var a := pts[0].lerp(pts[pts.size() - 1], t)
		var dir := (pts[pts.size() - 1] - pts[0]).normalized().orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
		dir = dir.rotated(r.randf_range(-0.5, 0.5))
		var b := a + dir * r.randf_range(220.0, 380.0)
		var ok := rect.grow(-120.0).has_point(b)
		for den in layout.dens:
			if b.distance_to(den.pos) < 520.0 or a.distance_to(den.pos) < 400.0:
				ok = false
		if not ok:
			continue
		_paint_line(_wobbly(a, b, 30.0), 7.0, Mat.WORN_LIGHT, 2.0, Mat.GRASS, 2.0)
		want -= 1


## Town outskirts: small farm/yard scenes just outside the build area, away from roads.
func _plan_vignettes() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = layout.seed + 47
	var kinds := ["farm", "woodcutter", "cart", "well", "farm", "yard"]
	var tc := _town_clear()
	var start := r.randf() * TAU
	var n := 0
	for i in 14:
		if n >= kinds.size():
			break
		var ang := start + i * TAU / 14.0 + r.randf_range(-0.15, 0.15)
		var d := r.randf_range(1.1, 1.4)
		var c := layout.town + Vector2(cos(ang) * tc.x, sin(ang) * tc.y) * d
		if not rect.grow(-160.0).has_point(c) or not _is_clear(c, 46.0) or _near_path(c, 70.0):
			continue
		var bad := false
		for o in [Vector2.ZERO, Vector2(60, 0), Vector2(-60, 0), Vector2(0, 36), Vector2(0, -36)]:
			if mat_at(c + o) in [Mat.FOREST, Mat.WATER, Mat.MUD]:
				bad = true
		for v in _vignettes:
			if c.distance_to(v.pos) < 220.0:
				bad = true
		if bad:
			continue
		_vignettes.append({"pos": c, "kind": kinds[n]})
		_paint_trampled(c + Vector2(0, 6), Vector2(70, 42))
		n += 1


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
			mat.set_shader_parameter("dominant", dominant)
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

## Flat decals of one map square, drawn by a single canvas item from one shared atlas
## texture (so the renderer batches them). Items: [source Rect2 in the atlas, top-left, flip].
class DecalBatch extends Node2D:
	var atlas: Texture2D
	var items: Array = []

	func _draw() -> void:
		for it: Array in items:
			var src: Rect2 = it[0]
			var tl: Vector2 = it[1]
			if it[2]:
				draw_texture_rect_region(atlas, Rect2(tl + Vector2(src.size.x, 0), Vector2(-src.size.x, src.size.y)), src)
			else:
				draw_texture_rect_region(atlas, Rect2(tl, src.size), src)


const DECAL_CHUNK := 512.0
## Categories that stand up (y-sorted sprite + CastShadow); everything else is a flat decal.
const TALL := [
	"bush", "shrub", "shrub_autumn", "bramble", "sapling", "sapling_autumn", "sapling_pine", "young",
	"stump", "log", "boulder", "mossrock", "cart", "well", "haystack", "haybale", "barrels",
	"crates", "woodpile", "sacks", "signpost", "fence_up", "fence_down", "fence_broken", "trough",
	"wheelbarrow", "milestone", "cairn", "chopblock", "mooring",
	# biomes
	"tomb", "crypt", "cryptwall", "gatepost", "ironfence_up", "ironfence_down", "ironfence_broken", "gravetree",
	"stalagmite", "crag", "rockblock", "mtshrub", "cattails", "rotlog", "rotstump", "boglantern", "totem",
	"swamptree", "bogstone",
]
## Solid props block navigation: footprint diamond half extents as a fraction of the sprite
## width (only sprites at least SOLID_MIN_W wide; smaller ones are walked around visually).
const SOLID := {
	"log": Vector2(0.38, 0.16), "boulder": Vector2(0.45, 0.22), "mossrock": Vector2(0.45, 0.22),
	"cart": Vector2(0.42, 0.2), "well": Vector2(0.45, 0.24), "haystack": Vector2(0.45, 0.22),
	"woodpile": Vector2(0.4, 0.2), "trough": Vector2(0.42, 0.18), "crates": Vector2(0.4, 0.2),
	"fence_up": Vector2(0.5, 0.25), "fence_down": Vector2(0.5, 0.25), "bramble": Vector2(0.38, 0.18),
	"crypt": Vector2(0.42, 0.2), "cryptwall": Vector2(0.4, 0.2), "ironfence_up": Vector2(0.5, 0.25),
	"ironfence_down": Vector2(0.5, 0.25), "stalagmite": Vector2(0.36, 0.18), "crag": Vector2(0.45, 0.22),
	"rockblock": Vector2(0.45, 0.22), "rotlog": Vector2(0.38, 0.16), "rotstump": Vector2(0.3, 0.15),
	"gravetree": Vector2(0.12, 0.06), "swamptree": Vector2(0.12, 0.06),
}
const SOLID_MIN_W := 28
var _fence_groups := 0
## Standing props lower than this get no cast shadow (they read as ground detail and every
## shadow costs a draw in the shadow layer).
const SHADOW_MIN_H := 22
## Decal atlas: every prop texture up to DECAL_ATLAS_MAX px packed into one runtime texture.
const DECAL_ATLAS_W := 1024
const DECAL_ATLAS_MAX := 72
var _atlas: ImageTexture
## Texture2D -> Rect2 in _atlas.
var _atlas_rect: Dictionary = {}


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
	_build_decal_atlas()


## Shelf-packs the small prop textures into one image (1 px gaps, no filtering bleed with
## nearest sampling).
func _build_decal_atlas() -> void:
	var texs: Array[Texture2D] = []
	for list: Array in catalog.values():
		for t: Texture2D in list:
			if t.get_width() <= DECAL_ATLAS_MAX and t.get_height() <= DECAL_ATLAS_MAX and not (t in texs):
				texs.append(t)
	texs.sort_custom(func(a: Texture2D, b: Texture2D) -> bool: return a.get_height() > b.get_height())
	var places: Array[Vector2i] = []
	var x := 0
	var y := 0
	var row_h := 0
	for t in texs:
		if x + t.get_width() > DECAL_ATLAS_W:
			x = 0
			y += row_h + 1
			row_h = 0
		places.append(Vector2i(x, y))
		x += t.get_width() + 1
		row_h = maxi(row_h, t.get_height())
	var img := Image.create(DECAL_ATLAS_W, y + row_h + 1, false, Image.FORMAT_RGBA8)
	for i in texs.size():
		var src := texs[i].get_image()
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), places[i])
		_atlas_rect[texs[i]] = Rect2(places[i], src.get_size())
	_atlas = ImageTexture.create_from_image(img)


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


## A random texture of `cat` no wider than `max_w`.
func _pick_max(cat: String, max_w: float) -> Texture2D:
	var ok: Array[Texture2D] = []
	for t: Texture2D in catalog.get(cat, []):
		if t.get_width() <= max_w:
			ok.append(t)
	return null if ok.is_empty() else ok[rng.randi() % ok.size()]


## Sprite with its bottom-center at `pos` (y-sort anchor). Tall props get a CastShadow.
## `ground_y`: px from the sprite bottom up to the middle of its ground footprint (objects
## standing on a base plate: cliffs, ruins); the shadow is mirrored there and kept shorter.
## With a streamer, props under the world root become streamed specs and this returns null.
func _sprite(parent: Node, tex: Texture2D, pos: Vector2, flip: bool = false, shadow: bool = false, ground_y: float = 0.0) -> Sprite2D:
	if streamer != null and parent == _root:
		streamer.add(tex, pos, flip, shadow, ground_y)
		stats.tall += 1
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	s.position = pos.round()
	s.flip_h = flip
	parent.add_child(s)
	stats.tall += 1
	if shadow:
		var o := PROP_SHADOW.duplicate()
		if ground_y > 0.0:
			o["base_y"] = -ground_y
			o["length"] = 0.45
		CastShadow.attach(s, o)
	return s


## Flat decal with its bottom-center at `pos`, batched per DECAL_CHUNK square.
func _decal(tex: Texture2D, pos: Vector2, flip: bool = false) -> void:
	if tex == null:
		return
	var key := Vector2i((pos / DECAL_CHUNK).floor())
	if not _atlas_rect.has(tex):
		_sprite(_decals, tex, pos, flip)
		return
	var b: DecalBatch = _batches.get(key)
	if b == null:
		b = DecalBatch.new()
		b.atlas = _atlas
		b.name = "Decals_%d_%d" % [key.x, key.y]
		_decals.add_child(b)
		_batches[key] = b
	var p := pos.round()
	b.items.append([_atlas_rect[tex], Vector2(p.x - floorf(tex.get_width() / 2.0), p.y - tex.get_height()), flip])
	stats.decals += 1


## Places one prop of `cat` at `p`: tall categories become y-sorted sprites with a shadow (only
## where tall props are allowed, solid ones block navigation), the rest flat decals.
## `force`: tall prop placed on purpose inside a keep-clear zone (signposts by the road).
## Props never touch units directly: decals and non-solid standing props are pure visuals;
## solid ones only block navigation cells (see nav_mask), and only where they leave wide
## passages (SOLID_CLEARANCE px to forest, water, mud and other solids; the pieces of one
## fence run share a `group` and may touch). A solid that does not fit is not placed at all.
func _put(cat: String, p: Vector2, tex: Texture2D = null, force: bool = false, group: int = 0) -> bool:
	if tex == null:
		tex = _pick(cat)
	if tex == null:
		return false
	var flip := rng.randf() < 0.5
	if not (cat in TALL):
		_decal(tex, p, flip)
		return true
	if not force and (not _is_clear(p) or _near_path(p, 40.0)):
		return false
	var solid := {}
	if SOLID.has(cat) and tex.get_width() >= SOLID_MIN_W:
		var f: Vector2 = SOLID[cat]
		var half := Vector2(tex.get_width() * f.x, maxf(tex.get_width() * f.y, 6.0))
		solid = {"pos": p + Vector2(0, -half.y * 0.6), "half": half, "decor": true, "group": group}
		if not _solid_fits(solid):
			return false
	var spr := _sprite(_root, tex, p, flip, tex.get_height() >= SHADOW_MIN_H)
	if not solid.is_empty():
		if spr != null:
			solid["sprite"] = spr
		else:
			solid["spec"] = streamer.last_id
		solids.append(solid)
	return true


const SOLID_CLEARANCE := 40.0


func _solid_fits(s: Dictionary) -> bool:
	var c: Vector2 = s.pos
	var half: Vector2 = s.half
	for i in 8:
		var a := i * TAU / 8.0
		var q := c + Vector2(cos(a) * (half.x + SOLID_CLEARANCE), sin(a) * (half.y + SOLID_CLEARANCE * 0.7))
		if mat_at(q) in [Mat.FOREST, Mat.WATER, Mat.MUD, Mat.BOG_WATER, Mat.SHALLOWS]:
			return false
	for o in solids:
		if int(s.group) != 0 and int(o.get("group", 0)) == int(s.group):
			continue
		var oh: Vector2 = o.half
		var d: Vector2 = (o.pos as Vector2) - c
		if absf(d.x) < half.x + oh.x + SOLID_CLEARANCE and absf(d.y) < half.y + oh.y + SOLID_CLEARANCE * 0.7:
			return false
	return true


## False inside the zones kept free of tall props: den clearings, the town area, along roads
## and around bridges.
func _is_clear(p: Vector2, margin: float = 0.0) -> bool:
	for den in layout.dens:
		if ((p - (den.pos as Vector2)) / (DEN_CLEAR + Vector2(margin, margin))).length() < 1.0:
			return false
	if ((p - layout.town) / (_town_clear() + Vector2(margin, margin))).length() < 1.0:
		return false
	if _road_dist(p) < 24.0 + margin:
		return false
	for b in layout.bridges:
		if p.distance_to(b.pos) < 130.0 + margin:
			return false
	return true


## Distance from `p` to the nearest road edge (negative = on the road).
func _road_dist(p: Vector2) -> float:
	if _road_grid.is_empty() and not layout.roads.is_empty():
		_index_segments()
	var best := INF
	for sg: Array in _road_grid.get(Vector2i((p / SEG_CELL).floor()), []):
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1])) - float(sg[2])
		best = minf(best, d)
	return best


## True within `margin` of an open (invisible) corridor to a den.
func _near_path(p: Vector2, margin: float) -> bool:
	if _path_grid.is_empty() and not (layout.data.get("paths", []) as Array).is_empty():
		_index_segments()
	for sg: Array in _path_grid.get(Vector2i((p / SEG_CELL).floor()), []):
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1])) < float(sg[2]) + margin:
			return true
	return false


## Spatial index of road and corridor segments (big maps have hundreds; every placement check
## used to scan them all): SEG_CELL squares -> [from, to, half width]. A segment is listed in every
## square within SEG_REACH of it, so queries up to that distance are exact.
const SEG_CELL := 128.0
const SEG_REACH := 200.0
var _road_grid: Dictionary = {}
var _path_grid: Dictionary = {}


func _index_segments() -> void:
	_road_grid = {}
	_path_grid = {}
	for road in layout.roads:
		var pts: PackedVector2Array = road.points
		for k in range(pts.size() - 1):
			_index_seg(_road_grid, pts[k], pts[k + 1], float(road.width) * 0.5)
	for path in layout.data.get("paths", []):
		_index_seg(_path_grid, path.from, path.to, float(path.get("width", 60.0)) * 0.5)
	# Keep the dictionaries non-empty so the index is built once.
	_road_grid[Vector2i(-99999, -99999)] = []
	_path_grid[Vector2i(-99999, -99999)] = []


func _index_seg(grid: Dictionary, a: Vector2, b: Vector2, half: float) -> void:
	var grow := half + SEG_REACH
	var lo := Vector2i(((Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(grow, grow)) / SEG_CELL).floor())
	var hi := Vector2i(((Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(grow, grow)) / SEG_CELL).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := (Vector2(x, y) + Vector2(0.5, 0.5)) * SEG_CELL
			if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) > grow + SEG_CELL * 0.71:
				continue
			var key := Vector2i(x, y)
			if not grid.has(key):
				grid[key] = []
			(grid[key] as Array).append([a, b, half])


func _near_bridge(p: Vector2, dist: float) -> bool:
	for b in layout.bridges:
		if p.distance_to(b.pos) < dist:
			return true
	return false


func _near_den(p: Vector2, dist: float) -> bool:
	for den in layout.dens:
		if p.distance_to(den.pos) < dist:
			return true
	return false


## 0..1: how much dressing gathers here (low-frequency clumps, so meadows have lush groves
## and open stretches instead of an even scatter).
func _lush(p: Vector2) -> float:
	return clampf(clump.get_noise_2dv(p) * 1.4 + 0.5, 0.0, 1.0)


func _tree_category() -> String:
	# Concept: mostly dark pines/spruces, rare autumn accents, a few dead trees.
	var r := rng.randf()
	# Autumn oaks have wide bright crowns (about twice a pine's area), so a 4.5% count reads
	# as ~8-10% of the forest: rare accents, as on the concept.
	var autumn := 0.045 if layout.theme == "autumn" else 0.02
	if r < autumn:
		return "autumn"
	if r < autumn + 0.05:
		return "dead"
	if r < autumn + 0.09:
		return "leafy"
	return "conifer"


var _root: Node2D


func _place_props(root: Node2D) -> void:
	_root = root
	_stage(0.56, 0.07)
	await _place_forest(root)
	_stage(0.63, 0.02)
	_place_obstacles(root)
	_place_bridges()
	_stage(0.65, 0.08)
	await _place_biomes()
	_stage(0.73, 0.03)
	await _place_regions()
	_place_roadside()
	_place_dens()
	_place_vignettes()
	_place_sites()
	_stage(0.76, 0.24)
	await _place_meadow()
	for b: DecalBatch in _batches.values():
		b.queue_redraw()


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
				var tex := _pick(_tree_category_at(p))
				# Thinner trees right at the forest edge so units read in front of them.
				var edge := mat_at(p + Vector2(0, 26)) != Mat.FOREST
				if not (edge and rng.randf() < 0.35):
					_sprite(root, tex, p, rng.randf() < 0.5, true)
			x += sx
		y += sy
		row += 1
		await _slice((y - rect.position.y) / rect.size.y)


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
				if r >= 48.0:
					tex = _pick_width("cliff", r * 2.0)
				elif rng.randf() < 0.5:
					tex = _pick_width("mossrock", r * 2.0)
				else:
					tex = _pick_width("boulder", r * 2.0)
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
			_dress_base(pos, 22.0, 3)
			continue
		# Iso footprint: a diamond of the sprite's width, its bottom corner at the sprite bottom.
		var half := Vector2(tw * 0.5, tw * 0.25)
		if kind == "ruins":
			half = Vector2(tw * 0.42, tw * 0.2)
		_sprite(root, tex, pos + Vector2(0, half.y), rng.randf() < 0.5, true, half.y)
		solids.append({"pos": pos, "half": half * 0.9})
		# Rocks, cliffs and ruins sit in the ground: rubble, moss and weeds around the base.
		_dress_base(pos + Vector2(0, half.y * 0.5), tw * 0.5, 4 + int(tw / 40.0))


## Small flat dressing around the base of a big object (ground contact, like the concept).
func _dress_base(c: Vector2, radius: float, n: int) -> void:
	const BASE := ["pebbles", "tuft", "fern", "rock", "tallgrass", "moss", "flatstone", "tuft"]
	for i in n:
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a) * radius, sin(a) * radius * 0.5) * rng.randf_range(0.8, 1.15)
		if mat_at(p) in [Mat.WATER, Mat.FOREST, Mat.BOG_WATER, Mat.SHALLOWS] or _road_dist(p) < 2.0:
			continue
		_decal(_pick(BASE[rng.randi() % BASE.size()]), p, rng.randf() < 0.5)


## Bridge sprite for a crossing direction: straight across (bridge_h), steep (bridge_v,
## drawn rising to the right) or diagonal (bridge_d, rising to the right); mirrored for the
## other lean.
func _place_bridges() -> void:
	for b in layout.bridges:
		var info := bridge_deck(b)
		var tex := _pick(str(info["cat"]))
		if tex == null:
			tex = _pick("bridge_d")
		if tex == null:
			return
		var s := Sprite2D.new()
		s.texture = tex
		s.position = (b.pos as Vector2).round()
		s.flip_h = bool(info["flip"])
		s.z_index = Z_BRIDGE - Z_DECAL
		_decals.add_child(s)


## The deck of a bridge as drawn: art category, mirror, and the deck's axis (unit, along the
## walking direction) and half length. Navigation opens exactly this strip, so units walk on the
## drawn deck and not over the water beside it. Axes measured on the bridge art (bridge_d:
## lower-left to upper-right at ~26 degrees, bridge_v the same at ~55 degrees, bridge_h level).
const DECK_AXIS := {"bridge_h": Vector2(1.0, 0.0), "bridge_d": Vector2(175.0, -85.0), "bridge_v": Vector2(109.0, -155.0)}
const DECK_HALF := {"bridge_h": 100.0, "bridge_d": 97.0, "bridge_v": 95.0}


static func bridge_deck(b: Dictionary) -> Dictionary:
	var dir: Vector2 = (b.dir as Vector2).normalized()
	if dir.x < 0.0:
		dir = -dir
	var ang := rad_to_deg(atan2(dir.y, dir.x))  # -90 (up) .. 90 (down), right-pointing
	var cat := "bridge_d"
	if absf(ang) < 20.0:
		cat = "bridge_h"
	elif absf(ang) > 62.0:
		cat = "bridge_v"
	var flip := cat != "bridge_h" and ang > 0.0
	var axis: Vector2 = (DECK_AXIS[cat] as Vector2).normalized()
	if flip:
		axis.x = -axis.x
	return {"cat": cat, "flip": flip, "axis": axis, "half": float(DECK_HALF[cat])}


## True where a unit would be standing in water (river, pond, bog pool) and not on a bridge deck.
func on_open_water(p: Vector2) -> bool:
	var m := mat_at(p)
	if m != Mat.WATER and m != Mat.BOG_WATER:
		return false
	for b in layout.bridges:
		var d := bridge_deck(b)
		var c: Vector2 = b.pos
		var ax: Vector2 = d["axis"]
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, c - ax * float(d["half"]), c + ax * float(d["half"]))) < 26.0:
			return false
	return true


## Weighted recipe pick: `table` = [[weight, recipe name], ...].
func _choose(table: Array) -> String:
	var total := 0.0
	for e: Array in table:
		total += float(e[0])
	var r := rng.randf() * total
	for e: Array in table:
		r -= float(e[0])
		if r <= 0.0:
			return e[1]
	return table[table.size() - 1][1]


## Cluster recipes: [category, min, max, spread px, same texture for the whole group].
const RECIPES := {
	"flowerbed": [["flowers", 4, 8, 22, true], ["clover", 1, 2, 18, false], ["tuft", 1, 3, 24, false]],
	"poppies": [["poppies", 3, 6, 18, true], ["tallgrass", 1, 2, 20, false]],
	"grass": [["tallgrass", 2, 5, 18, false], ["tuft", 2, 4, 24, false], ["flowers", 0, 2, 20, false]],
	"dry": [["tallgrass_dry", 2, 4, 18, false], ["tuft", 1, 3, 22, false], ["thistle", 0, 2, 18, false]],
	"weeds": [["thistle", 1, 3, 16, false], ["weeds", 1, 2, 18, false], ["tallgrass", 1, 2, 20, false]],
	"shrubs": [["shrub", 1, 2, 22, false], ["fern", 1, 2, 18, false], ["tuft", 1, 3, 24, false], ["flowers", 0, 2, 18, false]],
	"bushes": [["bush", 1, 2, 24, false], ["shrub", 0, 1, 20, false], ["tallgrass", 1, 3, 22, false]],
	"rocks": [["mossrock", 1, 1, 10, false], ["pebbles", 1, 3, 22, false], ["flatstone", 0, 1, 20, false], ["fern", 0, 2, 18, false], ["tuft", 1, 2, 22, false]],
	"stones": [["pebbles", 2, 4, 24, false], ["rock", 1, 2, 20, false], ["tuft", 1, 2, 18, false]],
	"deadwood": [["log", 1, 1, 6, false], ["mushrooms", 1, 3, 16, false], ["twigs", 1, 1, 18, false], ["fern", 0, 2, 20, false], ["moss", 0, 1, 14, false]],
	"stump": [["stump", 1, 1, 4, false], ["mushrooms", 1, 2, 12, false], ["leaves", 0, 1, 14, false], ["tuft", 1, 2, 18, false]],
	"grove": [["sapling", 1, 2, 26, false], ["shrub", 0, 2, 22, false], ["fern", 1, 2, 20, false], ["tallgrass", 1, 2, 22, false]],
	"fairy": [["fairyring", 1, 1, 4, false], ["mushrooms", 0, 2, 20, false], ["clover", 1, 1, 16, false]],
	"autumn": [["shrub_autumn", 1, 2, 22, false], ["leaves", 1, 2, 22, false], ["sapling_autumn", 0, 1, 24, false], ["tuft", 1, 2, 20, false]],
	"camp": [["campfire", 1, 1, 2, false], ["log", 1, 1, 34, false], ["twigs", 1, 1, 26, false], ["pebbles", 1, 2, 30, false]],
	"cairn": [["cairn", 1, 1, 2, false], ["pebbles", 1, 2, 18, false], ["tuft", 1, 2, 20, false]],
	# Forest edge: undergrowth spilling out of the trees.
	"edge_ferns": [["fern", 2, 4, 20, false], ["moss", 0, 1, 14, false], ["mushrooms", 0, 2, 16, false], ["tuft", 0, 2, 20, false]],
	"edge_young": [["sapling_pine", 1, 2, 22, false], ["fern", 1, 3, 20, false], ["tallgrass", 0, 2, 20, false]],
	"edge_brush": [["bramble", 1, 1, 10, false], ["fern", 1, 2, 22, false], ["shrub", 0, 1, 22, false]],
	"edge_log": [["log", 1, 1, 6, false], ["fern", 1, 2, 22, false], ["mushrooms", 1, 2, 14, false], ["twigs", 0, 1, 20, false]],
	"edge_stump": [["stump", 1, 1, 4, false], ["mushrooms", 1, 2, 12, false], ["moss", 0, 1, 14, false], ["fern", 0, 2, 18, false]],
	"edge_moss": [["moss", 1, 2, 18, false], ["mossrock", 0, 1, 20, false], ["fern", 0, 1, 18, false], ["leaves", 0, 1, 18, false]],
	# Water banks.
	"bank_reeds": [["reeds", 2, 4, 14, false], ["rushes", 1, 3, 16, false]],
	"bank_stones": [["bankrock", 1, 3, 16, false], ["rushes", 0, 2, 14, false], ["pebbles", 0, 1, 14, false]],
	"bank_wood": [["driftwood", 1, 1, 4, false], ["rushes", 1, 2, 16, false]],
	# Big meadow groups (readable at normal viewing distance).
	"thicket": [["bush", 2, 3, 26, false], ["shrub", 1, 2, 26, false], ["tallgrass", 2, 4, 30, false],
			["fern", 1, 2, 24, false], ["flowers", 1, 3, 30, false], ["tuft", 2, 3, 32, false]],
	"meadow_mix": [["flowers", 3, 6, 30, true], ["flowers", 2, 3, 30, false], ["tallgrass", 2, 4, 28, false],
			["tuft", 2, 4, 32, false], ["clover", 1, 2, 26, false], ["pebbles", 0, 2, 28, false]],
	"boulders": [["mossrock", 1, 2, 26, false], ["rock", 2, 3, 30, false], ["pebbles", 2, 3, 32, false],
			["tallgrass", 1, 3, 28, false], ["fern", 0, 2, 24, false]],
	# Biomes (_place_regions): graveyard.
	"gy_graves": [["tomb", 1, 3, 26, false], ["deadgrass", 1, 2, 22, false], ["candles", 0, 1, 20, false], ["heather", 0, 1, 24, false]],
	"gy_plot": [["tomb", 3, 5, 40, false], ["grave", 0, 1, 30, false], ["deadgrass", 1, 2, 30, false], ["skullpile", 0, 1, 30, false]],
	"gy_crypt": [["crypt", 1, 1, 2, false], ["tomb", 1, 2, 48, false], ["candles", 1, 2, 34, false], ["cryptwall", 0, 1, 60, false],
			["deadgrass", 1, 2, 40, false]],
	"gy_tree": [["gravetree", 1, 1, 3, false], ["deadgrass", 1, 2, 24, false], ["deadleaves", 0, 1, 22, false], ["tomb", 0, 1, 34, false]],
	"gy_heath": [["heather", 2, 4, 24, false], ["deadgrass", 1, 2, 24, false]],
	"gy_bones": [["skullpile", 0, 1, 14, false], ["bones", 1, 1, 18, false], ["candles", 1, 2, 20, false], ["grave", 0, 1, 24, false]],
	"gy_ruin": [["cryptwall", 1, 1, 3, false], ["tomb", 0, 2, 36, false], ["pebbles", 1, 2, 30, false], ["gatepost", 0, 1, 40, false]],
	# Mountain / cave.
	"mt_spires": [["stalagmite", 1, 2, 28, false], ["stalagmite_s", 1, 3, 24, false], ["scree", 1, 2, 26, false], ["crystals", 0, 1, 22, false]],
	"mt_blocks": [["rockblock", 1, 2, 32, false], ["rubble", 1, 2, 30, false], ["scree", 1, 1, 30, false], ["mtshrub", 0, 1, 28, false]],
	"mt_crystals": [["crystals", 2, 3, 18, false], ["cavemush", 1, 2, 20, false], ["scree", 0, 1, 20, false]],
	"mt_crag": [["crag", 1, 1, 3, false], ["rubble", 1, 2, 44, false], ["scree", 1, 2, 40, false], ["stalagmite_s", 0, 2, 36, false]],
	"mt_scree": [["scree", 2, 3, 28, false], ["rubble", 0, 1, 26, false], ["pebbles", 1, 2, 24, false], ["deadbranch", 0, 1, 26, false],
			["rockslab", 0, 1, 30, false]],
	"mt_mush": [["cavemush", 2, 3, 16, false], ["rock", 0, 1, 18, false], ["mtshrub", 0, 1, 20, false]],
	# Swamp.
	"sw_reeds": [["cattails", 1, 3, 18, false], ["marshgrass", 1, 3, 20, false]],
	"sw_tree": [["swamptree", 1, 1, 3, false], ["roots", 0, 1, 20, false], ["swampmush", 1, 2, 22, false], ["marshgrass", 1, 2, 24, false]],
	"sw_log": [["rotlog", 1, 1, 4, false], ["swampmush", 1, 2, 18, false], ["marshgrass", 0, 1, 20, false]],
	"sw_stump": [["rotstump", 1, 1, 3, false], ["swampmush", 0, 2, 16, false], ["marshgrass", 0, 1, 18, false]],
	"sw_lantern": [["boglantern", 1, 1, 2, false], ["marshgrass", 1, 2, 16, false]],
	"sw_totem": [["totem", 1, 1, 2, false], ["bogskull", 0, 1, 18, false], ["swampmush", 0, 1, 18, false]],
	"sw_mush": [["swampmush", 2, 3, 18, false], ["bogstone", 0, 1, 22, false], ["marshgrass", 0, 1, 20, false]],
}
## Biome groups per biome ([weight, recipe]; "gy_fence" = an iron fence run) and single flat bits.
const REGION_RECIPES := {
	Biome.GRAVEYARD: [[5, "gy_graves"], [2.5, "gy_plot"], [0.7, "gy_crypt"], [2, "gy_tree"], [3, "gy_heath"], [1.5, "gy_bones"],
			[0.9, "gy_fence"], [1.0, "gy_ruin"]],
	Biome.MOUNTAIN: [[3, "mt_spires"], [3, "mt_blocks"], [1.5, "mt_crystals"], [1, "mt_crag"], [4, "mt_scree"], [1.5, "mt_mush"]],
	Biome.SWAMP: [[5, "sw_reeds"], [2, "sw_tree"], [1.5, "sw_log"], [1.2, "sw_stump"], [0.8, "sw_lantern"], [0.5, "sw_totem"], [2.5, "sw_mush"]],
}
const BIOME_BITS := {
	Biome.GRAVEYARD: [[3, "deadgrass"], [1.5, "heather"], [1, "deadleaves"], [1, "pebbles"], [0.6, "candles"], [0.5, "bone"]],
	Biome.MOUNTAIN: [[4, "scree"], [2, "pebbles"], [1, "rock"], [0.8, "crystals"], [0.8, "cavemush"], [1, "rubble"]],
	Biome.SWAMP: [[4, "marshgrass"], [2, "swampmush"], [1, "twigs"], [1, "roots"], [0.5, "bogskull"], [1, "moss"]],
}
## Ground each biome's dressing may stand on.
const BIOME_GROUND := {
	Biome.GRAVEYARD: [Mat.DEAD_GRASS, Mat.GRAVE_SOIL], Biome.MOUNTAIN: [Mat.ROCK, Mat.GRAVEL, Mat.GRASS_DRY],
	Biome.SWAMP: [Mat.BOG, Mat.MOSS],
}
## Den clearing ground (mud, or its biome version).
const DEN_GROUND := [Mat.MUD, Mat.GRAVE_SOIL, Mat.GRAVEL, Mat.BOG]


## Spawns recipe `name` around `c`. Every member is checked against the ground (`ok_mats`).
func _cluster(name: String, c: Vector2, ok_mats: Array, scale: float = 1.0, mult: float = 1.0) -> void:
	for e: Array in RECIPES[name]:
		var cat: String = e[0]
		if cat == "flowers" or cat == "poppies":
			if rng.randf() > _flower_rate():
				continue
		var count := int(round(rng.randi_range(int(e[1]), int(e[2])) * mult))
		var same: Texture2D = _pick(cat) if e[4] else null
		for i in count:
			var sp := float(e[3]) * scale
			var p := c + Vector2(rng.randfn(0.0, sp * 0.6), rng.randfn(0.0, sp * 0.4))
			if not (mat_at(p) in ok_mats) or _road_dist(p) < 3.0:
				continue
			if cat == "mossrock":
				_put(cat, p, _pick_max("mossrock", 44.0))
			else:
				_put(cat, p, same)


func _flower_rate() -> float:
	match layout.theme:
		"winter":
			return 0.0
		"autumn":
			return 0.45
		"summer":
			return 0.8
	return 1.0


const MEADOW := [Mat.GRASS, Mat.FLOWERS]
const GROUND := [Mat.GRASS, Mat.FLOWERS, Mat.WORN_LIGHT, Mat.WORN_HEAVY, Mat.MUD, Mat.DIRT, Mat.DEAD_GRASS, Mat.GRAVEL, Mat.BOG]


## One pass over the map on a jittered grid: every sampled spot is classified by what is
## around it (forest edge, water bank, shallow water, forest interior edge) and gets that
## biome's dressing, gated by the clumping noise.
func _place_biomes() -> void:
	var step := 15.0
	var y := rect.position.y + step
	while y < rect.end.y - 4.0:
		await _slice((y - rect.position.y) / rect.size.y)
		var x := rect.position.x + step
		while x < rect.end.x - 4.0:
			var p := Vector2(x + rng.randf_range(-6, 6), y + rng.randf_range(-5, 5))
			x += step
			var gate := rng.randf()
			if gate > 0.16:
				continue
			var m := mat_at(p)
			var lush := _lush(p)
			if m == Mat.WATER:
				# Lily pads in calm water close to the bank, never by bridges.
				if gate < 0.012 + lush * 0.02 and not _near_bridge(p, 110.0) and _water_edge(p, 26.0):
					_decal(_pick("lily"), p, rng.randf() < 0.5)
				continue
			if m == Mat.FOREST:
				# Ferns and moss peeking out under the outer trees.
				if gate < 0.03 and _near_mat(p, 26.0, MEADOW):
					_decal(_pick("fern" if rng.randf() < 0.7 else "moss"), p, rng.randf() < 0.5)
				continue
			if _near_den(p, 150.0) or ((p - layout.town) / (_town_clear() * 0.9)).length() < 1.0:
				continue
			if (m == Mat.MUD or m in MEADOW) and _near_mat(p, 20.0, [Mat.WATER]):
				if _near_bridge(p, 60.0) or gate > 0.07 + lush * 0.08:
					continue
				var r := rng.randf()
				_cluster("bank_reeds" if r < 0.55 else ("bank_stones" if r < 0.92 else "bank_wood"), p, [Mat.MUD, Mat.GRASS, Mat.FLOWERS, Mat.WATER], 0.8)
				continue
			if m in MEADOW and _near_mat(p, 34.0, [Mat.FOREST]):
				if gate > 0.06 + lush * 0.09:
					continue
				var name := _choose([[5, "edge_ferns"], [3, "edge_young"], [2, "edge_brush"], [1, "edge_log"],
						[1.2, "edge_stump"], [2, "edge_moss"], [0.8 if layout.theme == "autumn" else 0.3, "autumn"]])
				_cluster(name, p, MEADOW)
		y += step


## Biome dressing: one pass on a jittered grid over the biome regions. Density follows the
## biome strength (sparse at the soft rim, dense in the core); single flat bits everywhere,
## groups (graves, crypts, stalagmites, reeds, rotten logs, ...) away from den clearings,
## lily pads, duckweed, reeds and boardwalk planks in swamp water.
func _place_regions() -> void:
	if sites.is_empty():
		return
	var step := 22.0
	var tc := _town_clear()
	var y := rect.position.y + step
	while y < rect.end.y - 4.0:
		await _slice((y - rect.position.y) / rect.size.y)
		var x := rect.position.x + step
		while x < rect.end.x - 4.0:
			var p := Vector2(x + rng.randf_range(-8, 8), y + rng.randf_range(-6, 6))
			x += step
			var v := biome_power(p)
			if v < 0.12:
				continue
			var b := biome_at(p)
			if b == Biome.NONE:
				continue
			var m := mat_at(p)
			var gate := rng.randf()
			if m == Mat.BOG_WATER or m == Mat.SHALLOWS:
				if gate > 0.07 * v or _near_bridge(p, 90.0):
					continue
				var r := rng.randf()
				if m == Mat.BOG_WATER:
					_decal(_pick("boglily" if r < 0.6 else "duckweed"), p, rng.randf() < 0.5)
				elif r < 0.35 and not _near_den(p, 170.0):
					_put("cattails", p)
				elif r < 0.55:
					_decal(_pick("planks"), p, rng.randf() < 0.5)
				else:
					_decal(_pick("duckweed" if r < 0.8 else "marshgrass"), p, rng.randf() < 0.5)
				continue
			if not (m in BIOME_GROUND[b]) or _road_dist(p) < 6.0 or ((p - layout.town) / (tc * 1.1)).length() < 1.0:
				continue
			if gate < 0.16 * v:
				_decal(_pick(_choose(BIOME_BITS[b])), p, rng.randf() < 0.5)
				continue
			if gate > 0.22 * v or _near_den(p, 170.0):
				continue
			var name := _choose(REGION_RECIPES[b])
			if name == "gy_fence":
				_fence_run(p, rng.randi_range(2, 4), rng.randf() < 0.5, "ironfence")
				_cluster("gy_heath", p + Vector2(0, 20), BIOME_GROUND[b])
			else:
				_cluster(name, p, BIOME_GROUND[b])
		y += step


## Forest tree kind at `p`: dead twisted trees in graveyard regions, moss-hung trees in swamps.
func _tree_category_at(p: Vector2) -> String:
	var b := biome_at(p)
	if b == Biome.GRAVEYARD or b == Biome.SWAMP:
		if rng.randf() < biome_power(p) * 1.6:
			return "gravetree" if b == Biome.GRAVEYARD else "swamptree"
	return _tree_category()


## True if one of the 8 points `d` px around `p` has a material in `mats`.
func _near_mat(p: Vector2, d: float, mats: Array) -> bool:
	for i in 8:
		var a := i * TAU / 8.0
		if mat_at(p + Vector2(cos(a) * d, sin(a) * d * 0.7)) in mats:
			return true
	return false


func _water_edge(p: Vector2, d: float) -> bool:
	for i in 8:
		var a := i * TAU / 8.0
		if mat_at(p + Vector2(cos(a) * d, sin(a) * d * 0.7)) != Mat.WATER:
			return true
	return false


## Roads: grass and stones along the edges, puddles in the ruts, a signpost where each road
## leaves town and a milestone further out.
func _place_roadside() -> void:
	for road in layout.roads:
		var pts: PackedVector2Array = road.points
		var half := float(road.width) * 0.5
		var walked := 0.0
		var sign_done := false
		var stone_at := rng.randf_range(380.0, 620.0)
		for k in range(pts.size() - 1):
			var a := pts[k]
			var b := pts[k + 1]
			var dir := (b - a).normalized()
			var n := dir.orthogonal()
			var steps := int(a.distance_to(b) / 16.0)
			for i in steps:
				var c := a.lerp(b, (i + 0.5) / steps)
				walked += 16.0
				var in_town := ((c - layout.town) / _town_clear()).length() < 1.0
				if not sign_done and not in_town and walked > 40.0:
					sign_done = true
					var side := 1.0 if rng.randf() < 0.5 else -1.0
					var sp := c + n * side * (half + 12.0)
					if mat_at(sp) in MEADOW:
						_put("signpost", sp, null, true)
						_dress_base(sp, 10.0, 3)
				if sign_done and walked >= stone_at and stone_at > 0.0:
					var sp2 := c + n * (half + 9.0) * (1.0 if rng.randf() < 0.5 else -1.0)
					if mat_at(sp2) in MEADOW and not _near_den(sp2, 400.0):
						_put("milestone", sp2, null, true)
						stone_at = -1.0
				if _near_bridge(c, 120.0):
					continue
				# Puddles lie in the ruts now and then.
				if not in_town and rng.randf() < 0.035:
					var pp := c + n * float(road.width) * 0.2 * (1.0 if rng.randf() < 0.5 else -1.0)
					_decal(_pick_max("puddle", 34.0), pp, rng.randf() < 0.5)
				if rng.randf() < 0.12:
					_decal(_pick("pebbles" if rng.randf() < 0.6 else "rock"), c + n * rng.randf_range(-half * 0.7, half * 0.7), rng.randf() < 0.5)
				for side in [-1.0, 1.0]:
					if rng.randf() > 0.32:
						continue
					var p: Vector2 = c + n * side * (half + rng.randf_range(0.0, 12.0)) + dir * rng.randf_range(-6, 6)
					if not (mat_at(p) in GROUND) or mat_at(p) == Mat.MUD:
						continue
					var r := rng.randf()
					var cat := "tuft"
					if r < 0.3:
						cat = "tallgrass"
					elif r < 0.45:
						cat = "pebbles"
					elif r < 0.55:
						cat = "clover"
					elif r < 0.62 and rng.randf() < _flower_rate():
						cat = "flowers"
					elif r < 0.7:
						cat = "tallgrass_dry"
					_decal(_pick(cat), p, rng.randf() < 0.5)


## Den clearings: trampled mud with bones, a hide, gnawed branches; camps (goblins, bandits,
## trolls) also have a cold fire pit. Only flat decals (no tall props near dens), and the
## clearing rim gets ferns and tall grass.
func _place_dens() -> void:
	for den in layout.dens:
		var c: Vector2 = den.pos
		var kind := String(den.get("kind", "wolf"))
		var camp := kind in ["goblin", "goblin_shaman", "bandit", "troll"]
		var bio := _den_biome(den)
		if camp:
			var fp := c + Vector2(rng.randf_range(-70, 70), rng.randf_range(38, 60))
			if mat_at(fp) in DEN_GROUND:
				_decal(_pick("campfire"), fp, rng.randf() < 0.5)
				for i in 3:
					var a := rng.randf() * TAU
					_decal(_pick("twigs" if i < 2 else "pebbles"), fp + Vector2(cos(a) * 22, sin(a) * 12), rng.randf() < 0.5)
		var placed := 0
		for i in 40:
			if placed >= 18:
				break
			var p := c + Vector2(rng.randf_range(-118, 118), rng.randf_range(-74, 74))
			if not (mat_at(p) in DEN_GROUND) or p.distance_to(c) < 58.0:
				continue
			# Biome lairs: a third of the clutter is the biome's (candles, crystals, swamp mushrooms).
			if bio != Biome.NONE and rng.randf() < 0.35:
				_decal(_pick(_choose(BIOME_BITS[bio])), p, rng.randf() < 0.5)
				placed += 1
				continue
			var r := rng.randf()
			var cat := "bones"
			if r < 0.2:
				cat = "bones"
			elif r < 0.32:
				cat = "skull"
			elif r < 0.45:
				cat = "bone"
			elif r < 0.53:
				cat = "hide"
			elif r < 0.66:
				cat = "twigs"
			elif r < 0.8:
				cat = "pebbles"
			elif r < 0.88:
				cat = "puddle"
			else:
				cat = "mushrooms"
			var tex := _pick_max(cat, 34.0) if cat == "puddle" else _pick(cat)
			_decal(tex, p, rng.randf() < 0.5)
			placed += 1
		# Rim of the clearing: tall grass, ferns and stones where mud meets grass.
		for i in 26:
			var a := rng.randf() * TAU
			var p := c + Vector2(cos(a) * DEN_CLEAR.x, sin(a) * DEN_CLEAR.y) * rng.randf_range(0.55, 0.95)
			var m := mat_at(p)
			if bio != Biome.NONE and m in BIOME_GROUND[bio]:
				_decal(_pick(_choose(BIOME_BITS[bio])), p, rng.randf() < 0.5)
				continue
			if not (m in MEADOW):
				continue
			var cats := ["tallgrass", "fern", "tuft", "pebbles", "tallgrass_dry", "weeds"]
			_decal(_pick(cats[rng.randi() % cats.size()]), p, rng.randf() < 0.5)


## Town outskirts scenes (planned in _plan_vignettes): fences, hay, carts, a well, woodpiles.
func _place_vignettes() -> void:
	for v in _vignettes:
		var c: Vector2 = v.pos
		match String(v.kind):
			"farm":
				_fence_run(c + Vector2(-40, 18), rng.randi_range(3, 4), rng.randf() < 0.5)
				_put("haystack", c + Vector2(rng.randf_range(-10, 20), -14))
				_put("haybale", c + Vector2(36, -2))
				_put("wheelbarrow", c + Vector2(-34, -20))
				_put("sacks", c + Vector2(12, 14))
			"woodcutter":
				_put("woodpile", c + Vector2(-14, -8))
				_put("chopblock", c + Vector2(22, 8))
				_put("stump", c + Vector2(44, -14))
				_decal(_pick("twigs"), c + Vector2(4, 18))
				_put("log", c + Vector2(-46, 16))
				_put("barrels", c + Vector2(-50, -20))
			"cart":
				_put("cart", c)
				_put("sacks", c + Vector2(34, 10))
				_put("crates", c + Vector2(-36, -6))
				_put("barrels", c + Vector2(-20, 16))
				_decal(_pick("wheel"), c + Vector2(30, -18))
			"well":
				_put("well", c)
				_put("trough", c + Vector2(40, 12))
				_put("barrels", c + Vector2(-30, 10))
				_decal(_pick("puddle"), c + Vector2(22, 24))
			"yard":
				_fence_run(c + Vector2(-50, -10), rng.randi_range(2, 3), rng.randf() < 0.5)
				_put("crates", c + Vector2(20, 6))
				_put("barrels", c + Vector2(40, -8))
				_decal(_pick("campfire"), c + Vector2(-10, 26))
		_dress_base(c, 64.0, 8)


## Zone maps: the look of the places in layout.sites (logic lives in the game; this is only the
## dressing). Guard camps: a fire with the camp's clutter around it.
func _place_sites() -> void:
	for st: Dictionary in layout.sites:
		var c: Vector2 = st.pos
		match String(st.kind):
			"camp":
				_decal(_pick("campfire"), c)
				var bits: Array = ["totem", "skullpile", "hide", "crates", "bones"]
				for k in 4:
					var a := TAU * (k + rng.randf() * 0.5) / 4.0
					_put(bits[(k + rng.randi_range(0, 4)) % bits.size()], c + Vector2(cos(a) * 70.0, sin(a) * 44.0))
				_dress_base(c, 60.0, 6)


## A run of fence segments along one iso diagonal (rising or falling to the right), with a
## broken piece now and then.
func _fence_run(start: Vector2, n: int, rising: bool, kind: String = "fence") -> void:
	var cat := kind + ("_up" if rising else "_down")
	var tex := _pick(cat)
	if tex == null:
		return
	_fence_groups += 1
	var w := float(tex.get_width())
	# Chain post to post: measure the end posts' feet (lowest opaque pixel near each side).
	var img := tex.get_image()
	var foot := func(x0: int, x1: int) -> Vector2:
		for y in range(img.get_height() - 1, -1, -1):
			for x in range(x0, x1):
				if img.get_pixel(x, y).a > 0.5:
					return Vector2(x, y)
		return Vector2(x0, img.get_height() - 1)
	var l: Vector2 = foot.call(0, 6)
	var r: Vector2 = foot.call(img.get_width() - 6, img.get_width())
	var step := Vector2(r.x - l.x, r.y - l.y)
	var p := start
	for i in n:
		if i == n - 1 and rng.randf() < 0.4:
			_put(kind + "_broken", p + Vector2(-w * 0.25, 0), null, false, _fence_groups)
		else:
			_put(cat, p, tex, false, _fence_groups)
		p += step


func _place_meadow() -> void:
	# Map-provided decor first (visual only).
	for d in layout.data.get("decor", []):
		var k := String(d.get("kind", "bush"))
		var cat := "bush"
		if k.begins_with("flower"):
			cat = "flowers"
		elif catalog.has(k):
			cat = k
		if (cat == "flowers" and rng.randf() > _flower_rate()) or _near_path(d.pos, 30.0):
			continue
		_put(cat, d.pos)
	var area := rect.size.x * rect.size.y
	# Single tufts, flowers and pebbles, denser in lush zones...
	for i in int(area / 3500.0 * Config.TERRAIN_DETAIL_DENSITY):
		await _slice()
		var p := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if rng.randf() > 0.35 + _lush(p) * 0.65 or not _free_meadow(p, 10.0):
			continue
		var r := rng.randf()
		var cat := "tuft"
		if r < 0.18 and rng.randf() < _flower_rate():
			cat = "flowers"
		elif r < 0.3:
			cat = "tallgrass"
		elif r < 0.4:
			cat = "pebbles"
		elif r < 0.48:
			cat = "clover"
		elif r < 0.53:
			cat = "rock"
		elif r < 0.58 and layout.theme == "autumn":
			cat = "leaves"
		_decal(_pick(cat), p, rng.randf() < 0.5)
	# ...and hand-made looking groups.
	var autumn := layout.theme == "autumn"
	for i in int(area / 6500.0 * Config.TERRAIN_GROUP_DENSITY):
		await _slice()
		var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		var lush := _lush(c)
		if rng.randf() > 0.3 + lush * 0.7 or not _free_meadow(c, 26.0):
			continue
		if ((c - layout.town) / (_town_clear() * 0.85)).length() < 1.0:
			continue
		var name := _choose([
			[4.0 * _flower_rate() + 0.2, "flowerbed"], [1.2 * _flower_rate(), "poppies"], [5, "grass"],
			[2.5 if lush < 0.5 else 1.0, "dry"], [1.5, "weeds"], [3, "shrubs"], [1.5, "bushes"],
			[2.5, "rocks"], [2, "stones"], [1.2, "deadwood"], [1.2, "stump"],
			[2.0 if lush > 0.55 else 0.5, "grove"], [0.3, "fairy"], [1.6 if autumn else 0.4, "autumn"],
			[0.25, "cairn"], [3.0 if lush > 0.4 else 1.0, "thicket"], [3.0 * _flower_rate() + 0.5, "meadow_mix"],
			[1.5, "boulders"],
		])
		_cluster(name, c, MEADOW, 1.25, 1.5)
	# A couple of old campfire spots in the wild (travellers), away from dens and town.
	for i in int(area / 2500000.0) + 1:
		await _slice()
		for _try in 20:
			var c := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
			if _free_meadow(c, 40.0) and _is_clear(c, 60.0) and not _near_den(c, 450.0) and not _near_path(c, 50.0):
				_cluster("camp", c, MEADOW)
				break


func _free_meadow(p: Vector2, margin: float) -> bool:
	if not (mat_at(p) in MEADOW):
		return false
	for d in [Vector2(margin, 0), Vector2(-margin, 0), Vector2(0, margin * 0.6), Vector2(0, -margin * 0.6)]:
		if not (mat_at(p + d) in MEADOW):
			return false
	return true


# --- Navigation -------------------------------------------------------------------

## 1 px per NAV_CELL world cell, white = walkable, covering `rect` from its top-left corner.
## The mask is built once (load time: the loading screen and the digest both ask for it).
var _nav_cache: Image = null


func nav_mask() -> Image:
	if _nav_cache != null:
		return _nav_cache
	_nav_cache = _build_nav_mask()
	return _nav_cache


func _build_nav_mask() -> Image:
	var nw := int(ceilf(rect.size.x / NAV_CELL))
	var nh := int(ceilf(rect.size.y / NAV_CELL))
	var k := NAV_CELL / CELL
	var blocked := PackedByteArray()
	blocked.resize(nw * nh)
	# Blocked when at least half of its k x k ground cells are forest / water (cells past the
	# map edge count as blocked). Summed row by row: one pass over the id map.
	var bad := PackedInt32Array()
	bad.resize(nw)
	# Big maps sample every other ground cell in both directions (4x fewer reads, ~0.5 M nav cells).
	var st := 2 if rect.size.x >= STREAM_MIN_W else 1
	var samples := (k / st) * (k / st)
	for ny in nh:
		bad.fill(0)
		for sy in range(0, k, st):
			var y := ny * k + sy
			if y >= h:
				for nx in nw:
					bad[nx] += k / st
				continue
			var row := y * w
			for x in range(0, w, st):
				var m := ids[row + x]
				if m == Mat.FOREST or m == Mat.WATER or m == Mat.BOG_WATER:
					bad[x / k] += 1
			# Columns past the right edge (last nav column only).
			for x in range(w - w % st if st > 1 else w, nw * k, st):
				if x >= w:
					bad[x / k] += 1
		for nx in nw:
			blocked[ny * nw + nx] = 1 if bad[nx] * 2 >= samples else 0
	var origin := rect.position
	for s in solids:
		if not s.get("decor", false):
			_block_diamond(blocked, s, 0.0, nw, nh)
	var open_line := func(a: Vector2, b: Vector2, half_w: float, skip: Callable = Callable()) -> void:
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
				if nx >= 0 and ny >= 0 and nx < nw and ny < nh and (not skip.is_valid() or not skip.call(origin + Vector2(nx + 0.5, ny + 0.5) * NAV_CELL)):
					blocked[ny * nw + nx] = 0
				o += 6.0
	# Corridors to dens: walkable but invisible (no trail is drawn, dens stay hidden). They never
	# open water: a corridor that crosses a river does so on the bridge deck below.
	var wet := func(p: Vector2) -> bool:
		var m := mat_at(p)
		return m == Mat.WATER or m == Mat.BOG_WATER
	for path in layout.data.get("paths", []):
		open_line.call(path.from, path.to, float(path.get("width", 60.0)) * 0.35, wet)
	# Bridge decks are walkable across the water: exactly the drawn deck (and a bit of bank).
	for b in layout.bridges:
		var deck := bridge_deck(b)
		var ax: Vector2 = deck["axis"]
		var half: float = float(deck["half"]) + 24.0
		open_line.call(b.pos - ax * half, b.pos + ax * half, 14.0)
	var t0 := Time.get_ticks_msec()
	_add_decor_solids(blocked, nw, nh)
	var t1 := Time.get_ticks_msec()
	_keep_reachable(blocked, nw, nh)
	if _profile:
		print("TERRAIN   nav: decor solids %d ms, reach %d ms" % [t1 - t0, Time.get_ticks_msec() - t1])
	var px := PackedByteArray()
	px.resize(nw * nh)
	for i in nw * nh:
		px[i] = 0 if blocked[i] else 255
	return Image.create_from_data(nw, nh, false, Image.FORMAT_L8, px)


## Blocks the nav cells of a solid's footprint diamond. `grow` > 0 also blocks every cell the
## diamond merely touches (whole cells, so no half-blocked gaps for the path finder).
## Returns the indices of the cells it newly blocked.
func _block_diamond(blocked: PackedByteArray, s: Dictionary, grow: float, nw: int, nh: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var origin := rect.position
	var c: Vector2 = s.pos
	var hf: Vector2 = s.half
	var g := Vector2(grow, grow)
	var lo := Vector2i(((c - hf - g - origin) / NAV_CELL).floor())
	var hi := Vector2i(((c + hf + g - origin) / NAV_CELL).floor())
	for ny in range(lo.y, hi.y + 1):
		for nx in range(lo.x, hi.x + 1):
			if nx < 0 or ny < 0 or nx >= nw or ny >= nh:
				continue
			var p := origin + Vector2(nx + 0.5, ny + 0.5) * NAV_CELL - c
			if maxf(absf(p.x) - grow, 0.0) / hf.x + maxf(absf(p.y) - grow, 0.0) / hf.y <= 1.0:
				var i := ny * nw + nx
				if not blocked[i]:
					out.append(i)
				blocked[i] = 1
	return out


## Terrain-dressing solids (rocks, logs, carts, fences, ...) block whole nav cells, but only if
## they never cut anything off: every cell reachable from the town without them must stay
## reachable with them. Solids near a lost cell are dropped (sprite removed), then re-checked.
func _add_decor_solids(blocked: PackedByteArray, nw: int, nh: int) -> void:
	var seen0 := _reach(blocked, nw, nh)
	for attempt in 4:
		var trial := blocked.duplicate()
		var owned := {}
		for s in solids:
			if s.get("decor", false):
				for i in _block_diamond(trial, s, NAV_CELL * 0.5, nw, nh):
					owned[i] = true
		var seen1 := _reach(trial, nw, nh)
		var lost: Array[Vector2] = []
		for i in nw * nh:
			if seen0[i] and not seen1[i] and not owned.has(i):
				lost.append(rect.position + Vector2(i % nw + 0.5, i / nw + 0.5) * NAV_CELL)
		if lost.is_empty():
			for i in nw * nh:
				blocked[i] = trial[i]
			return
		dropped_solids += 1
		var keep: Array[Dictionary] = []
		for s in solids:
			var drop := false
			if s.get("decor", false):
				var r := (s.half as Vector2).length() + NAV_CELL * 3.0
				for q in lost:
					if q.distance_to(s.pos) < r:
						drop = true
						break
			if drop:
				var spr: Variant = s.get("sprite")
				if is_instance_valid(spr):
					(spr as Node).queue_free()
				if s.has("spec") and streamer != null:
					streamer.remove(int(s["spec"]))
			else:
				keep.append(s)
		solids = keep
	push_warning("Terrain: decor solids still cut off cells; ignoring them for navigation")


## Cells reachable from the town (4-neighbour flood fill).
func _reach(blocked: PackedByteArray, nw: int, nh: int) -> PackedByteArray:
	var start := Vector2i(((layout.town - rect.position) / NAV_CELL).floor())
	var seen := PackedByteArray()
	seen.resize(nw * nh)
	if start.x < 0 or start.y < 0 or start.x >= nw or start.y >= nh:
		return seen
	# Flood fill over cell indices (marked when pushed, so each cell is pushed at most once).
	var stack := PackedInt32Array()
	var s0 := start.y * nw + start.x
	if blocked[s0]:
		return seen
	seen[s0] = 1
	stack.append(s0)
	var top := 1
	while top > 0:
		top -= 1
		var i := stack[top]
		var x := i % nw
		var n := -1
		for d in 4:
			match d:
				0:
					n = i + 1 if x < nw - 1 else -1
				1:
					n = i - 1 if x > 0 else -1
				2:
					n = i + nw if i + nw < nw * nh else -1
				3:
					n = i - nw if i >= nw else -1
			if n >= 0 and not seen[n] and not blocked[n]:
				seen[n] = 1
				if top < stack.size():
					stack[top] = n
				else:
					stack.append(n)
				top += 1
	return seen


## Blocks every walkable cell that cannot be reached from the town.
func _keep_reachable(blocked: PackedByteArray, nw: int, nh: int) -> void:
	var seen := _reach(blocked, nw, nh)
	for i in nw * nh:
		if not seen[i]:
			blocked[i] = 1
