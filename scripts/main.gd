extends Node2D
## World setup, camera and player input. Rules live in Kingdom, UI in Hud.
## Input modes: build (ghost + build ring, click to place), flag (click to plant an explore
## flag), none (click selects; bounties are placed from the selection panel).

enum Mode { NONE, BUILD, FLAG }

const CAMERA_SPEED := 520.0
const PICK_RADIUS := 26.0

var mode: Mode = Mode.NONE
var build_kind: String = ""
var camera: Camera2D
var hud: Hud
var kingdom: Kingdom
var ghost: Sprite2D
var ring: BuildRing
var castle: Building
var _drag: bool = false
## Command-line test hooks (after "--"): --autoplay, --speed=N, --shot=<file.png>,
## --shot-time=<sec>, --cam=x,y,zoom, --map=<id>, --seed=N (map and seed apply to the first start;
## Play Again / Try Again roll a new seed), --layout-png=<file> (save a layout preview and quit).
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
var _terrain: Terrain = null
static var _first_start: bool = true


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
		elif a.begins_with("--result-file="):
			_result_file = a.trim_prefix("--result-file=")
		elif a.begins_with("--select="):
			_select = a.trim_prefix("--select=")
		elif a.begins_with("--layout-png="):
			_layout_png = a.trim_prefix("--layout-png=")
		elif _first_start and a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
		elif _first_start and a.begins_with("--map="):
			map_arg = a.trim_prefix("--map=")
		elif _first_start and a == "--skirmish":
			Game.skirmish = true
	if _first_start:
		# Continue the campaign where the player left off (the newest unlocked map).
		Game.load_progress()
		Game.campaign_index = Game.maps_unlocked - 1
		if MapGen.CAMPAIGN.has(map_arg):
			Game.campaign_index = MapGen.CAMPAIGN.find(map_arg)
	_first_start = false

	# A fresh random layout every start (the seed is printed so a layout can be repeated).
	Game.campaign_index = clampi(Game.campaign_index, 0, MapGen.CAMPAIGN.size() - 1)
	if seed_value < 0:
		seed_value = Game.next_seed if Game.next_seed >= 0 else randi() % 2147483647
	Game.next_seed = -1
	var map_id := MapGen.CAMPAIGN[Game.campaign_index]
	if Game.skirmish and not MapGen.CAMPAIGN.has(map_arg):
		map_id = MapGen.CAMPAIGN[seed_value % MapGen.CAMPAIGN.size()]
	var layout := MapGen.generate_map(map_id, seed_value)
	Game.layout = layout
	Game.map_info = MapGen.map_info(map_id)
	if Game.skirmish:
		# Everything unlocked, nothing to introduce.
		Game.map_info["name"] = "Skirmish: %s" % Game.map_info["name"]
		Game.map_info["buildings"] = Config.BUILD_ORDER.duplicate()
		Game.map_info["max_building_level"] = 3
		Game.map_info["new"] = []
	Game.reset(layout.rect(), self)
	print("map=%s seed=%d theme=%s dens=%d bridges=%d" % [map_id, seed_value, layout.theme,
		layout.dens.size(), layout.bridges.size()])

	if _layout_png != "":
		LayoutPreview.render(layout).save_png(_layout_png)
		print("layout preview saved: ", _layout_png)
		get_tree().quit()
		return
	_build_terrain(layout)
	castle = _place("castle", layout.town)
	for d in layout.dens:
		var den := Building.new().setup("lair", d)
		den.position = d["pos"]
		add_child(den)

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

	camera = Camera2D.new()
	camera.position = layout.town + Vector2(0, -20)
	add_child(camera)
	camera.make_current()
	if _cam_override != "":
		var c := _cam_override.split(",")
		camera.position = Vector2(float(c[0]), float(c[1]))
		camera.zoom = Vector2(float(c[2]), float(c[2]))

	hud = Hud.new()
	add_child(hud)
	hud.build_pressed.connect(_start_build)
	hud.flag_pressed.connect(_start_flag)
	hud.begin_pressed.connect(_begin)
	hud.pause_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(_restart.bind(false))
	hud.next_pressed.connect(_restart.bind(true))
	hud.mode_pressed.connect(func() -> void:
		Game.skirmish = not Game.skirmish
		_restart(false))
	hud.panel.action_pressed.connect(func(t: Entity, a: String, amount: int) -> void:
		hud.toast(kingdom.try_action(t, a, amount)))
	# Heroes the castle starts with (map info "starting_heroes": {class: count}); they don't
	# take guild slots.
	var start: Dictionary = Game.map_value("starting_heroes", {})
	for cls: String in start:
		for i in int(start[cls]):
			kingdom.spawn_hero(cls, castle)
	kingdom.update_fog()
	if _autoplay or _shot_path != "":
		hud.overlay.visible = false
		_begin()
	else:
		get_tree().paused = true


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
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	camera.position += dir * CAMERA_SPEED * delta / camera.zoom.x
	_clamp_camera()
	_update_ghost()

	if not is_instance_valid(Game.selected) or not Game.selected.is_alive() or not kingdom.is_shown(Game.selected):
		Game.selected = null
	hud.panel.select(Game.selected)
	hud.refresh(get_tree().get_nodes_in_group("heroes").size(), kingdom.hero_capacity(),
			kingdom.dens_left(), kingdom.dens_found())
	_test_hooks(delta)


