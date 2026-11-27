extends Node2D
## Demo world: builds the map, camera and HUD, handles player input, wolf raids and win/lose.
## The player only builds, recruits and places bounties — never controls heroes.

enum Mode { NONE, PLACE, BOUNTY }

const WORLD := Rect2(-1300, -820, 2600, 1640)
const COSTS := {"guild_warrior": 150, "guild_ranger": 150, "recruit_warrior": 60, "recruit_ranger": 70}
const BOUNTY_STEP := 50
const CAMERA_SPEED := 520.0
const FIRST_WAVE := 90.0
const WAVE_INTERVAL := 70.0
const CASTLE_POS := Vector2(0, 40)
const LAIR_POS: Array[Vector2] = [Vector2(-950, -560), Vector2(1000, -470), Vector2(820, 560)]

var mode: Mode = Mode.NONE
var place_kind: String = ""
var camera: Camera2D
var hud: Hud
var ghost: Sprite2D
var castle: Building
var wave_timer: float = FIRST_WAVE
var wave_size: int = 1
var started: bool = false
var _drag_from: Vector2 = Vector2.ZERO
var _dragging: bool = false
## Command-line test hooks (after "--"): --autoplay, --shot=<file.png>, --shot-time=<sec>.
var _autoplay: bool = false
var _shot_path: String = ""
var _shot_time: float = 6.0
var _clock: float = 0.0
var _cam_override: String = ""


func _ready() -> void:
	y_sort_enabled = true
	Game.reset(WORLD, self)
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

	var map := WorldMap.new(self, WORLD)
	map.build_ground()
	map.dirt_patch(CASTLE_POS + Vector2(-30, 50), 230.0)
	for p in LAIR_POS:
		map.dirt_patch(p + Vector2(0, 40), 120.0)
		map.road(CASTLE_POS + (p - CASTLE_POS).normalized() * 200.0, p + (CASTLE_POS - p).normalized() * 90.0)
	map.keep_clear(CASTLE_POS, 420.0)

	castle = _place_building("castle", CASTLE_POS)
	castle.died.connect(func(_e: Entity) -> void: _end(false))
	var guild := _place_building("guild_warrior", CASTLE_POS + Vector2(-230, 120))
	var lairs: Array[Vector2] = []
	for p in LAIR_POS:
		var lair := _place_building("lair", p)
		lair.died.connect(_on_lair_died)
		lairs.append(p)
		for i in 2:
			lair.spawn_wolf()
	map.scatter_forest(lairs)
	for i in 2:
		_spawn_hero("warrior", guild)

	camera = Camera2D.new()
	camera.zoom = Vector2(1.3, 1.3)
	camera.position = CASTLE_POS + Vector2(-40, -10)
	camera.limit_left = int(WORLD.position.x)
	camera.limit_top = int(WORLD.position.y)
	camera.limit_right = int(WORLD.end.x)
	camera.limit_bottom = int(WORLD.end.y)
	add_child(camera)
	camera.make_current()
	if _cam_override != "":
		var c := _cam_override.split(",")
		camera.position = Vector2(float(c[0]), float(c[1]))
		camera.zoom = Vector2(float(c[2]), float(c[2]))

	ghost = Sprite2D.new()
	ghost.visible = false
	ghost.z_index = 50
	add_child(ghost)

	hud = Hud.new()
	add_child(hud)
	hud.action.connect(_on_action)
	hud.start_pressed.connect(_start)
	hud.restart_pressed.connect(func() -> void: get_tree().reload_current_scene())
	if _autoplay or _shot_path != "":
		hud.overlay.visible = false
		_start()
	else:
		get_tree().paused = true


func _start() -> void:
	started = true
	get_tree().paused = false
	Game.say("Post a bounty on a wolf or a den (Bounty button or the B key).")


