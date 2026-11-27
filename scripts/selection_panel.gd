class_name SelectionPanel
extends PanelContainer
## Bottom-right panel for the selected object: portrait, name, type, HP bar, info, a reward
## stepper for bounties and one button per action (cost or the reason it is unavailable).
## Emits action_pressed; the world runs it through the Kingdom and toasts the result.

signal action_pressed(target: Entity, action: String, amount: int)

const REFRESH := 0.15
const MUTED := Color(0.67, 0.64, 0.6)
const PORTRAITS := {
	"warrior": preload("res://assets/ui/portrait_warrior.png"),
	"rogue": preload("res://assets/ui/portrait_rogue.png"),
	"wolf": preload("res://assets/ui/portrait_wolf.png"),
}
const FLAG_TEX := preload("res://assets/ui/bounty_flag.png")
## Keyboard shortcut per action (also shown on the button).
const HOTKEYS := {"recruit": KEY_R, "upgrade": KEY_U, "bounty": KEY_B}

var target: Entity = null
## Index into Config.BOUNTY_AMOUNTS; kept between selections.
var reward_index: int = Config.DEFAULT_BOUNTY_INDEX
var _portrait: TextureRect
var _title: Label
var _sub: Label
var _hp_back: Panel
var _hp_fill: ColorRect
var _hp_text: Label
var _info: RichTextLabel
var _stepper: HBoxContainer
var _reward_label: Label
var _actions_box: VBoxContainer
## action id -> Button
var _buttons: Dictionary = {}
var _timer: float = 0.0


func _ready() -> void:
	# Anchored to the bottom-right corner, 12 px in; grows up and to the left with its content.
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -12.0
	offset_right = -12.0
	offset_top = -12.0
	offset_bottom = -12.0
	custom_minimum_size = Vector2(300, 0)
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(64, 70)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(_portrait)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	_title = Hud.make_label("", 21, Hud.GOLD)
	names.add_child(_title)
	_sub = Hud.make_label("", 14, MUTED)
	names.add_child(_sub)

	_hp_back = Panel.new()
	_hp_back.custom_minimum_size = Vector2(0, 16)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.12, 0.11, 0.1)
	back.set_corner_radius_all(3)
	_hp_back.add_theme_stylebox_override("panel", back)
	v.add_child(_hp_back)
	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(2, 2)
	_hp_back.add_child(_hp_fill)
	_hp_text = Hud.make_label("", 12)
	_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_back.add_child(_hp_text)

	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.custom_minimum_size = Vector2(276, 0)
	_info.add_theme_font_size_override("normal_font_size", 15)
	_info.add_theme_color_override("default_color", Hud.TEXT)
	v.add_child(_info)

	_stepper = HBoxContainer.new()
	_stepper.add_theme_constant_override("separation", 6)
	v.add_child(_stepper)
	var lbl := Hud.make_label("Reward", 15, MUTED)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stepper.add_child(lbl)
	_stepper.add_child(_step_button("-", -1))
	_reward_label = Hud.make_label("", 17, Color(1, 0.82, 0.31))
	_reward_label.custom_minimum_size.x = 56
	_reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stepper.add_child(_reward_label)
	_stepper.add_child(_step_button("+", 1))

	_actions_box = VBoxContainer.new()
	_actions_box.add_theme_constant_override("separation", 6)
	v.add_child(_actions_box)


func _step_button(text: String, delta: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(32, 30)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void:
		reward_index = clampi(reward_index + delta, 0, Config.BOUNTY_AMOUNTS.size() - 1)
		refresh())
	return b


func reward_amount() -> int:
	return Config.BOUNTY_AMOUNTS[reward_index]


func select(e: Entity) -> void:
	if e == target and visible:
		return
	target = e
	for b in _buttons.values():
		(b as Button).queue_free()
	_buttons.clear()
	if e == null:
		visible = false
		return
	for a in e.actions():
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(276, 0)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_on_action.bind(a))
		_actions_box.add_child(b)
		_buttons[a] = b
	visible = true
	refresh()


## R / U / B run the selected object's action; + / - change the reward.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or not key.pressed or key.echo or get_tree().paused:
		return
	for a: String in _buttons:
		if HOTKEYS.get(a, -1) == key.keycode:
			if not (_buttons[a] as Button).disabled:
				_on_action(a)
			get_viewport().set_input_as_handled()
			return
	if _stepper.visible and key.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		var up := key.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]
		reward_index = clampi(reward_index + (1 if up else -1), 0, Config.BOUNTY_AMOUNTS.size() - 1)
		refresh()
		get_viewport().set_input_as_handled()


func _on_action(action: String) -> void:
	if is_instance_valid(target):
		action_pressed.emit(target, action, reward_amount())
	refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		refresh()


func _portrait_for(e: Entity) -> Texture2D:
	if e is Hero:
		return PORTRAITS[(e as Hero).hero_class]
	if e is Monster:
		return PORTRAITS.get((e as Monster).enemy_kind, null)
	if e is Building:
		return (e as Building).sprite.texture
	return FLAG_TEX


func refresh() -> void:
	var e := target
	if not is_instance_valid(e) or not e.is_alive():
		select(null)
		return
	_portrait.texture = _portrait_for(e)
	_title.text = e.display_name()
	_sub.text = e.subtitle()
	_info.text = e.describe()

	_hp_back.visible = e.show_hp_bar
	if e.show_hp_bar:
		var frac := clampf(e.hp / e.max_hp, 0.0, 1.0)
		var w := _hp_back.size.x - 4.0
		_hp_fill.size = Vector2(maxf(0.0, w * frac), 12)
		_hp_fill.color = Color(0.75, 0.2, 0.15).lerp(Color(0.35, 0.72, 0.3), frac)
		_hp_text.text = "%d / %d" % [int(ceilf(e.hp)), int(e.max_hp)]

	_stepper.visible = _buttons.has("bounty")
	_reward_label.text = "%dg" % reward_amount()

	var k := Game.kingdom
	for a: String in _buttons:
		var b: Button = _buttons[a]
		var title: String = Config.ACTIONS[a]["name"]
		var desc: String = Config.ACTIONS[a]["description"]
		var cost := k.action_cost(e, a, reward_amount())
		var blocked := k.action_blocked(e, a)
		var bld := e as Building
		if a == "recruit":
			var hero_def: Dictionary = Config.HEROES[bld.recruits()]
			title = "Recruit %s" % hero_def["name"]
			desc = hero_def["description"]
		elif a == "upgrade":
			if cost < 0:
				title = "Upgrade"
				desc = "This building is fully upgraded."
			else:
				title = "Upgrade to Lv%d" % (bld.level + 1)
				desc = Config.describe_upgrade(bld.kind, bld.level)
				if blocked == "Locked":
					desc += "\nUnlocked on later maps."
		var status := blocked if blocked != "" else "%dg" % cost
		var hotkey := " [%s]" % OS.get_keycode_string(HOTKEYS[a]) if HOTKEYS.has(a) else ""
		b.text = "%s%s   %s\n%s" % [title, hotkey, status, desc]
		b.tooltip_text = desc if blocked == "" else "%s\n(%s)" % [desc, blocked]
		b.disabled = blocked != "" or cost < 0 or Game.gold < cost
