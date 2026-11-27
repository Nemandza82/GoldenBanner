class_name WorldMap
extends RefCounted
## Builds the ground, roads and nature props of the demo map (deterministic seed).

const GRASS := preload("res://assets/ground/grass.png")
const DIRT := preload("res://assets/ground/dirt.png")
const PINES := ["pine_0", "pine_1", "pine_2", "pine_3", "pine_4", "pine_5", "pine_6", "pine_7"]
const SMALL := ["rock_0", "rock_1", "rock_2", "bush_0", "bush_1", "bush_2", "stump", "dead_0", "dead_1"]

var root: Node2D
var rect: Rect2
var rng := RandomNumberGenerator.new()
## Places that must stay free of props: [center, radius].
var _clear: Array = []
var _roads: Array[PackedVector2Array] = []


func _init(world: Node2D, world_rect: Rect2) -> void:
	root = world
	rect = world_rect
	rng.seed = 7


func build_ground() -> void:
	var g := Sprite2D.new()
	g.texture = GRASS
	g.centered = false
	g.region_enabled = true
	g.region_rect = Rect2(Vector2.ZERO, rect.size + Vector2(512, 512))
	g.position = rect.position - Vector2(256, 256)
	g.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	g.modulate = Color(1.25, 1.25, 1.15)
	g.z_index = -20
	root.add_child(g)


func dirt_patch(center: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	var n := 28
	for i in n:
		var a := TAU * i / n
		var rr := r * rng.randf_range(0.85, 1.1)
		pts.append(center + Vector2(cos(a) * rr, sin(a) * rr * 0.6))
	var p := Polygon2D.new()
	p.polygon = pts
	p.uv = pts
	p.texture = DIRT
	p.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	p.z_index = -19
	root.add_child(p)
	_clear.append([center, r * 1.1])


func road(a: Vector2, b: Vector2) -> void:
	var pts := PackedVector2Array()
	var mid := (a + b) / 2.0 + (b - a).orthogonal().normalized() * rng.randf_range(-120.0, 120.0)
	for i in 21:
		var t := i / 20.0
		var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		pts.append(p + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)))
	var l := Line2D.new()
	l.points = pts
	l.width = 46.0
	l.texture = DIRT
	l.texture_mode = Line2D.LINE_TEXTURE_TILE
	l.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.z_index = -19
	root.add_child(l)
	_roads.append(pts)


func keep_clear(center: Vector2, r: float) -> void:
	_clear.append([center, r])


func _is_clear(p: Vector2, margin: float) -> bool:
	for c in _clear:
		if p.distance_to(c[0]) < c[1] + margin:
			return false
	for pts in _roads:
		for q in pts:
			if p.distance_to(q) < 40.0 + margin:
				return false
	return true


func prop(name: String, pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/props/%s.png" % name)
	s.offset = Vector2(0, -s.texture.get_height() / 2.0 + 4.0)
	s.position = pos
	s.flip_h = rng.randf() < 0.5
	root.add_child(s)
	if name.begins_with("pine") or name.begins_with("dead"):
		Game.block_circle(pos, 9.0)
	elif name.begins_with("rock"):
		Game.block_circle(pos, s.texture.get_width() * 0.4)


func scatter_forest(lairs: Array[Vector2]) -> void:
	# Dense belt along the map border.
	var step := 34.0
	var x := rect.position.x
	while x < rect.end.x:
		for row in 3:
			_try_tree(Vector2(x + rng.randf_range(-12, 12), rect.position.y + 20 + row * 34 + rng.randf_range(-8, 8)))
			_try_tree(Vector2(x + rng.randf_range(-12, 12), rect.end.y - 10 - row * 34 + rng.randf_range(-8, 8)))
		x += step
	var y := rect.position.y
	while y < rect.end.y:
		for row in 3:
			_try_tree(Vector2(rect.position.x + 20 + row * 40 + rng.randf_range(-8, 8), y + rng.randf_range(-10, 10)))
			_try_tree(Vector2(rect.end.x - 20 - row * 40 + rng.randf_range(-8, 8), y + rng.randf_range(-10, 10)))
		y += step * 0.7
	# Woods around the lairs.
	for c in lairs:
		for i in 70:
			var a := rng.randf() * TAU
			var r := rng.randf_range(150.0, 330.0)
			_try_tree(c + Vector2(cos(a) * r, sin(a) * r * 0.65))
	# Scattered groves and small props everywhere else.
	for i in 26:
		var center := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		for k in rng.randi_range(3, 8):
			_try_tree(center + Vector2(rng.randf_range(-70, 70), rng.randf_range(-45, 45)))
	for i in 140:
		var p := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if _is_clear(p, 10.0):
			prop(SMALL[rng.randi() % SMALL.size()], p)


func _try_tree(p: Vector2) -> void:
	if not rect.grow(10).has_point(p) or not _is_clear(p, 14.0):
		return
	prop(PINES[rng.randi() % PINES.size()], p)
