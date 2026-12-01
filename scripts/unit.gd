class_name Unit
extends Entity
## Moving, fighting entity. Subclasses implement think() and may override hit().
## Pure logic: the UnitView child reads facing / is_moving / attack_anim_left / dead.

const ATTACK_ANIM_TIME := 0.42
const CORPSE_TIME := 6.0
## Seconds without progress before move_to re-plans or gives up close to the goal.
const STUCK_TIME := 1.5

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
var _stuck_time: float = 0.0
var view: UnitView


## Ranged attackers shoot a missile ("arrow" | "bolt") instead of striking.
var ranged: bool = false
var projectile: String = "arrow"
var projectile_speed: float = Config.ARROW_SPEED
## Stand-in art for kinds without sprites: {"art": kind, "tint": Color, "scale": float}.
var placeholder: Dictionary = {}
## Busy with a job on the spot (workers hammering): the view plays "work" (or "attack").
var working: bool = false
## Status effects from monster hits: slowed (speed x _slow_mult), bleeding / poisoned
## (_dot_dps HP/s, ignores armor and dodge) and cursed (curse_armor less armor) until a time.
var _slow_until: float = -1.0
## Stunned / held in place (boss abilities) until this time: no moving, no attacking.
var stunned_until: float = -1.0
var _slow_mult: float = 1.0
var _dot_until: float = -1.0
var _dot_dps: float = 0.0
var _dot_src: Entity = null
var curse_armor: float = 0.0
var curse_until: float = -1.0
## Cursed: takes vuln_mult more damage until vuln_until (Bog Hag).
var vuln_mult: float = 0.0
var vuln_until: float = -1.0
## Test switch (--no-cadence): re-plan every frame with no commitment (the old behaviour), to
## measure what the decision cadence saves.
static var cadence_off: bool = false
## Flyers: the sprite is drawn this high above the ground (shadow and ring stay below).
var fly_height: float = 0.0
## Size of the contact shadow under the feet (big monsters).
var shadow_scale: float = 1.0
## Flat damage taken off every hit (see Config.MIN_DAMAGE_FRACTION).
var armor: float = 0.0
## The current attack animation is a spell (healing): the view plays "cast" (or "attack").
var casting: bool = false
## A one-off animation the view plays for special_left seconds (e.g. "howl"); skipped without art.
var special_anim: String = ""
var special_left: float = 0.0
## Selection ring radii on the ground (footprint of the unit).
var ring_radii: Vector2 = Vector2(16, 8)


func _ready() -> void:
	add_to_group("units")
	super()
	var ring := GroundRing.new()
	ring.entity = self
	ring.radii = ring_radii
	add_child(ring)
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
	if Game.elapsed < _dot_until and is_alive():
		hp -= _dot_dps * delta
		if hp <= 0.0:
			hp = 0.0
			_on_killed(_dot_src if is_instance_valid(_dot_src) else null)
			return
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	attack_anim_left = maxf(0.0, attack_anim_left - delta)
	special_left = maxf(0.0, special_left - delta)
	_path_age += delta
	if Game.elapsed < stunned_until:
		return
	if _windup_left >= 0.0:
		_windup_left -= delta
		if _windup_left < 0.0 and valid(_strike_target) and _strike_target.is_targetable():
			hit(_strike_target)
		return
	think(delta)


func think(_delta: float) -> void:
	pass


## Applies the attack to t (damage lands at the end of the windup).
func hit(t: Entity) -> void:
	# A monster shooting at us shows itself from the shot on, not only when the missile lands.
	if self is Monster and not t is Monster:
		(self as Monster).revealed_until = Game.elapsed + Config.ATTACKER_REVEAL_TIME
	if ranged:
		shoot(t, attack_damage(t))
	else:
		t.take_damage(attack_damage(t), self)


## Fires a missile at t; the damage lands when it arrives.
func shoot(t: Entity, dmg: float) -> Projectile:
	var world: Node = Game.world if is_instance_valid(Game.world) else get_parent()
	return Projectile.launch(world, global_position, 34.0, t, self, dmg, projectile, projectile_speed)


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


func stun(time: float) -> void:
	stunned_until = maxf(stunned_until, Game.elapsed + time)
	_windup_left = -1.0


func apply_slow(mult: float, time: float) -> void:
	_slow_mult = mult
	_slow_until = Game.elapsed + time


func apply_dot(dps: float, time: float, src: Entity) -> void:
	_dot_dps = maxf(dps, _dot_dps if Game.elapsed < _dot_until else 0.0)
	_dot_until = Game.elapsed + time
	_dot_src = src


func apply_curse(arm: float, time: float) -> void:
	curse_armor = arm
	curse_until = Game.elapsed + time


