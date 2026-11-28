class_name GraveMarker
extends Node2D
## A small wooden cross where a hero fell (decoration only, no gameplay).

var hero_name: String = ""


func _draw() -> void:
	var wood := Color(0.33, 0.24, 0.16)
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 9.0, Color(0.2, 0.15, 0.1, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-1.5, -20, 3, 20), wood)
	draw_rect(Rect2(-6, -15, 12, 3), wood)
	draw_line(Vector2(-1.5, -20), Vector2(1.5, -20), Color(0.45, 0.34, 0.22), 1.0)
