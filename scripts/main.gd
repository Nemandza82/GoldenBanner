extends Node2D
## World setup, camera and player input. Rules live in Kingdom, UI in Hud.
## Input modes: build (ghost + build ring, click to place), flag (click to plant an explore
## flag), none (click selects; bounties are placed from the selection panel).

enum Mode { NONE, BUILD, FLAG }

const PICK_RADIUS := 26.0

var mode: Mode = Mode.NONE
var build_kind: String = ""
var camera: CameraController
var hud: Hud
var kingdom: Kingdom
var ghost: Sprite2D
var ring: BuildRing
var castle: Building
## Command-line test hooks (after "--"): --autoplay, --speed=N, --shot=<file.png>,
## --shot-time=<sec>, --cam=x,y,zoom, --map=<id>, --seed=N (map and seed apply to the first start;
## Play Again / Try Again roll a new seed), --layout-png=<file> (save a layout preview and quit),
## --daylight=<0..1> (Lighting.set_daylight, e.g. 0.1 for a night screenshot).
var _autoplay: bool = false
var _shot_path: String = ""
var _shot_time: float = 6.0
var _clock: float = 0.0
var _cam_override: String = ""
var _auto_next: float = 0.0
var _layout_png: String = ""
## Test hook --select=<hero|warrior|rogue|monster|den|castle|guild_warrior|tavern|blacksmith>:
## selects the first such entity (and centers the camera on it) just before the screenshot.
var _select: String = ""
var _result_file: String = ""
## Regression probe: a hurt hero attacked at the castle door must not flicker in and out.
var _probe_door: bool = false
## Regression probe: heroes of a destroyed guild move into the rebuilt guild and count.
var _probe_orphans: bool = false
## Probe: exclusive buildings (two existing kinds as a stand-in) and workers speeding up builds.
var _probe_features: bool = false
## Suspend / resume: the saved match being resumed ({} = new game) and test hooks
## (--suspend-at=<s> --suspend-file=<path>: suspend at that game time and quit;
## --resume-file=<path>: resume it directly).
var _resume: Dictionary = {}
var _suspend_file: String = ""
var _suspend_at: float = -1.0
## Test hook --roster: open the hero roster (for screenshots).
var _open_roster: bool = false
var _probe_hero: Hero = null
var _probe_t: float = -1.0
var _terrain: Terrain = null
static var _first_start: bool = true
## [Session] Esc menu and the menu buttons on the intro/result card (scripts/ui/game_menus.gd).
var _menus: GameMenus = null


