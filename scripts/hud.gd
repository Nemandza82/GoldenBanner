class_name Hud
extends CanvasLayer
## Screen UI: top bar (gold, heroes), objective, peaceful-time countdown, toasts, build bar,
## hint line, selection panel, intro card and result screen.
## Emits signals; the world (main.gd) decides what they do.

signal build_pressed(kind: String)
signal flag_pressed
signal begin_pressed
signal pause_pressed
signal restart_pressed
signal next_pressed
signal mode_pressed

const FONT := preload("res://assets/fonts/Alegreya.ttf")
const GOLD := Color(0.9, 0.78, 0.55)
const TEXT := Color(0.86, 0.84, 0.8)
const BORDER := Color(0.42, 0.33, 0.2)
const DEFAULT_HINT := "WASD to move the camera  ·  Click buildings, heroes, wolves or flags for actions"
const TOAST_TIME := 3.5
const MAX_TOASTS := 3

var panel: SelectionPanel
var roster: HeroRoster
var overlay: Control
var _top_bar: PanelContainer
var _build_bar: PanelContainer
var _build_grid: GridContainer
var _gold_label: Label
var _heroes_label: Label
var _objective: Label
var _grace: Label
var _hint: Label
var _toasts: VBoxContainer
var _objectives: PanelContainer
var _objective_box: VBoxContainer
var _banner: PanelContainer
var _banner_title: Label
var _banner_text: Label
var _banner_tween: Tween
## id -> [Button, cost]
var _build_buttons: Dictionary = {}
var _overlay_title: Label
var _overlay_sub: Label
var _overlay_text: Label
var _overlay_extra: HBoxContainer
var _overlay_button: Button
var _mode_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	UiScale.fit_layer(self, root) # [UiScale] bigger UI on big windows (scripts/ui/ui_scale.gd)
	_build_top(root)
	_build_bottom(root)
	panel = SelectionPanel.new()
	root.add_child(panel)
	roster = HeroRoster.new()
	root.add_child(roster)
	_build_overlay(root)
	Game.gold_changed.connect(func(_g: int) -> void: _refresh_build_buttons())
	Game.message.connect(toast)
	show_intro()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY_SPACE and not overlay.visible:
		pause_pressed.emit()
		get_viewport().set_input_as_handled()


static func make_label(text: String, size: int = 17, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 17
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.065, 0.06, 0.92)
	bg.border_color = BORDER
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(10)
	bg.shadow_color = Color(0, 0, 0, 0.5)
	bg.shadow_size = 4
	t.set_stylebox("panel", "PanelContainer", bg)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.13, 0.11, 0.09)
	btn.border_color = BORDER
	btn.set_border_width_all(2)
	btn.set_corner_radius_all(3)
	btn.set_content_margin_all(7)
	var hover := btn.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.17, 0.11)
	hover.border_color = GOLD
	var pressed := btn.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.3, 0.22, 0.12)
	pressed.border_color = GOLD
	var disabled := btn.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.09, 0.085, 0.08)
	disabled.border_color = Color(0.25, 0.22, 0.18)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", GOLD)
	t.set_color("font_hover_color", "Button", Color(1, 0.9, 0.65))
	t.set_color("font_pressed_color", "Button", Color(1, 0.9, 0.65))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.46, 0.4))
	# Greyed icons on unavailable (e.g. castle-locked) buttons.
	t.set_color("icon_disabled_color", "Button", Color(0.35, 0.35, 0.35, 0.8))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color.BLACK)
	t.set_constant("outline_size", "Label", 4)
	return t


