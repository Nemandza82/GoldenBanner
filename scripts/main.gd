class_name Main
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
## Probe: the build zone is measured from ground anchors (edges N/S/E/W of the castle) and grows
## around finished buildings; also shows the zone outline for a screenshot.
var _probe_area: bool = false
## Probe: a working worker, a wolf spawned 100 px away -> does the worker reach the castle alive?
var _probe_flee: bool = false
## --probe-enter=<dir>: windowed check that fleeing workers and resting heroes really go inside
## (screenshot sequence into <dir>).
var _enter_dir: String = ""
var _probe_roster: bool = false
var _probe_power: bool = false
var _probe_roster2: bool = false
var _probe_names: bool = false
## --showcase=kind,kind,...: lines up these monsters / hero classes (frozen, mid-attack) south
## of the castle for an art screenshot (use with --shot).
var _showcase: PackedStringArray = PackedStringArray()
## --time-limit=<s>: autoplay gives up (timeout result) after this much game time.
var _time_limit: float = AUTOPLAY_TIME_LIMIT
## --soak (with --autoplay): endurance test of the epic levels. Lairs can't be destroyed (the wave
## table's repeats raise the levels), and the treasury gets SOAK_GOLD per bot tick so the bot
## survives; prints a level table every 300 s.
var _soak: bool = false
var _probe_react: bool = false
## --wave-timeline: no player, the town cannot fall; the log lists every wave (Kingdom WAVE lines)
## at the map's real timing until --time-limit.
var _wave_timeline: bool = false
var _wave_timeline_on: bool = false
## --probe-monastery: the first recruit at a Monastery picks its order; the other one leaves.
var _probe_monastery: bool = false
## --probe-coop: a warrior, a ranger, a rogue and a priestess on one far lair bounty: logs who
## leads, the gathering, the arrival spread and whom the priestess heals.
var _probe_coop: bool = false
## --probe-boss=<kind>: the boss's campaign party fights it (DevProbes._run_boss_fight_probe).
var _probe_boss_fight: String = ""
## --probe-lair-state=<lair selector>: heroes and a bounty on a sleeping / sealed lair
## (DevProbes._run_lair_state_probe).
var _probe_lair_state: String = ""
## --probe-scout: two level-1 rangers with nothing else to do scout for 10 min (the town can't
## fall); logs the fog they uncover, their XP, levels, states and deaths.
var _probe_scout: bool = false
## Autoplay: which Monastery order the bot recruits first (random per run, both paths get tested).
var _bot_alt_order: bool = randf() < 0.5
var _trickle_next: float = 0.0


var _probe_caravan: String = ""
var _soak_next: float = 300.0
## --probe-boss-save=save|check: suspend a boss fight after the first howl / check it on resume.
var _probe_boss: String = ""
var _probe_elder: String = ""
## Suspend / resume: the saved match being resumed ({} = new game) and test hooks
## (--suspend-at=<s> --suspend-file=<path>: suspend at that game time and quit;
## --resume-file=<path>: resume it directly).
var _resume: Dictionary = {}
var _suspend_file: String = ""
## True once this match was written by suspend() (Save & Quit / window close); Autosave keeps it.
var suspended := false
const SimLodScript := preload("res://scripts/sim_lod.gd")
const AutosaveScript := preload("res://scripts/autosave.gd")
var _suspend_at: float = -1.0
## Test hook --roster: open the hero roster (for screenshots).
var _open_roster: bool = false
var _probe_hero: Hero = null
var _probe_t: float = -1.0
var _terrain: Terrain = null
static var _first_start: bool = true
## Dev helpers (scripts/dev/, built in _ready): balance bot, test probes, power tables.
var bot: DevBot
var probes: DevProbes
var power: DevPowerSim
## [Session] Esc menu and the menu buttons on the intro/result card (scripts/ui/game_menus.gd).
var _menus: GameMenus = null


