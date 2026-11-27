class_name Hud
extends CanvasLayer
## Screen UI: resource bar, action buttons, info card, messages, start and end screens.
## Emits action(name) for buttons; the world (main.gd) decides what they do.

signal action(name: String)
signal start_pressed
signal restart_pressed

const FONT := preload("res://assets/fonts/Alegreya.ttf")
const GOLD := Color(0.9, 0.78, 0.55)
const TEXT := Color(0.86, 0.84, 0.8)
const BORDER := Color(0.42, 0.33, 0.2)

var gold_label: Label
var heroes_label: Label
var lairs_label: Label
var wave_label: Label
var hint_label: Label
var card: PanelContainer
var card_portrait: TextureRect
var card_title: Label
var card_sub: Label
var card_body: Label
var messages: VBoxContainer
var overlay: Control
var overlay_title: Label
var overlay_sub: Label
var overlay_text: Label
var overlay_button: Button
var buttons: Dictionary = {}

var _portraits := {
	"warrior": preload("res://assets/ui/portrait_warrior.png"),
	"rogue": preload("res://assets/ui/portrait_rogue.png"),
	"wolf": preload("res://assets/ui/portrait_wolf.png"),
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	_build_top(root)
	_build_bottom(root)
	_build_card(root)
	_build_messages(root)
	_build_overlay(root)
	Game.gold_changed.connect(func(g: int) -> void: gold_label.text = "%d" % g)
	Game.message.connect(push_message)


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 17
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.07, 0.065, 0.06, 0.92)
	panel.border_color = BORDER
	panel.set_border_width_all(2)
	panel.set_content_margin_all(8)
	panel.shadow_color = Color(0, 0, 0, 0.5)
	panel.shadow_size = 4
	t.set_stylebox("panel", "PanelContainer", panel)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.13, 0.11, 0.09)
	btn.border_color = BORDER
	btn.set_border_width_all(2)
	btn.set_content_margin_all(6)
	var hover := btn.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.17, 0.11)
	hover.border_color = GOLD
	var pressed := btn.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.3, 0.22, 0.12)
	pressed.border_color = GOLD
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", GOLD)
	t.set_color("font_hover_color", "Button", Color(1, 0.9, 0.65))
	t.set_color("font_pressed_color", "Button", Color(1, 0.9, 0.65))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color.BLACK)
	t.set_constant("outline_size", "Label", 3)
	return t


