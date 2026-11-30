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
var _probe_waves: bool = false
## --wave-timeline: no player, the town cannot fall; the log lists every wave (Kingdom WAVE lines)
## at the map's real timing until --time-limit.
var _wave_timeline: bool = false
var _wave_timeline_on: bool = false
## --probe-monastery: the first recruit at a Monastery picks its order; the other one leaves.
var _probe_monastery: bool = false
## --probe-coop: a warrior, a ranger, a rogue and a priestess on one far lair bounty: logs who
## leads, the gathering, the arrival spread and whom the priestess heals.
var _probe_coop: bool = false
## --probe-scout: two level-1 rangers with nothing else to do scout for 10 min (the town can't
## fall); logs the fog they uncover, their XP, levels, states and deaths.
var _probe_scout: bool = false
## Autoplay: which Monastery order the bot recruits first (random per run, both paths get tested).
var _bot_alt_order: bool = randf() < 0.5
var _trickle_next: float = 0.0


## Balance logs: a monster near the town that is not part of a wave (or a quest hunter) is a
## trickle; print each once ("TRICKLE ..."; the wave timeline expects none).
func _trickle_check() -> void:
	if Game.elapsed < _trickle_next or not is_instance_valid(castle):
		return
	_trickle_next = Game.elapsed + 1.0
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.raider and m.has_meta("burst") and not m.has_meta("burst_arrived") and m.global_position.distance_to(castle.global_position) < 600.0:
			m.set_meta("burst_arrived", true)
			print("BURST arrived t=%d %s (%d s after the burst)" % [int(Game.elapsed), m.enemy_kind, int(Game.elapsed - float(m.get_meta("wave_sent", Game.elapsed)))])
		if m.raider or m.has_meta("trickle") or not m.is_alive() or m.global_position.distance_to(castle.global_position) > 600.0:
			continue
		m.set_meta("trickle", true)
		print("TRICKLE t=%d %s den=%s guardian=%s boss=%s home=%d px" % [int(Game.elapsed), m.enemy_kind,
			is_instance_valid(m.den), m.guardian, m.is_boss(), int(m.home.distance_to(castle.global_position)) if m.home.x != INF else -1])
var _probe_caravan: String = ""
var _soak_next: float = 300.0
const SOAK_GOLD := 12
## --probe-boss-save=save|check: suspend a boss fight after the first howl / check it on resume.
var _probe_boss: String = ""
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
		elif a.begins_with("--probe-boss-save="):
			_probe_boss = a.trim_prefix("--probe-boss-save=")
		elif a.begins_with("--time-limit="):
			_time_limit = float(a.trim_prefix("--time-limit="))
		elif a == "--no-cadence":
			Unit.cadence_off = true
		elif a.begins_with("--probe-caravan"):
			_probe_caravan = a.trim_prefix("--probe-caravan").trim_prefix("=")
			if _probe_caravan == "":
				_probe_caravan = "run"
		elif a == "--probe-waves":
			_probe_waves = true
		elif a == "--probe-scout":
			_probe_scout = true
		elif a == "--probe-worktime":
			_probe_worktime()
			get_tree().quit()
			return
		elif a == "--probe-coop":
			_probe_coop = true
		elif a == "--probe-monastery":
			_probe_monastery = true
		elif a == "--wave-timeline":
			_wave_timeline = true
			_wave_timeline_on = true
		elif a == "--probe-react":
			_probe_react = true
		elif a == "--terrain-sync":
			_terrain_sync = true
		elif a.begins_with("--load-shot="):
			_load_shot = a.trim_prefix("--load-shot=")
		elif a == "--soak":
			_soak = true
		elif a.begins_with("--showcase="):
			_showcase = a.trim_prefix("--showcase=").split(",")
		elif a == "--probe-names":
			_probe_names = true
		elif a == "--probe-roster2":
			_probe_roster2 = true
		elif a == "--probe-power":
			_probe_power = true
		elif a == "--probe-roster":
			_probe_roster = true
		elif a.begins_with("--probe-enter="):
			_enter_dir = a.trim_prefix("--probe-enter=")
		elif a == "--probe-worker-flee":
			_probe_flee = true
		elif a == "--probe-area":
			_probe_area = true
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
		elif a == "--probe-water":
			_probe_water = true
		elif a == "--zone-check":
			_zone_check = true
		elif a.begins_with("--layout-png="):
			_layout_png = a.trim_prefix("--layout-png=")
		elif _first_start and a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
		elif _first_start and a.begins_with("--map="):
			map_arg = a.trim_prefix("--map=")
		elif _first_start and a == "--skirmish":
			Game.skirmish = true
		elif _first_start and a.begins_with("--template="):
			# A zone map from this template (scripts/mapgen/templates/), as a random map.
			_template_arg = a.trim_prefix("--template=")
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
	# Zone maps (Phase 3): random maps from a zone template when the generator is "zones"
	# (Session.random_settings / --generator=zones) or a template is named (--template=<id>).
	if _resume.is_empty() and Game.skirmish and not MapGen.CAMPAIGN.has(map_arg):
		var tid := _template_arg
		if tid != "" and not Session.active() and not " ".join(OS.get_cmdline_user_args()).contains("--size="):
			size = ZoneGen.default_size(ZoneTemplate.load_template(tid))
		if tid == "" and str(Session.random_settings.get("generator", "classic")) == "zones":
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
		var size_name := ""
		for k: String in Session.SIZES:
			if Session.SIZES[k] == size:
				size_name = k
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
	# Big zone maps: every boss and 80% of the lairs (provisional user decision, MAPGEN-PLAN 11).
	# Maps with their own objectives (info "objectives", campaign) keep them instead.
	if map_id.begins_with("zone:") and ZoneGen.size_name(layout.size) in ["L", "XL"] and not Game.map_info.has("objectives"):
		Game.map_info["victory_lair_share"] = 0.8
		Game.map_info["objective"] = "Slay every boss and destroy most of the lairs (80%)"
	# Zone maps: raids made of the monsters that live near the castle.
	var zinfo: Dictionary = layout.data.get("info", {})
	if zinfo.has("raid_pack") and Game.map_info.has("raids"):
		var raids: Dictionary = (Game.map_info["raids"] as Dictionary).duplicate()
		raids["pack"] = zinfo["raid_pack"]
		Game.map_info["raids"] = raids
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
			# Big maps: bigger waves (the standard wave timing stays) and a fuller purse to start
			# with (more to scout before the first lairs fall).
			var big: float = {"L": 1.3, "XL": 1.5}.get(ZoneGen.size_name(size), 1.0)
			if big > 1.0 and Game.map_info.has("raids"):
				var rd: Dictionary = (Game.map_info["raids"] as Dictionary).duplicate()
				rd["min"] = 5
				Game.map_info["raids"] = rd
				Game.map_info["starting_gold"] = int(float(Game.map_info.get("starting_gold", 600)) * (big + 0.1))
	# [Session] Random map difficulty (scripts/difficulty.gd; Normal and campaign maps: no change).
	Difficulty.apply(layout, Game.map_info, resume_difficulty if resume_difficulty >= 0 else Session.difficulty(Game.skirmish))
	_place_boss_lair(layout)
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
	# Placement spacing reads every buildable kind's drawn silhouette (Kingdom.spacing_conflict):
	# build them now, not on the first ghost frame.
	for k in ["castle"] + Array(Config.BUILD_ORDER):
		Building.silhouette(str(k))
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
	if _terrain_sync or not Terrain.new(layout).has_method("build_async"):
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
	if camera == null or hud == null:
		return  # still loading (main.gd _ready yields between build steps)
	_clock += delta
	if (_autoplay or _wave_timeline_on) and kingdom != null and kingdom.started:
		_trickle_check()
	camera.overscroll = hud.ui_margins()
	_update_ghost()

	if not is_instance_valid(Game.selected) or not Game.selected.is_alive() or not kingdom.is_shown(Game.selected):
		Game.selected = null
	hud.panel.select(Game.selected)
	hud.refresh(get_tree().get_nodes_in_group("heroes").size(), kingdom.hero_capacity(),
			kingdom.dens_left(), kingdom.dens_found())
	_test_hooks(delta)
	# Quest objectives in the HUD (twice a second).
	_obj_refresh -= delta
	if _obj_refresh <= 0.0 and kingdom.scenario != null and kingdom.scenario.has_objectives():
		_obj_refresh = 0.5
		hud.set_objectives(kingdom.scenario.hud_lines())


func _clamp_camera() -> void:
	camera.clamp_to_world()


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


