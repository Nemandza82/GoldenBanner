class_name AbilityTell
extends Node2D
## The visible warning of a boss ability (BossAbilities): a ring on the ground that fills up over
## the wind-up, then vanishes when the ability lands. Presentation only.

var radius: float = 60.0
var color: Color = Color(1.0, 0.45, 0.2)
var time: float = 1.0
var _t: float = 0.0


static func show_at(parent: Node, at: Vector2, r: float, t: float, c: Color) -> AbilityTell:
	var n := AbilityTell.new()
	n.radius = r
	n.time = maxf(t, 0.05)
	n.color = c
	n.global_position = at
	n.z_index = -1
	parent.add_child(n)
	return n


func _process(delta: float) -> void:
	_t += delta
	if _t >= time:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / time, 0.0, 1.0)
	var squash := Vector2(1.0, 0.5)  # iso ground
	draw_set_transform(Vector2.ZERO, 0.0, squash)
	draw_circle(Vector2.ZERO, radius * k, Color(color, 0.22))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.85), 2.0)
