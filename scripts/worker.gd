class_name Worker
extends Unit
## Town worker (NPC, not a hero). Buildings build and upgrade ONLY while workers work on them
## (Building.work_multiplier); workers also repair damaged buildings. Workers spread over the open
## sites: fewest workers first, then construction > upgrade > repair, then nearest. Workers don't fight: they run to the castle
## when a monster hits them, and monsters attack them if close.

enum Job { IDLE, BUILD, UPGRADE, REPAIR, FLEE }
const JOB_LABEL := ["Idle", "Building", "Upgrading", "Repairing", "Fleeing"]

var job: Job = Job.IDLE
## The building it is heading to or working on; may be freed.
var site: Building = null
var _rethink: float = 0.0
## Hiding inside the castle (invisible, untargetable) and since when it has been calm outside.
var sheltered: bool = false
var _calm: float = 0.0
var _hurt_at: float = -100.0
## Running for the castle: once hit it keeps running until it is inside (or the castle is gone);
## the hit only starts the flight (_danger), it does not end it.
var fleeing: bool = false


func _ready() -> void:
	unit_kind = "worker"
	var def: Dictionary = Config.WORKER
	placeholder = def.get("placeholder", {})
	max_hp = def["max_hp"]
	speed = def["speed"]
	damage = 0.0
	radius = 8.0
	bar_height = 46.0
	ring_radii = Vector2(13, 6)
	add_to_group("workers")
	super()


func display_name() -> String:
	return "Worker"


func subtitle() -> String:
	return "Town worker"


func describe() -> String:
	return "Status: %s\nSpeeds up construction and upgrades, repairs damage.\nDoes not fight: runs into the castle when monsters come." % status_text()


func status_text() -> String:
	if sheltered:
		return "Hiding in the Castle"
	if job == Job.IDLE:
		return "Idle at the Castle"
	var where := " the %s" % site.display_name() if is_instance_valid(site) and job != Job.FLEE else ""
	return JOB_LABEL[job] + where


func is_targetable() -> bool:
	return is_alive() and not sheltered


func take_damage(amount: float, attacker: Entity) -> void:
	if sheltered:
		return  # a blow already wound up when it slipped inside
	_hurt_at = Game.elapsed
	super(amount, attacker)


## Real danger only (user decision): a worker flees only when it was just hit. Monsters nearby
## or heading its way do not stop the work. WORKER_FLEE_RADIUS > 0 re-enables the proximity
## trigger (a monster that close) if ever wanted.
func _danger() -> bool:
	if Config.WORKER_FLEE_ON_DAMAGE and Game.elapsed - _hurt_at < 1.5:
		return true
	if Config.WORKER_FLEE_RADIUS <= 0.0:
		return false
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.global_position.distance_to(global_position) < Config.WORKER_FLEE_RADIUS:
			return true
	return false


