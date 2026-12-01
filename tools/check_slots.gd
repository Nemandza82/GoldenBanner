extends Node
## Suspend slots check (BUG-AUDIT #9), run: godot --headless --path . res://tools/check_slots.tscn
##   -- --ui-profile-dir=<empty test folder>
## Random A: Save & Quit -> random B plays 3+ min -> the app closes: both games are listed (Load
## "Autosave" entries, Continue = the newest); A resumes and keeps its own file. Campaign: each
## world map node has its own suspend file (Resume on that node).
## The runner lives on the root, so it outlives the scene changes of Session.


func _ready() -> void:
	if name != "SlotsRunner":
		var r: Node = (get_script() as Script).new()
		r.name = "SlotsRunner"
		get_tree().root.add_child.call_deferred(r)
		return
	if not Session.ui_args.has("ui-profile-dir"):
		print("SLOTS needs --ui-profile-dir=<test folder> (the player's saves stay untouched)")
		get_tree().quit()
		return
	_run.call_deferred()


func _wait_game() -> Node:
	while true:
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s != null and s.get("kingdom") != null and Game.kingdom != null and Game.kingdom.started:
			# (Not a combat test: the town can't fall, or an empty town lost to a wave would stop the
			# game clock and the waits below would never end.)
			for n in get_tree().get_nodes_in_group("buildings"):
				if not (n as Building).is_den():
					(n as Building).max_hp = 1e9
					(n as Building).hp = 1e9
			return s
	return null


## Waits t seconds of game time; ends at once if the match ended (game time stops then).
func _wait_time(t: float) -> void:
	var t0 := Game.elapsed
	while not Game.over and Game.elapsed - t0 < t:
		await get_tree().process_frame
	_expect(not Game.over, "the match ended (%s) during a %d s wait at t=%d" % [Game.stats.get("result", "?"), int(t), int(Game.elapsed)])


func _list(label: String) -> void:
	var autos: Array[String] = Session.random_suspends()
	print("SLOTS %s: autos=%s" % [label, autos.map(func(p: String) -> String: return p.get_file())])
	for e: Dictionary in RandomSaves.entries():
		if bool(e["exists"]):
			print("SLOTS   entry slot=%d title=%s short=%s" % [int(e["slot"]), e["title"], e["short"]])
	var l := RandomSaves.latest()
	print("SLOTS   latest=%s" % [str(l.get("path", "")).get_file()])


func _run() -> void:
	Engine.time_scale = 6.0
	Session.start_random({"seed": 111, "size": "S", "difficulty": 1})
	var a := await _wait_game()
	await _wait_time(20.0)
	var tag_a: String = Session.suspend_tag
	Session.save_and_quit(a)
	await get_tree().process_frame
	await get_tree().process_frame
	_list("after A save&quit (tag %s)" % tag_a)
	Session.start_random({"seed": 222, "size": "S", "difficulty": 1})
	var b := await _wait_game()
	await _wait_time(190.0)
	print("SLOTS B elapsed=%d tag=%s" % [int(Game.elapsed), Session.suspend_tag])
	b.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)  # app closed mid-match
	_list("after B closed")
	var after_b: Array[String] = Session.random_suspends()
	_expect(after_b.size() == 2, "A and B both listed after B closed (%d)" % after_b.size())
	_expect(not after_b.is_empty() and after_b[0].get_file().begins_with("222_"), "Continue = B, the newest")
	# Resume A from its file: it keeps writing the same file.
	var autos: Array[String] = Session.random_suspends()
	var pa := ""
	for p in autos:
		if p.get_file().begins_with("111_"):
			pa = p
	Session.resume(pa)
	var a2 := await _wait_game()
	print("SLOTS A resumed tag=%s elapsed=%d suspend_path=%s" % [Session.suspend_tag, int(Game.elapsed), Session.suspend_path().get_file()])
	_expect(Session.suspend_path().get_file().begins_with("111_"), "A resumed writes its own file")
	Session.save_and_quit(a2)
	await get_tree().process_frame
	await get_tree().process_frame
	_list("after A again")
	# Campaign: one suspend file per node.
	Campaign.create_profile(0, "Probe")
	Campaign.slot = 0
	var nodes: Array[String] = []
	for id: String in ["green_valley", "howling_hills"]:
		if not Campaign.node(id).is_empty():
			nodes.append(id)
	print("SLOTS campaign nodes=%s" % [nodes])
	for id in nodes:
		Session.start_campaign(id)
		var c := await _wait_game()
		await _wait_time(10.0)
		Session.save_and_quit(c)
		await get_tree().process_frame
		await get_tree().process_frame
	_expect(nodes.size() == 2, "two campaign nodes to test")
	for id in nodes:
		print("SLOTS campaign %s: resume=%s" % [id, not Session.campaign_suspend(id).is_empty()])
		_expect(not Session.campaign_suspend(id).is_empty(), "campaign node %s has its own suspend" % id)
	print("SLOTS campaign files=%s" % [Session.campaign_suspends(0).map(func(p: String) -> String: return p.get_file())])
	if _fails.is_empty():
		print("SLOTS CHECK OK")
		get_tree().quit(0)
	else:
		for f in _fails:
			print("  " + f)
		print("SLOTS CHECK FAIL (%d problems)" % _fails.size())
		get_tree().quit(1)


var _fails: Array[String] = []


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
