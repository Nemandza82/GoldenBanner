class_name TerrainStreamer
extends Node
## Streams the tall terrain props (trees, rocks, ruins...) of big maps: Terrain records each one
## as a spec instead of a node, and only the bins near the camera exist as Sprite2D + CastShadow.
## Placement is unchanged (specs are recorded in the same order with the same values), so a
## streamed map looks exactly like a fully built one wherever the camera is.
## Nodes are created and freed, never detached and re-added: CastShadow builds its shadow in
## _ready and frees it in _exit_tree.
## Navigation does not depend on these nodes (Terrain.nav_mask works from its solids list).

## Bin size in world px; specs are binned by their ground point.
const BIN := 512.0
## A bin is loaded when it comes within LOAD_MARGIN px of the visible rect and freed once it is
## farther than FREE_MARGIN px (the gap is hysteresis: panning back and forth does not thrash).
const LOAD_MARGIN := 320.0
const FREE_MARGIN := 1100.0
## Work per frame (sprites created / freed), so a new row of bins never stalls a frame.
const CREATE_BUDGET := 350
const FREE_BUDGET := 900
const CHECK_INTERVAL := 0.1

var root: Node2D
## Spec arrays (index = spec id). A removed spec keeps its slot with a null texture.
var _tex: Array[Texture2D] = []
var _pos := PackedVector2Array()
var _flip := PackedByteArray()
var _shadow := PackedByteArray()
var _ground_y := PackedFloat32Array()
## Bin -> PackedInt32Array of spec ids.
var _bins: Dictionary = {}
## Bin -> Array[Sprite2D] for loaded bins (complete or partly created).
var _loaded: Dictionary = {}
## Bins waiting to be created, nearest first: [bin, next spec index within it].
var _queue: Array = []
var _free_queue: Array[Node] = []
var _wanted := Rect2i()
var _timer := 0.0
var _all := Rect2()
## Spec id of the last add() (Terrain keeps it on solids so a dropped solid can be removed).
var last_id := -1


func add(tex: Texture2D, pos: Vector2, flip: bool, shadow: bool, ground_y: float) -> int:
	last_id = _tex.size()
	_tex.append(tex)
	_pos.append(pos.round())
	_flip.append(1 if flip else 0)
	_shadow.append(1 if shadow else 0)
	_ground_y.append(ground_y)
	var key := Vector2i((pos / BIN).floor())
	var ids: PackedInt32Array = _bins.get(key, PackedInt32Array())
	ids.append(last_id)
	_bins[key] = ids
	return last_id


## Drops a spec for good (Terrain.nav_mask removing a solid that cut off a passage).
func remove(id: int) -> void:
	if id < 0 or id >= _tex.size():
		return
	_tex[id] = null


func spec_count() -> int:
	return _tex.size()


func loaded_count() -> int:
	var n := 0
	for k: Vector2i in _loaded:
		n += (_loaded[k] as Array).size()
	return n


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = CHECK_INTERVAL
		_update_bins()
	_work()


## The visible world rect (camera or, without one, the whole map: everything loads).
func _view() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		if not _all.has_area():
			for k: Vector2i in _bins:
				var b := Rect2(Vector2(k) * BIN, Vector2(BIN, BIN))
				_all = _all.merge(b) if _all.has_area() else b
		return _all
	var size := get_viewport().get_visible_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - size * 0.5, size)


func _bin_rect(r: Rect2) -> Rect2i:
	var a := Vector2i((r.position / BIN).floor())
	var b := Vector2i((r.end / BIN).floor())
	return Rect2i(a, b - a + Vector2i.ONE)


func _update_bins() -> void:
	var view := _view()
	var want := _bin_rect(view.grow(LOAD_MARGIN))
	var keep := _bin_rect(view.grow(FREE_MARGIN))
	# Free bins out of the keep rect (and drop their pending creation).
	var gone: Array[Vector2i] = []
	for k: Vector2i in _loaded:
		if not keep.has_point(k):
			gone.append(k)
	for k in gone:
		for s: Node in _loaded[k]:
			if is_instance_valid(s):
				_free_queue.append(s)
		_loaded.erase(k)
	if not gone.is_empty():
		_queue = _queue.filter(func(q: Array) -> bool: return _loaded.has(q[0]))
	if want == _wanted and gone.is_empty():
		return
	_wanted = want
	var center := view.get_center() / BIN
	var fresh: Array[Vector2i] = []
	for y in range(want.position.y, want.end.y):
		for x in range(want.position.x, want.end.x):
			var k := Vector2i(x, y)
			if _bins.has(k) and not _loaded.has(k):
				fresh.append(k)
	fresh.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (Vector2(a) + Vector2(0.5, 0.5)).distance_squared_to(center) < (Vector2(b) + Vector2(0.5, 0.5)).distance_squared_to(center))
	for k in fresh:
		_loaded[k] = []
		_queue.append([k, 0])


func _work() -> void:
	var freed := 0
	while not _free_queue.is_empty() and freed < FREE_BUDGET:
		var n: Node = _free_queue.pop_back()
		if is_instance_valid(n):
			n.queue_free()
		freed += 1
	var made := 0
	while not _queue.is_empty() and made < CREATE_BUDGET:
		var q: Array = _queue[0]
		var k: Vector2i = q[0]
		var ids: PackedInt32Array = _bins[k]
		var list: Array = _loaded[k]
		var i: int = q[1]
		while i < ids.size() and made < CREATE_BUDGET:
			var id := ids[i]
			i += 1
			if _tex[id] == null:
				continue
			list.append(_make(id))
			made += 1
		if i >= ids.size():
			_queue.pop_front()
		else:
			q[1] = i


## Same node as Terrain._sprite builds.
func _make(id: int) -> Sprite2D:
	var tex := _tex[id]
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	s.position = _pos[id]
	s.flip_h = _flip[id] == 1
	root.add_child(s)
	if _shadow[id] == 1:
		var o := Terrain.PROP_SHADOW.duplicate()
		if _ground_y[id] > 0.0:
			o["base_y"] = -_ground_y[id]
			o["length"] = 0.45
		CastShadow.attach(s, o)
	return s