func _ready() -> void:
	y_sort_enabled = true
	var seed_value := -1
	var map_arg := ""
	for a in OS.get_cmdline_user_args():
		if a == "--autoplay":
			_autoplay = true
		elif a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
		elif a.begins_with("--shot-time="):
			_shot_time = float(a.trim_prefix("--shot-time="))
		elif a.begins_with("--cam="):
			_cam_override = a.trim_prefix("--cam=")
		elif a.begins_with("--speed="):
			Engine.time_scale = float(a.trim_prefix("--speed="))
		elif a == "--roster":
			_open_roster = true
		elif a.begins_with("--resume-file="):
			_resume = SaveGame.load_file(a.trim_prefix("--resume-file="))
		elif a.begins_with("--suspend-file="):
			_suspend_file = a.trim_prefix("--suspend-file=")
		elif a.begins_with("--suspend-at="):
			_suspend_at = float(a.trim_prefix("--suspend-at="))
		elif a == "--probe-features":
			_probe_features = true
		elif a == "--probe-orphans":
			_probe_orphans = true
		elif a == "--probe-door":
			_probe_door = true
		elif a.begins_with("--result-file="):
			_result_file = a.trim_prefix("--result-file=")
		elif a.begins_with("--select="):
			_select = a.trim_prefix("--select=")
		elif a.begins_with("--daylight="):
			Lighting.set_daylight(float(a.trim_prefix("--daylight=")))
		elif a.begins_with("--layout-png="):
			_layout_png = a.trim_prefix("--layout-png=")
		elif _first_start and a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
		elif _first_start and a.begins_with("--map="):
			map_arg = a.trim_prefix("--map=")
		elif _first_start and a == "--skirmish":
			Game.skirmish = true
	# [Session] Started from the menus (scripts/session.gd): mode, map and seed come from the
	# Session; the command-line args above only drive direct (test) starts.
	if Session.active():
		_first_start = false
		Game.skirmish = Session.is_skirmish()
		if not Game.skirmish and MapGen.CAMPAIGN.has(Session.map_id):
			Game.campaign_index = MapGen.CAMPAIGN.find(Session.map_id)
		seed_value = Session.seed_for_start()
	if _first_start:
		# Continue the campaign where the player left off (the newest unlocked map).
		Game.load_progress()
		Game.campaign_index = Game.maps_unlocked - 1
		if MapGen.CAMPAIGN.has(map_arg):
			Game.campaign_index = MapGen.CAMPAIGN.find(map_arg)
	_first_start = false

	if not Session.resume_data.is_empty():
		_resume = Session.resume_data
		Session.resume_data = {}
	var resume_size := Vector2.ZERO
	var resume_difficulty := -1
	if not _resume.is_empty():
		# Resuming: the same map is regenerated from its id, seed, size and difficulty.
		var meta: Dictionary = _resume["meta"]
		Game.skirmish = bool(meta["skirmish"])
		Game.campaign_index = int(meta["campaign_index"])
		seed_value = int(meta["seed"])
		map_arg = str(meta["map_id"])
		resume_size = meta["size"]
		resume_difficulty = int(meta["difficulty"])
	# A fresh random layout every start (the seed is printed so a layout can be repeated).
	Game.campaign_index = clampi(Game.campaign_index, 0, MapGen.CAMPAIGN.size() - 1)
	if seed_value < 0:
		seed_value = Game.next_seed if Game.next_seed >= 0 else randi() % 2147483647
	Game.next_seed = -1
	var map_id := MapGen.CAMPAIGN[Game.campaign_index]
	if Game.skirmish and not MapGen.CAMPAIGN.has(map_arg):
		map_id = MapGen.CAMPAIGN[seed_value % MapGen.CAMPAIGN.size()]
	if Session.active() and not Game.skirmish:
		map_id = Session.map_id # [Session] the world map node's map
	if not _resume.is_empty():
		map_id = str(_resume["meta"]["map_id"])
	var size := resume_size if not _resume.is_empty() else Session.map_size(seed_value, Game.skirmish)
	var layout := MapGen.generate_map(map_id, seed_value, size)
	Game.layout = layout
	Game.map_info = MapGen.map_info(map_id)
	if Game.skirmish:
		# Everything unlocked, nothing to introduce.
		Game.map_info["name"] = "Skirmish: %s" % Game.map_info["name"]
		Game.map_info["buildings"] = Config.BUILD_ORDER.duplicate()
		Game.map_info["max_castle_level"] = 3
		Game.map_info["new"] = []
	# [Session] Random map difficulty (scripts/difficulty.gd; Normal and campaign maps: no change).
	Difficulty.apply(layout, Game.map_info, resume_difficulty if resume_difficulty >= 0 else Session.difficulty(Game.skirmish))
	Game.reset(layout.rect(), self)
	print("map=%s seed=%d theme=%s dens=%d bridges=%d" % [map_id, seed_value, layout.theme,
		layout.dens.size(), layout.bridges.size()])

	if _layout_png != "":
		LayoutPreview.render(layout).save_png(_layout_png)
		print("layout preview saved: ", _layout_png)
		get_tree().quit()
		return
	_build_terrain(layout)
	var restored: Array[Building] = []
	if _resume.is_empty():
		castle = _place("castle", layout.town)
		for i in layout.dens.size():
			var d: Dictionary = layout.dens[i]
			var den := Building.new().setup(d.get("lair", "lair"), d)
			den.position = d["pos"]
			den.set_meta("den_index", i)
			add_child(den)
	else:
		restored = SaveGame.restore_buildings(self, _resume, layout)
		for i in restored.size():
			if bool(_resume["buildings"][i]["castle"]):
				castle = restored[i]

	kingdom = Kingdom.new().setup(self, castle)
	add_child(kingdom)
	kingdom.terrain = _terrain
	Game.kingdom = kingdom
	kingdom.finished.connect(_on_finished)

	var fog_view := FogView.new()
	add_child(fog_view)
	fog_view.setup(Game.fog)

	ring = BuildRing.new()
	ring.center = castle.global_position
	ring.radius = layout.build_radius
	ring.visible = false
	add_child(ring)
	ghost = Sprite2D.new()
	ghost.visible = false
	ghost.z_index = 50
	add_child(ghost)

	# Outside the map is plain dark (the camera may pan a little past the edges).
	RenderingServer.set_default_clear_color(Color(0.02, 0.02, 0.025))
	camera = CameraController.new()
	camera.position = layout.town + Vector2(0, -20)
	add_child(camera)
	camera.make_current()
	if _cam_override != "":
		var c := _cam_override.split(",")
		camera.position = Vector2(float(c[0]), float(c[1]))
		camera.zoom = Vector2(float(c[2]), float(c[2]))

	hud = Hud.new()
	add_child(hud)
	_menus = GameMenus.new().setup(hud, self) # [Session]
	add_child(_menus)
	# Fill the top bar now (the world is paused behind the intro card).
	hud.refresh(0, kingdom.hero_capacity(), kingdom.dens_left(), kingdom.dens_found())
	camera.overscroll = hud.ui_margins()
	hud.build_pressed.connect(_start_build)
	hud.flag_pressed.connect(_start_flag)
	hud.begin_pressed.connect(_begin)
	hud.pause_pressed.connect(_toggle_pause)
	hud.roster.hero_picked.connect(func(h: Hero) -> void:
		Game.selected = h
		camera.look_at_point(h.global_position))
	hud.restart_pressed.connect(_restart.bind(false))
	hud.next_pressed.connect(_restart.bind(true))
	hud.mode_pressed.connect(func() -> void:
		Game.skirmish = not Game.skirmish
		_restart(false))
	hud.panel.action_pressed.connect(func(t: Entity, a: String, amount: int) -> void:
		hud.toast(kingdom.try_action(t, a, amount)))
	# Heroes the castle starts with (map info "starting_heroes": {class: count}); they don't
	# take guild slots.
	var start: Dictionary = Game.map_value("starting_heroes", {}) if _resume.is_empty() else {}
	for cls: String in start:
		for i in int(start[cls]):
			kingdom.spawn_hero(cls, castle)
	if not _resume.is_empty():
		SaveGame.restore_rest(self, _resume, restored)
		kingdom.update_fog()
		hud.overlay.visible = false
		get_tree().paused = false
		kingdom.started = true
		Game.say("Welcome back! The battle continues.")
		print("RESUMED " + _snapshot())
		return
	kingdom.update_fog()
	if _autoplay:
		# Reachability check (debug): can heroes walk from the castle to every den?
		for d in get_tree().get_nodes_in_group("lairs"):
			var den := d as Building
			var path := Game.find_path(castle.entrance(), den.door())
			var end := path[path.size() - 1] if path.size() > 0 else castle.global_position
			print("  den %s reachable=%s (path end %d px from door)" % [den.global_position, end.distance_to(den.door()) < 80.0, int(end.distance_to(den.door()))])
	# [Session] No intro card: the world map card / random map setup already showed the map's
	# info; the game starts right away (GameMenus shows the objective and tips as toasts).
	hud.overlay.visible = false
	_begin()


