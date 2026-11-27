class_name Entity
extends Node2D
## Base for everything that has HP and can carry a bounty.

signal died(entity: Entity)

var max_hp: float = 100.0
var hp: float = 100.0
var radius: float = 12.0
## Gold the player promised to whoever kills this entity.
var bounty: int = 0


func _ready() -> void:
	hp = max_hp


func is_alive() -> bool:
	return hp > 0.0


func take_damage(amount: float, attacker: Entity) -> void:
	if not is_alive():
		return
	hp -= amount
	queue_redraw()
	if hp <= 0.0:
		_on_killed(attacker)


func _on_killed(killer: Entity) -> void:
	if is_instance_valid(killer) and killer.has_method("on_kill"):
		killer.call("on_kill", self, bounty)
	bounty = 0
	died.emit(self)
	queue_free()


func draw_hp_bar() -> void:
	var w := radius * 2.0
	var y := -radius - 8.0
	draw_rect(Rect2(-w / 2.0, y, w, 4.0), Color(0.25, 0.0, 0.0))
	draw_rect(Rect2(-w / 2.0, y, w * clampf(hp / max_hp, 0.0, 1.0), 4.0), Color(0.2, 0.9, 0.2))
	if bounty > 0:
		draw_string(ThemeDB.fallback_font, Vector2(-w / 2.0, y - 4.0), "%dg" % bounty,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.GOLD)
