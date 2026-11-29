class_name GroundRing
extends Node2D
## Selection ring on the ground: an ellipse drawn below the entity's sprite (above terrain and
## shadows), so it shows around the base/feet and its back part is hidden behind the sprite.
## Buildings: center and radii come from the building's meta ("ring", written by
## tools/art/export_buildings.py around the nav footprint), isometric 2:1. Units: set `radii`.

var entity: Entity
## Ellipse radii in px.
var radii: Vector2 = Vector2(16, 8)
## Building look the ring was fitted to; a new look (upgrade) refits it.
var _fitted_look: String = ""


func _ready() -> void:
	z_index = -5
	visible = false
	_refit()


## Buildings: ring from the current look's meta (each level has its own size).
func _refit() -> void:
	var b := entity as Building
	if b == null or b.look == _fitted_look:
		return
	_fitted_look = b.look
	var fit := Building.ring_of(b.look)
	position = fit[0]
	radii = fit[1]
	queue_redraw()


func _process(_delta: float) -> void:
	if is_instance_valid(entity):
		_refit()
	var on := is_instance_valid(entity) and Game.selected == entity and entity.is_alive()
	if on != visible:
		visible = on
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, radii.y / radii.x))
	draw_arc(Vector2.ZERO, radii.x, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.45), 5.0)
	draw_arc(Vector2.ZERO, radii.x, 0.0, TAU, 72, Color(1.0, 0.85, 0.35, 0.95), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