## Terrain for the layout. Until WorldMap.build(root, layout) exists, the old painted map is
## used and the den clearings and paths of the layout are opened in its nav grid so the
## generated map stays playable (the picture will not match it).
func _build_terrain(layout: MapLayout) -> void:
	var wm: GDScript = load("res://scripts/world_map.gd")
	for m in wm.get_script_method_list():
		if m["name"] == "build" and (m["args"] as Array).size() >= 2:
			_terrain = wm.call("build", self, layout)
			return
	wm.call("build", self)
	Game.unblock_diamond(layout.town, Vector2(layout.build_radius, layout.build_radius * Config.BUILD_ELLIPSE_Y))
	for d in layout.dens:
		Game.unblock_diamond(d["pos"], Vector2(150, 90))
	for p: Dictionary in layout.data.get("paths", []):
		var a: Vector2 = p["from"]
		var b: Vector2 = p["to"]
		var steps := int(a.distance_to(b) / 16.0) + 1
		for i in steps + 1:
			Game.unblock_diamond(a.lerp(b, float(i) / steps), Vector2(40, 28))


## Play Again / Try Again (same map, new seed) or Next Map.
func _restart(next_map: bool) -> void:
	if next_map:
		Game.campaign_index = mini(Game.campaign_index + 1, MapGen.CAMPAIGN.size() - 1)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _begin() -> void:
	get_tree().paused = false
	kingdom.start()
	Game.say("Build a Warriors' Guild, then click it to recruit heroes.")


## Space (handled by the HUD, which keeps running while the tree is paused).
func _toggle_pause() -> void:
	if not kingdom.started or Game.over:
		return
	get_tree().paused = not get_tree().paused
	hud.set_hint("PAUSED  ·  Space to resume" if get_tree().paused else "")


func _place(kind: String, pos: Vector2) -> Building:
	var b := Building.new().setup(kind)
	b.position = pos
	add_child(b)
	return b


func _process(delta: float) -> void:
	if camera == null:
		return
	_clock += delta
	camera.overscroll = hud.ui_margins()
	_update_ghost()

	if not is_instance_valid(Game.selected) or not Game.selected.is_alive() or not kingdom.is_shown(Game.selected):
		Game.selected = null
	hud.panel.select(Game.selected)
	hud.refresh(get_tree().get_nodes_in_group("heroes").size(), kingdom.hero_capacity(),
			kingdom.dens_left(), kingdom.dens_found())
	_test_hooks(delta)