func _ready() -> void:
	y_sort_enabled = true
	var seed_value := -1
	var map_arg := ""
	# Dev helpers (scripts/dev/): the autoplay bot, the probes and the power sim.
	bot = DevBot.new(self)
	probes = DevProbes.new(self)
	power = DevPowerSim.new(self)
	var cli := DevCli.parse(self)
	if cli.get("quit", false):
		get_tree().quit()
		return
	seed_value = int(cli["seed"])
	map_arg = str(cli["map"])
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
		seed_value = randi() % 2147483647
	var map_id := MapGen.CAMPAIGN[Game.campaign_index]
	if Session.active() and not Game.skirmish:
		map_id = Session.map_id # [Session] the world map node's map
	if not _resume.is_empty():
		map_id = str(_resume["meta"]["map_id"])
	var size := resume_size if not _resume.is_empty() else Session.map_size(seed_value, Game.skirmish)
	# Random maps always come from the zone generator: the named template (--template=<id> or the
	# setup screen's), else one picked for the size.
	if _resume.is_empty() and Game.skirmish and not MapGen.CAMPAIGN.has(map_arg):
		var tid := _template_arg
		if tid != "" and not Session.active() and not " ".join(OS.get_cmdline_user_args()).contains("--size="):
			size = ZoneGen.default_size(ZoneTemplate.load_template(tid))
		if tid == "":
			tid = str(Session.random_settings.get("template", ""))
			if not ZoneTemplate.for_size(ZoneGen.size_name(size)).has(tid):
				tid = ZoneGen.pick_template(size, seed_value)
		if tid != "":
			map_id = "zone:" + tid
	# Loading screen: the map is built in steps, yielding a frame between them so the bar moves.
	var title: String = MapGen.map_info(map_id).get("name", map_id)
	var sub := "Continuing the battle" if not _resume.is_empty() else ""
	if Game.skirmish:
		title = "Random Map"
		# "XL  ·  Hard" (the size name, else the size in px).
		var size_name := ZoneGen.size_name(size)
		if size_name == "" and size != Vector2.ZERO:
			size_name = ZoneGen.tiles_text(size)
		var parts: Array[String] = []
		for p: String in [sub, size_name, Difficulty.name_of(resume_difficulty if resume_difficulty >= 0 else Session.difficulty(true))]:
			if p != "":
				parts.append(p)
		sub = "  ·  ".join(parts)
	_loading = LoadingScreen.new().setup(title, sub)
	add_child(_loading)
	await _load_step("Drawing the map...", 0.04)
	var layout := MapGen.generate_map(map_id, seed_value, size)
	Game.layout = layout
	Game.map_info = MapGen.map_info(map_id)
	var zinfo: Dictionary = layout.data.get("info", {})
	# Random zone maps: the generator's wave table (ZoneGen._wave_table). Campaign maps author
	# their own tables in their info (never the generated one).
	if map_id.begins_with("zone:") and zinfo.has("waves") and not Game.map_info.has("waves"):
		Game.map_info["waves"] = (zinfo["waves"] as Dictionary).duplicate(true)
	if not Game.skirmish:
		# Branch-aware intro: what a won map on the other branch already introduced is not new.
		# What is new here: computed from the map facts (MapFacts.new_lines), never a hand list.
		Game.map_info["new"] = MapFacts.new_lines(map_id, MapFacts.seen_things(map_id))
	if Game.skirmish:
		# Everything unlocked, nothing to introduce.
		Game.map_info["name"] = "Skirmish: %s" % Game.map_info["name"]
		Game.map_info["buildings"] = Config.BUILD_ORDER.duplicate()
		Game.map_info["max_castle_level"] = 3
		Game.map_info["new"] = []
		if map_id.begins_with("zone:"):
			# Big maps: a fuller purse to start with (more to scout before the first lairs fall),
			# by one rule: +Config.RANDOM_GOLD_PER_STEP per size step above S (each step doubles the
			# area): S 1.0, M 1.2, L 1.4, XL 1.6. Their waves come from the generated table (ZoneGen).
			var steps := maxi(0, ZoneGen.size_step(ZoneGen.size_name(size)) - ZoneGen.size_step("S"))
			if steps > 0:
				Game.map_info["starting_gold"] = int(float(Game.map_info.get("starting_gold", Config.STARTING_GOLD)) * (1.0 + Config.RANDOM_GOLD_PER_STEP * steps))
	# [Session] Random map difficulty (scripts/difficulty.gd; Normal and campaign maps: no change).
	Difficulty.apply(layout, Game.map_info, resume_difficulty if resume_difficulty >= 0 else Session.difficulty(Game.skirmish))
	_place_boss_lair(layout)
	# Random zone maps: the generator's objectives (campaign maps author their own).
	if map_id.begins_with("zone:") and not Game.map_info.has("objectives"):
		Game.map_info["objectives"] = ZoneGen.random_objectives(layout)
	if _soak:
		Game.map_info["soak"] = true
	Game.reset(layout.rect(), self)
	Monster.ai_stats.clear()
	print("map=%s seed=%d theme=%s dens=%d bridges=%d" % [map_id, seed_value, layout.theme,
		layout.dens.size(), layout.bridges.size()])

	if _layout_png != "":
		LayoutPreview.render(layout).save_png(_layout_png)
		print("layout preview saved: ", _layout_png)
		get_tree().quit()
		return
	await _build_terrain_staged(layout)
	if _zone_check:
		# Zone maps: check the real navigation mask (no leaks between zones except at the
		# gates; every lair and zone reachable from the castle), print and quit.
		var nav: Image = _terrain.nav_mask()
		var bad: Array[String] = []
		for e in ZoneCheck.closed_nav(layout, nav, Terrain.NAV_CELL):
			bad.append("leak " + e)
		for e in ZoneCheck.unreachable_nav(layout, nav, Terrain.NAV_CELL):
			bad.append("unreachable " + e)
		print("ZONECHECK %s seed=%d %s" % ["OK" if bad.is_empty() else "FAIL", seed_value, "; ".join(bad)])
		get_tree().quit()
		return
	await _load_step("Building the kingdom...", 0.86)
	# Placement spacing reads every buildable kind's drawn base (Kingdom.spacing_conflict):
	# measure them now, not on the first ghost frame.
	for k in ["castle"] + Array(Config.BUILD_ORDER):
		Building.base_of(str(k))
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
	if _resume.is_empty():
		_spawn_camps(layout)
		_spawn_treasures(layout)
		_reveal_home(layout)
	kingdom.terrain = _terrain
	Game.kingdom = kingdom
	kingdom.finished.connect(_on_finished)
	add_child(GameRecord.new().setup(self, not _resume.is_empty()))  # match record: bot batches + the player's play log
	# Quest objectives and events of the map (scripts/scenario.gd).
	var scen := Scenario.new().setup()
	add_child(scen)
	kingdom.scenario = scen
	if _resume.is_empty():
		scen.apply_start_states()
	else:
		scen._count_tags()

	var fog_view := FogView.new()
	add_child(fog_view)
	fog_view.setup(Game.fog)
	# Big maps: far monsters sleep (scripts/sim_lod.gd). Every match: periodic autosave.
	if SimLodScript.wanted(Game.world_rect):
		var lod: Node = SimLodScript.new()
		lod.name = "SimLod"
		add_child(lod)
	var autosave: Node = AutosaveScript.new().setup(self)
	autosave.name = "Autosave"
	add_child(autosave)

	ring = BuildRing.new()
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

	await _load_step("Waking the monsters...", 0.94)
	hud = Hud.new()
	add_child(hud)
	_menus = GameMenus.new().setup(hud, self) # [Session]
	add_child(_menus)
	hud.add_child(Minimap.new().setup(_terrain, camera)) # top-right corner (scripts/ui/minimap.gd)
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
		_load_done()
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
	_load_done()


