class_name CameraController
extends Camera2D
## Player camera: fixed 1x zoom, WASD / arrow keys and middle-mouse drag, also while paused.
## It may pan a bit past the map edges ("into the dark") by the size of the UI on each side,
## so anything near an edge can be brought out from under the HUD. Positions stay on whole
## pixels so the pixel art stays crisp.

const SPEED := 520.0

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
	# Unscaled time: the camera moves at the same speed while paused or sped up.
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	position += dir * SPEED * real_delta / zoom.x
	clamp_to_world()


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
