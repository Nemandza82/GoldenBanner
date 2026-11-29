extends Control
## Campaign menu: Continue Campaign (most recent profile -> world map), New Campaign (name +
## slot, confirmation before replacing a profile) and Load Campaign (list of profiles).
## Profiles live in Campaign (user://campaign_<slot>.cfg).

const BG := "res://assets/ui/menu/menu_bg.png"
const CARD_WIDTH := 600.0

var _box: VBoxContainer
var _new_name: LineEdit
var _new_slot: int = 1
var _slot_buttons: Array[Button] = []
var _slot_warning: Label


func _ready() -> void:
	theme = UiTheme.make()
	UiScale.fit_control(self)
	add_child(UiTheme.background(BG, 0.55))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_box.custom_minimum_size.x = CARD_WIDTH
	card.add_child(_box)
	# Test hook: --ui-campaign=new|load|confirm opens that page.
	match str(Session.ui_args.get("ui-campaign", "")):
		"new": _show_new()
		"load": _show_load()
		"confirm":
			_show_new()
			_show_confirm(maxi(1, Campaign.last_slot()), "New Kingdom")
		_: _show_main()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		Session.go_main_menu()


func _clear(title: String) -> void:
	for c in _box.get_children():
		c.queue_free()
	var t := UiTheme.label(title, 40, UiTheme.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(t)
	var d := UiTheme.divider(400)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(d)


func _centered(text: String, size: int, color: Color) -> Label:
	var l := UiTheme.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = CARD_WIDTH - 40.0
	_box.add_child(l)
	return l


func _big_button(text: String, action: Callable) -> Button:
	var b := UiTheme.button(text, 24, Vector2(340, 54))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	_box.add_child(b)
	return b


func _buttons_row(items: Array) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for it: Array in items:
		var b := UiTheme.button(str(it[0]), 20, Vector2(190, 50))
		b.pressed.connect(it[1] as Callable)
		row.add_child(b)
	_box.add_child(row)


func _summary(p: Dictionary) -> String:
	return "Realms freed %d/%d  ·  Last played %s" % [int(p["done"]), int(p["total"]),
		Campaign.format_time(int(p["last_played"]))]


func _existing() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in Campaign.list_profiles():
		if bool(p["exists"]):
			out.append(p)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["last_played"]) > int(b["last_played"]))
	return out


# --- Main page ------------------------------------------------------------------------------

func _show_main() -> void:
	_clear("CAMPAIGN")
	var last := Campaign.last_slot()
	var cont := _big_button("Continue Campaign", func() -> void:
		Campaign.select_profile(last)
		Session.go_world_map())
	cont.disabled = last == 0
	if last > 0:
		var p: Dictionary = Campaign.list_profiles()[last - 1]
		_centered(str(p["name"]), 20, UiTheme.GOLD_BRIGHT)
		_centered(_summary(p), 15, UiTheme.MUTED)
	else:
		_centered("No campaign yet: start a new one.", 15, UiTheme.MUTED)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	_box.add_child(gap)
	_big_button("New Campaign", _show_new)
	var load_b := _big_button("Load Campaign", _show_load)
	load_b.disabled = _existing().is_empty()
	_big_button("Back", Session.go_main_menu)


# --- New campaign ---------------------------------------------------------------------------

