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
const HOTKEYS := {"recruit": KEY_R, "recruit_alt": KEY_T, "upgrade": KEY_U, "bounty": KEY_B,
	"cancel_build": KEY_DELETE, "cancel_upgrade": KEY_DELETE}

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
## The Blacksmith's items (Config.gear_shop_lines), scrolling past SHOP_MAX_H px.
var _shop: Control
var _shop_key: String = ""
const SHOP_MAX_H := 300.0
## Hero XP toward the next level (thin bar under the HP bar).
var _xp_back: ColorRect
var _xp_fill: ColorRect
var _stepper: HBoxContainer
var _reward_label: Label
var _actions_box: VBoxContainer
## action id -> Button
var _buttons: Dictionary = {}
var _timer: float = 0.0
## "Inside (n)": heroes resting/drinking in the selected building; click one to select it.
var _inside_box: VBoxContainer
var _inside_title: Label
## Hero instance ids shown in the list, in order (rebuilt when it changes).
var _inside_ids: Array[int] = []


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

	_xp_back = ColorRect.new()
	_xp_back.color = Color(0.12, 0.11, 0.1)
	_xp_back.custom_minimum_size = Vector2(0, 5)
	v.add_child(_xp_back)
	_xp_fill = ColorRect.new()
	_xp_fill.color = Color(0.85, 0.7, 0.3)
	_xp_back.add_child(_xp_fill)

	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.custom_minimum_size = Vector2(276, 0)
	_info.add_theme_font_size_override("normal_font_size", 15)
	_info.add_theme_color_override("default_color", Hud.TEXT)
	v.add_child(_info)
	_shop = VBoxContainer.new()
	_shop.visible = false
	v.add_child(_shop)

	_inside_box = VBoxContainer.new()
	_inside_box.add_theme_constant_override("separation", 3)
	_inside_box.visible = false
	v.add_child(_inside_box)
	_inside_title = Hud.make_label("", 15, MUTED)
	_inside_box.add_child(_inside_title)

	_stepper = HBoxContainer.new()
	_stepper.add_theme_constant_override("separation", 6)
	v.add_child(_stepper)
	var lbl := Hud.make_label("Add:", 15, MUTED)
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


## The actions shown for e (same filter as the buttons).
func _shown_actions(e: Entity) -> Array[String]:
	var out: Array[String] = []
	for a in e.actions():
		out.append(a)
	return out


func select(e: Entity) -> void:
	# (A freed target compares equal to null: never ask a null entity for its actions.)
	if e != null and is_instance_valid(target) and e == target and visible:
		var have: Array[String] = []
		for k: String in _buttons:
			have.append(k)
		if have == _shown_actions(e):
			return
		visible = false  # actions changed: rebuild below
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


## Portrait of a unit kind (assets/ui/portrait_<kind>.png), else its stand-in's, else none.
static func portrait(kind: String, ph: Dictionary = {}) -> Texture2D:
	for k: String in [kind, ph.get("art", "")]:
		var path := "res://assets/ui/portrait_%s.png" % k
		if k != "" and ResourceLoader.exists(path):
			return load(path)
	return null


func _portrait_for(e: Entity) -> Texture2D:
	if e is Hero:
		return (e as Hero).portrait_texture()
	if e is Monster:
		return portrait((e as Monster).enemy_kind, (e as Monster).placeholder)
	if e is Worker:
		return portrait("worker", (e as Worker).placeholder)
	if e is Building:
		return (e as Building).sprite.texture
	return FLAG_TEX


## Castle: its workers as clickable rows (click selects the worker).
var _workers_box: VBoxContainer
var _worker_ids: Array[int] = []


