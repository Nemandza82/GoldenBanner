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
		_disc(img, to_px.call(d["pos"]), 50.0 * scale, Color(0.8, 0.15, 0.1))
	return img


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