func apply_vuln(mult: float, time: float) -> void:
	vuln_mult = mult
	vuln_until = Game.elapsed + time


## Armor right now (a curse lowers it).
func current_armor() -> float:
	return maxf(0.0, armor - (curse_armor if Game.elapsed < curse_until else 0.0))


## Dragged `px` toward `to` (drowner, toad tongue), onto walkable ground.
func pull_toward(to: Vector2, px: float) -> void:
	var d := to - global_position
	if d.length() > 1.0:
		global_position = Game.nearest_open_point(global_position + d.normalized() * minf(px, d.length() - radius))
		_path = PackedVector2Array()


## A hit of `amount` after `arm` armor: never below MIN_DAMAGE_FRACTION of the hit.
static func after_armor(amount: float, arm: float) -> float:
	return maxf(amount * Config.MIN_DAMAGE_FRACTION, amount - arm)


## Untyped on purpose: t may be a freed instance.
func valid(t) -> bool:
	return is_instance_valid(t) and t.is_alive()


func gap_to(t: Entity) -> float:
	return global_position.distance_to(t.global_position) - t.radius - radius


## Moves toward point along the nav grid; returns true when arrived. A point inside a blocked
## cell (a building's footprint, a rock) is replaced by the nearest walkable spot, and a unit
## that makes no progress for STUCK_TIME re-plans its path (or counts as arrived when close).
func move_to(point: Vector2, delta: float) -> bool:
	point = Game.nearest_open_point(point)
	if global_position.distance_to(point) <= 4.0:
		_stuck_time = 0.0
		return true
	if _path.is_empty() or _path_goal.distance_to(point) > 24.0 or _path_age > 1.5:
		_path = Game.find_path(global_position, point)
		_path_goal = point
		_path_age = 0.0
	while _path.size() > 1 and global_position.distance_to(_path[0]) < 8.0:
		_path.remove_at(0)
	var next := point if _path.is_empty() else _path[0]
	var before := global_position
	_step_toward(next, delta)
	# Stuck detector: no real progress (pushed back by others, wedged at a corner).
	if before.distance_to(global_position) < speed * delta * 0.25:
		_stuck_time += delta
		if _stuck_time > STUCK_TIME:
			_stuck_time = 0.0
			if global_position.distance_to(point) < 48.0:
				return true
			_path = PackedVector2Array()
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta)
	return false


func _step_toward(next: Vector2, delta: float) -> void:
	var to := next - global_position
	var dist := to.length()
	var dir := to / dist if dist > 0.01 else Vector2.ZERO
	var spd := speed * (_slow_mult if Game.elapsed < _slow_until else 1.0)
	var step := minf(spd * delta, dist)
	var sep := _separation()
	global_position += dir * step + sep * speed * delta * 1.0
	if Game.world_rect.has_area():
		global_position = global_position.clamp(Game.world_rect.position, Game.world_rect.end)
	if dir != Vector2.ZERO:
		facing = dir
	is_moving = true


func _separation() -> Vector2:
	var push := Vector2.ZERO
	# Neighbours from a spatial hash built once per frame (audit F1: was all units x all units).
	var grid := _sep_grid(get_tree())
	var c := Vector2i((global_position / SEP_CELL).floor())
	var near: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			near.append_array(grid.get(c + Vector2i(dx, dy), []))
	for n in near:
		if n == self:
			continue
		var u := n as Unit
		if not is_instance_valid(u) or not u.visible:
			continue  # inside a building (or hidden in the fog)
		var d := global_position - u.global_position
		var min_d := radius + u.radius
		var l := d.length()
		if l < min_d and l > 0.01:
			push += d / l * (1.0 - l / min_d)
	return push


## Spatial hash for _separation: cell size above the largest two unit radii, so the 3x3 cells
## around a unit hold every unit that can touch it.
const SEP_CELL := 96.0
static var _sep_frame: int = -1
static var _sep_cells: Dictionary = {}


static func _sep_grid(tree: SceneTree) -> Dictionary:
	var frame := Engine.get_process_frames()
	if frame != _sep_frame:
		_sep_frame = frame
		_sep_cells = {}
		for n in tree.get_nodes_in_group("units"):
			var c := Vector2i(((n as Node2D).global_position / SEP_CELL).floor())
			if not _sep_cells.has(c):
				_sep_cells[c] = []
			(_sep_cells[c] as Array).append(n)
	return _sep_cells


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
		# Only walkable spots (never inside a building's footprint).
		for _try in 8:
			_wander_point = center + Vector2(randf_range(-rad, rad), randf_range(-rad, rad) * 0.6)
			if Game.is_open(Game.cell_of(_wander_point)):
				break
		_wander_point = Game.nearest_open_point(_wander_point)