func _test_hooks(delta: float) -> void:
	# --probe-water: report every unit standing in water off a bridge deck (twice a second).
	if _probe_water and _terrain != null:
		_water_t -= delta
		if _water_t <= 0.0:
			_water_t = 0.5
			for g: String in ["heroes", "workers", "monsters", "caravans"]:
				for n in get_tree().get_nodes_in_group(g):
					var u := n as Node2D
					var flier := u is Monster and (u as Monster).is_flying()
					if not flier and _terrain.on_open_water(u.global_position):
						_water_hits += 1
						if _water_hits <= 12:
							print("WATER %s %s at %s t=%d" % [g, u.name, u.global_position, int(Game.elapsed)])
			if Game.elapsed >= _time_limit - 1.0 and _water_end == INF:
				print("PROBE WATER hits=%d bridges=%d" % [_water_hits, Game.layout.bridges.size()])
				_water_end = Game.elapsed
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
	if _probe_flee and kingdom.started:
		_probe_flee = false
		_run_flee_probe()
	if _enter_dir != "" and kingdom.started:
		var d := _enter_dir
		_enter_dir = ""
		_run_enter_probe(d)
	if _probe_boss != "" and kingdom.started:
		var phase := _probe_boss
		_probe_boss = ""
		_run_boss_save_probe(phase)
	if not _showcase.is_empty() and kingdom.started:
		var spot := castle.global_position + Vector2(-(_showcase.size() - 1) * 45.0, 230)
		for i in _showcase.size():
			var k := _showcase[i]
			var u: Unit
			if Config.HEROES.has(k):
				u = kingdom.spawn_hero(k, castle)
			else:
				u = Monster.new().setup(k, 1, null)
				add_child(u)
			u.global_position = spot + Vector2(i * 90.0, (i % 2) * 30.0)
			u.facing = Vector2(1, 1).normalized()
			u.process_mode = Node.PROCESS_MODE_DISABLED
		kingdom.update_fog()
		for n in get_tree().get_nodes_in_group("monsters"):
			(n as Node2D).visible = true
		camera.look_at_point(spot + Vector2((_showcase.size() - 1) * 45.0, -20))
		_showcase = PackedStringArray()
	if _probe_names and kingdom.started:
		_probe_names = false
		_run_names_probe()
	if _probe_caravan != "" and kingdom.started:
		var mode := _probe_caravan
		_probe_caravan = ""
		_run_caravan_probe(mode)
	if _probe_scout and kingdom.started:
		_probe_scout = false
		_run_scout_probe()
	if _probe_coop and kingdom.started:
		_probe_coop = false
		_run_coop_probe()
	if _probe_monastery and kingdom.started:
		_probe_monastery = false
		Game.gold = 9000
		var mo := Building.new().setup("monastery")
		mo.position = _free_spot("monastery")
		add_child(mo)
		var before := mo.actions()
		var r := kingdom.try_action(mo, "recruit_alt", 0)
		print("PROBE monastery: before=%s -> %s | order=%s after=%s queue=%s | desc: %s" % [before, r, kingdom.monastery_order,
			mo.actions(), mo.train_queue, mo.describe().replace("
", " / ").left(220)])
		get_tree().quit()
	if _wave_timeline and kingdom.started:
		_wave_timeline = false
		for n in get_tree().get_nodes_in_group("buildings"):
			(n as Building).max_hp = 1e9
			(n as Building).hp = 1e9
	if _probe_waves and kingdom.started:
		_probe_waves = false
		_run_waves_probe()
	if _probe_react and kingdom.started:
		_probe_react = false
		_run_react_probe()
	if _probe_roster2 and kingdom.started:
		_probe_roster2 = false
		_run_roster2_probe()
	if _probe_power and kingdom.started:
		_probe_power = false
		_run_power_probe()
	if _probe_roster and kingdom.started:
		_probe_roster = false
		_run_roster_probe()
	if _probe_area and kingdom.started:
		_probe_area = false
		_run_area_probe()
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


func _run_flee_probe() -> void:
	# A building under construction east of the castle keeps the workers busy there.
	Game.gold = 5000
	var site_pos := _free_spot("guild_warrior")
	kingdom.try_place_building("guild_warrior", site_pos)
	var saved := 0
	var trials := 6
	for i in trials:
		while get_tree().get_nodes_in_group("workers").is_empty():
			await get_tree().process_frame
		var w := get_tree().get_nodes_in_group("workers")[0] as Worker
		# Wait until it is working on the site.
		var t0 := Game.elapsed
		while is_instance_valid(w) and not w.working and Game.elapsed - t0 < 20.0:
			await get_tree().process_frame
		if not is_instance_valid(w):
			continue
		var dir := (w.global_position - castle.global_position).normalized()
		var wolf := Monster.new().setup("wolf", 2, null)
		wolf.position = Game.nearest_open_point(w.global_position + dir * 100.0)
		add_child(wolf)
		t0 = Game.elapsed
		while is_instance_valid(w) and w.is_alive() and not w.sheltered and Game.elapsed - t0 < 15.0:
			await get_tree().process_frame
		var ok := is_instance_valid(w) and w.is_alive() and w.sheltered
		if ok:
			saved += 1
		print("  trial %d: worker %s (alive=%s, job=%s, %d px from the castle door)" % [i + 1, "safe in the castle" if ok else "LOST",
			is_instance_valid(w) and w.is_alive(), w.status_text() if is_instance_valid(w) else "-",
			int(w.global_position.distance_to(castle.entrance())) if is_instance_valid(w) else -1])
		if is_instance_valid(wolf):
			wolf.take_damage(9999.0, null)
		# Let it come back out before the next trial.
		t0 = Game.elapsed
		while is_instance_valid(w) and w.sheltered and Game.elapsed - t0 < 20.0:
			await get_tree().process_frame
	print("PROBE worker flee: %d/%d safe -> %s" % [saved, trials, "PASS" if saved >= trials - 1 else "FAIL"])
	get_tree().quit()


## Windowed: (1) a worker bitten while heroes crowd the castle door and a wolf stands on it must
## get inside; (2) a hurt warrior must enter the tavern, heal and come out; (3) a hurt warrior
## kept at the tavern door by a wolf (busy with the building) must not idle there past
## ENTER_MAX_WAIT. Saves a screenshot every 0.5 s into dir.
func _run_enter_probe(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Game.gold = 5000
	var results: Array[String] = []
	# --- 1: worker flees into the castle through a crowded, guarded door.
	var site := _instant_guild()
	site.hp = site.max_hp * 0.5  # needs repair: the workers walk over
	var crowd: Array[Hero] = []
	for i in 4:
		var h := kingdom.spawn_hero("warrior", site)
		h.global_position = Game.nearest_open_point(castle.entrance() + Vector2((i - 1.5) * 14.0, 4.0))
		h.process_mode = Node.PROCESS_MODE_DISABLED  # statues blocking the door
		crowd.append(h)
	while get_tree().get_nodes_in_group("workers").is_empty():
		await get_tree().process_frame
	var w := get_tree().get_nodes_in_group("workers")[0] as Worker
	var t0 := Game.elapsed
	while is_instance_valid(w) and not w.working and Game.elapsed - t0 < 20.0:
		await get_tree().process_frame
	var guard := Monster.new().setup("wolf", 1, null)
	guard.position = Game.nearest_open_point(castle.entrance() + Vector2(0, 18))
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(guard)
	var wolf := Monster.new().setup("wolf", 2, null)
	var away := (w.global_position - castle.global_position).normalized()
	wolf.position = Game.nearest_open_point(w.global_position + away * 40.0)
	add_child(wolf)
	w.take_damage(4.0, wolf)
	var ok1: bool = await _record(dir, "1_worker", func() -> bool: return not is_instance_valid(w) or not w.is_alive() or w.sheltered,
		func() -> Vector2: return w.global_position if is_instance_valid(w) else castle.global_position, 15.0)
	ok1 = is_instance_valid(w) and w.is_alive() and w.sheltered
	results.append("worker in the castle (crowded, guarded door): %s, hp %d" % [ok1, int(w.hp) if is_instance_valid(w) else 0])
	for e: Node2D in [wolf, guard]:
		if is_instance_valid(e):
			(e as Entity).take_damage(9999.0, null)
	for h in crowd:
		h.queue_free()
	# --- 2: hurt warrior rests in the tavern and comes out.
	var tav := Building.new().setup("tavern")
	tav.position = _free_spot("tavern")
	add_child(tav)
	var hero := kingdom.spawn_hero("warrior", site)
	hero.gold = 200
	hero.hp = hero.max_hp * 0.2
	var went_in := [false]
	var ok2: bool = await _record(dir, "2_tavern", func() -> bool:
			if hero.inside != null:
				went_in[0] = true
			return went_in[0] and hero.inside == null,
		func() -> Vector2: return hero.global_position if hero.visible else tav.global_position, 45.0)
	results.append("hero entered the tavern: %s, came out healed: %s (%d%% hp)" % [went_in[0], ok2, int(hero.hp / hero.max_hp * 100.0)])
	# --- 3: a wolf keeps the tavern door busy (attacking the building): no idling at the door.
	var pest := Monster.new().setup("wolf", 3, null)
	pest.position = Game.nearest_open_point(tav.entrance() + Vector2(10, 6))
	pest.process_mode = Node.PROCESS_MODE_DISABLED  # just stands in the doorway
	add_child(pest)
	hero.hp = hero.max_hp * 0.5
	hero.rest_until = 1.0
	var idle := [0.0, 0.0]
	var ok3: bool = await _record(dir, "3_blocked", func() -> bool:
			if hero.inside == null and not hero.is_moving and hero.attack_anim_left <= 0.0 and hero.global_position.distance_to(tav.entrance()) < 60.0:
				idle[0] += get_process_delta_time()
				idle[1] = maxf(idle[1], idle[0])
			else:
				idle[0] = 0.0
			return hero.inside != null or not is_instance_valid(pest) or not pest.is_alive(),
		func() -> Vector2: return tav.global_position, 20.0)
	ok3 = ok3 and idle[1] < Config.ENTER_MAX_WAIT + 1.5
	results.append("blocked door: hero dealt with it: %s (longest idle %.1f s)" % [ok3, idle[1]])
	var all := ok1 and ok2 and ok3
	print("PROBE enter: " + "; ".join(results) + " -> " + ("PASS" if all else "FAIL"))
	get_tree().quit()


## Screenshots every 0.5 s (camera on follow()) until done() or timeout; returns done().
func _record(dir: String, name: String, done: Callable, follow: Callable, timeout: float) -> bool:
	var t0 := Game.elapsed
	var next := 0.0
	var i := 0
	while Game.elapsed - t0 < timeout:
		if done.call():
			camera.look_at_point(follow.call())
			await get_tree().create_timer(0.3).timeout
			get_viewport().get_texture().get_image().save_png("%s/%s_%02d_done.png" % [dir, name, i])
			return true
		if Game.elapsed - t0 >= next:
			next += 0.5
			camera.look_at_point(follow.call())
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [dir, name, i])
			i += 1
		await get_tree().process_frame
	return false


func _run_area_probe() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--castle-level="):
			castle.level = int(a.trim_prefix("--castle-level="))
			castle.apply_level()
	var c := castle.global_position
	# The zone is the castle's vision circle x BUILD_AREA_OF_VISION (round, like the fog).
	var r := Config.CASTLE_SIGHT * Config.BUILD_AREA_OF_VISION
	var ry := r
	var ok := true
	var lines: Array[String] = []
	for d: Array in [["N", Vector2(0, -ry)], ["S", Vector2(0, ry)], ["E", Vector2(r, 0)], ["W", Vector2(-r, 0)]]:
		var v: Vector2 = d[1]
		var a := kingdom.in_build_radius(c + v * 0.97)
		var b := kingdom.in_build_radius(c + v * 1.05)
		ok = ok and a and not b
		lines.append("%s inside=%s outside=%s" % [d[0], a, not b])
	# The zone grows around a finished building east of the castle.
	var g := Building.new().setup("guild_warrior")
	g.position = c + Vector2(r - 40.0, 0)
	add_child(g)
	# How far the zone now reaches east (it should follow the guild's vision circle).
	var reach_before := r
	var east := r
	while kingdom.in_build_radius(c + Vector2(east + 2.0, 0)):
		east += 2.0
	var grows := east > reach_before + 100.0
	ok = ok and grows
	print("PROBE area: %s  east reach %d -> %d px after a guild at %d (vision %d x %.2f = %d) -> %s" % [", ".join(lines),
		int(reach_before), int(east), int(r - 40.0), int(Config.BUILDING_SIGHT), Config.BUILD_AREA_OF_VISION,
		int(Config.BUILDING_SIGHT * Config.BUILD_AREA_OF_VISION), "PASS" if ok else "FAIL"])
	g.take_damage(99999.0, null)
	# Spacing: how close a Warriors' Guild may stand N/S/E/W of the castle (base to base gap).
	var gaps: Array[String] = []
	var spots: Array[Vector2] = []
	for d: Array in [["N", Vector2(0, -1)], ["S", Vector2(0, 1)], ["E", Vector2(1, 0)], ["W", Vector2(-1, 0)]]:
		var dir: Vector2 = d[1]
		var dist := 0.0
		while dist < 600.0 and kingdom.placement_error("guild_warrior", c + dir * dist) != "":
			dist += 2.0
		var hc := Building.footprint("castle", Config.max_level("castle"))
		var hg := Building.footprint("guild_warrior", Config.max_level("guild_warrior"))
		var reach := hc.x + hg.x if dir.x != 0.0 else hc.y + hg.y
		gaps.append("%s at %d px (diamond gap %d)" % [d[0], int(dist), int(dist - reach)])
		spots.append(c + dir * dist)
	print("PROBE spacing: " + ", ".join(gaps))
	# Guard tower: shoots at its (longer) range and its sight shows in the fog.
	var tw := Building.new().setup("guard_tower")
	tw.position = c + Vector2(0, -900)
	add_child(tw)
	var wolf := Monster.new().setup("wolf", 3, null)
	wolf.position = tw.position + Vector2(225, 0)
	wolf.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(wolf)
	var hp0 := wolf.hp
	kingdom.update_fog()
	wolf.visible = true
	var seen_far := Game.fog.is_visible(tw.position + Vector2(0, 285))
	var t0 := Game.elapsed
	while Game.elapsed - t0 < 3.0 and is_instance_valid(wolf) and wolf.hp >= hp0:
		await get_tree().process_frame
	print("PROBE tower: range %d sight %d, wolf at 225 px hit=%s, fog visible at 285 px=%s, zone covers 250 px=%s | %s" % [
		int(tw.stats["range"]), int(Config.building_sight(tw)), not is_instance_valid(wolf) or wolf.hp < hp0, seen_far,
		kingdom.in_build_radius(tw.position + Vector2(250, 0)), tw.describe().replace("\n", " / ")])
	tw.take_damage(99999.0, null)
	for sp: Vector2 in spots:
		var gb := Building.new().setup("guild_warrior")
		gb.position = sp
		add_child(gb)
	ring.visible = false
	camera.look_at_point(c)
	ring.set_areas(kingdom.build_areas())
	ring.visible = true
	camera.look_at_point(c + Vector2(r * 0.5, 0))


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
	var groups := {"hero": "heroes", "monster": "monsters", "den": "lairs", "worker": "workers", "caravan": "caravans"}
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
	if Game.elapsed > _time_limit:
		_report("RESULT: timeout at t=%ds %s" % [int(Game.elapsed), _result_stats()])
		get_tree().quit()
		return
	# Unit-seconds for the target-switch rate in the result line.
	Monster.ai_stats["monster_secs"] = int(Monster.ai_stats.get("monster_secs", 0)) + int(get_tree().get_nodes_in_group("monsters").size() * AUTOPLAY_TICK)
	Monster.ai_stats["hero_secs"] = int(Monster.ai_stats.get("hero_secs", 0)) + int(get_tree().get_nodes_in_group("heroes").size() * AUTOPLAY_TICK)
	if _soak:
		Game.add_gold(SOAK_GOLD)
		if Game.elapsed >= _soak_next:
			_soak_next += 300.0
			print("SOAK " + _soak_line())
	var heroes := get_tree().get_nodes_in_group("heroes").size()
	var unlocked := Game.unlocked_buildings()
	# 1. Buildings: guild first, then tavern (rogues + rest) and blacksmith as the army grows,
	#    and another hero building whenever all are full. The bot saves gold for the next one.
	var hero_buildings: Array[Building] = _buildings_of("guild_warrior")
	hero_buildings.append_array(_buildings_of("tavern"))
	hero_buildings.append_array(_buildings_of("guild_ranger"))
	hero_buildings.append_array(_buildings_of("wizard_tower"))
	hero_buildings.append_array(_buildings_of("monastery"))
	hero_buildings.append_array(_buildings_of("guild_knight"))
	hero_buildings.append_array(_buildings_of("guild_berserker"))
	var all_full := true
	for g in hero_buildings:
		if not g.is_ready() or g.hero_count() + g.train_queue.size() < g.hero_capacity():
			all_full = false
	var want := ""
	var wanted := {"guild_warrior": 0, "tavern": 3, "guard_tower": 4, "guild_ranger": 5, "marketplace": 6, "blacksmith": 7, "monastery": 6, "wizard_tower": 8, "guild_berserker": 9, "guild_knight": 10}
	for kind: String in ["guild_warrior", "tavern", "guard_tower", "guild_ranger", "marketplace", "blacksmith", "monastery", "wizard_tower", "guild_berserker", "guild_knight"]:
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
			var built := kingdom.try_place_building(want, _free_spot(want))
			if OS.get_cmdline_user_args().has("--bot-debug"):
				print("BOT build %s at %d s: %s" % [want, int(Game.elapsed), built])
		else:
			# Only hero buildings are worth saving for; towers and shops come from spare gold.
			saving = cost if kingdom.is_guild(want) else 0
	# 2. Recruit into the emptiest hero building while there is room (always first priority).
	var guilds := hero_buildings.duplicate()
	guilds.sort_custom(func(x: Building, y: Building) -> bool: return x.hero_count() < y.hero_count())
	for g: Building in guilds:
		# The Monastery: the bot picks an order by the seed (both paths get tested).
		var act := "recruit_alt" if g.order_open() and _bot_alt_order else "recruit"
		if g.is_ready() and kingdom.action_blocked(g, act) == "":
			var cost := kingdom.action_cost(g, act, 0)
			if Game.gold >= cost:
				if g.stats.has("orders"):
					print("BOT recruit %s at %s t=%d" % [g.recruit_class(act), g.kind, int(Game.elapsed)])
				kingdom.try_action(g, act, 0)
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
	# Quest caravans: a guard bounty right away (the bot has to understand the objective).
	for n in get_tree().get_nodes_in_group("caravans"):
		var cv := n as Entity
		if cv.bounty < 200 and Game.gold >= 100:
			kingdom.try_action(cv, "bounty", 100)
	if int(spare.call()) >= 75:
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if m.visible and m.bounty == 0 and is_instance_valid(m.target) and m.target is Building:
				kingdom.try_action(m, "bounty", 25)
				break
	# 4b. Zone maps: open the guarded passes once the band is big enough (a bounty on a guard).
	if kingdom.zones != null and heroes >= 5 and int(spare.call()) >= 60:
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if m.visible and m.camp >= 0 and m.bounty == 0:
				kingdom.try_action(m, "bounty", 50)
				break
	# 5. Explore while dens are missing: corners first (dens tend to hide there), about one flag
	#    per three idle heroes (at most 3 out at once).
	var idle := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		if (h as Hero).state == Hero.State.IDLE:
			idle += 1
	# Big maps need more scouts out at once.
	var flag_cap := 3 if Game.world_rect.size.x < 5000.0 else 6
	var max_flags := clampi(1 + idle / 3, 1, flag_cap)
	if kingdom.dens_found() < kingdom.dens_left() and heroes >= 2 			and get_tree().get_nodes_in_group("flags").size() < max_flags and (int(spare.call()) >= 60 or (get_tree().get_nodes_in_group("flags").is_empty() and Game.gold >= Config.EXPLORE_FLAG_REWARD)):
		var spot := _unexplored_spot()
		if spot.x == INF:
			spot = _follow_wolf_spot()
		if spot.x == INF:
			spot = _any_unexplored_spot()
		if spot.x != INF:
			var placed := kingdom.try_place_flag(spot)
			if OS.get_cmdline_user_args().has("--bot-debug"):
				print("BOT flag at %s: %s (flags %d)" % [spot, placed, get_tree().get_nodes_in_group("flags").size()])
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
		print("t=%ds fps=%d gold=%d heroes=%d wolves=%d dens=%d (found %d) castle=%d wave=%d" % [
			int(Game.elapsed), Engine.get_frames_per_second(), Game.gold, heroes, get_tree().get_nodes_in_group("monsters").size(),
			kingdom.dens_left(), kingdom.dens_found(),
			int(castle.hp) if is_instance_valid(castle) else 0, kingdom._raids_sent])
		var states := {}
		for h in get_tree().get_nodes_in_group("heroes"):
			var st: String = Hero.STATE_LABEL[(h as Hero).state] + (" (in)" if (h as Hero).inside != null else "")
			states[st] = int(states.get(st, 0)) + 1
		var bounties: Array[String] = []
		for d in get_tree().get_nodes_in_group("lairs"):
			bounties.append("%d%s" % [(d as Building).bounty, "" if (d as Building).discovered else "?"])
		print("    heroes: %s  den bounties: %s" % [states, ", ".join(bounties)])
		var fl: Array[String] = []
		for f in get_tree().get_nodes_in_group("flags"):
			var fp := (f as Node2D).global_position
			var near := INF
			for h in get_tree().get_nodes_in_group("heroes"):
				near = minf(near, (h as Node2D).global_position.distance_to(fp))
			fl.append("%d px (hero %d px, explored=%s)" % [int(fp.distance_to(castle.global_position)), int(near), Game.fog.is_explored(fp)])
		if not fl.is_empty():
			print("    flags: " + ", ".join(fl))
		var ld: Array[String] = []
		for d in get_tree().get_nodes_in_group("lairs"):
			var b := d as Building
			ld.append("%d px %s%s" % [int(b.global_position.distance_to(castle.global_position)), "E" if Game.fog.is_explored(b.global_position) else "-", "D" if b.discovered else ""])
		print("    lairs: " + ", ".join(ld))
		for b in _bosses():
			print("    boss %s hp=%d/%d lv%d raider=%s hidden=%s den=%s bounty=%d visible=%s" % [b.enemy_kind, int(b.hp), int(b.max_hp), b.level,
				b.raider, b.in_lair, is_instance_valid(b.den), b.bounty, b.visible])
		if kingdom.zones != null:
			print("    zones: " + kingdom.zones.summary())


## An unexplored, walkable spot to send explorers to: the nearest unexplored map corner area
## (dens tend to hide in corners), else the nearest unexplored spot on rings around the castle.
func _unexplored_spot() -> Vector2:
	var best := Vector2(INF, INF)
	var best_d := INF
	# Zone maps: the edge of what the kingdom has seen (fog frontier), nearest first, in the
	# lands that are awake (the bot uses only what a player sees).
	if kingdom.zones != null:
		best = _frontier_spot()
		if best.x != INF:
			return best
	var half := Game.world_rect.size / 2.0
	var candidates: Array[Vector2] = []
	for cx in [-1.0, 1.0]:
		for cy in [-1.0, 1.0]:
			for f in [0.62, 0.82, 0.72, 0.52]:
				candidates.append(Vector2(cx * half.x * f, cy * half.y * f))
	var corner_count := candidates.size()
	# Rings grow with the map. 2752 px is the bot's reference width (the old small map), kept
	# on purpose so its scouting rings did not change when S grew to 3392 px.
	var k := clampf(Game.world_rect.size.x / 2752.0, 1.0, 3.5)
	for r in [500.0, 700.0, 900.0, 1100.0]:
		for i in 24:
			var a := TAU * i / 24.0
			candidates.append(castle.global_position + Vector2(cos(a), sin(a) * 0.6) * r * k)
	for idx in candidates.size():
		if idx == corner_count and best.x != INF:
			break
		var p: Vector2 = candidates[idx]
		if not Game.world_rect.grow(-60.0).has_point(p) or Game.fog.is_explored(p):
			continue
		if not Game.is_open(Game.cell_of(p)):
			continue
		# Zone maps: the bot explores the awake lands first (dormant ones are for later).
		if kingdom.zones != null and kingdom.zones.zone_at(p) >= 0 and kingdom.zones.state[kingdom.zones.zone_at(p)] == ZoneState.DORMANT:
			continue
		var taken := false
		for f in get_tree().get_nodes_in_group("flags"):
			if (f as Node2D).global_position.distance_to(p) < 450.0:
				taken = true
		if taken:
			continue
		var d := p.distance_to(castle.global_position)
		# Big maps: skip the near belt (explored by the town's growth anyway), push outward.
		if k > 1.5 and d < Game.world_rect.size.x * 0.3:
			d += 100000.0
		if d < best_d:
			best_d = d
			best = p
	return best


## Bot (zone maps): an unexplored walkable spot right next to explored land (the fog frontier),
## nearest to the castle, not in a dormant zone and not near another flag.
func _frontier_spot() -> Vector2:
	var p := _frontier_pass(false)
	# Nothing left to scout in the awake lands: on to the sleeping ones (passes, the boss).
	if p.x == INF:
		p = _frontier_pass(true)
	if p.x == INF:
		return p
	# A player plants the flag well past the fog edge, not on it: push it outward (balance runs on
	# big maps crept 200 px per flag otherwise).
	var out := (p - castle.global_position).normalized()
	for push in [700.0, 450.0, 250.0]:
		var q: Vector2 = Game.nearest_open_point(p + out * push)
		if Game.world_rect.grow(-80.0).has_point(q) and not Game.fog.is_explored(q) and q.distance_to(p) > push * 0.6:
			return q
	return p


func _frontier_pass(dormant_too: bool) -> Vector2:
	var cands: Array = []
	var r := Game.world_rect.grow(-80.0)
	var step := 128.0
	var y := r.position.y
	while y < r.end.y:
		var x := r.position.x
		while x < r.end.x:
			var p := Vector2(x, y)
			x += step
			if Game.fog.is_explored(p) or not Game.is_open(Game.cell_of(p)):
				continue
			var seen := false
			for o: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
				if Game.fog.is_explored(p + o) and Game.is_open(Game.cell_of(p + o)):
					seen = true
					break
			if not seen:
				continue
			var zi := kingdom.zones.zone_at(p)
			if zi >= 0 and kingdom.zones.state[zi] == ZoneState.DORMANT and not dormant_too:
				continue
			var taken := false
			for f in get_tree().get_nodes_in_group("flags"):
				if (f as Node2D).global_position.distance_to(p) < 450.0:
					taken = true
			if not taken:
				# Roads lead out of the town to the passes (a player follows them too).
				# Along a road: push out as far as the road is seen; elsewhere: nearest first.
				var score := p.distance_to(castle.global_position)
				# Big maps: scout outward first (fog pockets behind the town's woods can wait;
				# nearest-first kept the flags within 3 km of the castle for 15 min on L maps).
				if _near_road(p, 320.0) or Game.world_rect.size.x > 5000.0:
					score = -score
				cands.append([score, p])
		y += step
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# Only spots heroes can walk to (the frontier may lie behind a forest belt).
	var tries := 0
	for c: Array in cands:
		tries += 1
		if tries > 12:
			break
		var p: Vector2 = c[1]
		# A player drops the flag well into the dark, not on its edge: try deeper first.
		var deep: Vector2 = p + (p - castle.global_position).normalized() * 600.0
		for q: Vector2 in [deep, p]:
			if not Game.world_rect.grow(-80.0).has_point(q) or not Game.is_open(Game.cell_of(q)) or Game.fog.is_explored(q):
				continue
			var again := false
			for old_q: Vector2 in _scout_history:
				if old_q.distance_to(q) < 250.0:
					again = true
			if again:
				continue
			var path := Game.find_path(castle.entrance(), q)
			if path.size() > 0 and path[path.size() - 1].distance_to(q) < 120.0:
				_scout_history.append(q)
				return q
	return Vector2(INF, INF)


## Bot: where it already sent scouts (a spot that stayed dark is not tried again and again).
var _scout_history: Array[Vector2] = []


func _near_road(p: Vector2, dist: float) -> bool:
	for road: Dictionary in Game.layout.roads:
		var pts: PackedVector2Array = road["points"]
		for k in pts.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1])) < dist:
				return true
	return false


