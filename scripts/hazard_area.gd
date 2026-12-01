class_name HazardArea
extends Node2D
## A lingering boss effect on the ground (BossAbilities): a poison cloud, burning ground. Every
## TICK s it hurts the heroes inside ("dps") and slows them ("slow" multiplier). Saved with the
## match (SaveGame, group "hazards").

const TICK := 0.5

var radius: float = 60.0
var until: float = 0.0
var dps: float = 0.0
var slow: float = 1.0
var color: Color = Color(0.5, 0.9, 0.3)
var _tick: float = 0.0


static func spawn(parent: Node, at: Vector2, spec: Dictionary, c: Color) -> HazardArea:
	var n := HazardArea.new()
	n.global_position = at
	n.radius = float(spec.get("radius", 60.0))
	n.until = Game.elapsed + float(spec.get("time", 5.0))
	n.dps = float(spec.get("dps", 0.0))
	n.slow = float(spec.get("slow", 1.0))
	n.color = c
	n.z_index = -1
	parent.add_child(n)
	return n


func _ready() -> void:
	add_to_group("hazards")


func _process(delta: float) -> void:
	if Game.elapsed >= until:
		queue_free()
		return
	_tick += delta
	if _tick >= TICK:
		_tick -= TICK
		for n in get_tree().get_nodes_in_group("heroes"):
			var h := n as Hero
			if h.is_targetable() and h.global_position.distance_to(global_position) <= radius:
				if dps > 0.0:
					h.take_damage(dps * TICK, null)
				if slow < 1.0:
					h.apply_slow(slow, TICK * 2.0)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	var left := clampf((until - Game.elapsed) / 2.0, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.28 * left))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color, 0.6 * left), 1.5)


func save(now: float) -> Dictionary:
	return {"pos": global_position, "radius": radius, "left": until - now, "dps": dps, "slow": slow, "color": color}


static func restore(parent: Node, d: Dictionary, now: float) -> void:
	var n := spawn(parent, d["pos"], {"radius": d["radius"], "time": float(d["left"]), "dps": d["dps"], "slow": d["slow"]}, d["color"])
	n.until = now + float(d["left"])
