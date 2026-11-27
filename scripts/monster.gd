class_name Monster
extends Unit
## Wolf spawned by a lair. Attacks heroes and player buildings nearby; joins raids on the castle.

const AGGRO := 150.0

var lair: Building
## Set by the lair when the pack raids the town.
var raid_target: Entity = null


func _ready() -> void:
	unit_kind = "wolf"
	max_hp = 45.0
	radius = 12.0
	speed = 44.0
	damage = 7.0
	attack_range = 6.0
	attack_cooldown = 1.1
	attack_windup = 0.25
	bar_height = 40.0
	add_to_group("monsters")
	super()


func display_name() -> String:
	return "Wolf"


func think(delta: float) -> void:
	if not valid(target) or global_position.distance_to(target.global_position) > 260.0:
		target = nearest_in_group("heroes", AGGRO)
		if target == null:
			target = nearest_in_group("buildings", AGGRO)
		if target == null and valid(raid_target):
			target = raid_target
	if valid(target):
		engage(target, delta)
	else:
		raid_target = null
		var c := lair.global_position + Vector2(0, 90) if is_instance_valid(lair) else global_position
		wander(c, 120.0, delta)