## Last resort for the bot's exploring: the walkable unexplored spot nearest to the castle
## (scanned on a coarse grid), so a den hidden in a forgotten corner is found eventually.
func _any_unexplored_spot() -> Vector2:
	var best := Vector2(INF, INF)
	var best_d := INF
	var r := Game.world_rect.grow(-60.0)
	var step := 96.0
	var y := r.position.y
	while y < r.end.y:
		var x := r.position.x
		while x < r.end.x:
			var p := Vector2(x, y)
			if not Game.fog.is_explored(p) and Game.is_open(Game.cell_of(p)):
				var d := p.distance_to(castle.global_position)
				var taken := false
				for f in get_tree().get_nodes_in_group("flags"):
					if (f as Node2D).global_position.distance_to(p) < 300.0:
						taken = true
				if not taken and d < best_d:
					best_d = d
					best = p
			x += step
		y += step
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


## "t=900 monsters<=L12 heroes 14: lvl 9,8,8,... classes w3 r2 ... deaths 4".
func _soak_line() -> String:
	var lv: Array[int] = []
	var cls := {}
	for h in get_tree().get_nodes_in_group("heroes"):
		lv.append((h as Hero).level)
		var c: String = (h as Hero).hero_class
		cls[c] = int(cls.get(c, 0)) + 1
	lv.sort()
	lv.reverse()
	var mlv := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		mlv = maxi(mlv, (m as Monster).level)
	return "t=%d wave=%d monsters_max_lvl_now=%d heroes=%d levels=%s classes=%s deaths=%d castle=%d" % [
		int(Game.elapsed), kingdom._raids_sent, mlv, lv.size(), lv, cls, Game.stats["hero_deaths"],
		int(castle.hp) if is_instance_valid(castle) else 0]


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
	var st := Monster.ai_stats
	var mm := maxf(1.0, float(st.get("monster_secs", 0)) / 60.0)
	var hm := maxf(1.0, float(st.get("hero_secs", 0)) / 60.0)
	var rate := "per unit/min: voluntary switches monsters=%.2f heroes=%.2f, forced retargets monsters=%.2f heroes=%.2f%s " % [
		float(st.get("switches", 0)) / mm, float(st.get("hero_switches", 0)) / hm,
		float(st.get("retargets", 0)) / mm, float(st.get("hero_retargets", 0)) / hm,
		" (no cadence)" if Unit.cadence_off else ""]
	var quest := ""
	if kingdom.scenario != null and kingdom.scenario.has_objectives():
		var parts: Array[String] = []
		for o: Dictionary in kingdom.scenario.objectives:
			parts.append("%s=%s" % [o["id"], o["state"]])
		quest = "quest[%s caravans=%s] " % [",".join(parts), str(kingdom.scenario.caravan_stats)]
	return quest + rate + Monster.stats_text() + " killers=%s hero_spent=%d " % [str(Game.stats.get("hero_killers", {})), int(Game.stats.get("hero_spent", 0.0))] + _hero_levels() + " castle_lv=%d looted=%d bags=%d" % [kingdom.castle_level(), int(Game.stats.get("looted", 0)),
			get_tree().get_nodes_in_group("loot").size()] + " castle=%d%% dens_left=%d heroes=%d recruited=%d hero_deaths=%d kills=%d income=%d taxes=%d gold=%d" % [
		int(hp * 100.0), kingdom.dens_left(), get_tree().get_nodes_in_group("heroes").size(),
		Game.stats["recruited"], Game.stats["hero_deaths"], Game.stats["monsters_killed"],
		Game.stats["income"], Game.stats["taxes"], Game.gold] + (" zones_woken=%d zones_cleared=%d" % [
		int(Game.stats.get("zones_woken", 0)), int(Game.stats.get("zones_cleared", 0))] if kingdom.zones != null else "") + _scout_stats()