## Loading screen step: status + bar, then one frame so it is drawn (main.gd _ready yields).
## Also prints how long the previous step took (load timing in the console).
var _loading: LoadingScreen = null
## --probe-water: count units standing in water off the bridge decks (printed at --time-limit).
var _probe_water := false
var _water_t := 0.0
var _water_hits := 0
var _water_end := INF
## --zone-check: check the built terrain's navigation against the zones, then quit.
var _zone_check: bool = false
## --template=<id>: play a zone map of this template (direct test start).
var _template_arg: String = ""
var _load_shot: String = ""
var _obj_refresh: float = 0.0
var _terrain_sync: bool = false
var _load_t0: int = 0
var _load_last := ""


func _load_step(text: String, fraction: float) -> void:
	var now := Time.get_ticks_msec()
	if _load_last != "":
		print("LOAD %-28s %5d ms" % [_load_last, now - _load_t0])
	_load_last = text
	_load_t0 = now
	if is_instance_valid(_loading):
		_loading.step(text, fraction)
	await get_tree().process_frame
	# --load-shot=<file.png>: a screenshot of the loading screen half-way (test hook).
	if _load_shot != "" and fraction >= 0.5:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_load_shot)
		print("loading screenshot saved: ", _load_shot)
		_load_shot = ""


func _load_done() -> void:
	if _load_last != "":
		print("LOAD %-28s %5d ms" % [_load_last, Time.get_ticks_msec() - _load_t0])
		_load_last = ""
	if is_instance_valid(_loading):
		_loading.finish()