func _icon(path: String, h: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(h, h)
	return r


func _centered_label(root: Control, y: float, size: int, color: Color) -> Label:
	var l := make_label("", size, color)
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.position = Vector2(-400, y)
	l.size = Vector2(800, size + 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _build_top(root: Control) -> void:
	var p := PanelContainer.new()
	_top_bar = p
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.position.y = 8
	root.add_child(p)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	p.add_child(box)
	box.add_child(_icon("res://assets/ui/gold.png", 24))
	_gold_label = make_label("", 20, Color(1, 0.86, 0.45))
	_gold_label.custom_minimum_size.x = 110
	box.add_child(_gold_label)
	box.add_child(_icon("res://assets/ui/swords.png", 22))
	_heroes_label = make_label("", 20)
	_heroes_label.custom_minimum_size.x = 120
	box.add_child(_heroes_label)
	var rb := Button.new()
	rb.text = "Roster [H]"
	rb.focus_mode = Control.FOCUS_NONE
	rb.add_theme_font_size_override("font_size", 15)
	rb.pressed.connect(func() -> void: roster.toggle())
	box.add_child(rb)

	_objective = _centered_label(root, 58, 15, Color(0.86, 0.85, 0.9))
	_grace = _centered_label(root, 80, 16, Color(0.55, 0.9, 0.55))
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toasts.position = Vector2(-400, 104)
	_toasts.size = Vector2(800, 0)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)
	# Quest objectives (Scenario), top-left: one line each with its progress.
	_objectives = PanelContainer.new()
	_objectives.position = Vector2(12, 12)
	_objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objectives.visible = false
	root.add_child(_objectives)
	_objective_box = VBoxContainer.new()
	_objective_box.add_theme_constant_override("separation", 2)
	_objectives.add_child(_objective_box)
	# Narrator banner (Reeve Aldwin), upper middle.
	_banner = PanelContainer.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.position.y = 150
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	root.add_child(_banner)
	var bv := VBoxContainer.new()
	_banner.add_child(bv)
	_banner_title = make_label("", 15, Color(0.85, 0.7, 0.45))
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(_banner_title)
	_banner_text = make_label("", 22, Color(1.0, 0.9, 0.65))
	_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_text.custom_minimum_size = Vector2(640, 0)
	bv.add_child(_banner_text)


func _build_bottom(root: Control) -> void:
	# Bottom-left, so the selection panel (bottom-right) never covers it.
	var p := PanelContainer.new()
	_build_bar = p
	p.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_horizontal = Control.GROW_DIRECTION_END
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 12.0
	p.offset_right = 12.0
	p.offset_top = -12.0
	p.offset_bottom = -12.0
	root.add_child(p)
	# A grid that wraps into more rows when the buildings don't fit beside the selection panel
	# (_layout_build_bar picks the columns from the window width).
	var box := GridContainer.new()
	box.add_theme_constant_override("h_separation", 8)
	box.add_theme_constant_override("v_separation", 6)
	_build_grid = box
	p.add_child(box)
	var hotkey := 1
	for kind in Game.unlocked_buildings():
		var b := _bar_button(box, "")
		b.icon = Building.texture_for(kind)  # own art, or the stand-in until it exists
		b.pressed.connect(func() -> void: build_pressed.emit(kind))
		var cost: int = Config.BUILDINGS[kind]["cost"]
		# Hotkeys 1-9, then 0 for the tenth; later ones have none.
		var key := str(hotkey % 10) if hotkey <= 10 else ""
		b.set_meta("title", "%s%s" % [Building.label_for(kind), "  [%s]" % key if key != "" else ""])
		_build_buttons[kind] = [b, cost]
		hotkey += 1
	var f := _bar_button(box, "res://assets/ui/bounty_flag.png")
	f.pressed.connect(func() -> void: flag_pressed.emit())
	f.set_meta("title", "Explore Flag  [F]")
	_build_buttons["flag"] = [f, Config.EXPLORE_FLAG_REWARD]
	_refresh_build_buttons()

	_hint = make_label(DEFAULT_HINT, 15)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 18.0
	_hint.offset_right = 918.0
	_hint.offset_top = -112.0
	_hint.offset_bottom = -90.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint)
	_layout_build_bar()
	get_viewport().size_changed.connect(_layout_build_bar)
	p.resized.connect(_place_hint)


## Columns of the build grid: as many as fit left of the selection panel (rows wrap).
func _layout_build_bar() -> void:
	if _build_grid == null:
		return
	var ui_w := get_viewport().get_visible_rect().size.x / maxf(scale.x, 0.01)
	var free := ui_w - 24.0 - (panel.custom_minimum_size.x + 36.0 if panel else 340.0)
	var n := _build_buttons.size()
	var cols := clampi(int((free + 8.0) / (BUILD_BUTTON_W + 8.0)), 1, n)
	# Balance the rows (e.g. 12 buttons in 2 x 6 rather than 11 + 1).
	var rows := ceili(float(n) / cols)
	_build_grid.columns = ceili(float(n) / rows)
	_place_hint()


## The hint line sits just above the build bar, whatever its height.
func _place_hint() -> void:
	if _hint == null or _build_bar == null:
		return
	_hint.offset_bottom = -_build_bar.size.y - 16.0
	_hint.offset_top = _hint.offset_bottom - 22.0


const BUILD_BUTTON_W := 128.0


func _bar_button(box: Container, icon_path: String) -> Button:
	var b := Button.new()
	if icon_path != "":
		b.icon = load(icon_path)
	b.expand_icon = true
	b.custom_minimum_size = Vector2(BUILD_BUTTON_W, 62)
	b.add_theme_constant_override("icon_max_width", 34)
	b.add_theme_font_size_override("font_size", 13)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	box.add_child(b)
	return b