func _clamp_camera() -> void:
	camera.clamp_to_world()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_ESCAPE: _cancel_or_deselect()
			KEY_F: _start_flag()
			KEY_H:
				hud.roster.toggle()
			KEY_TAB:
				# Jump to the last building that was attacked.
				if kingdom.last_alert_pos.x != INF:
					camera.look_at_point(kingdom.last_alert_pos)
			_:
				var i := key.keycode - KEY_1
				var unlocked := Game.unlocked_buildings()
				if i >= 0 and i < unlocked.size():
					_start_build(unlocked[i])
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if not mb.pressed or get_tree().paused:
		return
	match mb.button_index:
		MOUSE_BUTTON_RIGHT:
			_cancel_or_deselect()
		MOUSE_BUTTON_LEFT:
			_on_click(get_global_mouse_position())


func _start_build(kind: String) -> void:
	if Game.over or not kingdom.started or not Game.unlocked_buildings().has(kind):
		return
	_cancel()
	mode = Mode.BUILD
	build_kind = kind
	ghost.texture = Building.texture_for(kind)
	ghost.offset = Building.sprite_offset(ghost.texture)
	ring.visible = true
	hud.set_hint("Click inside the golden ring to place the %s  ·  Right-click or Esc to cancel" % Building.label_for(kind))


func _start_flag() -> void:
	if Game.over or not kingdom.started:
		return
	_cancel()
	mode = Mode.FLAG
	ghost.texture = preload("res://assets/ui/bounty_flag.png")
	ghost.offset = Vector2(0, -23)
	hud.set_hint("Click anywhere to plant an explore flag (%dg reward)  ·  Right-click or Esc to cancel" % Config.EXPLORE_FLAG_REWARD)


func _cancel() -> void:
	mode = Mode.NONE
	ghost.visible = false
	ring.visible = false
	hud.set_hint("")


func _cancel_or_deselect() -> void:
	if mode != Mode.NONE:
		_cancel()
	else:
		Game.selected = null


func _update_ghost() -> void:
	if mode == Mode.NONE:
		ghost.visible = false
		return
	ghost.visible = true
	ghost.position = get_global_mouse_position()
	var ok := true
	if mode == Mode.BUILD:
		ok = kingdom.placement_error(build_kind, ghost.position) == "" \
				and Game.gold >= kingdom.building_cost(build_kind)
	else:
		ok = Game.is_open(Game.cell_of(ghost.position))
	ghost.modulate = Color(0.6, 1.0, 0.6, 0.75) if ok else Color(1.0, 0.4, 0.4, 0.6)


func _on_click(pos: Vector2) -> void:
	match mode:
		Mode.BUILD:
			var kind := build_kind
			var err := kingdom.placement_error(kind, pos)
			if err != "":
				hud.toast(err)
				return
			_cancel()
			hud.toast(kingdom.try_place_building(kind, pos))
		Mode.FLAG:
			_cancel()
			hud.toast(kingdom.try_place_flag(pos))
		Mode.NONE:
			Game.selected = _pick(pos)


## The selectable entity nearest to the click (units around their body, buildings around their base).
func _pick(pos: Vector2) -> Entity:
	var best: Entity = null
	var best_d := INF
	for group in ["heroes", "monsters", "flags", "buildings", "lairs"]:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e == null or not e.is_alive() or not kingdom.is_shown(e):
				continue
			var center := e.global_position
			var reach := PICK_RADIUS
			if e is Unit:
				center += Vector2(0, -20)
			elif e is Building:
				center += Vector2(0, -30)
				reach = e.radius + 10.0
			var d := pos.distance_to(center)
			if d < reach and d < best_d:
				best_d = d
				best = e
	return best


func _on_finished(won: bool, text: String) -> void:
	_cancel()
	# [Session] From the menus the campaign continues on the world map (no linear "Next Map").
	var has_next := not Session.active() and not Game.skirmish and Game.campaign_index < MapGen.CAMPAIGN.size() - 1
	if won and not Game.skirmish and not _autoplay and not Session.active():
		Game.complete_map(Game.campaign_index, MapGen.CAMPAIGN[Game.campaign_index])
	Session.report_result(won, Game.elapsed)
	hud.show_result(won, text, has_next)
	if _menus != null:
		_menus.show_result_buttons()
	_report("RESULT: %s at t=%ds %s" % ["victory" if won else "defeat", int(Game.elapsed), _result_stats()])
	if _autoplay:
		get_tree().quit()