func _process(delta: float) -> void:
	_clock += delta
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	camera.position += dir * CAMERA_SPEED * delta / camera.zoom.x
	var half := get_viewport_rect().size / camera.zoom / 2.0
	camera.position = camera.position.clamp(WORLD.position + half, WORLD.end - half)

	if not Game.over:
		wave_timer -= delta
		if wave_timer <= 0.0:
			_raid()
			wave_timer = WAVE_INTERVAL
	_update_ghost()
	hud.set_stats(get_tree().get_nodes_in_group("heroes").size(),
			get_tree().get_nodes_in_group("lairs").size(), wave_timer)
	if not is_instance_valid(Game.selected) or not Game.selected.is_alive():
		Game.selected = null
	hud.update_card(Game.selected)
	_test_hooks()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_ESCAPE: _cancel()
			KEY_B: _on_action("bounty")
			KEY_1: _on_action("guild_warrior")
			KEY_2: _on_action("guild_ranger")
			KEY_R: _on_action("recruit_warrior")
			KEY_T: _on_action("recruit_ranger")
			KEY_SPACE:
				if started and not Game.over:
					get_tree().paused = not get_tree().paused
					hud.set_hint("PAUSED" if get_tree().paused else "")
		return
	var mm := event as InputEventMouseMotion
	if mm and _dragging:
		camera.position -= mm.relative / camera.zoom.x
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if mb.button_index == MOUSE_BUTTON_MIDDLE:
		_dragging = mb.pressed
		return
	if not mb.pressed:
		return
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			camera.zoom = (camera.zoom * 1.1).clamp(Vector2(1, 1), Vector2(3.5, 3.5))
		MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom = (camera.zoom / 1.1).clamp(Vector2(1, 1), Vector2(3.5, 3.5))
		MOUSE_BUTTON_RIGHT:
			_cancel()
		MOUSE_BUTTON_LEFT:
			_on_click(get_global_mouse_position())


func _on_action(n: String) -> void:
	if Game.over or not started:
		return
	match n:
		"guild_warrior", "guild_ranger":
			mode = Mode.PLACE
			place_kind = n
			ghost.texture = Building.texture_for(n)
			var anchor: float = Building.INFO[n]["anchor"]
			var h := float(ghost.texture.get_height())
			ghost.offset = Vector2(0, -h / 2.0 + anchor * h)
			hud.set_hint("Click where to build: %s (%dg). Right click cancels." % [Building.INFO[n]["label"], COSTS[n]])
		"recruit_warrior":
			_recruit("warrior")
		"recruit_ranger":
			_recruit("ranger")
		"bounty":
			mode = Mode.BOUNTY
			ghost.visible = false
			hud.set_hint("Click a wolf or a den to post a bounty (+%dg per click)." % BOUNTY_STEP)


func _cancel() -> void:
	mode = Mode.NONE
	ghost.visible = false
	hud.set_hint("")


func _update_ghost() -> void:
	if mode != Mode.PLACE:
		ghost.visible = false
		return
	ghost.visible = true
	ghost.position = get_global_mouse_position()
	var ok := _can_place(place_kind, ghost.position)
	ghost.modulate = Color(0.6, 1.0, 0.6, 0.7) if ok else Color(1.0, 0.4, 0.4, 0.6)


func _can_place(kind: String, pos: Vector2) -> bool:
	var foot: Vector2 = Building.INFO[kind]["foot"]
	if not Game.is_area_free(pos, foot + Vector2(10, 10)):
		return false
	for n in get_tree().get_nodes_in_group("lairs"):
		if (n as Node2D).global_position.distance_to(pos) < 380.0:
			return false
	return pos.distance_to(CASTLE_POS) < 650.0


func _on_click(pos: Vector2) -> void:
	match mode:
		Mode.PLACE:
			if not _can_place(place_kind, pos):
				Game.say("Cannot build here: too close to something or too far from the castle.")
			elif Game.spend(COSTS[place_kind]):
				var b := _place_building(place_kind, pos)
				Game.selected = b
				Game.say("Built: %s." % b.display_name())
				_cancel()
		Mode.BOUNTY:
			var t := _entity_at(pos, ["monsters", "lairs"])
			if t == null:
				Game.say("Click a wolf or a den.")
			elif Game.spend(BOUNTY_STEP):
				t.add_bounty(BOUNTY_STEP)
				Game.selected = t
				Game.say("Bounty on the %s is now %dg." % [t.display_name().to_lower(), t.bounty])
		Mode.NONE:
			Game.selected = _entity_at(pos, ["heroes", "monsters", "buildings", "lairs"])


