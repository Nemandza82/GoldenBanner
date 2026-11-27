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
	refresh()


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