## The terrain for the loading screen: Terrain.build_async() yields between slices and reports
## progress, so the bar moves during the raster and the props; then the nav mask and the light
## (as WorldMap.build does). --terrain-sync builds it in one go (for comparing the result).
func _build_terrain_staged(layout: MapLayout) -> void:
	if _terrain_sync:
		await _load_step("Raising the land...", 0.2)
		_build_terrain(layout)
		_terrain_digest()
		return
	var t := Terrain.new(layout)
	await _load_step("Painting the land...", 0.1)
	await t.build_async(self, func(f: float) -> void:
		var text := "Painting the land..."
		if f >= 0.76:
			text = "Scattering the meadows..."
		elif f >= 0.56:
			text = "Raising the forests..."
		elif f >= 0.46:
			text = "Drawing roads and rivers..."
		if is_instance_valid(_loading):
			_loading.step(text, 0.1 + 0.68 * f)
		# --load-shot: a picture of the loading screen while the props are placed.
		if _load_shot != "" and f >= 0.6:
			var path := _load_shot
			_load_shot = ""
			RenderingServer.frame_post_draw.connect(func() -> void:
				get_viewport().get_texture().get_image().save_png(path)
				print("loading screenshot saved: ", path), CONNECT_ONE_SHOT))
	await _load_step("Mapping the roads...", 0.8)
	Game.load_nav_mask(t.nav_mask())
	Lighting.setup(self)
	_terrain = t
	_terrain_digest()


## Prints a digest of the built terrain (ground ids, nav mask, random state, node count), to
## check that the sliced build gives exactly the same map as the one-shot build.
func _terrain_digest() -> void:
	if _terrain == null:
		return
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_MD5)
	hc.update(_terrain.ids)
	hc.update(_terrain.nav_mask().get_data())
	# (Streamed props are created lazily around the camera, so count specs, not nodes.)
	var specs: int = _terrain.streamer.spec_count() if _terrain.streamer != null else -1
	print("TERRAIN DIGEST ids+nav=%s rng=%d props=%d streamed=%d" % [hc.finish().hex_encode(), _terrain.rng.state,
		int(_terrain.stats.tall), specs])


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
	if kingdom.started:
		return  # (UI tests press Begin after the start already ran)
	kingdom.start()
	Game.say("Build a Warriors' Guild, then click it to recruit heroes.")


## Space (handled by the HUD, which keeps running while the tree is paused).
func _toggle_pause() -> void:
	if not kingdom.started or Game.over:
		return
	# The Esc menu holds the pause itself: Space doesn't resume behind it (BUG-AUDIT #7).
	if _menus != null and _menus.menu_open():
		return
	get_tree().paused = not get_tree().paused
	hud.set_hint("PAUSED  ·  Space to resume" if get_tree().paused else "")


func _place(kind: String, pos: Vector2) -> Building:
	var b := Building.new().setup(kind)
	b.position = pos
	add_child(b)
	return b


func _process(delta: float) -> void:
	if camera == null or hud == null:
		return  # still loading (main.gd _ready yields between build steps)
	_clock += delta
	if (_autoplay or _wave_timeline_on) and kingdom != null and kingdom.started:
		bot._trickle_check()
	camera.overscroll = hud.ui_margins()
	_update_ghost()

	if not is_instance_valid(Game.selected) or not Game.selected.is_alive() or not kingdom.is_shown(Game.selected):
		Game.selected = null
	hud.panel.select(Game.selected)
	hud.refresh(get_tree().get_nodes_in_group("heroes").size(), kingdom.hero_capacity(),
			kingdom.dens_left(), kingdom.dens_found())
	probes._test_hooks(delta)
	# Quest objectives in the HUD (twice a second).
	_obj_refresh -= delta
	if _obj_refresh <= 0.0 and kingdom.scenario != null and kingdom.scenario.has_objectives():
		_obj_refresh = 0.5
		hud.set_objectives(kingdom.scenario.hud_lines())


func _unhandled_input(event: InputEvent) -> void:
	if hud == null:
		return  # still loading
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
				var i := key.keycode - KEY_1 if key.keycode != KEY_0 else 9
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
	if BuildRing.SHOW:  # (the outline is hidden: no need to rebuild its areas every frame)
		ring.set_areas(kingdom.build_areas())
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
	for group in ["heroes", "workers", "monsters", "flags", "buildings", "lairs"]:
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
	# (Campaign progress is the Session's (profiles); a direct test start writes nothing.)
	Session.report_result(won, Game.elapsed)
	hud.show_result(won, text, has_next)
	if _menus != null:
		_menus.show_result_buttons()
	bot._report("RESULT: %s at t=%ds %s" % ["victory" if won else "defeat", int(Game.elapsed), bot._result_stats()])
	if _autoplay:
		get_tree().quit()


