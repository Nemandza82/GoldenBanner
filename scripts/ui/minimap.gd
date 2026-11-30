class_name Minimap
extends PanelContainer
## Minimap in the top-right corner of the HUD: the land (terrain materials, drawn once from the
## terrain's material grid), the fog of war exactly as in the world (unexplored black, explored
## but unseen dimmed), and live markers for what is visible right now: buildings (castle
## distinct), heroes, workers, discovered lairs (sleeping / sealed tinted), visible monsters,
## explore flags, the caravan (pulsing) and the camera's view. Click or drag to move the camera.
##
## No per-pixel script work: the land and the fog are textures combined by a small shader (the
## fog bytes are copied into a texture a few times a second); the markers are a few hundred draw
## calls at MARKER_HZ.

const WIDTH := 260.0
const MARGIN := 12.0
## Updates per second of the markers and the fog copy.
const MARKER_HZ := 5.0
## Terrain material colors (Terrain.Mat order), dimmed a little for a map look.
const PALETTE: Array[Color] = [
	Color(0.30, 0.40, 0.20),  # GRASS
	Color(0.34, 0.42, 0.22),  # FLOWERS
	Color(0.12, 0.22, 0.12),  # FOREST
	Color(0.46, 0.37, 0.24),  # DIRT (roads)
	Color(0.45, 0.43, 0.40),  # COBBLE
	Color(0.30, 0.25, 0.17),  # MUD
	Color(0.16, 0.27, 0.42),  # WATER
	Color(0.45, 0.43, 0.40),  # COBBLE_RIM
	Color(0.43, 0.40, 0.35),  # COBBLE_WORN
	Color(0.38, 0.38, 0.22),  # WORN_LIGHT
	Color(0.42, 0.36, 0.23),  # WORN_HEAVY
	Color(0.24, 0.34, 0.18),  # MOSS
	Color(0.40, 0.40, 0.22),  # GRASS_DRY
	Color(0.40, 0.32, 0.21),  # RUT
	Color(0.34, 0.32, 0.20),  # DEAD_GRASS
	Color(0.26, 0.22, 0.18),  # GRAVE_SOIL
	Color(0.44, 0.43, 0.41),  # ROCK
	Color(0.40, 0.38, 0.34),  # GRAVEL
	Color(0.24, 0.26, 0.17),  # BOG
	Color(0.22, 0.33, 0.36),  # SHALLOWS
	Color(0.13, 0.20, 0.20),  # BOG_WATER
]
const SHADER := "shader_type canvas_item;
uniform sampler2D fog_tex : filter_linear;
uniform vec4 palette[24];
void fragment() {
	int id = int(texture(TEXTURE, UV).r * 255.0 + 0.5);
	vec3 c = palette[clamp(id, 0, 23)].rgb;
	float f = texture(fog_tex, UV).r;
	COLOR = vec4(c * (1.0 - f), 1.0);
}
"

var _terrain: Terrain
var _camera: Camera2D
var _world := Rect2()
var _map: TextureRect
var _marks: Control
var _fog_image: Image
var _fog_tex: ImageTexture
var _fog_version := -1
var _tick := 0.0
var _dragging := false


func setup(terrain: Terrain, camera: Camera2D) -> Minimap:
	_terrain = terrain
	_camera = camera
	_world = Game.world_rect
	return self


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.07, 0.065, 0.06, 0.92)
	frame.border_color = Hud.BORDER
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(4)
	frame.set_content_margin_all(5)
	frame.shadow_color = Color(0, 0, 0, 0.5)
	frame.shadow_size = 4
	add_theme_stylebox_override("panel", frame)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var aspect := _world.size.y / maxf(1.0, _world.size.x)
	var size_px := Vector2(WIDTH, roundf(WIDTH * aspect))
	_map = TextureRect.new()
	_map.custom_minimum_size = size_px
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.clip_contents = true
	add_child(_map)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_map.add_child(_marks)
	_build_land(size_px)
	_place()


## The land texture: the terrain's material grid shrunk to the minimap (native resize), colored
## by the shader's palette; the fog texture next to it.
func _build_land(size_px: Vector2) -> void:
	var w := 2
	var h := 2
	var ids := PackedByteArray([0, 0, 0, 0])
	if _terrain != null and _terrain.ids.size() == _terrain.w * _terrain.h:
		w = _terrain.w
		h = _terrain.h
		ids = _terrain.ids
	var img := Image.create_from_data(w, h, false, Image.FORMAT_R8, ids)
	# Twice the shown size: thin roads and rivers survive the shrink.
	img.resize(int(size_px.x * 2.0), int(size_px.y * 2.0), Image.INTERPOLATE_NEAREST)
	_map.texture = ImageTexture.create_from_image(img)
	var fog: FogOfWar = Game.fog
	_fog_image = Image.create_from_data(fog.width, fog.height, false, Image.FORMAT_R8, fog.shade)
	_fog_tex = ImageTexture.create_from_image(_fog_image)
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var pal: Array[Color] = []
	for i in 24:
		pal.append(PALETTE[i] if i < PALETTE.size() else Color(0.3, 0.4, 0.2))
	mat.set_shader_parameter("palette", pal)
	mat.set_shader_parameter("fog_tex", _fog_tex)
	_map.material = mat


