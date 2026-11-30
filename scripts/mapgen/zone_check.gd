class_name ZoneCheck
extends RefCounted
## Validators for zone maps (docs/MAPGEN-PLAN.md 3.7). validate() is cheap and runs on every
## generation (a failure retries the attempt); closed() rasterizes the blockers and checks that
## no zone leaks into another except through its gates (batch tool only: it is slower).

## Least distance from the castle to the zone border (build area inside its own zone).
const TOWN_DEPTH := 300.0
const LEAK_CELL := 32.0


static func validate(g: ZoneGen) -> Array[String]:
	var errs: Array[String] = []
	var layout := g.layout
	if float(g.zones[g.start].get("core_depth", 0.0)) < TOWN_DEPTH:
		errs.append("start zone too thin (%d px)" % int(g.zones[g.start].get("core_depth", 0.0)))
	for d in layout.dens:
		if not d.has("near_town") and (d["pos"] as Vector2).distance_to(layout.town) < g.den_from_town() * 0.9:
			errs.append("lair %s too close to the castle" % d.get("name", ""))
	for i in g.zones.size():
		var z := g.zones[i]
		# Difficulty grows with distance: some shallower neighbour is not of a higher tier.
		if i != g.start:
			var ok := false
			for n in g._neighbors(i):
				if int(g.zones[n]["depth"]) < int(z["depth"]) and int(g.zones[n]["tier"]) <= int(z["tier"]):
					ok = true
			if not ok:
				errs.append("tier drops into %s (T%d)" % [z["id"], z["tier"]])
		if str(z["type"]) in ["wild", "boss"] and (z["dens"] as Array).is_empty() and not (z.has("lairs") and int(_lo(z["lairs"])) == 0):
			errs.append("zone %s has no lair" % z["id"])
		if str(z["type"]) == "boss":
			for l in g.links:
				if (int(l["a"]) == i and int(l["b"]) == g.start) or (int(l["b"]) == i and int(l["a"]) == g.start):
					errs.append("boss zone %s borders the start" % z["id"])
		if float(z.get("area", 0.0)) < float(z.get("area_goal", 0.0)) * 0.45:
			errs.append("zone %s too small (%d%% of its goal)" % [z["id"], int(100.0 * float(z["area"]) / float(z["area_goal"]))])
	# Template requirements: named markers and lair tags (campaign events rely on them).
	var req: Dictionary = g.tpl.get("require", {})
	var markers: Dictionary = g.kit.data.get("markers", {})
	for m: String in req.get("markers", []):
		if not markers.has(m):
			errs.append("missing marker %s" % m)
	var tags := {}
	for d in layout.dens:
		if d.has("tag"):
			tags[d["tag"]] = int(tags.get(d["tag"], 0)) + 1
	var want_tags: Dictionary = req.get("tags", {})
	for t: String in want_tags:
		if int(tags.get(t, 0)) != int(want_tags[t]):
			errs.append("lair tag %s: %d, want %d" % [t, int(tags.get(t, 0)), int(want_tags[t])])
	# Big maps: obstacle budget (props are streamed, but the nav mask and generation scale).
	var mpx := g.size.x * g.size.y / 1000000.0
	if layout.obstacles.size() > int(mpx * 60.0) + 200:
		errs.append("too many obstacles (%d)" % layout.obstacles.size())
	return errs


static func _lo(v: Variant) -> int:
	return int(v[0]) if v is Array else int(v)


## Leaks between zones: blocking is rasterized pessimistically (the smallest the terrain may
## paint a forest or wall), gate corridors are closed, and a flood from every zone's core must
## not get deep into another zone. Returns the leaking pairs ("a>b").
static func closed(layout: MapLayout, debug_png: String = "") -> Array[String]:
	var grid: Dictionary = layout.data.get("zone_grid", {})
	if grid.is_empty():
		return []
	var rect := layout.rect()
	var w := int(ceilf(rect.size.x / LEAK_CELL))
	var h := int(ceilf(rect.size.y / LEAK_CELL))
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	var fill := func(c: Vector2, radii: Vector2, value: int) -> void:
		var lo := Vector2i(((c - radii - rect.position) / LEAK_CELL).floor()).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
		var hi := Vector2i(((c + radii - rect.position) / LEAK_CELL).ceil()).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var p := rect.position + Vector2(x + 0.5, y + 0.5) * LEAK_CELL
				if ((p - c) / radii).length() <= 1.0:
					blocked[y * w + x] = value
	var line := func(a: Vector2, b: Vector2, half: float, value: int) -> void:
		var steps := int(a.distance_to(b) / 12.0) + 1
		for s in steps + 1:
			fill.call(a.lerp(b, float(s) / steps), Vector2(half, half), value)
	# Map edge (the border forest is at least ~40 px deep).
	for y in h:
		for x in w:
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				blocked[y * w + x] = 1
	for wl: Dictionary in layout.data.get("walls", []):
		var r: float = wl["radius"]
		fill.call(wl["center"], Vector2(r * 0.8, r * 0.64), 1)  # terrain paints them with wobble 0.18
	for f in layout.forests:
		var r: float = f["radius"]
		fill.call(f["center"], Vector2(r * 0.7, r * 0.56), 1)
	for wt in layout.water:
		if wt["kind"] == "river":
			var pts: PackedVector2Array = wt["points"]
			for i in pts.size() - 1:
				line.call(pts[i], pts[i + 1], float(wt["width"]) * 0.45, 1)
	# Openings: invisible corridors and bridges.
	for p: Dictionary in layout.data.get("paths", []):
		line.call(p["from"], p["to"], float(p.get("width", 60.0)) * 0.35, 0)
	for b in layout.bridges:
		var bd: Vector2 = (b["dir"] as Vector2).normalized()
		line.call(b["pos"] - bd * 110.0, b["pos"] + bd * 110.0, 18.0, 0)
	# Close the gates.
	for l in layout.links:
		if l.has("pos"):
			var g: Vector2 = l["pos"]
			var d: Vector2 = l["dir"]
			var n := d.orthogonal()
			# The whole gap (the corridor through the belt) becomes wall.
			var hw := float(l["width"]) / 2.0 + 60.0
			var t := -170.0
			while t <= 170.0:
				line.call(g + d * t - n * hw, g + d * t + n * hw, 20.0, 1)
				t += 24.0
	return _leaks(layout, blocked, w, h, LEAK_CELL, debug_png)


