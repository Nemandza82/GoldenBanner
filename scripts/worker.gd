class_name Worker
extends Unit
## Town worker (NPC, not a hero). Buildings still build and upgrade by themselves; a worker on
## site speeds that up (Building.work_multiplier) and repairs damaged buildings. Job priority:
## construction > upgrade > repair, nearest first. Workers don't fight: they run to the castle
## when a monster comes within Config.WORKER_FLEE_RADIUS, and monsters attack them if close.

enum Job { IDLE, BUILD, UPGRADE, REPAIR, FLEE }
const JOB_LABEL := ["Idle", "Building", "Upgrading", "Repairing", "Fleeing"]

var job: Job = Job.IDLE
## The building it is heading to or working on; may be freed.
var site: Building = null
var _rethink: float = 0.0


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
	var where := " the %s" % site.display_name() if is_instance_valid(site) and job != Job.FLEE else ""
	return "Status: %s%s\nSpeeds up construction and upgrades, repairs damage.\nDoes not fight." % [
		JOB_LABEL[job], where]


func status_text() -> String:
	var where := " the %s" % site.display_name() if is_instance_valid(site) and job != Job.FLEE else ""
	return JOB_LABEL[job] + where


func think(delta: float) -> void:
	working = false
	var castle: Building = Game.kingdom.castle if is_instance_valid(Game.kingdom) else null
	# Danger: run to the castle.
	var threat := nearest_in_group("monsters", Config.WORKER_FLEE_RADIUS, true)
	if threat != null and is_instance_valid(castle):
		job = Job.FLEE
		var s := speed
		speed = s * 1.2
		move_to(castle.entrance(), delta)
		speed = s
		return
	_rethink -= delta
	if _rethink <= 0.0 or not _site_needs_work():
		_rethink = 1.0
		_pick_job()
	if not is_instance_valid(site):
		job = Job.IDLE
		var c := castle.entrance() if is_instance_valid(castle) else global_position
		wander(c, 90.0, delta)
		return
	var spot := site.entrance()
	if global_position.distance_to(spot) > 34.0:
		move_to(spot, delta)
		return
	# On site: hammer away (the building reads `working` workers for its speed-up).
	working = true
	facing = (site.global_position - global_position).normalized()
	if job == Job.REPAIR:
		site.hp = minf(site.max_hp, site.hp + Config.WORKER_REPAIR_HP * delta)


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


## Construction > upgrade > repair, nearest first.
func _pick_job() -> void:
	var best: Building = null
	var best_rank := 99
	var best_d := INF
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
		var d := global_position.distance_to(b.global_position)
		if rank < best_rank or (rank == best_rank and d < best_d):
			best = b
			best_rank = rank
			best_d = d
	site = best
	job = [Job.BUILD, Job.UPGRADE, Job.REPAIR][best_rank] if best != null else Job.IDLE


func _die() -> void:
	working = false
	super()