func _recruit(cls: String) -> void:
	var best: Building = null
	for g in get_tree().get_nodes_in_group("guilds"):
		var b := g as Building
		if b.hero_class() == cls and b.hero_count() < Building.MAX_HEROES_PER_GUILD:
			if best == null or b.hero_count() < best.hero_count():
				best = b
	if best == null:
		var guild_name: String = Building.INFO["guild_%s" % cls]["label"]
		Game.say("You need a %s with a free slot." % guild_name.to_lower())
	elif Game.spend(COSTS["recruit_%s" % cls]):
		var h := _spawn_hero(cls, best)
		Game.say("%s the %s has joined the guild." % [h.hero_name, h.class_label().to_lower()])


func _place_building(kind: String, pos: Vector2) -> Building:
	var b := Building.new().setup(kind)
	b.position = pos
	add_child(b)
	return b


func _spawn_hero(cls: String, guild: Building) -> Hero:
	var h := Hero.new().setup(cls, guild)
	h.position = guild.door()
	add_child(h)
	return h


func _entity_at(pos: Vector2, groups: Array) -> Entity:
	var best: Entity = null
	var best_d := INF
	for group in groups:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e == null or not e.is_alive():
				continue
			# Units are picked around their body (above the feet), buildings around their base.
			var center := e.global_position + (Vector2(0, -20) if e is Unit else Vector2(0, -30))
			var d := pos.distance_to(center)
			if d < e.radius + 18.0 and d < best_d:
				best_d = d
				best = e
	return best


func _raid() -> void:
	var sent := 0
	for n in get_tree().get_nodes_in_group("lairs"):
		sent += (n as Building).send_raid(castle, wave_size)
	if sent > 0:
		Game.say("A pack of %d wolves is attacking the town!" % sent)
	wave_size += 1


func _on_lair_died(_e: Entity) -> void:
	var left := get_tree().get_nodes_in_group("lairs").size()
	if left > 0:
		Game.say("Den destroyed! %d left." % left)
	else:
		_end(true)


func _end(won: bool) -> void:
	if Game.over:
		return
	Game.over = true
	_cancel()
	hud.show_end(won)


func _test_hooks() -> void:
	if _autoplay and int(_clock * 10) % 100 == 0 and int((_clock - get_process_delta_time()) * 10) % 100 != 0:
		_autoplay_tick()
	if _shot_path != "" and _clock >= _shot_time:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("screenshot saved: ", _shot_path)
		_shot_path = ""
		get_tree().quit()


## Simple scripted player for headless tests: builds, recruits and puts bounties on the lairs.
func _autoplay_tick() -> void:
	if get_tree().get_nodes_in_group("guilds").size() < 2:
		started = true
		if Game.gold >= 150:
			var pos := CASTLE_POS + Vector2(240, 130)
			if _can_place("guild_ranger", pos) and Game.spend(150):
				_place_building("guild_ranger", pos)
	if Game.gold >= 70:
		_recruit("ranger" if randf() < 0.5 else "warrior")
	for n in get_tree().get_nodes_in_group("lairs"):
		var lair := n as Building
		if Game.gold >= 50 and lair.bounty < 200:
			Game.spend(50)
			lair.add_bounty(50)
			break
	print("t=%ds gold=%d heroes=%d wolves=%d lairs=%d castle=%d" % [
		int(_clock), Game.gold, get_tree().get_nodes_in_group("heroes").size(),
		get_tree().get_nodes_in_group("monsters").size(), get_tree().get_nodes_in_group("lairs").size(),
		int(castle.hp) if is_instance_valid(castle) else 0])