func _clamp_camera() -> void:
	var half := get_viewport_rect().size / camera.zoom / 2.0
	var world := Game.world_rect
	camera.position = camera.position.clamp(world.position + half, world.end - half)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_ESCAPE: _cancel_or_deselect()
			KEY_F: _start_flag()
			KEY_SPACE:
				if kingdom.started and not Game.over:
					get_tree().paused = not get_tree().paused
					hud.set_hint("PAUSED  Â·  Space to resume" if get_tree().paused else "")
			_:
				var i := key.keycode - KEY_1
				var unlocked := Game.unlocked_buildings()
				if i >= 0 and i < unlocked.size():
					_start_build(unlocked[i])
		return
	var mm := event as InputEventMouseMotion
	if mm and _drag:
		camera.position -= mm.relative / camera.zoom.x
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if mb.button_index == MOUSE_BUTTON_MIDDLE:
		_drag = mb.pressed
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
	hud.set_hint("Click inside the golden ring to place the %s  Â·  Right-click or Esc to cancel" % Building.label_for(kind))


func _start_flag() -> void:
	if Game.over or not kingdom.started:
		return
	_cancel()
	mode = Mode.FLAG
	ghost.texture = preload("res://assets/ui/bounty_flag.png")
	ghost.offset = Vector2(0, -23)
	hud.set_hint("Click anywhere to plant an explore flag (%dg reward)  Â·  Right-click or Esc to cancel" % Config.EXPLORE_FLAG_REWARD)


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
				and Game.gold >= int(Config.BUILDINGS[build_kind]["cost"])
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
	var has_next := not Game.skirmish and Game.campaign_index < MapGen.CAMPAIGN.size() - 1
	if won and not Game.skirmish and not _autoplay:
		Game.complete_map(Game.campaign_index, MapGen.CAMPAIGN[Game.campaign_index])
	hud.show_result(won, text, has_next)
	_report("RESULT: %s at t=%ds %s" % ["victory" if won else "defeat", int(Game.elapsed), _result_stats()])
	if _autoplay:
		get_tree().quit()


# --- Test hooks -------------------------------------------------------------------------

func _test_hooks(delta: float) -> void:
	if _autoplay and not Game.over:
		_auto_next -= delta
		if _auto_next <= 0.0:
			_auto_next = AUTOPLAY_TICK
			_autoplay_tick()
	if _select != "" and _shot_path != "" and _clock >= _shot_time - 0.5:
		var e := _find_for_select(_select)
		if e != null:
			Game.selected = e
			camera.position = e.global_position + Vector2(120, 40)
			_clamp_camera()
			_select = ""
	if _shot_path != "" and _clock >= _shot_time:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("screenshot saved: ", _shot_path)
		_shot_path = ""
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