# --- Test hooks -------------------------------------------------------------------------

## Writes the match to the suspend slot (Save & Quit, or closing the window mid-match).
func suspend() -> bool:
	if kingdom == null or not kingdom.started or Game.over:
		return false
	var path := _suspend_file if _suspend_file != "" else Session.suspend_path()
	var ok := SaveGame.save(self, path)
	print("SUSPENDED %s -> %s" % [_snapshot(), path])
	return ok


func _notification(what: int) -> void:
	# Quitting the app mid-match suspends it automatically.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		suspend()


## Counts for the suspend/resume test.
func _snapshot() -> String:
	var lv := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		lv += (h as Hero).level
	return "t=%d gold=%d heroes=%d hero_levels=%d buildings=%d dens=%d monsters=%d workers=%d" % [
		int(Game.elapsed), Game.gold, get_tree().get_nodes_in_group("heroes").size(), lv,
		get_tree().get_nodes_in_group("buildings").size(), get_tree().get_nodes_in_group("lairs").size(),
		get_tree().get_nodes_in_group("monsters").size(), get_tree().get_nodes_in_group("workers").size()]


func _test_hooks(delta: float) -> void:
	if _suspend_at >= 0.0 and Game.elapsed >= _suspend_at:
		_suspend_at = -1.0
		suspend()
		get_tree().quit()
		return
	if _open_roster and _shot_path != "" and _clock >= _shot_time - 1.0:
		_open_roster = false
		hud.roster.toggle()
	if _probe_door:
		_run_door_probe(delta)
	if _probe_orphans:
		_probe_orphans = false
		_run_orphan_probe()
	if _probe_features and kingdom.started:
		_probe_features = false
		_run_feature_probe()
	if _autoplay and not Game.over:
		_auto_next -= delta
		if _auto_next <= 0.0:
			_auto_next = AUTOPLAY_TICK
			_autoplay_tick()
	# --select=<what>[+inside]: "+inside" waits (past --shot-time) until a hero is inside it.
	var wait_inside := _select.ends_with("+inside")
	if _select != "" and _shot_path != "" and _clock >= _shot_time - 0.5:
		var e := _find_for_select(_select.trim_suffix("+inside"))
		if e != null and (not wait_inside or kingdom.heroes_inside(e as Building).size() > 0):
			Game.selected = e
			camera.position = e.global_position + Vector2(120, 40)
			_clamp_camera()
			_select = ""
			_shot_time = _clock + 0.4
	if _shot_path != "" and _clock >= _shot_time and not (wait_inside and _select != ""):
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("screenshot saved: ", _shot_path)
		_shot_path = ""
		get_tree().quit()


## Builds a guild, gives it 4 warriors + 2 more (6 heroes of the class), destroys it, rebuilds it:
## the new guild must take 4, the other 2 wait without a guild and recruiting must be blocked.
func _run_orphan_probe() -> void:
	var g1 := _instant_guild()
	var heroes: Array[Hero] = []
	for i in 6:
		var h := kingdom.spawn_hero("warrior", g1)
		heroes.append(h)
	g1.take_damage(99999.0, null)
	var orphans_after_loss := kingdom.orphans_of("warrior").size()
	var g2 := _instant_guild()
	kingdom.on_building_completed(g2)
	var in_new := g2.hero_count()
	var left := kingdom.orphans_of("warrior").size()
	var blocked := kingdom.action_blocked(g2, "recruit")
	var ok := orphans_after_loss == 6 and in_new == 4 and left == 2 and blocked == "Guild full"
	print("PROBE orphans: orphaned=%d adopted=%d still_homeless=%d recruit=\"%s\" -> %s" % [
		orphans_after_loss, in_new, left, blocked, "PASS" if ok else "FAIL"])
	# Panel: the Cancel Upgrade button must disappear as soon as the upgrade finishes.
	Game.selected = g2
	g2.start_upgrade(0)
	g2.upgrade_left = 0.3
	await get_tree().create_timer(0.15).timeout
	var during := hud.panel._buttons.has("cancel_upgrade")
	await get_tree().create_timer(0.6).timeout
	var after := hud.panel._buttons.has("cancel_upgrade")
	print("PROBE cancel button: during=%s after=%s level=%d -> %s" % [during, after, g2.level,
		"PASS" if during and not after and g2.level == 2 else "FAIL"])
	get_tree().quit()


