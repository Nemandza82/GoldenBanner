extends Node
## Big-map benchmark (dev tool, not part of the game).
## Usage:
##   godot --path . res://tools/perf/bench.tscn -- --skirmish --size=XL --seed=3 [--bench-time=20]
##         [--bench-speed=1] [--bench-out=<file.txt>] [--bench-log=<s>]
## --bench-log: every <s> real seconds print a SOAK line (game time, frame times of that window,
## nodes, memory, monsters and how many SimLod has asleep) for long sped-up soak runs.
## Loads the game scene with the normal command-line args, measures the load time (scene change
## to first frame), then sweeps the camera over the map for --bench-time seconds while the game
## runs at --bench-speed (Engine.time_scale), and prints frame-time stats, node count, memory,
## draw calls and the terrain/fog/nav sizes. Last line: "BENCH key=value ...".

const GAME := "res://scenes/main.tscn"

var _t0 := 0
var _loaded_ms := -1
var _frames: PackedFloat32Array = []
var _bench_time := 20.0
var _speed := 1.0
var _elapsed := 0.0
var _out := ""
var _main: Node = null
var _path: Array[Vector2] = []
var _leg := 0
var _peak_nodes := 0
var _peak_mem := 0.0
var _warm := 0
var _log_every := 0.0
var _log_left := 0.0
var _win: PackedFloat32Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bench-time="):
			_bench_time = float(a.trim_prefix("--bench-time="))
		elif a.begins_with("--bench-speed="):
			_speed = float(a.trim_prefix("--bench-speed="))
		elif a.begins_with("--bench-out="):
			_out = a.trim_prefix("--bench-out=")
		elif a.begins_with("--bench-log="):
			_log_every = float(a.trim_prefix("--bench-log="))
			_log_left = _log_every
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Real frame times, not the 60 Hz vsync cap.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_go.call_deferred()


func _go() -> void:
	# Survive the scene change: live directly under the root.
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	_t0 = Time.get_ticks_msec()
	tree.change_scene_to_file(GAME)


func _process(delta: float) -> void:
	var tree := get_tree()
	if _loaded_ms < 0:
		var cs := tree.current_scene
		if cs != null and cs.scene_file_path == GAME and cs.get("camera") != null:
			_loaded_ms = Time.get_ticks_msec() - _t0
			_main = cs
			_plan_sweep()
			Engine.time_scale = _speed
			tree.paused = false
		return
	# Skip the first frames after loading (shader compiles, first uploads).
	if _warm < 30:
		_warm += 1
		return
	var real := delta / maxf(Engine.time_scale, 0.001)
	_elapsed += real
	_frames.append(real * 1000.0)
	if _log_every > 0.0:
		_win.append(real * 1000.0)
		_log_left -= real
		if _log_left <= 0.0:
			_log_left = _log_every
			_soak_line()
	_peak_nodes = maxi(_peak_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	_peak_mem = maxf(_peak_mem, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	_move_camera(real)
	if _elapsed >= _bench_time:
		_report()
		tree.quit()


## A zig-zag over the whole map so every region gets visited.
func _plan_sweep() -> void:
	var r: Rect2 = Game.world_rect
	var rows := 4
	for i in rows:
		var y := r.position.y + r.size.y * (i + 0.5) / rows
		if i % 2 == 0:
			_path.append(Vector2(r.position.x + 600, y))
			_path.append(Vector2(r.end.x - 600, y))
		else:
			_path.append(Vector2(r.end.x - 600, y))
			_path.append(Vector2(r.position.x + 600, y))


func _move_camera(real: float) -> void:
	var cam: Camera2D = _main.get("camera")
	if cam == null or _path.is_empty():
		return
	# Cover the whole sweep within the bench time.
	var total := 0.0
	for i in range(1, _path.size()):
		total += _path[i - 1].distance_to(_path[i])
	var speed := total / maxf(_bench_time, 1.0)
	var target := _path[mini(_leg, _path.size() - 1)]
	var step := speed * real
	if cam.position.distance_to(target) <= step:
		cam.position = target
		_leg = mini(_leg + 1, _path.size() - 1)
	else:
		cam.position += (target - cam.position).normalized() * step


func _soak_line() -> void:
	var s := _win.duplicate()
	s.sort()
	var avg := 0.0
	for f in s:
		avg += f
	avg /= maxf(s.size(), 1)
	var lod: Node = _main.get_node_or_null("SimLod")
	print("SOAK real=%ds game=%ds avg_ms=%.2f p99_ms=%.2f nodes=%d mem_mb=%.0f monsters=%d asleep=%d heroes=%d buildings=%d" % [
		int(_elapsed), int(Game.elapsed), avg, s[int(s.size() * 0.99)] if s.size() > 0 else 0.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		get_tree().get_nodes_in_group("monsters").size(), int(lod.get("asleep")) if lod else -1,
		get_tree().get_nodes_in_group("heroes").size(), get_tree().get_nodes_in_group("buildings").size()])
	_win.clear()


func _report() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	var avg := 0.0
	for f in sorted:
		avg += f
	avg /= maxf(n, 1)
	var p99 := sorted[int(n * 0.99)] if n > 0 else 0.0
	var worst := sorted[n - 1] if n > 0 else 0.0
	var fog: FogOfWar = Game.fog
	var nav: AStarGrid2D = Game.nav
	var line := "BENCH size=%s load_ms=%d frames=%d avg_ms=%.2f p99_ms=%.2f worst_ms=%.1f nodes=%d mem_mb=%.0f draw_calls=%d objects=%d monsters=%d fog=%dx%d nav=%s" % [
		str(Game.world_rect.size), _loaded_ms, n, avg, p99, worst, _peak_nodes, _peak_mem,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		get_tree().get_nodes_in_group("monsters").size(),
		fog.width if fog else 0, fog.height if fog else 0,
		str(nav.region.size) if nav else "-"]
	var auto: Node = _main.get_node_or_null("Autosave")
	if auto:
		line += " autosave_ms=%d autosave_kb=%d" % [int(auto.get("last_ms")), int(auto.get("last_bytes")) / 1024]
	print(line)
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		if f:
			f.store_line(line)