func _autoplay_tick() -> void:
	if Game.elapsed > AUTOPLAY_TIME_LIMIT:
		_report("RESULT: timeout at t=%ds %s" % [int(Game.elapsed), _result_stats()])
		get_tree().quit()
		return
	var heroes := get_tree().get_nodes_in_group("heroes").size()
	var unlocked := Game.unlocked_buildings()
	# 1. Buildings: guild first, then tavern (rogues + rest) and blacksmith as the army grows.
	var wanted := {"guild_warrior": 0, "tavern": 3, "blacksmith": 5}
	for kind: String in ["guild_warrior", "tavern", "blacksmith"]:
		if unlocked.has(kind) and _buildings_of(kind).is_empty() and heroes >= int(wanted[kind]):
			if Game.gold >= int(Config.BUILDINGS[kind]["cost"]):
				kingdom.try_place_building(kind, _free_spot(kind))
			break
	# 1b. All guilds full and gold to spare: another guild (any unlocked hero building).
	var full := true
	for g in _buildings_of("guild_warrior") + _buildings_of("tavern"):
		if not g.is_ready() or g.hero_count() < g.hero_capacity():
			full = false
	if full and heroes >= 4 and Game.gold >= 320:
		var extra := "tavern" if unlocked.has("tavern") and _buildings_of("tavern").size() < _buildings_of("guild_warrior").size() else "guild_warrior"
		kingdom.try_place_building(extra, _free_spot(extra))
	# 2. Recruit into the emptiest guild while there is room.
	var guilds: Array[Building] = _buildings_of("guild_warrior")
	guilds.append_array(_buildings_of("tavern"))
	guilds.sort_custom(func(a: Building, b: Building) -> bool: return a.hero_count() < b.hero_count())
	for g in guilds:
		if g.is_ready() and g.hero_count() < g.hero_capacity():
			var cost := kingdom.action_cost(g, "recruit", 0)
			if Game.gold >= cost:
				kingdom.try_action(g, "recruit", 0)
				break
	# 3. Upgrades once the army is decent: castle (income) first, then guilds, then the smithy.
	if heroes >= 4:
		var order: Array[Building] = [castle]
		order.append_array(guilds)
		order.append_array(_buildings_of("blacksmith"))
		for b in order:
			var cost := kingdom.action_cost(b, "upgrade", 0)
			if is_instance_valid(b) and cost > 0 and kingdom.action_blocked(b, "upgrade") == "" 					and Game.gold >= cost + 60:
				kingdom.try_action(b, "upgrade", 0)
				break
	# 4. Bounties: known dens get a growing reward (the way to win); a wolf hitting a building
	#    gets a small one only when gold is plentiful.
	for n in get_tree().get_nodes_in_group("lairs"):
		var d := n as Building
		if d.discovered and d.bounty < 400 and heroes >= 3 and Game.gold >= 120:
			kingdom.try_action(d, "bounty", 100 if Game.gold >= 250 else 50)
			break
	if Game.gold >= 75:
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if m.visible and m.bounty == 0 and m.target is Building:
				kingdom.try_action(m, "bounty", 25)
				break
	# 5. Explore: one flag at a time, corners first (dens tend to hide there), while dens are missing.
	if kingdom.dens_found() < kingdom.dens_left() and heroes >= 2 			and get_tree().get_nodes_in_group("flags").is_empty() and Game.gold >= 80:
		var spot := _unexplored_spot()
		if spot.x == INF:
			spot = _follow_wolf_spot()
		if spot.x != INF:
			kingdom.try_place_flag(spot)
			var flags := get_tree().get_nodes_in_group("flags")
			if not flags.is_empty() and Game.gold >= 80:
				kingdom.try_action(flags[0] as Entity, "bounty", 50)
	if int(Game.elapsed) % 20 < AUTOPLAY_TICK:
		print("t=%ds gold=%d heroes=%d wolves=%d dens=%d (found %d) castle=%d growth=%d" % [
			int(Game.elapsed), Game.gold, heroes, get_tree().get_nodes_in_group("monsters").size(),
			kingdom.dens_left(), kingdom.dens_found(),
			int(castle.hp) if is_instance_valid(castle) else 0, Game.den_growth])


## An unexplored, walkable spot to send explorers to: the nearest unexplored map corner area
## (dens tend to hide in corners), else the nearest unexplored spot on rings around the castle.
func _unexplored_spot() -> Vector2:
	var best := Vector2(INF, INF)
	var best_d := INF
	var half := Game.world_rect.size / 2.0
	var candidates: Array[Vector2] = []
	for cx in [-1.0, 1.0]:
		for cy in [-1.0, 1.0]:
			for f in [0.62, 0.72, 0.52]:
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


func _result_stats() -> String:
	var hp := castle.hp / castle.max_hp if is_instance_valid(castle) and castle.is_alive() else 0.0
	return "castle=%d%% dens_left=%d heroes=%d recruited=%d hero_deaths=%d kills=%d income=%d taxes=%d gold=%d" % [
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
