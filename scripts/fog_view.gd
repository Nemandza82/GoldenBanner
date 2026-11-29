class_name FogView
extends Sprite2D
## Draws the FogOfWar grid as a soft dark overlay: unexplored land is nearly black,
## explored land out of sight is dimmed, visible land is clear.
## FogOfWar keeps one alpha byte per cell (`shade`); it is uploaded as an R8 texture in one copy
## and a tiny shader turns red into overlay alpha (no per-pixel script loops, fine on XL maps).

const SHADER := "shader_type canvas_item;
void fragment() {
	COLOR = vec4(0.02, 0.02, 0.03, texture(TEXTURE, UV).r);
}
"

var fog: FogOfWar
var _image: Image
var _texture: ImageTexture
var _version: int = -1


func setup(f: FogOfWar) -> void:
	fog = f
	_image = Image.create_from_data(fog.width, fog.height, false, Image.FORMAT_R8, fog.shade)
	_texture = ImageTexture.create_from_image(_image)
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material = mat
	texture = _texture
	centered = false
	position = fog.rect.position
	scale = Vector2(fog.cell, fog.cell)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 30
	_add_edge_frame()
	refresh()


## Dark frame around the map: the camera may pan past the edges (UI overscroll), and nothing
## outside the playable land (e.g. border trees overhanging the edge) should show there.
func _add_edge_frame() -> void:
	var r := fog.rect
	var m := 4000.0
	var outer := r.grow(m)
	var pieces := [
		Rect2(outer.position, Vector2(outer.size.x, m)),  # top
		Rect2(Vector2(outer.position.x, r.end.y), Vector2(outer.size.x, m)),  # bottom
		Rect2(Vector2(outer.position.x, r.position.y), Vector2(m, r.size.y)),  # left
		Rect2(Vector2(r.end.x, r.position.y), Vector2(m, r.size.y)),  # right
	]
	for p: Rect2 in pieces:
		var poly := Polygon2D.new()
		poly.top_level = true
		poly.z_index = 31
		poly.color = Color(0.02, 0.02, 0.025)
		poly.polygon = PackedVector2Array([p.position, Vector2(p.end.x, p.position.y), p.end, Vector2(p.position.x, p.end.y)])
		add_child(poly)


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if fog == null or fog.version == _version:
		return
	_version = fog.version
	_image.set_data(fog.width, fog.height, false, Image.FORMAT_R8, fog.shade)
	_texture.update(_image)