func _refresh_build_buttons() -> void:
	for id: String in _build_buttons:
		var entry: Array = _build_buttons[id]
		var b: Button = entry[0]
		var cost: int = entry[1]
		var blocked := ""
		if Config.BUILDINGS.has(id) and Game.kingdom != null:
			cost = Game.kingdom.building_cost(id)
			blocked = Game.kingdom.build_blocked(id)
		var locked := blocked.begins_with("Requires") or blocked.begins_with("Locked")
		b.text = "%s\n%s" % [b.get_meta("title"), (("[locked] " if locked else "") + blocked) if blocked != "" else "%dg" % cost]
		b.disabled = blocked != "" or Game.gold < cost
		var desc: String = Config.BUILDINGS[id]["description"] if Config.BUILDINGS.has(id) \
				else "Click the map to plant a flag: the first hero to reach it earns the reward and reveals the land."
		var reason := blocked if blocked != "" else ("Not enough gold" if b.disabled else "")
		b.tooltip_text = desc + ("\n(%s)" % reason if reason != "" else "")


func _build_overlay(root: Control) -> void:
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0.02, 0.02, 0.02, 0.78)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size.x = 620
	card.add_child(v)
	_overlay_title = make_label("", 46, GOLD)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_overlay_title)
	_overlay_sub = make_label("", 20, Color(0.78, 0.62, 0.45))
	_overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_overlay_sub)
	_overlay_text = make_label("", 17)
	_overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_overlay_text)
	_overlay_extra = HBoxContainer.new()
	_overlay_extra.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_extra.add_theme_constant_override("separation", 26)
	v.add_child(_overlay_extra)
	_overlay_button = Button.new()
	_overlay_button.custom_minimum_size = Vector2(220, 50)
	_overlay_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overlay_button.add_theme_font_size_override("font_size", 22)
	_overlay_button.focus_mode = Control.FOCUS_NONE
	_overlay_button.pressed.connect(_on_overlay_button)
	v.add_child(_overlay_button)
	# Intro only: switch between the campaign and a skirmish (random map, all unlocked).
	_mode_button = Button.new()
	_mode_button.custom_minimum_size = Vector2(220, 34)
	_mode_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_mode_button.add_theme_font_size_override("font_size", 16)
	_mode_button.focus_mode = Control.FOCUS_NONE
	_mode_button.pressed.connect(func() -> void: mode_pressed.emit())
	v.add_child(_mode_button)


