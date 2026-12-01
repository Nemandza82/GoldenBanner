extends Node2D
## Map build timing breakdown (dev tool).
##   godot --path . res://tools/perf/build_bench.tscn -- --size=XL --seed=3 [--map=troll_bridge]
##         [--paths=200]   (also times N random long paths with and without AStar jumping)
## Prints the time of each build step: layout generation, terrain rasterize, ground chunks,
## props, nav mask, nav load, fog; then node counts. Quits.

func _ready() -> void:
	var size := "M"
	var seed_value := 3
	var map_id := "troll_bridge"
	var paths := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			size = a.trim_prefix("--size=").to_upper()
		elif a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
		elif a.begins_with("--map="):
			map_id = a.trim_prefix("--map=")
		elif a.begins_with("--paths="):
			paths = int(a.trim_prefix("--paths="))
	_run.call_deferred(ZoneGen.SIZES.get(size, ZoneGen.SIZES[ZoneGen.DEFAULT_SIZE]), seed_value, map_id, paths)


func _run(dims: Vector2, seed_value: int, map_id: String, paths: int) -> void:
	# Lambdas capture locals by value: keep the lap start in an array so each lap is its own time.
	var t := [Time.get_ticks_usec()]
	var times: Array[String] = []
	var lap := func(label: String) -> void:
		var now := Time.get_ticks_usec()
		times.append("%s=%dms" % [label, (now - int(t[0])) / 1000])
		t[0] = now
	var layout := MapGen.generate_map(map_id, seed_value, dims)
	lap.call("layout")
	Game.reset(layout.rect(), self)
	lap.call("game_reset")
	var ter := Terrain.new(layout)
	lap.call("terrain_init")
	ter._rasterize()
	lap.call("rasterize")
	add_child(ter._ground())
	lap.call("ground")
	ter._decals = Node2D.new()
	add_child(ter._decals)
	CastShadow.set_root(self)
	if ter.rect.size.x >= Terrain.STREAM_MIN_W:
		ter.streamer = Terrain.Streamer.new()
		ter.streamer.root = self
		add_child(ter.streamer)
	ter._place_props(self)
	lap.call("props")
	var mask := ter.nav_mask()
	lap.call("nav_mask")
	Game.load_nav_mask(mask)
	lap.call("nav_load")
	var nodes := 0
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		nodes += 1
		for c in n.get_children():
			stack.append(c)
	print("BUILD size=%s %s nodes=%d tall=%d decals=%d ids_hash=%d mask_hash=%d" % [str(dims), " ".join(times), nodes, ter.stats.tall, ter.stats.decals, hash(ter.ids), hash(mask.get_data())])
	if paths > 0:
		_bench_paths(paths, seed_value)
	get_tree().quit()


## Times `n` random far-apart paths with jumping off and on; prints total time and length.
func _bench_paths(n: int, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var r: Rect2 = Game.world_rect.grow(-100.0)
	var pairs: Array = []
	while pairs.size() < n:
		var a := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		var b := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		if a.distance_to(b) > r.size.x * 0.4:
			pairs.append([a, b])
	for jump in [false, true]:
		Game.nav.jumping_enabled = jump
		var t0 := Time.get_ticks_usec()
		var total_len := 0.0
		var pts := 0
		var found := 0
		var worst := 0
		for pr: Array in pairs:
			var t1 := Time.get_ticks_usec()
			var path := Game.find_path(pr[0], pr[1])
			worst = maxi(worst, Time.get_ticks_usec() - t1)
			if path.size() > 1:
				found += 1
				pts += path.size()
				for i in range(1, path.size()):
					total_len += path[i - 1].distance_to(path[i])
		print("PATHS jump=%s n=%d found=%d total_ms=%d avg_ms=%.2f worst_ms=%.1f avg_len=%.0f avg_pts=%.0f" % [
			str(jump), n, found, (Time.get_ticks_usec() - t0) / 1000,
			(Time.get_ticks_usec() - t0) / 1000.0 / n, worst / 1000.0, total_len / maxi(found, 1),
			float(pts) / maxi(found, 1)])