func _run_feature_probe() -> void:
	# Exclusive: make Tavern and Rangers' Guild rivals for this test, build a Tavern.
	kingdom.exclusive_override = {"tavern": ["guild_ranger"], "guild_ranger": ["tavern"]}
	var tav := Building.new().setup("tavern")
	tav.position = _free_spot("tavern")
	add_child(tav)
	var why := kingdom.build_blocked("guild_ranger")
	print("PROBE exclusive: guild_ranger -> \"%s\" -> %s" % [why, "PASS" if why.begins_with("Your kingdom follows") else "FAIL"])
	# Workers: a Warriors' Guild (8 s alone) must finish clearly faster with the workers on it.
	Game.gold = 2000
	var start := Game.elapsed
	print("  ", kingdom.try_place_building("guild_warrior", _free_spot("guild_warrior")))
	var g := _buildings_of("guild_warrior")[0]
	while g.constructing and Game.elapsed - start < 20.0:
		await get_tree().process_frame
	var took := Game.elapsed - start
	var workers := get_tree().get_nodes_in_group("workers").size()
	print("PROBE workers: count=%d/%d guild built in %.1f s (8 s alone) -> %s" % [workers, kingdom.max_workers(), took,
		"PASS" if workers == kingdom.max_workers() and took < 7.5 else "FAIL"])
	get_tree().quit()


func _instant_guild() -> Building:
	var b := Building.new().setup("guild_warrior")
	b.position = _free_spot("guild_warrior")
	add_child(b)
	return b


func _run_door_probe(delta: float) -> void:
	if _probe_t < 0.0:
		_probe_t = 0.0
		_probe_hero = kingdom.spawn_hero("warrior", castle)
		_probe_hero.global_position = castle.entrance() + Vector2(0, 10)
		_probe_hero.hp = _probe_hero.max_hp * 0.2
		for i in 2:
			var w := Monster.new().setup("wolf", 1, null)
			w.position = castle.entrance() + Vector2(30 + i * 10, 20)
			add_child(w)
		return
	_probe_t += delta
	if _probe_t >= 20.0:
		var n := _probe_hero.door_transitions if is_instance_valid(_probe_hero) else -1
		print("PROBE door: transitions=%d alive=%s inside=%s -> %s" % [n, is_instance_valid(_probe_hero) and _probe_hero.is_alive(),
				is_instance_valid(_probe_hero) and _probe_hero.inside != null, "PASS" if n >= 0 and n <= 3 else "FAIL"])
		get_tree().quit()


func _find_for_select(what: String) -> Entity:
	var groups := {"hero": "heroes", "monster": "monsters", "den": "lairs"}
	if groups.has(what):
		for n in get_tree().get_nodes_in_group(groups[what]):
			var e := n as Entity
			if e.is_alive() and kingdom.is_shown(e):
				return e
		return null
	for n in get_tree().get_nodes_in_group("heroes"):
		if (n as Hero).hero_class == what:
			return n as Entity
	var list := _buildings_of(what)
	return list[0] if not list.is_empty() else null


func _buildings_of(kind: String) -> Array[Building]:
	var out: Array[Building] = []
	for n in get_tree().get_nodes_in_group("buildings"):
		if (n as Building).kind == kind:
			out.append(n as Building)
	return out


## Scripted player for headless tests, playing like a decent (not perfect) player: builds
## what the map unlocks, keeps recruiting, upgrades when the army is solid, explores the
## unknown with flags (it does not know where the dens are) and posts bounties on dens and
## on wolves near the town. Runs every AUTOPLAY_TICK seconds of game time.
const AUTOPLAY_TICK := 2.0
const AUTOPLAY_TIME_LIMIT := 900.0
## The bot stops building more hero buildings at this many heroes.
const AUTOPLAY_ARMY := 12