func _intro_item(texture_path: String, caption: String, text: String) -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 170
	var img := _icon(texture_path, 72)
	v.add_child(img)
	var c := make_label(caption, 13, Color(0.75, 0.6, 0.45))
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	var t := make_label(text, 16, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_overlay_extra.add_child(v)


## Intro card: what the map is about, its objective, what it introduces and the controls.
func show_intro() -> void:
	overlay.visible = true
	_overlay_title.text = _map_name().to_upper()
	var where := Session.intro_tag() # [Session] e.g. "Campaign · Difficulty: Easy"
	_overlay_sub.text = "%s  ·  %s" % [where, _objective_text()]
	_overlay_text.text = (str(Game.map_value("description", "")) + "\n\nYou never command your heroes. Build guilds, hire heroes and post "
		+ "rewards: bounties on wolves and dens, explore flags on unknown land. Heroes decide for themselves "
		+ "what is worth their while.\n\nWASD / arrows: camera   ·   Left click: select   ·   "
		+ "Right click / Esc: cancel   ·   Space: pause")
	for c in _overlay_extra.get_children():
		c.queue_free()
	for item: Dictionary in Game.map_value("new", []):
		_intro_item(item["icon"], item["caption"], item["text"])
	_overlay_button.text = "Begin"
	_mode_button.visible = true
	_mode_button.text = "Back to Campaign" if Game.skirmish else "Random Map (Skirmish)"


## has_next: a later campaign map exists (victory then offers "Next Map").
func show_result(won: bool, text: String, has_next: bool) -> void:
	overlay.visible = true
	_grace.text = ""
	var st := Game.stats
	text += "\n\nTime %d:%02d   ·   Monsters slain %d   ·   Heroes recruited %d, lost %d   ·   Gold earned %d" % [
		int(Game.elapsed) / 60, int(Game.elapsed) % 60, int(st.get("monsters_killed", 0)),
		int(st.get("recruited", 0)), int(st.get("hero_deaths", 0)),
		int(st.get("income", 0)) + int(st.get("taxes", 0))]
	_overlay_title.text = "VICTORY!" if won else "DEFEAT"
	_overlay_title.add_theme_color_override("font_color", GOLD if won else Color(0.9, 0.32, 0.27))
	_overlay_sub.text = _map_name()
	var fallen: Array = st.get("fallen", [])
	if not fallen.is_empty():
		text += "\n\nThe fallen:"
		# Highest level first, at most CHRONICLE_RESULT_SHOW lines (+ how many more).
		var shown := Campaign.sort_fallen(fallen)
		var more := maxi(0, shown.size() - Config.CHRONICLE_RESULT_SHOW)
		for f: Dictionary in shown.slice(0, Config.CHRONICLE_RESULT_SHOW):
			text += "\n%s the %s, level %d, %d kills (fell at %d:%02d)" % [
				f["name"], f["class"], int(f["level"]), int(f["kills"]), int(f["time"]) / 60, int(f["time"]) % 60]
		if more > 0:
			text += "\n...and %d more" % more
	_overlay_text.text = text
	for c in _overlay_extra.get_children():
		c.queue_free()
	_mode_button.visible = false
	if won:
		_overlay_button.text = "Next Map" if has_next else "Play Again"
	else:
		_overlay_button.text = "Try Again"


func _on_overlay_button() -> void:
	overlay.visible = false
	match _overlay_button.text:
		"Begin": begin_pressed.emit()
		"Next Map": next_pressed.emit()
		_: restart_pressed.emit()


func _map_name() -> String:
	return str(Game.map_value("name", "Unknown Land"))


func _objective_text() -> String:
	return str(Game.map_value("objective", Config.OBJECTIVE))


## How far (screen px) the camera may pan past each map edge so nothing stays hidden under
## the UI: x = left, y = top, z = right (selection panel), w = bottom (build bar + hint).
func ui_margins() -> Vector4:
	var top := _top_bar.position.y + _top_bar.size.y + 8.0 if _top_bar else 60.0
	var bottom := _build_bar.size.y + 12.0 + 30.0 if _build_bar else 90.0
	var right := panel.custom_minimum_size.x + 24.0 if panel else 310.0
	return Vector4(60.0, round(top), round(right), round(bottom)) * scale.x # [UiScale] screen px


func toast(text: String) -> void:
	if text == "":
		return
	var l := make_label(text, 19)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toasts.add_child(l)
	while _toasts.get_child_count() > MAX_TOASTS:
		_toasts.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(TOAST_TIME)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


## Quest objectives: lines of [text, state ("open"/"done"/"failed"), progress text].
func set_objectives(lines: Array) -> void:
	_objectives.visible = not lines.is_empty()
	while _objective_box.get_child_count() < lines.size() + 1:
		_objective_box.add_child(make_label("", 15))
	(_objective_box.get_child(0) as Label).text = "Objectives"
	(_objective_box.get_child(0) as Label).add_theme_color_override("font_color", Color(0.9, 0.78, 0.55))
	for i in _objective_box.get_child_count() - 1:
		var l := _objective_box.get_child(i + 1) as Label
		if i >= lines.size():
			l.visible = false
			continue
		var ln: Array = lines[i]
		var mark := "[x]" if ln[1] == "done" else ("[!]" if ln[1] == "failed" else "[ ]")
		l.visible = true
		l.text = "%s %s%s" % [mark, ln[0], ("  " + str(ln[2])) if str(ln[2]) != "" else ""]
		l.add_theme_color_override("font_color", Color(0.6, 0.85, 0.55) if ln[1] == "done" else (Color(0.9, 0.4, 0.35) if ln[1] == "failed" else TEXT))


## A narrator card: title (speaker) and text, fades after a few seconds.
func banner(text: String, title: String = "") -> void:
	_banner_title.text = title
	_banner_text.text = text
	_banner.visible = true
	_banner.modulate.a = 1.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_interval(6.0 + text.length() * 0.03)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.8)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)


func set_hint(text: String) -> void:
	_hint.text = text if text != "" else DEFAULT_HINT


## The standard wave clock (every map): "Peace: 1:45" before the first wave, "RAID!" while
## raiders are in the field, "Next raid in 0:30" between waves.
func _raid_clock() -> String:
	var k := Game.kingdom
	if k == null:
		return ""
	var left := k.seconds_to_raid()
	if left == INF:
		return ""
	var clock := "%d:%02d" % [int(left) / 60, int(left) % 60]
	if k._arrival_at > Game.elapsed:
		return "Raid reaches the town in %s" % clock
	if k.raid_active():
		return "RAID!  ·  next in %s" % clock
	if k._raids_sent == 0:
		return "Peace: %s  ·  Build your kingdom!" % clock
	return "Next raid in %s" % clock


func refresh(heroes: int, capacity: int, dens_left: int, dens_found: int) -> void:
	_refresh_build_buttons()
	_gold_label.text = "Gold: %d" % Game.gold
	_heroes_label.text = "Heroes: %d/%d" % [heroes, capacity]
	# Maps with quest objectives list them in the Objectives panel: the top line shows only the
	# map's name (the old "destroy all lairs (N left)" text contradicted the real goals).
	var k: Kingdom = Game.kingdom
	if k != null and k.scenario != null and k.scenario.has_objectives():
		_objective.text = _map_name()
	else:
		_objective.text = "%s  ·  %s  (%d left, %d found)" % [_map_name(), _objective_text(), dens_left, dens_found]
	_grace.text = "" if overlay.visible else _raid_clock()