func _show_new() -> void:
	_clear("NEW CAMPAIGN")
	var profiles := Campaign.list_profiles()
	_new_slot = Campaign.free_slot()
	if _new_slot == 0:
		# All slots taken: suggest the one played longest ago.
		var oldest: Dictionary = profiles[0]
		for p in profiles:
			if int(p["last_played"]) < int(oldest["last_played"]):
				oldest = p
		_new_slot = int(oldest["slot"])
	_centered("NAME OF YOUR KINGDOM", 14, Color(0.75, 0.6, 0.45))
	_new_name = LineEdit.new()
	_new_name.text = "Kingdom %d" % _new_slot
	_new_name.max_length = 24
	_new_name.custom_minimum_size = Vector2(360, 46)
	_new_name.add_theme_font_size_override("font_size", 22)
	_new_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_new_name.text_submitted.connect(func(_t: String) -> void: _on_create())
	_box.add_child(_new_name)
	_centered("SLOT", 14, Color(0.75, 0.6, 0.45))
	var slots := GridContainer.new()
	slots.columns = 1
	slots.add_theme_constant_override("v_separation", 6)
	slots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(slots)
	_slot_buttons.clear()
	for p in profiles:
		var s := int(p["slot"])
		var text := "%d.  %s" % [s, ("%s  (%d/%d)" % [p["name"], int(p["done"]), int(p["total"])]) if bool(p["exists"]) else "Empty slot"]
		var b := UiTheme.button(text, 17, Vector2(400, 38))
		b.toggle_mode = true
		b.pressed.connect(func() -> void:
			_new_slot = s
			_refresh_slots())
		slots.add_child(b)
		_slot_buttons.append(b)
	_slot_warning = _centered("", 15, Color(0.9, 0.5, 0.4))
	_refresh_slots()
	_buttons_row([["Cancel", _show_main], ["Start Campaign", _on_create]])
	_new_name.grab_focus.call_deferred()
	_new_name.select_all.call_deferred()


func _refresh_slots() -> void:
	for i in _slot_buttons.size():
		_slot_buttons[i].set_pressed_no_signal(i + 1 == _new_slot)
	var p: Dictionary = Campaign.list_profiles()[_new_slot - 1]
	_slot_warning.text = ("This replaces \"%s\" (Realms freed %d/%d)." % [p["name"], int(p["done"]), int(p["total"])]) \
		if bool(p["exists"]) else ""


func _on_create() -> void:
	var profile_name := _new_name.text.strip_edges()
	if profile_name == "":
		profile_name = "Kingdom %d" % _new_slot
	if Campaign.profile_exists(_new_slot):
		_show_confirm(_new_slot, profile_name)
		return
	_create(_new_slot, profile_name)


func _show_confirm(slot: int, profile_name: String) -> void:
	var p: Dictionary = Campaign.list_profiles()[slot - 1]
	_clear("REPLACE CAMPAIGN?")
	_centered("Slot %d holds \"%s\"" % [slot, p["name"]], 20, UiTheme.GOLD_BRIGHT)
	_centered(_summary(p), 15, UiTheme.MUTED)
	_centered("Starting \"%s\" here erases that campaign for good." % profile_name, 17, Color(0.9, 0.5, 0.4))
	_buttons_row([["Cancel", _show_new], ["Replace", _create.bind(slot, profile_name)]])


func _create(slot: int, profile_name: String) -> void:
	Campaign.create_profile(slot, profile_name)
	Session.node_id = ""
	Session.go_world_map()


# --- Load -----------------------------------------------------------------------------------

func _show_load() -> void:
	_clear("LOAD CAMPAIGN")
	var list := _existing()
	if list.is_empty():
		_centered("No saved campaigns.", 17, UiTheme.MUTED)
	for p in list:
		var row := PanelContainer.new()
		var style := UiTheme.panel_box()
		style.bg_color = Color(0.1, 0.09, 0.075, 0.95)
		style.shadow_size = 0
		style.set_content_margin_all(10)
		row.add_theme_stylebox_override("panel", style)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		row.add_child(h)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		h.add_child(v)
		var current := "  (current)" if int(p["slot"]) == Campaign.last_slot() else ""
		v.add_child(UiTheme.label(str(p["name"]) + current, 21, UiTheme.GOLD_BRIGHT))
		v.add_child(UiTheme.label(_summary(p), 15, UiTheme.MUTED))
		var b := UiTheme.button("Load", 19, Vector2(110, 44))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var s := int(p["slot"])
		b.pressed.connect(func() -> void:
			Campaign.select_profile(s)
			Session.node_id = ""
			Session.go_world_map())
		h.add_child(b)
		_box.add_child(row)
	_buttons_row([["Back", _show_main]])
