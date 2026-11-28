class_name FogView
extends Sprite2D
## Draws the FogOfWar grid as a soft dark overlay: unexplored land is nearly black,
## explored land out of sight is dimmed, visible land is clear.

const UNEXPLORED := 0.9
const REMEMBERED := 0.45

var fog: FogOfWar
var _image: Image
var _texture: ImageTexture
var _version: int = -1


func setup(f: FogOfWar) -> void:
	fog = f
	_image = Image.create(fog.width, fog.height, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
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
	for y in fog.height:
		for x in fog.width:
			var i := y * fog.width + x
			var a := 0.0
			if fog.seen[i] == 0:
				a = REMEMBERED if fog.explored[i] == 1 else UNEXPLORED
			_image.set_pixel(x, y, Color(0.02, 0.02, 0.03, a))
	_texture.update(_image)
