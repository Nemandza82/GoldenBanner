class_name GroundRing
extends Node2D
## Selection ring for buildings and dens: an ellipse on the ground around the plinth, drawn
## below the building sprite (above terrain and shadows), so it shows around the base and is
## hidden behind the building.

var entity: Entity
## Ellipse radii in px.
var radii: Vector2 = Vector2(100, 50)


func _ready() -> void:
	z_index = -5
	visible = false


func _process(_delta: float) -> void:
	var on := Game.selected == entity and is_instance_valid(entity) and entity.is_alive()
	if on != visible:
		visible = on
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, radii.y / radii.x))
	draw_arc(Vector2.ZERO, radii.x, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.45), 6.0)
	draw_arc(Vector2.ZERO, radii.x, 0.0, TAU, 72, Color(1.0, 0.85, 0.35, 0.95), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
