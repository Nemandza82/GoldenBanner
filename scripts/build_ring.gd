class_name BuildRing
extends Node2D
## Golden ellipse around the castle showing where buildings may be placed (while placing).

var center: Vector2 = Vector2.ZERO
var radius: float = 490.0


func _ready() -> void:
	z_index = 25  # below the fog (30): dimmed over unexplored land


func _draw() -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, Config.BUILD_ELLIPSE_Y))
	draw_circle(Vector2.ZERO, radius, Color(0.9, 0.75, 0.35, 0.07))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(0.95, 0.8, 0.4, 0.8), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