## Scouting (rangers): fog cells they uncovered and the XP it gave, per living scout.
func _scout_stats() -> String:
	var parts: Array[String] = []
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.def.get("scout", false):
			parts.append("%s Lv%d %d cells %.0f xp" % [h.hero_name, h.level, h.scout_cells, h.scout_cells * Config.SCOUT_XP_PER_CELL])
	return " scout_cells=%d scouts=[%s]" % [int(Game.stats.get("scout_cells", 0)), ", ".join(parts)]


func _bosses() -> Array[Monster]:
	var out: Array[Monster] = []
	for n in get_tree().get_nodes_in_group("monsters"):
		if (n as Monster).is_boss():
			out.append(n as Monster)
	return out


func _boss_line() -> String:
	var parts: Array[String] = []
	for b in _bosses():
		parts.append("%s hp=%d phases=%s target=%s home=%s" % [b.enemy_kind, int(b.hp), b._phases_done,
			b.target.display_name() if is_instance_valid(b.target) else "-", b.home.round()])
	return "bosses=%d [%s] wolves=%d" % [parts.size(), "; ".join(parts), get_tree().get_nodes_in_group("monsters").size()]


## save: wait for the boss, wound it past its first howl, suspend and quit. check (with
## --resume-file): the same boss with the same HP and phase, and no second boss after a while.
func _run_boss_save_probe(phase: String) -> void:
	if phase == "save":
		var t0 := Game.elapsed
		while _bosses().is_empty() and Game.elapsed - t0 < 200.0:
			await get_tree().process_frame
		if _bosses().is_empty():
			print("PROBE boss save: no boss spawned -> FAIL")
			get_tree().quit()
			return
		var b := _bosses()[0]
		b.take_damage(b.max_hp * 0.4, null)
		await get_tree().create_timer(0.5).timeout
		print("PROBE boss before: " + _boss_line())
		suspend()
		get_tree().quit()
		return
	print("PROBE boss resumed: " + _boss_line())
	var start := _bosses().size()
	var t1 := Game.elapsed
	while Game.elapsed - t1 < 20.0:
		await get_tree().process_frame
	var spawned := false
	for n in get_tree().get_nodes_in_group("lairs"):
		if (n as Building).boss_spawned:
			spawned = true
	var after := _bosses()
	var ok := start == 1 and after.size() <= 1 and spawned and (after.is_empty() or after[0]._phases_done == [0])
	print("PROBE boss after 20 s: %s lair_boss_spawned=%s -> %s" % [_boss_line(), spawned, "PASS" if ok else "FAIL"])
	get_tree().quit()


