class_name LayoutPreview
extends RefCounted
## Debug picture of a MapLayout (main.gd --layout-png=<file>): forests dark green, water blue,
## bridges tan, roads brown, patches, obstacles grey/red, den paths faint, dens red, town gold.


static func render(layout: MapLayout, scale: float = 0.25) -> Image:
	var size := Vector2i(layout.size * scale)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	img.fill(Color(0.33, 0.45, 0.25))
	var o := layout.size / 2.0
	var to_px := func(p: Vector2) -> Vector2: return (p + o) * scale
	_zones(img, layout, scale)
	if layout.forest_border:
		var b := 60.0 * scale
		img.fill_rect(Rect2i(0, 0, size.x, int(b)), Color(0.12, 0.25, 0.12))
		img.fill_rect(Rect2i(0, size.y - int(b), size.x, int(b)), Color(0.12, 0.25, 0.12))
		img.fill_rect(Rect2i(0, 0, int(b), size.y), Color(0.12, 0.25, 0.12))
		img.fill_rect(Rect2i(size.x - int(b), 0, int(b), size.y), Color(0.12, 0.25, 0.12))
	for pt in layout.patches:
		var c := Color(0.45, 0.35, 0.22) if pt["material"] != "meadow" else Color(0.42, 0.55, 0.3)
		_disc(img, to_px.call(pt["center"]), float(pt["radius"]) * scale, c)
	for f in layout.forests:
		_disc(img, to_px.call(f["center"]), float(f["radius"]) * scale, Color(0.2, 0.33, 0.18))
	for p in layout.data.get("paths", []):
		_line(img, to_px.call(p["from"]), to_px.call(p["to"]), float(p["width"]) * scale, Color(0.4, 0.5, 0.32))
	for r in layout.roads:
		var pts: PackedVector2Array = r["points"]
		for i in pts.size() - 1:
			_line(img, to_px.call(pts[i]), to_px.call(pts[i + 1]), float(r["width"]) * scale, Color(0.55, 0.4, 0.25))
	for w in layout.water:
		if w["kind"] == "pond":
			_disc(img, to_px.call(w["center"]), float(w["radius"]) * scale, Color(0.2, 0.35, 0.6))
		else:
			var pts: PackedVector2Array = w["points"]
			for i in pts.size() - 1:
				_line(img, to_px.call(pts[i]), to_px.call(pts[i + 1]), float(w["width"]) * scale, Color(0.2, 0.35, 0.6))
	for b in layout.bridges:
		var p: Vector2 = b["pos"]
		var d: Vector2 = b["dir"]
		_line(img, to_px.call(p - d * 70.0), to_px.call(p + d * 70.0), 30.0 * scale, Color(0.75, 0.65, 0.5))
	for ob in layout.obstacles:
		var c := Color(0.1, 0.2, 0.1)
		match ob["kind"]:
			"rock", "cliff": c = Color(0.45, 0.45, 0.48)
			"ruins": c = Color(0.6, 0.5, 0.65)
		_disc(img, to_px.call(ob["pos"]), float(ob["radius"]) * scale, c)
	_disc(img, to_px.call(layout.town), 40.0 * scale, Color(1, 0.85, 0.3))
	for d in layout.dens:
		var col := Color(0.8, 0.15, 0.1)
		if d.has("boss_slot"):
			col = Color(0.85, 0.1, 0.85)
		_disc(img, to_px.call(d["pos"]), 50.0 * scale, col)
		# Tier pips above the lair.
		for t in int(d.get("tier", 0)):
			_disc(img, to_px.call(d["pos"] + Vector2(-60.0 + t * 30.0, -90.0)), maxf(1.5, 10.0 * scale), Color(1, 1, 1))
	# Sites: chests gold, shrines cyan, ruins violet, guard camps dark red.
	for st in layout.sites:
		var col := Color(1, 0.8, 0.2)
		match str(st["kind"]):
			"shrine": col = Color(0.4, 0.9, 1.0)
			"ruins": col = Color(0.7, 0.45, 0.9)
			"camp": col = Color(0.55, 0.1, 0.05)
		var p: Vector2 = to_px.call(st["pos"])
		var hs := maxf(2.0, 26.0 * scale)
		img.fill_rect(Rect2i(int(p.x - hs), int(p.y - hs), int(hs * 2.0), int(hs * 2.0)), col)
	# Gates: open white, guarded red, bridge tan, sealed black; rally points yellow.
	for l in layout.links:
		if not l.has("pos"):
			continue
		var g: Vector2 = l["pos"]
		var n: Vector2 = (l["dir"] as Vector2).orthogonal()
		var hw := float(l["width"]) / 2.0
		var col := Color(1, 1, 1)
		match str(l["gate"]):
			"guard", "toll": col = Color(1, 0.2, 0.2)
			"bridge", "ford": col = Color(0.85, 0.7, 0.45)
			"sealed": col = Color(0, 0, 0)
		_line(img, to_px.call(g - n * hw), to_px.call(g + n * hw), maxf(2.0, 24.0 * scale), col)
		if l.has("rally"):
			_disc(img, to_px.call(l["rally"]), maxf(2.0, 18.0 * scale), Color(1, 0.9, 0.2))
	return img


## Zone map underlay: every zone tinted by its biome (darker = higher tier), the walls on top.
const BIOME_COLORS := {"meadow": Color(0.42, 0.55, 0.3), "forest": Color(0.28, 0.45, 0.25), "mountain": Color(0.5, 0.48, 0.45),
	"graveyard": Color(0.45, 0.45, 0.5), "swamp": Color(0.35, 0.42, 0.3)}


static func _zones(img: Image, layout: MapLayout, scale: float) -> void:
	var grid: Dictionary = layout.data.get("zone_grid", {})
	if grid.is_empty():
		return
	var cell: float = grid["cell"]
	var gw: int = grid["w"]
	var gh: int = grid["h"]
	var zone_of: PackedInt32Array = grid["zone"]
	var cols: Array[Color] = []
	for z in layout.zones:
		var c: Color = BIOME_COLORS.get(str(z["biome"]), Color(0.4, 0.5, 0.3))
		c = c.darkened(0.09 * int(z["tier"]))
		if str(z["type"]) == "start":
			c = c.lightened(0.15)
		cols.append(c)
	var cs := cell * scale
	for i in gw * gh:
		var x := i % gw
		var y := i / gw
		img.fill_rect(Rect2i(int(x * cs), int(y * cs), int(ceilf(cs)) + 1, int(ceilf(cs)) + 1), cols[zone_of[i]])
	var o := layout.size / 2.0
	for wl: Dictionary in layout.data.get("walls", []):
		_disc(img, ((wl["center"] as Vector2) + o) * scale, float(wl["radius"]) * 0.75 * scale, Color(0.1, 0.2, 0.1))


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in range(maxi(0, int(c.y - r)), mini(h, int(c.y + r) + 1)):
		for x in range(maxi(0, int(c.x - r)), mini(w, int(c.x + r) + 1)):
			if Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, col)


static func _line(img: Image, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var steps := int(a.distance_to(b)) + 1
	for i in steps + 1:
		_disc(img, a.lerp(b, float(i) / steps), maxf(1.0, width / 2.0), col)
