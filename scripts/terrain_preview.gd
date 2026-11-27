extends SceneTree
## Dev tool: renders the terrain of the demo layout (or a seed) without the game and saves
## screenshots. Usage:
##   godot --path . -s res://scripts/terrain_preview.gd -- --out=<file.png> [--cam=x,y,zoom]
##     [--size=1280x720] [--nav] [--units] [--map=<id> --seed=N]  (default: demo layout)
## Several --cam/--out pairs may be given as --shots=x,y,zoom,file;x,y,zoom,file

var _shots: Array = []
var _frames := 0
var _cam: Camera2D
var _args := {}
var _built := false


func _initialize() -> void:
	var args := _args
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("shots"):
		for s in String(args["shots"]).split(";"):
			var p := s.split(",")
			_shots.append([Vector2(float(p[0]), float(p[1])), float(p[2]), p[3]])
	else:
		var c := String(args.get("cam", "0,0,1")).split(",")
		_shots.append([Vector2(float(c[0]), float(c[1])), float(c[2]), String(args.get("out", "terrain.png"))])
	var sz := String(args.get("size", "1280x720")).split("x")
	root.size = Vector2i(int(sz[0]), int(sz[1]))


## Built on the first frame: the Game autoload is not an identifier in a main-loop script.
func _build() -> void:
	var args := _args
	var game: Node = root.get_node("Game")
	var world := Node2D.new()
	world.y_sort_enabled = true
	root.add_child(world)
	var layout: MapLayout = null
	if args.has("map"):
		layout = MapGen.generate_map(String(args["map"]), int(args.get("seed", "1")))
	var rect: Rect2 = layout.rect() if layout else WorldMap.RECT
	game.reset(rect, world)
	var t0 := Time.get_ticks_msec()
	var terrain := WorldMap.build(world, layout)
	print("terrain built in %d ms, %d nodes" % [Time.get_ticks_msec() - t0, world.get_child_count() + terrain._decals.get_child_count()])
	if args.has("nav"):
		_draw_nav(world)
	if args.has("units"):
		_add_units(world)
	Lighting.set_daylight(float(args.get("day", str(Lighting.DEFAULT_DAYLIGHT))))
	_cam = Camera2D.new()
	world.add_child(_cam)
	_apply(0)


func _apply(i: int) -> void:
	_cam.position = _shots[i][0]
	_cam.zoom = Vector2.ONE * float(_shots[i][1])


func _process(_delta: float) -> bool:
	if not _built:
		_built = true
		_build()
		return false
	_frames += 1
	if _args.has("fps") and _frames == 6:
		var t0 := Time.get_ticks_usec()
		for i in 120:
			RenderingServer.force_draw(false)
		var ms := (Time.get_ticks_usec() - t0) / 120000.0
		var lights := root.find_children("*", "PointLight2D", true, false).size()
		print("frame %.2f ms (~%d fps), PointLight2D: %d" % [ms, int(1000.0 / ms), lights])
	if _frames % 6 == 0:
		var shot: Array = _shots.pop_front()
		root.get_texture().get_image().save_png(shot[2])
		print("saved ", shot[2])
		if _shots.is_empty():
			return true
		_apply(0)
	return false


func _draw_nav(world: Node2D) -> void:
	var nav: AStarGrid2D = root.get_node("Game").nav
	var img := Image.create(nav.region.size.x, nav.region.size.y, false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := nav.region.position + Vector2i(x, y)
			if nav.is_point_solid(c):
				img.set_pixel(x, y, Color(1, 0, 0, 0.35))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.scale = Vector2(16, 16)
	s.position = Vector2(nav.region.position * 16)
	s.z_index = 100
	world.add_child(s)


func _add_units(world: Node2D) -> void:
	# Static unit + building sprites for scale comparison.
	var put := func(path: String, pos: Vector2) -> void:
		var s := Sprite2D.new()
		s.texture = load(path)
		s.centered = false
		s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height())
		s.position = pos
		world.add_child(s)
	var lit := not _args.has("nolights")
	for b in [["castle", WorldMap.TOWN + Vector2(0, 80)], ["tavern", WorldMap.TOWN + Vector2(290, 100)],
			["guild_warrior", WorldMap.TOWN + Vector2(-290, 170)], ["blacksmith", WorldMap.TOWN + Vector2(60, -150)],
			["lair", WorldMap.DENS[1] + Vector2(0, 40)]]:
		var s := Sprite2D.new()
		s.texture = load("res://assets/buildings/%s.png" % b[0])
		s.centered = false
		s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height())
		s.position = b[1]
		world.add_child(s)
		CastShadow.attach(s, {"static": true, "base_y": -s.texture.get_width() * 0.25, "length": 0.32})
		if lit:
			BuildingLights.attach(s, b[0])
	for i in 4:
		put.call("res://assets/units/warrior/walk_S_0.png", WorldMap.TOWN + Vector2(-120 + i * 70, 200))
		put.call("res://assets/units/rogue/walk_SE_0.png", Vector2(470 + i * 30, -200 - i * 15))
		put.call("res://assets/units/wolf/walk_E_0.png", WorldMap.DENS[1] + Vector2(-140 + i * 50, 90))