## --probe-caravan[=save|check]: Troll Bridge caravans on both routes with a guard bounty and
## escorting heroes (no waves). "save" suspends mid-route (--suspend-file), "check" (with
## --resume-file) verifies the caravan continues and arrives.
func _run_scout_probe() -> void:
	for n in get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var g := _instant_guild()
	var team: Array[Hero] = []
	for i in 2:
		team.append(kingdom.spawn_hero("ranger", g))
	var deaths := 0
	var t0 := Game.elapsed
	var next_log := t0 + 60.0
	while Game.elapsed - t0 < 600.0:
		if Game.elapsed >= next_log:
			next_log += 60.0
			var parts: Array[String] = []
			for h in team:
				parts.append("%s Lv%d %s %d cells %.0f xp hp %d%%" % [h.hero_name, h.level, Hero.STATE_LABEL[h.state], h.scout_cells,
					h.scout_cells * Config.SCOUT_XP_PER_CELL, int(100.0 * h.hp / h.max_hp)] if is_instance_valid(h) and h.is_alive() else "dead")
			print("PROBE scout t=%d: %s" % [int(Game.elapsed - t0), "; ".join(parts)])
		await get_tree().process_frame
	deaths = int(Game.stats["hero_deaths"])
	print("PROBE scout result: deaths=%d killers=%s map explored %.0f%%" % [deaths, Game.stats.get("hero_killers", {}), 100.0 * _explored_frac()])
	get_tree().quit()


func _explored_frac() -> float:
	var n := 0
	for b in Game.fog.explored:
		n += b
	return float(n) / maxf(1.0, Game.fog.explored.size())


## --probe-worktime: real seconds to build / upgrade every building with 1 and 2 workers on site
## (time / Config.WORK_RATE sum, as Building._process advances it).
func _probe_worktime() -> void:
	var r1 := float(Config.WORK_RATE[0])
	var r2 := r1 + float(Config.WORK_RATE[1])
	for kind: String in Config.BUILDINGS:
		var b: Dictionary = Config.BUILDINGS[kind]
		var parts: Array[String] = []
		if float(b.get("build_time", 0.0)) > 0.0:
			parts.append("build %.1f/%.1f" % [float(b["build_time"]) / r1, float(b["build_time"]) / r2])
		for l in range(2, Config.max_level(kind) + 1):
			var ut := float(Config.building_stats(kind, l).get("upgrade_time", 0.0))
			if ut > 0.0:
				parts.append("Lv%d %.1f/%.1f" % [l, ut / r1, ut / r2])
		print("WORKTIME %s: %s" % [kind, ", ".join(parts)])


func _run_coop_probe() -> void:
	Game.gold = 9000
	kingdom.raids_paused_until = INF
	for n in get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var far: Building = null
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.lair_state != "sealed" and (far == null or b.global_position.distance_to(castle.global_position) > far.global_position.distance_to(castle.global_position)):
			far = b
	var g := _instant_guild()
	var team: Array[Hero] = []
	for cls: String in ["ranger", "rogue", "priestess", "warrior"]:
		var h := kingdom.spawn_hero(cls, g)
		while h.level < 5:
			h._level_up()
		h.gold = 0
		team.append(h)
	far.discovered = true
	Game.fog.reveal(far.global_position, 300.0)
	kingdom.try_action(far, "bounty", 400)
	print("PROBE coop: lair %s at %d px" % [far.display_name(), int(far.global_position.distance_to(castle.global_position))])
	var arrived := {}
	var heals := {}
	var t0 := Game.elapsed
	var next_log := t0
	while Game.elapsed - t0 < 400.0 and is_instance_valid(far) and far.is_alive():
		for h in team:
			if is_instance_valid(h) and not arrived.has(h.hero_class) and h.global_position.distance_to(far.global_position) < 300.0:
				arrived[h.hero_class] = Game.elapsed - t0
				if h.hero_class == "warrior":
					h.hp = h.max_hp * 0.5  # a wounded tank: whom does the priestess heal?
		if Game.elapsed >= next_log:
			next_log += 10.0
			var parts: Array[String] = []
			for h in team:
				if is_instance_valid(h):
					parts.append("%s %d px %s%s" % [h.hero_class, int(h.global_position.distance_to(far.global_position)), Hero.STATE_LABEL[h.state],
						" (gather)" if h._gather_t == far and not h._gather_free and h._gather_since >= 0.0 else ""])
			print("PROBE coop t=%d: %s" % [int(Game.elapsed - t0), ", ".join(parts)])
		await get_tree().process_frame
	var pr := team[2]
	if is_instance_valid(pr):
		for e: Array in pr.heal_log:
			var who := instance_from_id(int(e[2]))
			if who is Hero:
				var on := (who as Hero).goal == far
				heals["mates" if on else "others"] = float(heals.get("mates" if on else "others", 0.0)) + float(e[1])
	var times: Array = arrived.values()
	var spread: float = (float(times.max()) - float(times.min())) if times.size() > 1 else -1.0
	print("PROBE coop result: arrival order %s, spread %.0f s, lair %s, priestess healed %s" % [arrived, spread,
		"destroyed" if not (is_instance_valid(far) and far.is_alive()) else "standing", heals])
	get_tree().quit()


