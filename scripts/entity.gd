class_name Entity
extends Node2D
## Base for everything that has HP and can carry a bounty.

signal died(entity: Entity)

var max_hp: float = 100.0
var hp: float = 100.0
## Collision/interaction radius in world pixels.
var radius: float = 12.0
## Gold the player promised to whoever kills this entity.
var bounty: int = 0
## Height of the HP bar / bounty flag above the entity origin (its feet).
var bar_height: float = 60.0
## Seconds left of the white "got hit" flash (read by the view).
var hit_flash: float = 0.0
var overlay: EntityOverlay


func _ready() -> void:
	hp = max_hp
	overlay = EntityOverlay.new()
	overlay.entity = self
	add_child(overlay)


func is_alive() -> bool:
	return hp > 0.0


func display_name() -> String:
	return ""


func take_damage(amount: float, attacker: Entity) -> void:
	if not is_alive():
		return
	hp -= amount
	hit_flash = 0.12
	if hp <= 0.0:
		hp = 0.0
		_on_killed(attacker)


func add_bounty(amount: int) -> void:
	bounty += amount


func _on_killed(killer: Entity) -> void:
	if is_instance_valid(killer) and killer.has_method("on_kill"):
		killer.call("on_kill", self, bounty)
	bounty = 0
	var groups := get_groups()
	for g in groups:
		remove_from_group(g)
	died.emit(self)
	_die()


## Called once after death; units override this to play a death animation.
func _die() -> void:
	queue_free()