func _autoplay_tick() -> void:
	if Game.elapsed > AUTOPLAY_TIME_LIMIT:
		_report("RESULT: timeout at t=%ds %s" % [int(Game.elapsed), _result_stats()])
		get_tree().quit()
		return
	var heroes := get_tree().get_nodes_in_group("heroes").size()
	var unlocked := Game.unlocked_buildings()
	# 1. Buildings: guild first, then tavern (rogues + rest) and blacksmith as the army grows,
	#    and another hero building whenever all are full. The bot saves gold for the next one.
	var hero_buildings: Array[Building] = _buildings_of("guild_warrior")
	hero_buildings.append_array(_buildings_of("tavern"))
	hero_buildings.append_array(_buildings_of("guild_ranger"))
	var all_full := true
	for g in hero_buildings:
		if not g.is_ready() or g.hero_count() + g.train_queue.size() < g.hero_capacity():
			all_full = false
	var want := ""
	var wanted := {"guild_warrior": 0, "tavern": 3, "guard_tower": 4, "guild_ranger": 5, "marketplace": 6, "blacksmith": 7}
	for kind: String in ["guild_warrior", "tavern", "guard_tower", "guild_ranger", "marketplace", "blacksmith"]:
		if unlocked.has(kind) and _buildings_of(kind).is_empty() and heroes >= int(wanted[kind]):
			want = kind
			break
	if want == "" and all_full and not hero_buildings.is_empty() and heroes < AUTOPLAY_ARMY:
		want = "tavern" if unlocked.has("tavern") and _buildings_of("tavern").size() < _buildings_of("guild_warrior").size() 				else "guild_warrior"
	var saving := 0
	if want != "":
		var cost := kingdom.building_cost(want)
		if kingdom.build_blocked(want) != "":
			cost = 0
		elif Game.gold >= cost:
			kingdom.try_place_building(want, _free_spot(want))
		else:
			# Only hero buildings are worth saving for; towers and shops come from spare gold.
			saving = cost if kingdom.is_guild(want) else 0
	# 2. Recruit into the emptiest hero building while there is room (always first priority).
	var guilds := hero_buildings.duplicate()
	guilds.sort_custom(func(x: Building, y: Building) -> bool: return x.hero_count() < y.hero_count())
	for g: Building in guilds:
		if g.is_ready() and kingdom.action_blocked(g, "recruit") == "":
			var cost := kingdom.action_cost(g, "recruit", 0)
			if Game.gold >= cost:
				kingdom.try_action(g, "recruit", 0)
				break
	# Gold above what we are saving for may go to upgrades, bounties and flags.
	var spare := func() -> int: return Game.gold - saving
	# 3. Upgrades once the army is decent: castle (income) first, then guilds, then the smithy.
	# Upgrades take long: start them in calm moments (no raid due soon, nothing in training).
	if heroes >= 4 and kingdom.seconds_to_raid() > 40.0:
		var order: Array[Building] = [castle]
		for g: Building in guilds:
			order.append(g)
		order.append_array(_buildings_of("blacksmith"))
		for bld in order:
			var cost := kingdom.action_cost(bld, "upgrade", 0)
			if is_instance_valid(bld) and cost > 0 and kingdom.action_blocked(bld, "upgrade") == "" and bld.train_queue.is_empty() 					and int(spare.call()) >= cost + 60:
				kingdom.try_action(bld, "upgrade", 0)
				break
	# 4. Bounties: known dens get a growing reward (the way to win); a wolf hitting a building
	#    gets a small one only when gold is plentiful.
	for n in get_tree().get_nodes_in_group("lairs"):
		var d := n as Building
		# With a decent army, den bounties come before saving for more buildings.
		var budget := Game.gold if heroes >= 5 else int(spare.call())
		if d.discovered and d.bounty < 400 and heroes >= 3 and budget >= 120:
			kingdom.try_action(d, "bounty", 100 if budget >= 250 else 50)
			break
	if int(spare.call()) >= 75:
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if m.visible and m.bounty == 0 and m.target is Building:
				kingdom.try_action(m, "bounty", 25)
				break
	# 5. Explore while dens are missing: corners first (dens tend to hide there), about one flag
	#    per three idle heroes (at most 3 out at once).
	var idle := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		if (h as Hero).state == Hero.State.IDLE:
			idle += 1
	var max_flags := clampi(1 + idle / 3, 1, 3)
	if kingdom.dens_found() < kingdom.dens_left() and heroes >= 2 			and get_tree().get_nodes_in_group("flags").size() < max_flags and int(spare.call()) >= 60:
		var spot := _unexplored_spot()
		if spot.x == INF:
			spot = _follow_wolf_spot()
		if spot.x != INF:
			kingdom.try_place_flag(spot)
			var flags := get_tree().get_nodes_in_group("flags")
			if not flags.is_empty() and int(spare.call()) >= 100:
				kingdom.try_action(flags[flags.size() - 1] as Entity, "bounty", 50)
	# Veterans ignore small rewards: lift existing flags above the pride of the best heroes.
	var pride := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		pride = maxi(pride, (h as Hero).min_bounty())
	for f in get_tree().get_nodes_in_group("flags"):
		var fl := f as Entity
		if fl.bounty < pride + 25 and int(spare.call()) >= 120:
			kingdom.try_action(fl, "bounty", 50)
			break
	if int(Game.elapsed) % 20 < AUTOPLAY_TICK:
		print("t=%ds fps=%d gold=%d heroes=%d wolves=%d dens=%d (found %d) castle=%d growth=%d" % [
			int(Game.elapsed), Engine.get_frames_per_second(), Game.gold, heroes, get_tree().get_nodes_in_group("monsters").size(),
			kingdom.dens_left(), kingdom.dens_found(),
			int(castle.hp) if is_instance_valid(castle) else 0, Game.den_growth])
		var states := {}
		for h in get_tree().get_nodes_in_group("heroes"):
			var st: String = Hero.STATE_LABEL[(h as Hero).state] + (" (in)" if (h as Hero).inside != null else "")
			states[st] = int(states.get(st, 0)) + 1
		var bounties: Array[String] = []
		for d in get_tree().get_nodes_in_group("lairs"):
			bounties.append("%d%s" % [(d as Building).bounty, "" if (d as Building).discovered else "?"])
		print("    heroes: %s  den bounties: %s" % [states, ", ".join(bounties)])


