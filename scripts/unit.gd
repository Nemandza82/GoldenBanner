class_name Unit
extends Entity
## Moving, fighting entity. Subclasses implement think() and may override hit().
## Pure logic: the UnitView child reads facing / is_moving / attack_anim_left / dead.

const ATTACK_ANIM_TIME := 0.42
const CORPSE_TIME := 6.0

## Asset folder under res://assets/units/.
var unit_kind: String = ""
var speed: float = 60.0
var damage: float = 10.0
## Gap between the two radii at which a melee/ranged attack can start.
var attack_range: float = 14.0
var attack_cooldown: float = 1.0
## Delay between starting the swing and the hit landing.
var attack_windup: float = 0.3
var target: Entity = null

var facing: Vector2 = Vector2.DOWN
var is_moving: bool = false
var attack_anim_left: float = 0.0
var dead: bool = false
var fade: float = 1.0

var _cooldown_left: float = 0.0
var _windup_left: float = -1.0
var _strike_target: Entity = null
var _path: PackedVector2Array = PackedVector2Array()
var _path_goal: Vector2 = Vector2(INF, INF)
var _path_age: float = 0.0
var _wander_point: Vector2 = Vector2(INF, INF)
var _wander_wait: float = 0.0
var _dead_time: float = 0.0
var view: UnitView


func _ready() -> void:
	add_to_group("units")
	super()
	view = UnitView.new()
	add_child(view)
	view.setup(self)


func _process(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta)
	if dead:
		_dead_time += delta
		if _dead_time > CORPSE_TIME:
			fade = maxf(0.0, 1.0 - (_dead_time - CORPSE_TIME) / 2.0)
			if fade <= 0.0:
				queue_free()
		return
	is_moving = false
	if Game.over:
		return
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	attack_anim_left = maxf(0.0, attack_anim_left - delta)
	_path_age += delta
	if _windup_left >= 0.0:
		_windup_left -= delta
		if _windup_left < 0.0 and valid(_strike_target):
			hit(_strike_target)
		return
	think(delta)


func think(_delta: float) -> void:
	pass


## Applies the attack to t (damage lands at the end of the windup).
func hit(t: Entity) -> void:
	t.take_damage(attack_damage(t), self)


## Damage of one attack against t after modifiers; heroes add abilities and gear.
func attack_damage(_t: Entity) -> float:
	return damage


## Drawn half-transparent (a vanished rogue).
func is_ghost() -> bool:
	return false


func _die() -> void:
	dead = true
	is_moving = false
	attack_anim_left = 0.0
	target = null
	overlay.visible = false
	z_index = -1


## Untyped on purpose: t may be a freed instance.
func valid(t) -> bool:
	return is_instance_valid(t) and t.is_alive()


func gap_to(t: Entity) -> float:
	return global_position.distance_to(t.global_position) - t.radius - radius


## Moves toward point along the nav grid; returns true when arrived.
func move_to(point: Vector2, delta: float) -> bool:
	if global_position.distance_to(point) <= 4.0:
		return true
	if _path.is_empty() or _path_goal.distance_to(point) > 24.0 or _path_age > 1.5:
		_path = Game.find_path(global_position, point)
		_path_goal = point
		_path_age = 0.0
	while _path.size() > 1 and global_position.distance_to(_path[0]) < 8.0:
		_path.remove_at(0)
	var next := point if _path.is_empty() else _path[0]
	_step_toward(next, delta)
	return false


func _step_toward(next: Vector2, delta: float) -> void:
	var to := next - global_position
	var dist := to.length()
	var dir := to / dist if dist > 0.01 else Vector2.ZERO
	var step := minf(speed * delta, dist)
	var sep := _separation()
	global_position += dir * step + sep * speed * delta * 0.5
	if Game.world_rect.has_area():
		global_position = global_position.clamp(Game.world_rect.position, Game.world_rect.end)
	if dir != Vector2.ZERO:
		facing = dir
	is_moving = true


func _separation() -> Vector2:
	var push := Vector2.ZERO
	for n in get_tree().get_nodes_in_group("units"):
		if n == self:
			continue
		var u := n as Unit
		var d := global_position - u.global_position
		var min_d := radius + u.radius
		var l := d.length()
		if l < min_d and l > 0.01:
			push += d / l * (1.0 - l / min_d)
	return push


func engage(t: Entity, delta: float) -> void:
	if gap_to(t) > attack_range:
		move_to(t.global_position, delta)
		return
	facing = (t.global_position - global_position).normalized()
	if _cooldown_left <= 0.0:
		_cooldown_left = attack_cooldown
		_windup_left = attack_windup
		_strike_target = t
		attack_anim_left = ATTACK_ANIM_TIME


func nearest_in_group(group: String, max_dist: float, targetable_only: bool = false) -> Entity:
	var best: Entity = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group(group):
		var e := n as Entity
		if e == null or not e.is_alive() or (targetable_only and not e.is_targetable()):
			continue
		var d := global_position.distance_to(e.global_position) - e.radius
		if d < best_d:
			best_d = d
			best = e
	return best


func wander(center: Vector2, rad: float, delta: float) -> void:
	if _wander_wait > 0.0:
		_wander_wait -= delta
		return
	if _wander_point.x == INF or move_to(_wander_point, delta):
		if _wander_point.x != INF:
			_wander_wait = randf_range(1.0, 4.0)
		_wander_point = center + Vector2(randf_range(-rad, rad), randf_range(-rad, rad) * 0.6)
