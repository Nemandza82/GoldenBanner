class_name Unit
extends Entity
## Moving, fighting entity. Subclasses implement think().

var speed: float = 60.0
var damage: float = 10.0
var attack_range: float = 14.0
var attack_cooldown: float = 1.0
var target: Entity = null

var _cooldown_left: float = 0.0
var _wander_point: Vector2 = Vector2.ZERO


func _process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	think(delta)
	queue_redraw()


func think(_delta: float) -> void:
	pass


## Moves toward point; returns true when arrived.
func move_to(point: Vector2, delta: float) -> bool:
	var to := point - global_position
	var step := speed * delta
	if to.length() <= step:
		global_position = point
		return true
	global_position += to.normalized() * step
	return false


func engage(t: Entity, delta: float) -> void:
	var dist := global_position.distance_to(t.global_position)
	if dist > attack_range + t.radius + radius:
		move_to(t.global_position, delta)
	elif _cooldown_left <= 0.0:
		_cooldown_left = attack_cooldown
		t.take_damage(damage, self)


## Untyped on purpose: t may be a freed instance.
func valid(t) -> bool:
	return is_instance_valid(t) and t.is_alive()


func nearest_in_group(group: String, max_dist: float) -> Entity:
	var best: Entity = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group(group):
		var e := n as Entity
		if e == null or not e.is_alive():
			continue
		var d := global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func wander(center: Vector2, rad: float, delta: float) -> void:
	if _wander_point == Vector2.ZERO or move_to(_wander_point, delta):
		_wander_point = center + Vector2(randf_range(-rad, rad), randf_range(-rad, rad))