## An unexplored, walkable spot to send explorers to: the nearest unexplored map corner area
## (dens tend to hide in corners), else the nearest unexplored spot on rings around the castle.
func _unexplored_spot() -> Vector2:
	var best := Vector2(INF, INF)
	var best_d := INF
	var half := Game.world_rect.size / 2.0
	var candidates: Array[Vector2] = []
	for cx in [-1.0, 1.0]:
		for cy in [-1.0, 1.0]:
			for f in [0.62, 0.82, 0.72, 0.52]:
				candidates.append(Vector2(cx * half.x * f, cy * half.y * f))
	var corner_count := candidates.size()
	for r in [500.0, 700.0, 900.0, 1100.0]:
		for i in 24:
			var a := TAU * i / 24.0
			candidates.append(castle.global_position + Vector2(cos(a), sin(a) * 0.6) * r)
	for idx in candidates.size():
		if idx == corner_count and best.x != INF:
			break
		var p: Vector2 = candidates[idx]
		if not Game.world_rect.grow(-60.0).has_point(p) or Game.fog.is_explored(p):
			continue
		if not Game.is_open(Game.cell_of(p)):
			continue
		var taken := false
		for f in get_tree().get_nodes_in_group("flags"):
			if (f as Node2D).global_position.distance_to(p) < 450.0:
				taken = true
		if taken:
			continue
		var d := p.distance_to(castle.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


## Where wolves come from: a bit beyond the visible wolf farthest from the castle.
func _follow_wolf_spot() -> Vector2:
	var far: Monster = null
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.visible and (far == null or m.global_position.distance_to(castle.global_position) > far.global_position.distance_to(castle.global_position)):
			far = m
	if far == null:
		return Vector2(INF, INF)
	var dir := (far.global_position - castle.global_position).normalized()
	for step in [300.0, 200.0, 100.0]:
		var p: Vector2 = far.global_position + dir * step
		if Game.world_rect.grow(-60.0).has_point(p) and Game.is_open(Game.cell_of(p)):
			return p
	return Vector2(INF, INF)


## Prints a result line and appends it to --result-file=<path> (batch balance runs).
func _report(line: String) -> void:
	var full := "map=%s seed=%d %s" % [Game.layout.map_id, Game.layout.seed, line]
	print(full)
	if _result_file != "":
		var f := FileAccess.open(_result_file, FileAccess.READ_WRITE if FileAccess.file_exists(_result_file) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(full)


func _hero_levels() -> String:
	var mx := 0
	var total := 0
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		var lv := (h as Hero).level
		mx = maxi(mx, lv)
		total += lv
		n += 1
	return "lvl_max=%d lvl_avg=%.1f" % [mx, float(total) / maxi(n, 1)]


func _result_stats() -> String:
	var hp := castle.hp / castle.max_hp if is_instance_valid(castle) and castle.is_alive() else 0.0
	return _hero_levels() + " castle_lv=%d looted=%d bags=%d" % [kingdom.castle_level(), int(Game.stats.get("looted", 0)),
			get_tree().get_nodes_in_group("loot").size()] + " castle=%d%% dens_left=%d heroes=%d recruited=%d hero_deaths=%d kills=%d income=%d taxes=%d gold=%d" % [
		int(hp * 100.0), kingdom.dens_left(), get_tree().get_nodes_in_group("heroes").size(),
		Game.stats["recruited"], Game.stats["hero_deaths"], Game.stats["monsters_killed"],
		Game.stats["income"], Game.stats["taxes"], Game.gold]


## First free building spot on rings around the castle (autoplay).
func _free_spot(kind: String) -> Vector2:
	for r in [260.0, 330.0, 200.0, 400.0]:
		for i in 16:
			var a := TAU * i / 16.0
			var p: Vector2 = castle.global_position + Vector2(cos(a), sin(a) * Config.BUILD_ELLIPSE_Y) * r
			if kingdom.placement_error(kind, p) == "":
				return p
	return castle.global_position + Vector2(260, 0)
