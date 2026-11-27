extends Node2D
## Prototype world: builds the map, UI, camera and handles player input.
## The player only builds, recruits and places bounties — never controls heroes.

enum Mode { NONE, PLACE_GUILD, PLACE_BOUNTY }

const GUILD_COST := 150
const HERO_COST := 60
const BOUNTY_STEP := 50
const WORLD := Rect2(-1200, -800, 2400, 1600)
const CAMERA_SPEED := 600.0

var mode: Mode = Mode.NONE
var camera: Camera2D
var status_label: Label
var info_label: Label


func _ready() -> void:
	_build_ui()
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	var castle := _place_building("castle", Vector2.ZERO)
	castle.died.connect(func(_e): _say("Zamak je pao! Kraj igre."))
	var guild := _place_building("guild", Vector2(-160, 70))
	for i in 2:
		_spawn_hero(guild)
	for p in [Vector2(-900, -550), Vector2(950, -400), Vector2(700, 600)]:
		var lair := _place_building("lair", p)
		lair.died.connect(_on_lair_died)

	Game.message.connect(_say)
	_say("WASD/strelice = kamera, točkić = zum, desni klik = otkaži. Postavi nagradu na čudovište!")


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	camera.position += dir * CAMERA_SPEED * delta / camera.zoom.x
	camera.position = camera.position.clamp(WORLD.position, WORLD.end)

	var mode_text: String = [""," | Klikni gde da gradiš gildu", " | Klikni na čudovište/jazbinu"][mode]
	status_label.text = "Zlato: %d   Heroji: %d%s" % [
		Game.gold, get_tree().get_nodes_in_group("heroes").size(), mode_text]


func _draw() -> void:
	draw_rect(WORLD, Color(0.36, 0.55, 0.3))


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			camera.zoom = (camera.zoom * 1.1).clamp(Vector2(0.4, 0.4), Vector2(2.5, 2.5))
		MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom = (camera.zoom / 1.1).clamp(Vector2(0.4, 0.4), Vector2(2.5, 2.5))
		MOUSE_BUTTON_RIGHT:
			mode = Mode.NONE
		MOUSE_BUTTON_LEFT:
			_on_click(get_global_mouse_position())


func _on_click(pos: Vector2) -> void:
	match mode:
		Mode.PLACE_GUILD:
			if Game.spend(GUILD_COST):
				_place_building("guild", pos)
				mode = Mode.NONE
		Mode.PLACE_BOUNTY:
			var t := _entity_at(pos, ["monsters", "lairs"])
			if t == null:
				_say("Klikni na čudovište ili jazbinu.")
			elif Game.spend(BOUNTY_STEP):
				t.bounty += BOUNTY_STEP
				t.queue_redraw()
				_say("Nagrada je sada %dg." % t.bounty)
		Mode.NONE:
			var h := _entity_at(pos, ["heroes"]) as Hero
			if h:
				_say(h.describe())


func _recruit() -> void:
	var best: Building = null
	for g in get_tree().get_nodes_in_group("guilds"):
		var b := g as Building
		if b.is_alive() and b.hero_count() < Building.MAX_HEROES_PER_GUILD:
			if best == null or b.hero_count() < best.hero_count():
				best = b
	if best == null:
		_say("Nema mesta — izgradi novu gildu.")
	elif Game.spend(HERO_COST):
		_spawn_hero(best)


func _place_building(kind: String, pos: Vector2) -> Building:
	var b := Building.new().setup(kind)
	b.position = pos
	add_child(b)
	return b


func _spawn_hero(guild: Building) -> void:
	var h := Hero.new()
	h.home = guild
	h.position = guild.position + Vector2(randf_range(-30.0, 30.0), 40.0)
	add_child(h)


func _entity_at(pos: Vector2, groups: Array) -> Entity:
	var best: Entity = null
	var best_d := INF
	for group in groups:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e == null or not e.is_alive():
				continue
			var d := pos.distance_to(e.global_position)
			if d < e.radius + 12.0 and d < best_d:
				best_d = d
				best = e
	return best


func _on_lair_died(_e: Entity) -> void:
	for n in get_tree().get_nodes_in_group("lairs"):
		if (n as Entity).is_alive():
			_say("Jazbina uništena!")
			return
	_say("POBEDA! Sve jazbine su uništene.")


func _say(text: String) -> void:
	info_label.text = text


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(10, 10)
	layer.add_child(box)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	box.add_child(bar)
	_add_button(bar, "Gilda (%dg)" % GUILD_COST, func(): mode = Mode.PLACE_GUILD)
	_add_button(bar, "Regrutuj heroja (%dg)" % HERO_COST, _recruit)
	_add_button(bar, "Nagrada +%dg" % BOUNTY_STEP, func(): mode = Mode.PLACE_BOUNTY)
	status_label = Label.new()
	bar.add_child(status_label)
	info_label = Label.new()
	box.add_child(info_label)


func _add_button(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
