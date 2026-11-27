class_name GroundRing
extends Node2D
## Selection ring on the ground: an ellipse drawn below the entity's sprite (above terrain and
## shadows), so it shows around the base/feet and its back part is hidden behind the sprite.
## Buildings: the ring is fitted to the plinth measured from the sprite's alpha (the widest
## opaque row in the lower part of the sprite), isometric 2:1. Units: set `radii` directly.

const MARGIN := 6.0
## Lower part of the sprite searched for the plinth (fraction of its height).
const PLINTH_SEARCH := 0.5

static var _fit_cache: Dictionary = {}

var entity: Entity
## Ellipse radii in px.
var radii: Vector2 = Vector2(16, 8)


func _ready() -> void:
	z_index = -5
	visible = false
	var b := entity as Building
	if b != null and b.sprite != null and b.sprite.texture != null:
		var fit := _fit(b.sprite.texture)
		position = b.sprite.position + b.sprite.offset + fit[0]
		radii = fit[1]


func _process(_delta: float) -> void:
	var on := is_instance_valid(entity) and Game.selected == entity and entity.is_alive()
	if on != visible:
		visible = on
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, radii.y / radii.x))
	draw_arc(Vector2.ZERO, radii.x, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.45), 5.0)
	draw_arc(Vector2.ZERO, radii.x, 0.0, TAU, 72, Color(1.0, 0.85, 0.35, 0.95), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## [center relative to the texture center, radii] of the plinth of a building texture.
static func _fit(tex: Texture2D) -> Array:
	var key := tex.resource_path
	if _fit_cache.has(key):
		return _fit_cache[key]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var best_row := h - 1
	var best_l := 0
	var best_r := w - 1
	var best_span := -1
	for y in range(int(h * (1.0 - PLINTH_SEARCH)), h):
		var l := -1
		var r := -1
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				if l < 0:
					l = x
				r = x
		if l >= 0 and r - l > best_span:
			best_span = r - l
			best_row = y
			best_l = l
			best_r = r
	var rx := best_span / 2.0 + MARGIN
	var center := Vector2((best_l + best_r) / 2.0 - w / 2.0, best_row - h / 2.0)
	var out := [center, Vector2(rx, rx * 0.5)]
	_fit_cache[key] = out
	return out