# --- Test hooks -------------------------------------------------------------------------

## Writes the match to the suspend slot (Save & Quit, or closing the window mid-match).
func suspend() -> bool:
	if kingdom == null or not kingdom.started or Game.over:
		return false
	if _suspend_file == "" and not Session.active():
		return false  # (a direct test start: the player's suspend files stay untouched)
	var path := _suspend_file if _suspend_file != "" else Session.suspend_path()
	var ok := SaveGame.save(self, path)
	suspended = ok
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


func _buildings_of(kind: String) -> Array[Building]:
	var out: Array[Building] = []
	for n in get_tree().get_nodes_in_group("buildings"):
		if (n as Building).kind == kind:
			out.append(n as Building)
	return out


const AUTOPLAY_TIME_LIMIT := 900.0


## Bot: where it already sent scouts (a spot that stayed dark is not tried again and again).
var _scout_history: Array[Vector2] = []


## Map info "boss": a boss lair kind, or "auto" (picked by the family of that den), replaces the
## den farthest from the castle; a list of kinds (e.g. ["wolf_king_den", "bandit_lord_hold"])
## replaces the farthest dens in turn. Map info "boss_den" (optional) overrides fields of each
## boss den (lair_level, max_hp, levels, ...), "boss_dens" ({lair kind: overrides}) of one kind.
## Random maps get "auto" at every difficulty (MapFacts.apply_boss_lairs; one of each boss).
func _place_boss_lair(layout: MapLayout) -> void:
	var diff := int(Game.map_info.get("difficulty", Difficulty.NORMAL))
	for d: Dictionary in MapFacts.apply_boss_lairs(layout, Game.map_info, Game.skirmish, diff):
		print("boss lair: %s at %s" % [d["lair"], d["pos"]])


## Big random zone maps: the kingdom knows its own land (the start zone is revealed), so the
## scouting starts at its borders instead of crawling across a wide home meadow.
func _reveal_home(layout: MapLayout) -> void:
	if not Game.skirmish or layout.zones.is_empty() or ZoneGen.size_step(ZoneGen.size_name(layout.size)) < ZoneGen.size_step("L"):
		return
	var g: Dictionary = layout.data.get("zone_grid", {})
	if g.is_empty():
		return
	var zone_of: PackedInt32Array = g["zone"]
	var cell: float = g["cell"]
	var gw: int = g["w"]
	var home := -1
	for i in layout.zones.size():
		if str(layout.zones[i]["type"]) == "start":
			home = i
	for i in zone_of.size():
		if zone_of[i] == home and (i % gw) % 3 == 0 and (i / gw) % 3 == 0:
			Game.fog.reveal(layout.rect().position + Vector2(i % gw + 0.5, i / gw + 0.5) * cell, cell * 2.6)


## Zone maps: chests, shrines and ruins (layout.sites; their guards are camps too).
func _spawn_treasures(layout: MapLayout) -> void:
	for si in layout.sites.size():
		var s: Dictionary = layout.sites[si]
		if Treasure.KINDS.has(str(s["kind"])):
			add_child(Treasure.new().setup_site(si, s))


## Zone maps: the guard camps at the "guard" gates (layout.sites kind "camp").
func _spawn_camps(layout: MapLayout) -> void:
	for si in layout.sites.size():
		var s: Dictionary = layout.sites[si]
		if str(s["kind"]) != "camp":
			continue
		var group: Array = s["monsters"]
		for k in group.size():
			var m := Monster.new().setup(str(group[k]), int(s["level"]), null)
			var ang := TAU * k / maxf(1.0, group.size())
			m.position = (s["pos"] as Vector2) + Vector2(cos(ang) * 46.0, sin(ang) * 28.0)
			m.home = m.position
			m.camp = si
			m.visible = false
			add_child(m)


## First free building spot on rings around the castle (autoplay).
func _free_spot(kind: String) -> Vector2:
	# Wider rings since spacing also keeps the drawn sprites apart (Kingdom.spacing_conflict).
	for r in [260.0, 330.0, 200.0, 400.0, 480.0, 560.0, 650.0]:
		for i in 24:
			var a := TAU * i / 24.0
			var p: Vector2 = castle.global_position + Vector2(cos(a), sin(a) * Config.BUILD_ELLIPSE_Y) * r
			if kingdom.placement_error(kind, p) == "":
				return p
	return castle.global_position + Vector2(260, 0)
