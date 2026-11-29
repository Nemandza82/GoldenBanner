class_name CameraController
extends Camera2D
## Player camera: fixed 1x zoom, WASD / arrow keys and middle-mouse drag, also while paused.
## It may pan a bit past the map edges ("into the dark") by the size of the UI on each side,
## so anything near an edge can be brought out from under the HUD. Positions stay on whole
## pixels so the pixel art stays crisp.
## Big maps: the pan speed grows with the map width (up to MAX_SIZE_BOOST), Shift pans
## FAST_FACTOR times faster, and the mouse at a window edge pans too (edge pan: only with
## window focus and while the game is not paused).

const SPEED := 520.0
const FAST_FACTOR := 2.5
## Pan speed x sqrt(map width / REF_WIDTH), clamped to [1, MAX_SIZE_BOOST].
const REF_WIDTH := 4800.0
const MAX_SIZE_BOOST := 1.6
## Edge pan: mouse within EDGE_PX screen px of a window edge.
const EDGE_PAN := true
const EDGE_PX := 6.0

## Extra room past each map edge in screen px: x = left, y = top, z = right, w = bottom.
var overscroll: Vector4 = Vector4.ZERO
var _drag: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	# Edge pan only while the game runs (not under a pause menu or the intro card).
	if EDGE_PAN and not _drag and not get_tree().paused:
		dir += _edge_dir()
	dir = dir.limit_length(1.0)
	# Unscaled time: the camera moves at the same speed while paused or sped up.
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	var speed := SPEED * _size_boost()
	if Input.is_key_pressed(KEY_SHIFT):
		speed *= FAST_FACTOR
	position += dir * speed * real_delta / zoom.x
	clamp_to_world()


func _size_boost() -> float:
	var w := Game.world_rect.size.x
	return clampf(sqrt(w / REF_WIDTH), 1.0, MAX_SIZE_BOOST) if w > 0.0 else 1.0


## Direction from the mouse touching a window edge (zero without focus or outside the window).
func _edge_dir() -> Vector2:
	if not get_window().has_focus():
		return Vector2.ZERO
	var size := get_viewport_rect().size
	var m := get_viewport().get_mouse_position()
	if m.x < 0.0 or m.y < 0.0 or m.x > size.x or m.y > size.y:
		return Vector2.ZERO
	var d := Vector2.ZERO
	if m.x <= EDGE_PX: d.x -= 1
	elif m.x >= size.x - EDGE_PX: d.x += 1
	if m.y <= EDGE_PX: d.y -= 1
	elif m.y >= size.y - EDGE_PX: d.y += 1
	return d


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_MIDDLE:
		_drag = mb.pressed
		return
	var mm := event as InputEventMouseMotion
	if mm and _drag:
		position -= mm.relative / zoom.x
		clamp_to_world()


## Keeps the view inside the map plus the UI overscroll, on whole pixels.
func clamp_to_world() -> void:
	var world := Game.world_rect
	if not world.has_area():
		return
	var half := get_viewport_rect().size / zoom / 2.0
	var lo := world.position + half - Vector2(overscroll.x, overscroll.y) / zoom
	var hi := world.end - half + Vector2(overscroll.z, overscroll.w) / zoom
	position = Vector2(clampf(position.x, lo.x, maxf(lo.x, hi.x)), clampf(position.y, lo.y, maxf(lo.y, hi.y))).round()


## Centers the view on a world point (e.g. a building under attack).
func look_at_point(p: Vector2) -> void:
	position = p
	clamp_to_world()