func _label(text: String, size: int = 17, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _icon(path: String, h: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(h, h)
	return r


func _build_top(root: Control) -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(p)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	p.add_child(box)
	var title := _label("GOLDEN BANNER", 20, GOLD)
	box.add_child(title)
	box.add_child(VSeparator.new())
	box.add_child(_icon("res://assets/ui/gold.png", 24))
	gold_label = _label("%d" % Game.gold, 20, Color(1, 0.86, 0.45))
	gold_label.custom_minimum_size.x = 60
	box.add_child(gold_label)
	box.add_child(_icon("res://assets/ui/swords.png", 22))
	heroes_label = _label("Heroes: 0")
	box.add_child(heroes_label)
	lairs_label = _label("Dens: 3")
	box.add_child(lairs_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	wave_label = _label("", 17, Color(0.95, 0.55, 0.45))
	box.add_child(wave_label)
	hint_label = _label("", 16, GOLD)
	hint_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_label.position = Vector2(-300, 52)
	hint_label.size = Vector2(600, 24)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint_label)


func _build_bottom(root: Control) -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.position.y = -8
	root.add_child(p)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	var defs := [
		["guild_warrior", "Warriors' Guild\n150g  [1]", "res://assets/buildings/guild_warrior.png"],
		["tavern", "Tavern\n150g  [2]", "res://assets/buildings/tavern.png"],
		["recruit_warrior", "Warrior\n60g  [R]", "res://assets/ui/portrait_warrior.png"],
		["recruit_rogue", "Rogue\n50g  [T]", "res://assets/ui/portrait_rogue.png"],
		["bounty", "Bounty +50g\n[B]", "res://assets/ui/bounty_flag.png"],
	]
	for d in defs:
		var b := Button.new()
		b.text = d[1]
		b.icon = load(d[2])
		b.expand_icon = true
		b.custom_minimum_size = Vector2(176, 58)
		b.add_theme_constant_override("icon_max_width", 44)
		b.add_theme_font_size_override("font_size", 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		var n: String = d[0]
		b.pressed.connect(func() -> void: action.emit(n))
		box.add_child(b)
		buttons[n] = b


func _build_card(root: Control) -> void:
	card = PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.position = Vector2(-10, 54)
	card.visible = false
	root.add_child(card)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	card_portrait = TextureRect.new()
	card_portrait.custom_minimum_size = Vector2(96, 104)
	card_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(card_portrait)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 190
	box.add_child(v)
	card_title = _label("", 20, GOLD)
	v.add_child(card_title)
	card_sub = _label("", 15, Color(0.75, 0.6, 0.45))
	v.add_child(card_sub)
	card_body = _label("", 15)
	v.add_child(card_body)


func _build_messages(root: Control) -> void:
	messages = VBoxContainer.new()
	messages.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	messages.grow_vertical = Control.GROW_DIRECTION_BEGIN
	messages.position = Vector2(12, -92)
	messages.alignment = BoxContainer.ALIGNMENT_END
	messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(messages)


func _build_overlay(root: Control) -> void:
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0.02, 0.02, 0.02, 0.82)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	var flag := _icon("res://assets/ui/bounty_flag.png", 90)
	v.add_child(flag)
	overlay_title = _label("GOLDEN BANNER", 60, GOLD)
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(overlay_title)
	overlay_sub = _label("Heroes fight for gold, not orders.", 22, Color(0.78, 0.62, 0.45))
	overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(overlay_sub)
	overlay_text = _label("", 17)
	overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_text.custom_minimum_size.x = 620
	overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(overlay_text)
	overlay_button = Button.new()
	overlay_button.custom_minimum_size = Vector2(220, 50)
	overlay_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	overlay_button.add_theme_font_size_override("font_size", 22)
	overlay_button.focus_mode = Control.FOCUS_NONE
	overlay_button.pressed.connect(_on_overlay_button)
	v.add_child(overlay_button)
	show_start()


func show_start() -> void:
	overlay.visible = true
	overlay_title.text = "GOLDEN BANNER"
	overlay_sub.text = "Heroes fight for gold, not orders."
	overlay_text.text = ("Wolf dens threaten your town. You do not command your heroes: you build guilds and a tavern, hire "
		+ "warriors and rogues, and post golden bounties on wolves and dens. Heroes decide for themselves "
		+ "what is worth their while, and spend their gold in your town.\n\nDestroy all three dens. If the castle falls, you lose.\n\n"
		+ "WASD / arrows: camera   Wheel: zoom   Left click: select   Right click / Esc: cancel   Space: pause")
	overlay_button.text = "Begin"


func show_end(won: bool) -> void:
	overlay.visible = true
	overlay_title.text = "VICTORY!" if won else "DEFEAT"
	overlay_sub.text = "All dens are destroyed. The kingdom celebrates its heroes." if won \
		else "The castle has fallen. The wolves rule the valley."
	overlay_text.text = ""
	overlay_button.text = "Play again"


func _on_overlay_button() -> void:
	overlay.visible = false
	if overlay_button.text == "Begin":
		start_pressed.emit()
	else:
		restart_pressed.emit()


func push_message(text: String) -> void:
	var l := _label(text, 15)
	messages.add_child(l)
	while messages.get_child_count() > 5:
		messages.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.5)
	tw.tween_callback(l.queue_free)


func set_stats(heroes: int, lairs: int, wave_in: float) -> void:
	heroes_label.text = "Heroes: %d" % heroes
	lairs_label.text = "Dens: %d" % lairs
	wave_label.text = "Wolf raid in %ds" % int(ceilf(wave_in)) if wave_in > 0.0 else ""


func set_hint(text: String) -> void:
	hint_label.text = text


func update_card(e: Entity) -> void:
	if e == null or not is_instance_valid(e) or not e.is_alive():
		card.visible = false
		return
	card.visible = true
	if e is Hero:
		var h := e as Hero
		card_portrait.texture = _portraits[h.hero_class]
		card_portrait.visible = true
		card_title.text = h.hero_name
		card_sub.text = h.class_label()
		card_body.text = h.describe()
	elif e is Building:
		var b := e as Building
		card_portrait.texture = b.sprite.texture
		card_portrait.visible = true
		card_title.text = b.display_name()
		card_sub.text = "Bounty: %dg" % b.bounty if b.kind == "lair" else ""
		var body := "HP %d/%d" % [b.hp, b.max_hp]
		if b.is_in_group("guilds"):
			body += "\nHeroes: %d/%d" % [b.hero_count(), Building.MAX_HEROES_PER_GUILD]
		elif b.kind == "lair":
			body += "\nWolves: %d" % b.wolves().size()
		card_body.text = body
	else:
		card_portrait.texture = _portraits["wolf"]
		card_portrait.visible = true
		card_title.text = e.display_name()
		card_sub.text = "Bounty: %dg" % e.bounty
		card_body.text = "HP %d/%d" % [e.hp, e.max_hp]
