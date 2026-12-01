class_name Entity
extends Node2D
## Base for everything that has HP and can carry a bounty (units, buildings, dens, flags).

signal died(entity: Entity)

var max_hp: float = 100.0
var hp: float = 100.0
## Collision/interaction radius in world pixels.
var radius: float = 12.0
## Gold the player promised to whoever kills (or reaches) this entity.
var bounty: int = 0
## Gold a hero gets for the kill on top of the bounty.
var gold_reward: int = 0
## Height of the HP bar / bounty flag above the entity origin (its feet).
var bar_height: float = 60.0
## Seconds left of the white "got hit" flash (read by the view).
var hit_flash: float = 0.0
var show_hp_bar: bool = true
var overlay: EntityOverlay
## Who hurt this entity: hero instance id -> [total damage, last time] (shared payouts).
var hits: Dictionary = {}


func _ready() -> void:
	hp = max_hp
	overlay = EntityOverlay.new()
	overlay.entity = self
	add_child(overlay)


func is_alive() -> bool:
	return hp > 0.0


## Never more HP than max HP: called after anything that changes max_hp (gear, levels, loads).
func clamp_hp() -> void:
	hp = minf(hp, max_hp)


## "123 / 267": both rounded the same way (up: a sliver of HP still shows 1), current never
## above max. The one HP text of every panel, list and card.
func hp_text() -> String:
	return "%d / %d" % [ceili(minf(hp, max_hp)), ceili(max_hp)]


## Can monsters pick this as a target right now?
func is_targetable() -> bool:
	return is_alive()


func display_name() -> String:
	return ""


## Short type line under the name in the selection panel.
func subtitle() -> String:
	return ""


## Body text for the selection panel (BBCode allowed).
func describe() -> String:
	return ""


## Selection-panel actions this entity offers (keys of Config.ACTIONS).
func actions() -> Array[String]:
	return []


func take_damage(amount: float, attacker: Entity) -> void:
	if not is_alive() or Game.over:
		return
	hp -= amount
	hit_flash = 0.12
	# A monster that hurts our side shows itself (Kingdom.update_fog lights the spot).
	if is_instance_valid(attacker) and attacker is Monster and not self is Monster:
		(attacker as Monster).revealed_until = Game.elapsed + Config.ATTACKER_REVEAL_TIME
	if attacker is Hero and is_instance_valid(attacker):
		var id := attacker.get_instance_id()
		var rec: Array = hits.get(id, [0.0, 0.0])
		hits[id] = [float(rec[0]) + amount, Game.elapsed]
	if self is Building and is_instance_valid(Game.kingdom):
		Game.kingdom.on_building_hit(self as Building)
	if hp <= 0.0:
		hp = 0.0
		_on_killed(attacker)


func _on_killed(killer: Entity) -> void:
	if is_instance_valid(Game.kingdom):
		Game.kingdom.on_killed(self, killer)
	bounty = 0
	for g in get_groups():
		remove_from_group(g)
	died.emit(self)
	_die()


## Called once after death; units override this to play a death animation.
func _die() -> void:
	queue_free()