func _calm_around(p: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("monsters"):
		if (n as Monster).is_alive() and (n as Node2D).global_position.distance_to(p) < Config.WORKER_CALM_RADIUS:
			return false
	return true


func think(delta: float) -> void:
	working = false
	var castle: Building = Game.kingdom.castle if is_instance_valid(Game.kingdom) else null
	if not is_instance_valid(castle) or not castle.is_alive():
		_unhide(null)
	# Hiding in the castle: come out after a few calm seconds.
	if sheltered:
		job = Job.FLEE
		var calm := _calm_around(castle.entrance()) and (not is_instance_valid(site) or _calm_around(site.global_position))
		_calm = _calm + delta if calm else 0.0
		if _calm >= Config.WORKER_HIDE_CALM:
			_unhide(castle)
		return
	# Danger: drop the work and run into the castle (faster than walking: panic), all the way in.
	if _danger():
		fleeing = true
	if not is_instance_valid(castle) or not castle.is_alive():
		fleeing = false
	if fleeing:
		job = Job.FLEE
		# Enters at once (no calm wait, even with a monster in melee) from anywhere next to the
		# castle's base: the door, or any side if the door is crowded or blocked.
		if _at_castle(castle):
			_hide()
			return
		var s := speed
		speed = s * Config.WORKER_FLEE_SPEED
		if move_to(_entry_point(castle), delta):
			_hide()
		speed = s
		return
	_rethink -= delta
	if _rethink <= 0.0 or not _site_needs_work():
		_rethink = 1.0
		_pick_job()
	if not is_instance_valid(site):
		job = Job.IDLE
		var c := castle.global_position + Vector2(0, castle.foot.y + 60.0) if is_instance_valid(castle) else global_position
		wander(c, 110.0, delta)
		return
	# Each worker has its own spot around the base (no crowding at the door).
	var spot := site.work_point(_slot())
	if global_position.distance_to(spot) > 20.0 and not move_to(spot, delta):
		return
	# On site: hammer away (the building reads `working` workers for its speed-up).
	working = true
	facing = (site.global_position - global_position).normalized()
	if job == Job.REPAIR:
		site.hp = minf(site.max_hp, site.hp + Config.WORKER_REPAIR_HP * delta)


## Close enough to slip inside: near the door or touching the footprint's edge (an ellipse just
## outside the base, Config.WORKER_ENTER_MARGIN px).
func _at_castle(castle: Building) -> bool:
	if global_position.distance_to(castle.entrance()) < Config.WORKER_ENTER_MARGIN + 10.0:
		return true
	var d := global_position - castle.global_position
	var rx := castle.foot.x + Config.WORKER_ENTER_MARGIN
	var ry := castle.foot.y + Config.WORKER_ENTER_MARGIN
	return (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) <= 1.0


## The nearest walkable point around the castle (door first) without a monster standing on it.
func _entry_point(castle: Building) -> Vector2:
	var points: Array[Vector2] = [Game.nearest_open_point(castle.entrance())]
	for i in 9:
		points.append(castle.work_point(i))
	var best := points[0]
	var best_d := INF
	for p in points:
		var d := global_position.distance_to(p)
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if m.is_alive() and m.global_position.distance_to(p) < 24.0:
				d += 400.0  # occupied: only if nothing else
				break
		if d < best_d:
			best_d = d
			best = p
	return best


func _hide() -> void:
	sheltered = true
	fleeing = false
	visible = false
	_calm = 0.0
	target = null
	is_moving = false


func _unhide(castle: Building) -> void:
	if not sheltered:
		return
	sheltered = false
	visible = true
	if is_instance_valid(castle):
		global_position = Game.nearest_open_point(castle.door())
	job = Job.IDLE
	_path = PackedVector2Array()


## This worker's index among the workers (picks its work spot).
func _slot() -> int:
	return get_tree().get_nodes_in_group("workers").find(self)


func _site_needs_work() -> bool:
	if not is_instance_valid(site) or not site.is_alive():
		return false
	match job:
		Job.BUILD:
			return site.constructing
		Job.UPGRADE:
			return site.upgrading
		Job.REPAIR:
			return site.hp < site.max_hp
	return false


## Spread over the open sites: fewest other workers first, then construction > upgrade > repair,
## then nearest; the current site gets a small bonus so workers don't flip between equal sites.
func _pick_job() -> void:
	var best: Building = null
	var best_rank := 99
	var best_cost := INF
	var crew := {}
	for n in get_tree().get_nodes_in_group("workers"):
		var o := n as Worker
		if o != self and is_instance_valid(o.site) and not o.sheltered:
			crew[o.site] = int(crew.get(o.site, 0)) + 1
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if not b.is_alive():
			continue
		var rank := 99
		if b.constructing:
			rank = 0
		elif b.upgrading:
			rank = 1
		elif b.hp < b.max_hp * 0.98:
			rank = 2
		if rank == 99:
			continue
		var cost := global_position.distance_to(b.global_position) + 1500.0 * int(crew.get(b, 0)) + 400.0 * rank
		if b == site:
			cost -= 300.0
		if cost < best_cost:
			best = b
			best_rank = rank
			best_cost = cost
	site = best
	job = [Job.BUILD, Job.UPGRADE, Job.REPAIR][best_rank] if best != null else Job.IDLE


func _die() -> void:
	working = false
	super()
