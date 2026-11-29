extends SceneTree
## Dev probe (terrain QA): runs the game in autoplay and logs units that do not move for more
## than STUCK_S game seconds while they have a path to follow (stuck on terrain/props).
## Usage:
##   godot --headless --path . -s res://tools/art/stuck_probe.gd -- --autoplay --speed=6
##     --map=<id> --seed=N [--probe-time=600]
## Prints one "STUCK" line per event (unit kind, position, nearest nav block) and a summary
## "PROBE <map> units=.. moving_s=.. stuck_events=.. stuck_s=..".

const STUCK_S := 2.0
const MOVE_EPS := 2.0

var _limit := 600.0
var _t := 0.0
var _track := {}  # instance id -> {"pos": Vector2, "still": float, "flagged": bool}
var _events := 0
var _stuck_s := 0.0
var _moving_s := 0.0
var _units := {}
var _map := "?"
var _acc := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--probe-time="):
			_limit = float(a.trim_prefix("--probe-time="))
		elif a.begins_with("--map="):
			_map = a.trim_prefix("--map=")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _process(delta: float) -> bool:
	_t += delta
	var game := root.get_node_or_null("Game")
	if game == null:
		return false
	_acc += delta
	if _acc < 0.25:
		return false
	var dt := _acc
	_acc = 0.0
	# Duck-typed (no class names: a -s script compiles before the Game autoload exists).
	for n in root.find_children("*", "Node2D", true, false):
		var path = n.get("_path")
		if not (path is PackedVector2Array) or n.get("dead") == true or n.get("dead") == null:
			continue
		var pos: Vector2 = n.global_position
		var goal: Vector2 = n.get("_path_goal")
		var id := n.get_instance_id()
		_units[id] = true
		var has_path: bool = not (path as PackedVector2Array).is_empty() and goal.x != INF 				and pos.distance_to(goal) > 20.0 and float(n.get("_windup_left")) < 0.0
		var rec: Dictionary = _track.get(id, {"pos": pos, "still": 0.0, "flagged": false})
		if not has_path:
			rec = {"pos": pos, "still": 0.0, "flagged": false}
		else:
			_moving_s += dt
			if pos.distance_to(rec.pos) < MOVE_EPS:
				rec.still += dt
				if rec.still > STUCK_S:
					_stuck_s += dt
					if not rec.flagged:
						rec.flagged = true
						_events += 1
						print("STUCK %s at %s goal %s open=%s" % [n.get("unit_kind"), pos.round(), goal.round(),
								game.is_open(game.cell_of(pos))])
			else:
				rec = {"pos": pos, "still": 0.0, "flagged": false}
		_track[id] = rec
	if _t > _limit or (game.get("over") == true):
		return true
	return false


## Also runs when the game quits on its own (autoplay ends after a win/loss).
func _finalize() -> void:
	print("PROBE %s units=%d moving_s=%d stuck_events=%d stuck_s=%.1f game_s=%d" % [_map, _units.size(),
			int(_moving_s), _events, _stuck_s, int(_t)])
