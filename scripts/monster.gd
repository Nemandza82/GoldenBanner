class_name Monster
extends Unit
## Spawned by a lair. Attacks heroes and player buildings nearby.

var lair: Building


func _ready() -> void:
	max_hp = 50.0
	radius = 9.0
	speed = 45.0
	damage = 6.0
	attack_cooldown = 1.2
	add_to_group("monsters")
	super()


func think(delta: float) -> void:
	if not valid(target) or global_position.distance_to(target.global_position) > 220.0:
		target = nearest_in_group("heroes", 130.0)
		if target == null:
			target = nearest_in_group("buildings", 130.0)
	if valid(target):
		engage(target, delta)
	else:
		wander(lair.global_position if is_instance_valid(lair) else global_position, 140.0, delta)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(0.85, 0.2, 0.2))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color.BLACK, 1.5)
	draw_hp_bar()