func _refresh_workers(e: Entity) -> void:
	if _workers_box == null:
		_workers_box = VBoxContainer.new()
		_workers_box.add_theme_constant_override("separation", 2)
		_inside_box.get_parent().add_child(_workers_box)
		_inside_box.get_parent().move_child(_workers_box, _inside_box.get_index() + 1)
	var list: Array[Worker] = []
	if e is Building and (e as Building).kind == "castle":
		for n in get_tree().get_nodes_in_group("workers"):
			list.append(n as Worker)
	_workers_box.visible = not list.is_empty()
	var ids: Array[int] = []
	for w in list:
		ids.append(w.get_instance_id())
	if ids != _worker_ids:
		_worker_ids = ids
		for c in _workers_box.get_children():
			c.queue_free()
		for w in list:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 13)
			b.custom_minimum_size = Vector2(276, 0)
			b.pressed.connect(func() -> void:
				if is_instance_valid(w):
					Game.selected = w)
			b.set_meta("worker", w)
			_workers_box.add_child(b)
	for c in _workers_box.get_children():
		var w: Variant = c.get_meta("worker", null)
		if is_instance_valid(w):
			(c as Button).text = "Worker  ·  HP %s  ·  %s" % [w.hp_text().replace(" ", ""), w.status_text()]


func _refresh_inside(e: Entity) -> void:
	var heroes: Array[Hero] = []
	if e is Building and Game.kingdom != null:
		heroes = Game.kingdom.heroes_inside(e as Building)
	_inside_box.visible = not heroes.is_empty()
	if heroes.is_empty():
		return
	_inside_title.text = "Inside (%d)" % heroes.size()
	var ids: Array[int] = []
	for h in heroes:
		ids.append(h.get_instance_id())
	if ids != _inside_ids:
		_inside_ids = ids
		for c in _inside_box.get_children():
			if c != _inside_title:
				c.queue_free()
		for h in heroes:
			_inside_box.add_child(_inside_entry(h))
	var i := 0
	for c in _inside_box.get_children():
		if c == _inside_title or c.is_queued_for_deletion():
			continue
		if i < heroes.size():
			_update_entry(c as Button, heroes[i])
		i += 1


