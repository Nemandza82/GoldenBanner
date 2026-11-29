class_name SimLod
extends Node
## Simulation level of detail for big maps: monsters far from everything the player has
## (heroes, workers, town buildings, explore flags) are paused until something comes near.
## Never paused: raiders (raid waves, a fled boss leading a raid), bosses and their guardians,
## monsters hiding in a lair, monsters with a target. Lairs keep running (spawns and waves are
## unchanged); a fresh spawn far away simply falls asleep on the next check.
## Sleep at SLEEP_DIST, wake at WAKE_DIST (hysteresis), both well beyond any aggro or sight
## range, so nothing a hero could notice or reach soon is ever paused.
## Only monsters this node paused (meta SLEEP_META) are ever woken: nodes disabled by other code
## (scripted statues, test hooks) are left alone.

const SLEEP_DIST := 2800.0
const WAKE_DIST := 2400.0
const INTERVAL := 0.5
## Only maps at least this wide use it (campaign S/M maps keep the full simulation).
const MIN_WORLD_W := 6000.0
const SLEEP_META := &"sim_lod_asleep"

var asleep: int = 0
var _timer := 0.0


static func wanted(world_rect: Rect2) -> bool:
	return world_rect.size.x >= MIN_WORLD_W


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = INTERVAL
	var tree := get_tree()
	var sources := PackedVector2Array()
	for group in ["heroes", "workers", "buildings", "flags"]:
		for n in tree.get_nodes_in_group(group):
			var e := n as Node2D
			if e != null and is_instance_valid(e):
				sources.append(e.global_position)
	var sleep2 := SLEEP_DIST * SLEEP_DIST
	var wake2 := WAKE_DIST * WAKE_DIST
	var count := 0
	for n in tree.get_nodes_in_group("monsters"):
		var m := n as Monster
		if m == null or not is_instance_valid(m):
			continue
		var paused := m.has_meta(SLEEP_META)
		if not paused and m.process_mode == Node.PROCESS_MODE_DISABLED:
			continue  # disabled by someone else
		if not _may_sleep(m):
			if paused:
				_wake(m)
			continue
		var near := INF
		var p := m.global_position
		for s in sources:
			near = minf(near, p.distance_squared_to(s))
			if near < wake2:
				break
		if paused and near < wake2:
			_wake(m)
		elif not paused and near > sleep2:
			m.process_mode = Node.PROCESS_MODE_DISABLED
			m.set_meta(SLEEP_META, true)
			count += 1
		elif paused:
			count += 1
	asleep = count


func _may_sleep(m: Monster) -> bool:
	if not m.is_alive() or m.raider or m.guardian or m.is_boss():
		return false
	if m.get("_hidden_until") != null and float(m.get("_hidden_until")) >= 0.0:
		return false
	return not m.valid(m.target)


func _wake(m: Monster) -> void:
	m.process_mode = Node.PROCESS_MODE_INHERIT
	m.remove_meta(SLEEP_META)