## Same check on the real navigation mask of a built terrain (Terrain.nav_mask(): white =
## walkable, NAV_CELL px per pixel), with the gate gaps closed.
static func closed_nav(layout: MapLayout, nav: Image, cell: float, debug_png: String = "") -> Array[String]:
	var w := nav.get_width()
	var h := nav.get_height()
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	var data := nav.get_data()
	for i in w * h:
		blocked[i] = 1 if data[i] < 128 else 0
	var rect := layout.rect()
	for l in layout.links:
		if not l.has("pos"):
			continue
		var g: Vector2 = l["pos"]
		var d: Vector2 = l["dir"]
		var n := d.orthogonal()
		var hw := float(l["width"]) / 2.0 + 60.0
		var t := -170.0
		while t <= 170.0:
			var o := -hw
			while o <= hw:
				var c := Vector2i(((g + d * t + n * o - rect.position) / cell).floor())
				if c.x >= 0 and c.y >= 0 and c.x < w and c.y < h:
					blocked[c.y * w + c.x] = 1
				o += cell * 0.5
			t += cell * 0.5
	return _leaks(layout, blocked, w, h, cell, debug_png)


static func _leaks(layout: MapLayout, blocked: PackedByteArray, w: int, h: int, cell: float, debug_png: String) -> Array[String]:
	var grid: Dictionary = layout.data.get("zone_grid", {})
	var rect := layout.rect()
	var gcell: float = grid["cell"]
	var gw: int = grid["w"]
	var zone_of: PackedInt32Array = grid["zone"]
	var depth: PackedFloat32Array = grid["depth"]
	var leaks: Array[String] = []
	if zone_of.is_empty() or depth.size() != zone_of.size():
		return ["no distance field"]
	for zi in layout.zones.size():
		var c: Vector2 = layout.zones[zi]["center"]
		var s := Vector2i(((c - rect.position) / cell).floor())
		var si := s.y * w + s.x
		if blocked[si]:
			continue
		var seen := PackedByteArray()
		seen.resize(w * h)
		var stack := PackedInt32Array([si])
		seen[si] = 1
		var found := {}
		while not stack.is_empty():
			var i := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			var x := i % w
			var p := rect.position + Vector2(x + 0.5, i / w + 0.5) * cell
			var gc := Vector2i(((p - rect.position) / gcell).floor()).clamp(Vector2i.ZERO, Vector2i(gw - 1, depth.size() / gw - 1))
			var gi := gc.y * gw + gc.x
			if zone_of[gi] != zi and depth[gi] >= 120.0:
				found[zone_of[gi]] = true
				continue
			for n: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if n >= 0 and n < w * h and not seen[n] and not blocked[n]:
					seen[n] = 1
					stack.append(n)
		for o: int in found:
			leaks.append("%s>%s" % [layout.zones[zi]["id"], layout.zones[o]["id"]])
		if debug_png != "" and not found.is_empty():
			var img := Image.create(w, h, false, Image.FORMAT_RGB8)
			for i in w * h:
				var col := Color(0.1, 0.3, 0.1) if blocked[i] else Color(0.6, 0.6, 0.5)
				if seen[i]:
					col = Color(0.9, 0.3, 0.3)
				img.set_pixel(i % w, i / w, col)
			img.save_png(debug_png.replace(".png", "_%s.png" % layout.zones[zi]["id"]))
	return leaks



## Lairs and zone cores the castle cannot walk to on a real navigation mask.
static func unreachable_nav(layout: MapLayout, nav: Image, cell: float) -> Array[String]:
	var w := nav.get_width()
	var h := nav.get_height()
	var data := nav.get_data()
	var rect := layout.rect()
	var to_i := func(p: Vector2) -> int:
		var c := Vector2i(((p - rect.position) / cell).floor()).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
		return c.y * w + c.x
	var seen := PackedByteArray()
	seen.resize(w * h)
	var s: int = to_i.call(layout.town + Vector2(0, 90))
	var stack := PackedInt32Array([s])
	seen[s] = 1
	while not stack.is_empty():
		var i := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var x := i % w
		for n: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
			if n >= 0 and n < w * h and not seen[n] and data[n] >= 128:
				seen[n] = 1
				stack.append(n)
	var out: Array[String] = []
	var near_seen := func(p: Vector2, r: float) -> bool:
		var k := int(r / cell)
		var c := Vector2i(((p - rect.position) / cell).floor())
		for y in range(c.y - k, c.y + k + 1):
			for x in range(c.x - k, c.x + k + 1):
				if x >= 0 and y >= 0 and x < w and y < h and seen[y * w + x]:
					return true
		return false
	for d in layout.dens:
		if not near_seen.call(d["pos"], 110.0):
			out.append("lair %s (%s)" % [d.get("name", ""), d.get("zone", "")])
	for z in layout.zones:
		if not near_seen.call(z["center"], 200.0):
			out.append("zone %s" % z["id"])
	return out