## One clickable row: portrait, "Name  ·  Class", an HP bar and the status line.
func _inside_entry(h: Hero) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(276, 46)
	b.pressed.connect(func() -> void:
		if is_instance_valid(h):
			Game.selected = h)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.offset_right = -4
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var pic := TextureRect.new()
	pic.texture = h.portrait_texture()
	pic.custom_minimum_size = Vector2(36, 40)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var name_l := Hud.make_label("", 14, Hud.GOLD)
	name_l.name = "Name"
	col.add_child(name_l)
	var bar := ColorRect.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(0, 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	var st := Hud.make_label("", 12, MUTED)
	st.name = "Status"
	col.add_child(st)
	return b


func _update_entry(b: Button, h: Hero) -> void:
	if not is_instance_valid(h):
		return
	var col := b.get_child(0).get_child(1)
	(col.get_node("Name") as Label).text = "%s  ·  %s  ·  HP %s" % [h.hero_name, h.class_label(), h.hp_text().replace(" ", "")]
	var frac := clampf(h.hp / h.max_hp, 0.0, 1.0)
	var bar := col.get_node("Bar") as ColorRect
	bar.color = Color(0.75, 0.2, 0.15).lerp(Color(0.35, 0.72, 0.3), frac)
	bar.custom_minimum_size.x = 200.0 * frac
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	(col.get_node("Status") as Label).text = h.status_text()


## The Blacksmith's item list (Config.gear_shop_lines), built anew only when its level changes (a
## scroll position survives the per-frame refresh).
## Heroes and monsters get the framed card (assets/ui/card_frame_9slice.png, 14 px corners);
## buildings keep the plain panel.
var _card_style: StyleBoxTexture = null


func _frame_for(e: Entity) -> void:
	var unit := e is Unit and not e is Worker
	if unit and _card_style == null and ResourceLoader.exists("res://assets/ui/card_frame_9slice.png"):
		_card_style = StyleBoxTexture.new()
		_card_style.texture = load("res://assets/ui/card_frame_9slice.png")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_card_style.set_texture_margin(side, 14.0)
			_card_style.set_content_margin(side, 16.0)
	if unit and _card_style != null:
		add_theme_stylebox_override("panel", _card_style)
	else:
		remove_theme_stylebox_override("panel")


func _refresh_shop(e: Entity) -> void:
	var b := e as Building
	if b == null or b.kind != "blacksmith" or b.constructing:
		_shop.visible = false
		_shop_key = ""
		return
	var level := int(b.stats["gear_tier"])
	var key := str(level)
	_shop.visible = true
	if key == _shop_key:
		return
	_shop_key = key
	for c in _shop.get_children():
		c.queue_free()
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(276, SHOP_MAX_H)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_size_override("normal_font_size", 14)
	rt.add_theme_color_override("default_color", Hud.TEXT)
	rt.text = Config.gear_shop_lines(level)
	sc.add_child(rt)
	_shop.add_child(sc)


func refresh() -> void:
	var e := target
	if not is_instance_valid(e) or not e.is_alive():
		select(null)
		return
	_portrait.texture = _portrait_for(e)
	_title.text = e.display_name()
	_sub.text = e.subtitle()
	_info.text = e.describe()
	_refresh_shop(e)
	_frame_for(e)

	_hp_back.visible = e.show_hp_bar
	if e.show_hp_bar:
		var frac := clampf(e.hp / e.max_hp, 0.0, 1.0)
		var w := _hp_back.size.x - 4.0
		_hp_fill.size = Vector2(maxf(0.0, w * frac), 12)
		_hp_fill.color = Color(0.75, 0.2, 0.15).lerp(Color(0.35, 0.72, 0.3), frac)
		_hp_text.text = e.hp_text()

	# Thin progress bar: hero XP, or a building's training / upgrade progress.
	var prog := -1.0
	if e is Hero:
		prog = (e as Hero).xp_fraction()
	elif e is Building:
		prog = (e as Building).activity_fraction()
	_xp_back.visible = prog >= 0.0
	if prog >= 0.0:
		_xp_fill.size = Vector2(maxf(0.0, _xp_back.size.x * prog), 5)
	_refresh_inside(e)
	_refresh_workers(e)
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
		if a == "recruit" or a == "recruit_alt":
			var rc := bld.recruit_class(a)
			var hero_def: Dictionary = Config.HEROES[rc]
			title = "Recruit %s" % hero_def["name"]
			desc = "%s Trains for %d s." % [hero_def["description"], int(Building.train_time(rc))]
			if bld.order_open():
				desc += "\nThe first order you recruit here stays; the other leaves for this map."
		elif a == "cancel_build" or a == "cancel_upgrade":
			title = "Cancel (+%dg)" % k.cancel_refund(bld)
		elif a == "upgrade":
			if cost < 0:
				title = "Upgrade"
				desc = "This building is fully upgraded."
			else:
				title = "Upgrade to Lv%d" % (bld.level + 1)
				desc = Config.describe_upgrade(bld.kind, bld.level) + "
Takes %d s%s." % [
					int(Config.building_stats(bld.kind, bld.level + 1).get("upgrade_time", 60.0)),
					"; recruiting pauses meanwhile" if bld.recruits() != "" else ""]
				if blocked.begins_with("Locked"):
					desc += "\nUnlocked on later maps."
		var status := blocked if blocked != "" else ("%dg" % cost if Game.gold >= cost else "%dg  Not enough gold" % cost)
		if cost == 0 and blocked == "":
			status = ""
		var hotkey := " [%s]" % OS.get_keycode_string(HOTKEYS[a]) if HOTKEYS.has(a) else ""
		b.text = "%s%s   %s\n%s" % [title, hotkey, status, desc]
		var cost_line := "\nCost: %dg" % cost if cost > 0 else ""
		b.tooltip_text = desc + cost_line if blocked == "" else "%s%s\n(%s)" % [desc, cost_line, blocked]
		b.disabled = blocked != "" or cost < 0 or Game.gold < cost
