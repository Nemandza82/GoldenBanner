class_name Projectile
extends Node2D
## A missile flying to its target (ranger and tower arrows, wraith bolts). It homes on the
## target's current position and deals its damage on arrival (nothing if the target is gone).
## Visuals: the arrow sprite (assets/units/projectiles/arrow.png, pointing east) when it
## exists, otherwise a drawn stand-in (arrow line or teal bolt).

const ARROW_TEX := "res://assets/units/projectiles/arrow.png"
## Height above the ground the missile flies at (px).
const FLY_HEIGHT := 30.0

var target: Entity
var attacker: Entity
var damage: float = 0.0
var speed: float = 350.0
## "arrow" | "bolt"
var kind: String = "arrow"
## Splash radius: every other monster this close to the target takes the same damage (mage).
var splash: float = 0.0
var _sprite: Sprite2D


## from: launch point (ground position of the shooter), lift: launch height above it.
static func launch(world: Node, from: Vector2, lift: float, t: Entity, by: Entity, dmg: float,
		missile: String = "arrow", spd: float = 350.0) -> Projectile:
	var p := Projectile.new()
	p.position = from + Vector2(0, -lift)
	p.target = t
	p.attacker = by
	p.damage = dmg
	p.kind = missile
	p.speed = spd
	world.add_child(p)
	return p


func _ready() -> void:
	z_index = 45
	# Sprite per kind (assets/units/projectiles/<kind>.png, pointing east), else drawn.
	var tex := "res://assets/units/projectiles/%s.png" % kind
	if ResourceLoader.exists(tex):
		_sprite = Sprite2D.new()
		_sprite.texture = load(tex)
		add_child(_sprite)


func _process(delta: float) -> void:
	if not is_instance_valid(target) or not target.is_alive():
		queue_free()
		return
	var aim := target.global_position + Vector2(0, -FLY_HEIGHT)
	var to := aim - global_position
	var step := speed * delta
	if to.length() <= step:
		var by: Entity = attacker if is_instance_valid(attacker) else null
		var center := target.global_position
		var hit_monster := target is Monster
		target.take_damage(damage, by)
		if by is Monster and is_instance_valid(target):
			(by as Monster).on_hit(target)
		if splash > 0.0 and hit_monster:
			for n in get_tree().get_nodes_in_group("monsters"):
				var m := n as Monster
				if m != target and m.is_alive() and m.global_position.distance_to(center) <= splash + m.radius:
					m.take_damage(damage, by)
		queue_free()
		return
	global_position += to.normalized() * step
	rotation = to.angle()
	queue_redraw()


func _draw() -> void:
	if _sprite != null:
		return
	if kind == "bolt":
		draw_circle(Vector2.ZERO, 5.0, Color(0.35, 0.95, 0.85, 0.35))
		draw_circle(Vector2.ZERO, 3.0, Color(0.6, 1.0, 0.95))
	elif kind == "spirit_bolt":
		draw_circle(Vector2.ZERO, 5.0, Color(0.5, 1.0, 0.5, 0.35))
		draw_circle(Vector2.ZERO, 3.0, Color(0.8, 1.0, 0.75))
	elif kind == "curse_bolt":
		draw_circle(Vector2.ZERO, 5.0, Color(0.6, 0.3, 0.8, 0.4))
		draw_circle(Vector2.ZERO, 3.0, Color(0.85, 0.6, 1.0))
	elif kind == "spit":
		draw_circle(Vector2.ZERO, 3.5, Color(0.55, 0.85, 0.3, 0.8))
	elif kind == "firebolt":
		draw_circle(Vector2(-6, 0), 4.0, Color(1.0, 0.35, 0.1, 0.35))
		draw_circle(Vector2.ZERO, 6.0, Color(1.0, 0.5, 0.15, 0.4))
		draw_circle(Vector2.ZERO, 3.5, Color(1.0, 0.85, 0.4))
	else:
		draw_line(Vector2(-9, 0), Vector2(6, 0), Color(0.55, 0.4, 0.25), 1.5)
		draw_line(Vector2(6, 0), Vector2(2, -2), Color(0.8, 0.8, 0.85), 1.5)
		draw_line(Vector2(6, 0), Vector2(2, 2), Color(0.8, 0.8, 0.85), 1.5)
