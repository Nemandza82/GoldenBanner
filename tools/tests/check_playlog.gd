extends Node
## Play log check (test suite "playlog"): `godot --headless --path . res://tools/tests/check_playlog.tscn
## -- --ui-profile-dir=<empty folder>`. A random map started from the menus (Session) is a player's
## game: when it is won, GameRecord appends one record to <folder>/playlog/<yyyy-mm>.jsonl (the real
## game writes user://playlog; --ui-profile-dir keeps tests out of it). A direct start (no Session)
## must write nothing. Prints "PLAYLOG CHECK OK" / "PLAYLOG CHECK FAIL".


func _ready() -> void:
	if name != "PlaylogRunner":
		var r: Node = (get_script() as Script).new()
		r.name = "PlaylogRunner"
		get_tree().root.add_child.call_deferred(r)
		return
	if not Session.ui_args.has("ui-profile-dir"):
		print("PLAYLOG needs --ui-profile-dir=<test folder> -> FAIL")
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	Engine.time_scale = 4.0
	var dir := GameRecord.playlog_dir()
	Session.start_random({"seed": 333, "size": "S", "difficulty": 1})
	var g: Node = null
	while g == null:
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s != null and s.get("kingdom") != null and Game.kingdom != null and Game.kingdom.started:
			g = s
	var t0 := Game.elapsed
	while not Game.over and Game.elapsed - t0 < 15.0:
		await get_tree().process_frame
	Game.kingdom.finish(true)
	await get_tree().process_frame
	var files := DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()
	var recs: Array[Dictionary] = []
	for f in files:
		for line in FileAccess.get_file_as_string(dir.path_join(f)).split("\n", false):
			var v: Variant = JSON.parse_string(line)
			if v is Dictionary:
				recs.append(v)
	var fails: Array[String] = []
	if recs.size() != 1:
		fails.append("want 1 record, found %d in %s" % [recs.size(), dir])
	else:
		var r: Dictionary = recs[0]
		print("PLAYLOG record: map=%s result=%s duration=%s source=%s buildings=%s castle=%s" % [r.get("map"), r.get("result"),
			r.get("duration"), r.get("source"), (r.get("buildings", {}) as Dictionary).keys(), r.get("castle")])
		for k: String in ["map", "result", "duration", "fallen", "recruited", "max_hero_level", "waves", "buildings", "castle", "heroes"]:
			if not r.has(k):
				fails.append("record has no '%s'" % k)
		if str(r.get("result", "")) != "victory" or str(r.get("source", "")) != "player":
			fails.append("result/source %s/%s (want victory/player)" % [r.get("result"), r.get("source")])
		if int(r.get("duration", 0)) < 14:
			fails.append("duration %s < 15 s played" % r.get("duration"))
	if fails.is_empty():
		print("PLAYLOG CHECK OK")
		get_tree().quit(0)
	else:
		for f in fails:
			print("  " + f)
		print("PLAYLOG CHECK FAIL")
		get_tree().quit(1)