func _run_caravan_probe(mode: String) -> void:
	Game.gold = 9000
	kingdom.raids_paused_until = INF
	for n in get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var scen := kingdom.scenario
	if mode == "check":
		var cs := get_tree().get_nodes_in_group("caravans")
		print("PROBE caravan resumed: caravans=%d stats=%s" % [cs.size(), scen.caravan_stats])
		var t1 := Game.elapsed
		while Game.elapsed - t1 < 400.0 and int(scen.caravan_stats["arrived"]) + int(scen.caravan_stats["lost"]) < 1:
			await get_tree().process_frame
		print("PROBE caravan after resume: %s -> %s" % [scen.caravan_stats, "PASS" if int(scen.caravan_stats["arrived"]) >= 1 else "FAIL"])
		get_tree().quit()
		return
	if mode == "lose":
		# Two caravans fall one after the other: the map must go on after the first (max_lost 1).
		for i in 2:
			scen._act({"caravan": {"routes": ["route_a"], "reward": 100, "id": "lose_%d" % i}}, "probe")
			var cv := get_tree().get_nodes_in_group("caravans").back() as Caravan
			cv.take_damage(1e9, null)
			var t := Game.elapsed
			while Game.elapsed - t < 2.0:
				await get_tree().process_frame
			print("PROBE caravan lose %d: stats=%s over=%s" % [i + 1, scen.caravan_stats, Game.over])
		get_tree().quit()
		return
	var g := _instant_guild()
	for i in 4:
		var h := kingdom.spawn_hero("warrior", g)
		h.global_position = Game.nearest_open_point(scen.marker_pos("caravan_in") + Vector2(-80 - i * 20, 30))
		while h.level < 6:
			h._level_up()
	for route: String in ["route_a", "route_b"]:
		var before: int = int(scen.caravan_stats["arrived"]) + int(scen.caravan_stats["lost"])
		var t0 := Game.elapsed
		scen._act({"caravan": {"routes": [route], "reward": 100, "kingdom_gold": 300, "id": "probe_" + route}}, "probe")
		var cv := get_tree().get_nodes_in_group("caravans").back() as Caravan
		kingdom.try_action(cv, "bounty", 200)
		# The escort starts near the caravan (as heroes sent ahead would); the ambush comes later.
		var k := 0
		for h in get_tree().get_nodes_in_group("heroes"):
			(h as Hero).global_position = Game.nearest_open_point(cv.global_position + Vector2(-60 - k * 20, 30))
			k += 1
		var ambush_at := Game.elapsed + 40.0
		var ambushed := false
		var waited := -1.0
		var max_guards := 0
		while Game.elapsed - t0 < 500.0 and int(scen.caravan_stats["arrived"]) + int(scen.caravan_stats["lost"]) == before:
			if not ambushed and Game.elapsed >= ambush_at:
				ambushed = true
				scen._act({"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "ambush_a" if route == "route_a" else "ambush_b", "behavior": "hunt:caravan"}}, "probe")
			if is_instance_valid(cv):
				if waited < 0.0 and cv._waited < 0.0:
					waited = Game.elapsed - t0
				max_guards = maxi(max_guards, cv.guards_now().size())
				if mode == "save" and cv._next >= 3:
					print("PROBE caravan saving mid-route (point %d/%d)" % [cv._next, cv.route.size()])
					suspend()
					get_tree().quit()
					return
			await get_tree().process_frame
		print("PROBE caravan %s: %s after %.0f s (waited %.0f s for a guard, up to %d guards, %d route points)" % [route,
			"ARRIVED" if int(scen.caravan_stats["arrived"]) > 0 and int(scen.caravan_stats["lost"]) == 0 else str(scen.caravan_stats),
			Game.elapsed - t0, waited, max_guards, cv.route.size() if is_instance_valid(cv) else -1])
	print("PROBE caravan: %s -> %s" % [scen.caravan_stats, "PASS" if int(scen.caravan_stats["arrived"]) == 2 else "FAIL"])
	get_tree().quit()


## --probe-waves: raids come as synchronized waves from every lair. Shortens the peace (first
## wave 30 s after the start, then every 70 s), sends no heroes, and logs per lair group when it
## left and when its first and last member reached the town (build zone).
func _run_waves_probe() -> void:
	var raids: Dictionary = (Game.map_info.get("raids", {}) as Dictionary).duplicate()
	raids["first"] = Game.elapsed + 30.0
	raids["interval"] = 70.0
	Game.map_info["raids"] = raids
	kingdom._next_raid = -1.0
	# Nobody defends: keep the town standing so the clock keeps running.
	for n in get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var arrived := {}  # instance id -> arrival time
	var info := {}  # instance id -> [wave, sent time, den name]
	var t0 := Game.elapsed
	var seen := 0
	while Game.elapsed - t0 < 175.0 and not Game.over:
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if not m.raider or not m.has_meta("wave"):
				continue
			var id := m.get_instance_id()
			if not info.has(id):
				var den_name := "?"
				for e: Dictionary in kingdom.wave_log:
					if absf(float(e["t"]) - float(m.get_meta("wave_sent"))) < 0.01 and (e["pos"] as Vector2).distance_to(m.global_position) < 260.0:
						den_name = e["den"]
				info[id] = [int(m.get_meta("wave")), float(m.get_meta("wave_sent")), den_name]
			if not arrived.has(id) and kingdom.in_build_radius(m.global_position):
				arrived[id] = Game.elapsed
		await get_tree().process_frame
	# Summary per wave and lair group.
	var groups := {}
	for id: int in info:
		var k := "wave %d  %s" % [info[id][0] + 1, info[id][2]]
		if not groups.has(k):
			groups[k] = {"sent": info[id][1], "n": 0, "arr": []}
		groups[k]["n"] += 1
		if arrived.has(id):
			(groups[k]["arr"] as Array).append(arrived[id])
	var keys := groups.keys()
	keys.sort()
	for k: String in keys:
		var g: Dictionary = groups[k]
		var arr: Array = g["arr"]
		arr.sort()
		print("WAVE %-36s sent t=%5.1f  n=%d  reached town: %d, first t=%s last t=%s" % [k, float(g["sent"]) - t0, int(g["n"]), arr.size(),
			"%.1f" % (float(arr[0]) - t0) if not arr.is_empty() else "-", "%.1f" % (float(arr[-1]) - t0) if not arr.is_empty() else "-"])
	var sends := {}
	for e: Dictionary in kingdom.wave_log:
		var key := "%.1f" % (float(e["t"]) - t0)
		sends[key] = int(sends.get(key, 0)) + 1
	print("PROBE waves: wave start times and lair groups per wave: %s -> %s" % [sends, "PASS" if sends.size() >= 2 and sends.values().max() >= 2 else "CHECK"])
	get_tree().quit()


## --probe-react: heroes still react at once when hit (cadence interrupts): a warrior walking to
## a far explore flag is bitten from behind; how long until it turns on the biter?
func _run_react_probe() -> void:
	Game.gold = 5000
	var g := _instant_guild()
	var times: Array[float] = []
	for i in 5:
		var h := kingdom.spawn_hero("warrior", g)
		h.global_position = Game.nearest_open_point(castle.global_position + Vector2(-200 + i * 100, 260))
		var flag := ExploreFlag.new()
		flag.position = Game.nearest_open_point(castle.global_position + Vector2(-200 + i * 100, 700))
		flag.bounty = 100
		add_child(flag)
		var t0 := Game.elapsed
		while Game.elapsed - t0 < 2.0:
			await get_tree().process_frame
		var wolf := Monster.new().setup("wolf", 1, null)
		wolf.position = Game.nearest_open_point(h.global_position + Vector2(0, -12))
		add_child(wolf)
		while is_instance_valid(h) and h.hp >= h.max_hp and Game.elapsed - t0 < 8.0:
			await get_tree().process_frame
		var hit_at := Game.elapsed
		while is_instance_valid(h) and is_instance_valid(wolf) and h.target != wolf and Game.elapsed - hit_at < 5.0:
			await get_tree().process_frame
		times.append(Game.elapsed - hit_at)
		if is_instance_valid(wolf):
			wolf.take_damage(9999.0, null)
		if is_instance_valid(flag):
			flag.queue_free()
		h.queue_free()
	var worst := 0.0
	for x in times:
		worst = maxf(worst, x)
	print("PROBE react: warrior turns on the biter after %s s (re-plan interval %.1f s) -> %s" % [str(times),
		Config.HERO_PLAN_INTERVAL, "PASS" if worst < 0.3 else "FAIL"])
	get_tree().quit()


## --probe-names: names come from data/hero_portraits.json, unused first, each with its face.
func _run_names_probe() -> void:
	var g := _instant_guild()
	var names: Array[String] = []
	var faces := 0
	for i in 12:
		var h := kingdom.spawn_hero("warrior", g)
		h.process_mode = Node.PROCESS_MODE_DISABLED
		names.append(h.hero_name)
		if h.portrait_path() != "":
			faces += 1
	var first := names.slice(0, 10)
	var unique := {}
	for n in first:
		unique[n] = true
	var godric := HeroNames.portrait_path("warrior", "Godric")
	var m := kingdom.spawn_hero("mage", g)
	print("PROBE names: %s | first 10 unique=%d/10, faces %d/12, Godric -> %s, mage %s -> %s -> %s" % [
		", ".join(names), unique.size(), faces, godric.get_file(), m.hero_name, m.portrait_path().get_file(),
		"PASS" if unique.size() == 10 and faces == 12 and godric.ends_with("warrior_01.png") else "FAIL"])
	get_tree().quit()


## --probe-roster2: the Knight/Berserker/Monk, the swamp/forest/air creeps and the three new
## bosses (mechanics only, no balance).
func _run_roster2_probe() -> void:
	Game.gold = 9000
	var out: Array[String] = []
	var spot := castle.global_position + Vector2(0, 280)
	var g := _instant_guild()
	var dummy := Monster.new().setup("cave_troll", 5, null)
	dummy.position = spot + Vector2(300, 0)
	dummy.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(dummy)
	# Knight charge, berserker rage + undying, monk no-gold + aura.
	var kn := kingdom.spawn_hero("knight", g)
	kn.process_mode = Node.PROCESS_MODE_DISABLED
	var base := kn.attack_damage(dummy)
	kn._charge_ready = true
	out.append("knight charge %.0f->%.0f" % [base, kn.attack_damage(dummy)])
	var bz := kingdom.spawn_hero("berserker", g)
	bz.process_mode = Node.PROCESS_MODE_DISABLED
	var full := bz.attack_damage(dummy)
	bz.hp = bz.max_hp * 0.2
	out.append("berserker rage %.0f->%.0f retreat_at=%.2f" % [full, bz.attack_damage(dummy), bz.retreat_at])
	bz.features["undying"] = Config.HERO_FEATURES["berserker"][9]
	bz.take_damage(9999.0, dummy)
	out.append("undying hp=%.0f" % bz.hp)
	var monk := kingdom.spawn_hero("monk", g)
	monk.global_position = spot
	var gold0 := Game.gold
	monk.reward(20, true)
	out.append("monk reward to treasury +%d (monk gold %d)" % [Game.gold - gold0, int(monk.gold)])
	var hurt := kingdom.spawn_hero("warrior", g)
	hurt.global_position = spot + Vector2(20, 0)
	hurt.process_mode = Node.PROCESS_MODE_DISABLED
	hurt.hp = 50.0
	var t0 := Game.elapsed
	while Game.elapsed - t0 < 3.2:
		await get_tree().process_frame
	out.append("monk aura warrior 50->%.0f" % hurt.hp)
	# Creep effects on a hero.
	var v := kingdom.spawn_hero("warrior", g)
	v.global_position = spot + Vector2(-200, 0)
	v.process_mode = Node.PROCESS_MODE_DISABLED
	v.armor = 5.0
	for kind: String in ["giant_leech", "drowner", "bog_hag", "toad"]:
		var m := Monster.new().setup(kind, 1, null)
		m.position = v.global_position + Vector2(60, 0)
		m.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(m)
		var p0 := v.global_position
		m.on_hit(v)
		out.append("%s: moved %d px, slowed=%s, dot=%.0f/s, armor %.0f" % [kind, int(p0.distance_to(v.global_position)),
			Game.elapsed < v._slow_until, v._dot_dps if Game.elapsed < v._dot_until else 0.0, v.current_armor()])
		m.free()
	var hp0 := v.hp
	t0 = Game.elapsed
	while Game.elapsed - t0 < 2.0:
		await get_tree().process_frame
	out.append("dot drained %.0f HP in 2 s" % (hp0 - v.hp))
	# Hag mends allies; wyvern shrugs off melee unless it just bit; spirit hides.
	var hag := Monster.new().setup("bog_hag", 1, null)
	hag.position = spot + Vector2(-400, 100)
	add_child(hag)
	var wy := Monster.new().setup("wyvern", 1, null)
	wy.position = hag.position + Vector2(40, 0)
	wy.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(wy)
	wy.hp = 100.0
	t0 = Game.elapsed
	while Game.elapsed - t0 < 0.3:
		await get_tree().process_frame
	out.append("hag mended wyvern 100->%.0f" % wy.hp)
	var before := wy.hp
	wy.take_damage(20.0, v)
	out.append("wyvern took %.0f of a 20 melee blow (flying)" % (before - wy.hp))
	hag.take_damage(9999.0, null)
	wy.take_damage(9999.0, null)
	var sp := Monster.new().setup("forest_spirit", 1, null)
	sp.position = spot + Vector2(-700, -150)
	sp.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(sp)
	kingdom.update_fog()
	var hidden := sp.stealthed
	v.global_position = sp.position + Vector2(40, 0)
	kingdom.update_fog()
	out.append("spirit stealthed far=%s near=%s" % [hidden, sp.stealthed])
	sp.take_damage(9999.0, null)
	# Bosses.
	var n0 := get_tree().get_nodes_in_group("monsters").size()
	var ab := Monster.new().setup("bone_abbot", 1, null)
	ab.position = spot + Vector2(0, 250)
	ab.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(ab)
	var a0 := ab.hp
	ab.take_damage(100.0, v)
	var phys := a0 - ab.hp
	ab.take_damage(ab.max_hp * 0.6, null)
	out.append("bone abbot: 100 physical -> %.0f, raised %d" % [phys, get_tree().get_nodes_in_group("monsters").size() - n0 - 1])
	var bm := Monster.new().setup("bog_mother", 1, null)
	bm.position = spot + Vector2(300, 250)
	bm.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(bm)
	n0 = get_tree().get_nodes_in_group("monsters").size()
	bm.take_damage(bm.max_hp * 0.85, null)
	out.append("bog mother spawned %d" % (get_tree().get_nodes_in_group("monsters").size() - n0))
	var dr := Monster.new().setup("three_headed_dragon", 28, null)
	dr.position = spot + Vector2(-300, 400)
	dr.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(dr)
	var group: Array[Hero] = []
	for i in 3:
		var h := kingdom.spawn_hero("warrior", g)
		h.process_mode = Node.PROCESS_MODE_DISABLED
		h.global_position = dr.global_position + Vector2(60, (i - 1) * 25.0)
		h.max_hp = 99999.0
		h.hp = 99999.0
		group.append(h)
	dr.hit(group[1])
	var burned := 0
	for h in group:
		if h.hp < 99999.0:
			burned += 1
	var dmg0 := dr.damage
	dr.take_damage(dr.max_hp * 0.4, null)
	out.append("dragon L28 hp=%d dmg=%.0f armor=%.0f breath hit %d/3, after a head %.0f" % [int(dr.max_hp), dmg0, dr.armor, burned, dr.damage])
	print("PROBE roster2: " + "; ".join(out))
	print("PROBE capacity: " + ", ".join(["wizard_tower", "guild_knight", "guild_berserker", "monastery", "tavern"].map(
		func(k: String) -> String: return "%s %s" % [k, str(range(1, 5).map(func(l: int) -> int: return int(Config.building_stats(k, l)["hero_capacity"])))])))
	for k: String in ["guild_warrior", "tavern", "guild_ranger", "monastery", "guild_berserker", "guild_knight", "wizard_tower"]:
		print("PROBE guild %s: build %dg, upgrades %s" % [k, int(Config.BUILDINGS[k]["cost"]), str(range(1, 4).map(
			func(l: int) -> String: return "Lv%d %dg/%ds" % [l + 1, Config.upgrade_cost(k, l), int(Config.building_stats(k, l + 1)["upgrade_time"])]))])
	print("PROBE upgrade text: " + Config.describe_upgrade("wizard_tower", 1).replace("\n", " | "))
	get_tree().quit()


## --probe-power: power table. Heroes built by the real level-up code; fights are a quick
## simultaneous-damage simulation on their expected numbers (focus fire, extra targets spill
## over, armor and dodge applied), so it shows the Lanchester balance, not AI behaviour.
func _run_power_probe() -> void:
	var classes: Array[String] = ["warrior", "rogue", "ranger", "priestess", "mage", "monk", "knight", "berserker"]
	var dummy := Monster.new().setup("wolf", 1, null)
	dummy.position = Vector2(-90000, -90000)
	dummy.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(dummy)
	print("PROBE power: hero level L vs how many level-1 heroes of its class it beats (and HPxDPS ratio)")
	for cls in classes:
		var one := _power_hero(cls, 1).power_profile(dummy)
		var row: Array[String] = []
		for lvl in [1, 5, 9, 10, 11, 13, 15, 17, 20]:
			var p := _power_hero(cls, lvl).power_profile(dummy)
			row.append("L%d: %d (x%d)" % [lvl, _max_beaten(p, one), int(_pw(p, one) / _pw(one, one))])
		print("  %-9s %s" % [cls, "  ".join(row)])
	print("PROBE power: level-M monster vs level-M warrior (min(M,20)): 1v1 winner + HP left, monsters of level M one hero beats")
	for kind: String in ["wolf", "bandit", "cave_troll", "skeleton", "dire_wolf"]:
		var row: Array[String] = []
		for lvl in [1, 3, 5, 10, 15, 20, 25, 30]:
			var m := Monster.new().setup(kind, lvl, null)
			var mp := m.power_profile()
			m.free()
			var hp := _power_hero("warrior", mini(lvl, 20)).power_profile(dummy)
			var r := _sim(hp, 1, mp, 1)
			row.append("M%d: %s%d%% beats %d" % [lvl, "H" if r[0] > 0 else "M", int(100.0 * (r[0] if r[0] > 0 else r[1])), _max_beaten(hp, mp)])
		print("  %-10s %s" % [kind, "  ".join(row)])
	for lv in [10, 12, 16, 20]:
		var sample := _power_hero("warrior", lv)
		print("PROBE power: warrior L%d HP %d dmg %.0f cd %.2f armor %.1f  next: %s  xp bar %.2f" % [lv, int(sample.max_hp),
			sample.damage, sample.attack_cooldown, sample.armor, sample.next_milestone(), sample.xp_fraction()])
	# A level-20 warrior and mage against swarms of level-1 wolves.
	var wolf := Monster.new().setup("wolf", 1, null).power_profile()
	for cls: String in ["warrior", "mage", "ranger"]:
		var p := _power_hero(cls, 20).power_profile(dummy)
		print("PROBE power: level-20 %s vs level-1 wolves: beats %d (a level-1 wolf lands %.1f per bite)" % [
			cls, _max_beaten(p, wolf, 400), Unit.after_armor(wolf["hit"], p["armor"]) * p["taken"]])
	get_tree().quit()


func _power_hero(cls: String, lvl: int) -> Hero:
	var h := Hero.new().setup(cls, castle)
	h.position = Vector2(-90000, -90000)
	h.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(h)
	var r: Array = h.def["greed_range"]
	h.greed = (float(r[0]) + float(r[1])) / 2.0
	while h.level < lvl:
		h._level_up()
	h.hp = h.max_hp
	h.queue_free()
	return h


## HP x DPS against `foe` (Lanchester fighting strength).
func _pw(p: Dictionary, foe: Dictionary) -> float:
	var hit_in: float = Unit.after_armor(foe["hit"], p["armor"]) * float(p["taken"])
	var hit_out: float = Unit.after_armor(p["hit"], foe["armor"]) * float(foe["taken"])
	return float(p["hp"]) / maxf(hit_in, 0.01) * hit_out * float(p["rate"])


## The biggest group of `b` the single `a` defeats (up to cap), by doubling + bisection.
func _max_beaten(a: Dictionary, b: Dictionary, cap: int = 120) -> int:
	if _sim(a, 1, b, 1)[0] <= 0.0:
		return 0
	var lo := 1
	var hi := 2
	while hi <= cap and _sim(a, 1, b, hi)[0] > 0.0:
		lo = hi
		hi *= 2
	hi = mini(hi, cap + 1)
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if _sim(a, 1, b, mid)[0] > 0.0:
			lo = mid
		else:
			hi = mid
	return lo


## Simultaneous fight: na units with profile a vs nb with profile b. Each side focuses the first
## living enemy; extra targets (cleave, splash, multishot) hit the next ones. Returns
## [a's HP fraction left (0 = lost), b's HP fraction left].
func _sim(a: Dictionary, na: int, b: Dictionary, nb: int) -> Array:
	var ha: Array[float] = []
	var hb: Array[float] = []
	ha.resize(na)
	ha.fill(float(a["hp"]))
	hb.resize(nb)
	hb.fill(float(b["hp"]))
	var ab: float = Unit.after_armor(a["hit"], b["armor"]) * float(b["taken"]) * float(a["rate"])
	var ba: float = Unit.after_armor(b["hit"], a["armor"]) * float(a["taken"]) * float(b["rate"])
	# Time step: ~300 steps for the slower side to wear the other down.
	var dt := minf(float(a["hp"]) / maxf(ba * nb, 0.001), float(b["hp"]) * nb / maxf(ab * na, 0.001)) / 300.0
	dt = clampf(dt, 0.001, 1.0)
	var alive_a := na
	var alive_b := nb
	for step in 6000:
		if alive_a == 0 or alive_b == 0:
			break
		var da := ab * alive_a * dt
		var db := ba * alive_b * dt
		alive_b = _deal(hb, da, float(a["extra"]) * da)
		alive_a = _deal(ha, db, float(b["extra"]) * db)
	var la := 0.0
	var lb := 0.0
	for x in ha:
		la += maxf(x, 0.0)
	for x in hb:
		lb += maxf(x, 0.0)
	return [la / (float(a["hp"]) * na), lb / (float(b["hp"]) * nb)]


## Main damage to the first living unit, the extra spread over the next three; returns how
## many are still alive.
func _deal(hps: Array[float], main: float, extra: float) -> int:
	var first := -1
	var alive := 0
	var others: Array[int] = []
	for i in hps.size():
		if hps[i] > 0.0:
			if first < 0:
				first = i
			elif others.size() < 3:
				others.append(i)
	if first < 0:
		return 0
	hps[first] -= main
	for i in others:
		hps[i] -= extra / others.size()
	for x in hps:
		if x > 0.0:
			alive += 1
	return alive


## --probe-roster: quick sanity of the new heroes, creeps and boss phases (no balance check).
func _run_roster_probe() -> void:
	Game.gold = 9000
	var out: Array[String] = []
	var spot := castle.global_position + Vector2(0, 260)
	var g := _instant_guild()
	# Priestess heals a hurt warrior.
	var w := kingdom.spawn_hero("warrior", g)
	w.global_position = spot
	w.hp = w.max_hp * 0.5
	var p := kingdom.spawn_hero("priestess", g)
	p.global_position = spot + Vector2(60, 0)
	var t0 := Game.elapsed
	while Game.elapsed - t0 < 6.0:
		await get_tree().process_frame
	out.append("priestess heals=%d warrior %d%%" % [int(Game.stats.get("heals", 0)), int(w.hp / w.max_hp * 100.0)])
	# Mage fire bolt splashes a pack (and magic ignores a physical resistance).
	var m := kingdom.spawn_hero("mage", g)
	m.global_position = spot + Vector2(-200, 0)
	var pack: Array[Monster] = []
	for i in 3:
		var s := Monster.new().setup("skeleton", 3, null)
		s.position = Game.nearest_open_point(spot + Vector2(-80, 0) + Vector2(i * 10.0, i * 6.0))
		s.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(s)
		pack.append(s)
	t0 = Game.elapsed
	while Game.elapsed - t0 < 4.0:
		await get_tree().process_frame
	var hurt := 0
	for s in pack:
		if not is_instance_valid(s) or s.hp < s.max_hp:
			hurt += 1
		if is_instance_valid(s):
			s.take_damage(9999.0, null)
	out.append("mage splash hit %d/3" % hurt)
	# Dire wolf buffs wolves; boar charge doubles its first blow; ghoul lifesteal.
	var dummy := Building.new().setup("guild_warrior")
	var wolf := Monster.new().setup("wolf", 1, null)
	wolf.position = spot + Vector2(300, 0)
	add_child(wolf)
	var base := wolf.attack_damage(dummy)
	var dire := Monster.new().setup("dire_wolf", 1, null)
	dire.position = spot + Vector2(320, 0)
	add_child(dire)
	out.append("pack leader %.1f->%.1f" % [base, wolf.attack_damage(dummy)])
	var boar := Monster.new().setup("wild_boar", 1, null)
	boar.position = spot + Vector2(500, 0)
	boar.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(boar)
	boar._charge_ready = true
	var b1 := boar.attack_damage(dummy)
	out.append("boar charge %.0f then %.0f" % [b1, boar.attack_damage(dummy)])
	boar.free()
	dummy.free()
	var ghoul := Monster.new().setup("ghoul", 1, null)
	ghoul.position = spot + Vector2(400, 40)
	add_child(ghoul)
	ghoul.hp = 10.0
	var victim := kingdom.spawn_hero("warrior", g)
	victim.global_position = ghoul.position + Vector2(12, 0)
	ghoul.hit(victim)
	out.append("ghoul lifesteal hp 10->%.1f" % ghoul.hp)
	for e: Entity in [wolf, dire, ghoul]:
		e.take_damage(9999.0, null)
	# Bosses: wolf king summons at 66% / 33%; bandit lord flees at 50% and comes back raiding.
	var before := get_tree().get_nodes_in_group("monsters").size()
	var king := Monster.new().setup("wolf_king", 1, null)
	king.position = spot + Vector2(0, 200)
	add_child(king)
	king.take_damage(king.max_hp * 0.4, null)
	king.take_damage(king.max_hp * 0.3, null)
	out.append("wolf king summoned %d" % (get_tree().get_nodes_in_group("monsters").size() - before - 1))
	var lord := Monster.new().setup("bandit_lord", 1, null)
	lord.position = spot + Vector2(200, 200)
	lord.home = spot + Vector2(260, 200)
	add_child(lord)
	lord.take_damage(lord.max_hp * 0.55, null)
	var fled := not lord.is_targetable()
	lord._hidden_until = Game.elapsed + 1.0
	t0 = Game.elapsed
	while Game.elapsed - t0 < 4.0:
		await get_tree().process_frame
	out.append("bandit lord fled=%s back raiding=%s" % [fled, lord.raider and lord.is_targetable()])
	print("PROBE roster: " + "; ".join(out) + "  " + Monster.stats_text())
	get_tree().quit()


## Map info "boss": a boss lair kind, or "auto" (picked by the family of that den), replaces the
## den farthest from the castle; a list of kinds (e.g. ["wolf_king_den", "bandit_lord_hold"])
## replaces the farthest dens in turn. Map info "boss_den" (optional) overrides fields of each
## boss den (lair_level, max_hp, levels, ...), "boss_dens" ({lair kind: overrides}) of one kind.
## Skirmish on Hard and up gets "auto". A boss lair counts as a lair (victory still means
## all lairs destroyed).
func _place_boss_lair(layout: MapLayout) -> void:
	var diff := int(Game.map_info.get("difficulty", Difficulty.NORMAL))
	for d: Dictionary in MapFacts.apply_boss_lairs(layout, Game.map_info, Game.skirmish, diff):
		print("boss lair: %s at %s" % [d["lair"], d["pos"]])


## Big random zone maps: the kingdom knows its own land (the start zone is revealed), so the
## scouting starts at its borders instead of crawling across a wide home meadow.
func _reveal_home(layout: MapLayout) -> void:
	if not Game.skirmish or layout.zones.is_empty() or not ZoneGen.size_name(layout.size) in ["L", "XL"]:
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