## Top-right corner of the (UiScale-scaled) HUD layer, under nothing else.
func _place() -> void:
	var layer := get_parent() as CanvasLayer
	var s := layer.scale.x if layer != null else 1.0
	var vp := get_viewport().get_visible_rect().size / maxf(s, 0.01)
	position = Vector2(vp.x - size.x - MARGIN, MARGIN)


func _process(delta: float) -> void:
	_tick -= delta / maxf(Engine.time_scale, 0.001)
	if _tick > 0.0:
		return
	_tick = 1.0 / MARKER_HZ
	_place()
	_marks.size = _map.size
	var fog: FogOfWar = Game.fog
	if fog != null and fog.version != _fog_version:
		_fog_version = fog.version
		_fog_image.set_data(fog.width, fog.height, false, Image.FORMAT_R8, fog.shade)
		_fog_tex.update(_fog_image)
	_marks.queue_redraw()


func _to_map(p: Vector2) -> Vector2:
	return (p - _world.position) / _world.size * _map.size


func _to_world(m: Vector2) -> Vector2:
	return _world.position + m / _map.size * _world.size


func _draw_marks() -> void:
	var tree := get_tree()
	var fog: FogOfWar = Game.fog
	# Lairs once found (tinted when sleeping or sealed).
	for n in tree.get_nodes_in_group("lairs"):
		var b := n as Building
		if not b.discovered:
			continue
		var col := Color(0.85, 0.15, 0.1)
		match b.lair_state:
			"dormant": col = Color(0.55, 0.65, 0.95)
			"sealed": col = Color(0.6, 0.55, 0.75)
		var p := _to_map(b.global_position)
		_marks.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color.BLACK)
		_marks.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), col)
	# Our buildings (the castle bigger, gold).
	for n in tree.get_nodes_in_group("buildings"):
		var b := n as Building
		var p := _to_map(b.global_position)
		if b.kind == "castle":
			_marks.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color.BLACK)
			_marks.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.82, 0.3))
		else:
			_marks.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(0.85, 0.75, 0.5))
	# Explore flags and other rewards.
	for n in tree.get_nodes_in_group("flags"):
		var p := _to_map((n as Node2D).global_position)
		_marks.draw_line(p, p + Vector2(0, -6), Color(1, 0.85, 0.3), 1.0)
		_marks.draw_rect(Rect2(p + Vector2(0, -6), Vector2(4, 3)), Color(1, 0.85, 0.3))
	# Workers and heroes.
	for n in tree.get_nodes_in_group("workers"):
		_marks.draw_circle(_to_map((n as Node2D).global_position), 1.3, Color(0.8, 0.8, 0.75))
	for n in tree.get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.is_alive() and h.visible:
			_marks.draw_circle(_to_map(h.global_position), 2.0, Color(0.35, 0.75, 1.0))
	# Monsters seen right now only.
	for n in tree.get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.visible and fog != null and fog.is_visible(m.global_position):
			_marks.draw_circle(_to_map(m.global_position), 1.8 if not m.is_boss() else 3.2, Color(1.0, 0.2, 0.15))
	# The caravan: always shown, pulsing (the escort target).
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
	for group: String in ["caravans", "caravan"]:
		for n in tree.get_nodes_in_group(group):
			var p := _to_map((n as Node2D).global_position)
			_marks.draw_circle(p, 5.0 + pulse * 3.0, Color(1.0, 0.85, 0.2, 0.25 + 0.25 * pulse))
			_marks.draw_circle(p, 3.0, Color(1.0, 0.9, 0.3))
			_marks.draw_arc(p, 3.5, 0.0, TAU, 12, Color.BLACK, 1.0)
	# The camera's view.
	if is_instance_valid(_camera):
		var half := _camera.get_viewport_rect().size / _camera.zoom / 2.0
		var r := Rect2(_to_map(_camera.global_position - half), (half * 2.0) / _world.size * _map.size)
		_marks.draw_rect(r, Color(1, 1, 1, 0.75), false, 1.0)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		_dragging = mb.pressed
		if mb.pressed:
			_jump(mb.position)
		accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _dragging:
		_jump(mm.position)
		accept_event()


func _jump(local: Vector2) -> void:
	if not is_instance_valid(_camera):
		return
	var in_map := local - _map.position
	var p := _to_world(in_map.clamp(Vector2.ZERO, _map.size))
	if _camera.has_method("look_at_point"):
		_camera.call("look_at_point", p)
	else:
		_camera.global_position = p
	_marks.queue_redraw()
