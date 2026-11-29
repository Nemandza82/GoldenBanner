extends Control
## Random map setup: size, difficulty and seed, then Start (Session.start_random).
## Everything is unlocked on a random map; the settings are kept for the next visit.

const BG := "res://assets/ui/menu/menu_bg.png"
const SIZE_LABELS := {"S": "Small", "M": "Medium", "L": "Large", "XL": "Huge"}

var _settings: Dictionary = {}
var _size_buttons: Dictionary = {}
var _diff_buttons: Array[Button] = []
var _diff_blurb: Label
var _size_info: Label
var _seed_edit: LineEdit
## Land: "classic" (old generator) or a zone template ("" = any of this size).
var _land_row: HBoxContainer
var _land_info: Label


func _ready() -> void:
	theme = UiTheme.make()
	UiScale.fit_control(self)
	add_child(UiTheme.background(BG, 0.55))
	_settings = Session.random_settings.duplicate()
	# First visit: the zone generator ("Regions"); Classic stays one click away.
	if not _settings.has("template"):
		_settings["generator"] = "zones"
		_settings["template"] = ""
	if int(_settings.get("seed", -1)) < 0:
		_settings["seed"] = Session.new_seed()

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size.x = 640
	card.add_child(v)
	var title := UiTheme.label("RANDOM MAP", 42, UiTheme.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UiTheme.label("A new land every time. All buildings and heroes are available.
Goal: find and destroy every monster lair before they overrun your castle.", 16, UiTheme.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var d := UiTheme.divider(420)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)

	# Size
	v.add_child(_caption("MAP SIZE"))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 8)
	sizes.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(sizes)
	for id: String in Session.SIZE_ORDER:
		var b := _toggle("%s  ·  %s" % [id, SIZE_LABELS[id]], Vector2(150, 44))
		b.pressed.connect(_choose_size.bind(id))
		sizes.add_child(b)
		_size_buttons[id] = b
	_size_info = UiTheme.label("", 15, UiTheme.MUTED)
	_size_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_size_info)

	# Land (generator / zone template; docs/MAPGEN-PLAN.md)
	v.add_child(_caption("LAND"))
	_land_row = HBoxContainer.new()
	_land_row.add_theme_constant_override("separation", 8)
	_land_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_land_row)
	_land_info = UiTheme.label("", 15, UiTheme.MUTED)
	_land_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_land_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_land_info)

	# Difficulty
	v.add_child(_caption("DIFFICULTY"))
	var diffs := HBoxContainer.new()
	diffs.add_theme_constant_override("separation", 8)
	diffs.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(diffs)
	for i in Difficulty.NAMES.size():
		var b := _toggle(Difficulty.NAMES[i], Vector2(118, 44))
		b.pressed.connect(_choose_difficulty.bind(i))
		diffs.add_child(b)
		_diff_buttons.append(b)
	_diff_blurb = UiTheme.label("", 15, UiTheme.MUTED)
	_diff_blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_diff_blurb)

	# Seed
	v.add_child(_caption("SEED"))
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	seed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(seed_row)
	_seed_edit = LineEdit.new()
	_seed_edit.custom_minimum_size = Vector2(240, 44)
	_seed_edit.add_theme_font_size_override("font_size", 20)
	_seed_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_edit.max_length = 10
	_seed_edit.tooltip_text = "The same seed, size and difficulty always make the same map."
	_seed_edit.text_changed.connect(_on_seed_text)
	seed_row.add_child(_seed_edit)
	var rnd := UiTheme.button("Random", 18, Vector2(120, 44))
	rnd.tooltip_text = "Roll a new seed"
	rnd.pressed.connect(func() -> void:
		_settings["seed"] = Session.new_seed()
		_refresh())
	seed_row.add_child(rnd)
	var copy := UiTheme.button("Copy", 18, Vector2(100, 44))
	copy.tooltip_text = "Copy the seed to the clipboard"
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(str(_settings["seed"])))
	seed_row.add_child(copy)

	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	v.add_child(gap)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	v.add_child(buttons)
	var back := UiTheme.button("Back", 20, Vector2(160, 52))
	back.pressed.connect(Session.go_main_menu)
	buttons.add_child(back)
	var start := UiTheme.button("Start", 24, Vector2(240, 52))
	start.pressed.connect(_on_start)
	buttons.add_child(start)
	_refresh()
	# Test hooks: --ui-size=XL --ui-difficulty=hard --ui-play (press Start).
	if Session.ui_args.has("ui-size"):
		_choose_size(str(Session.ui_args["ui-size"]).to_upper())
	if Session.ui_args.has("ui-difficulty"):
		_choose_difficulty(Difficulty.parse(str(Session.ui_args["ui-difficulty"])))
	if Session.ui_args.has("ui-play"):
		get_tree().create_timer(1.0).timeout.connect(_on_start)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		Session.go_main_menu()


func _caption(text: String) -> Label:
	var l := UiTheme.label(text, 14, Color(0.75, 0.6, 0.45))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _toggle(text: String, min_size: Vector2) -> Button:
	var b := UiTheme.button(text, 17, min_size)
	b.toggle_mode = true
	return b


func _choose_size(id: String) -> void:
	if Session.SIZES.has(id):
		_settings["size"] = id
	_refresh()


func _choose_difficulty(level: int) -> void:
	_settings["difficulty"] = clampi(level, 0, Difficulty.NAMES.size() - 1)
	_refresh()


func _on_seed_text(text: String) -> void:
	var digits := ""
	for ch in text:
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits != text:
		var caret := _seed_edit.caret_column
		_seed_edit.text = digits
		_seed_edit.caret_column = mini(caret, digits.length())
	if digits != "":
		_settings["seed"] = int(digits)


func _refresh() -> void:
	var size_id := str(_settings.get("size", "M"))
	for id: String in _size_buttons:
		(_size_buttons[id] as Button).set_pressed_no_signal(id == size_id)
	var dims: Vector2 = Session.SIZES[size_id]
	_size_info.text = "%s map  ·  %d × %d" % [SIZE_LABELS[size_id], int(dims.x), int(dims.y)]
	_refresh_land(size_id)
	var level := int(_settings.get("difficulty", Difficulty.NORMAL))
	for i in _diff_buttons.size():
		_diff_buttons[i].set_pressed_no_signal(i == level)
	_diff_blurb.text = Difficulty.BLURBS[level]
	var seed_text := str(int(_settings.get("seed", 0)))
	if _seed_edit.text != seed_text:
		_seed_edit.text = seed_text


## Land buttons for this size: "Regions" (any zone template), each template, "Classic".
func _refresh_land(size_id: String) -> void:
	for c in _land_row.get_children():
		c.queue_free()
	var ids := ZoneTemplate.for_size(size_id)
	var gen := str(_settings.get("generator", "zones"))
	var tid := str(_settings.get("template", ""))
	if tid != "" and not ids.has(tid):
		tid = ""
		_settings["template"] = ""
	var opts: Array = [["zones", "", "Regions", "Lands walled by forests and rivers, guarded passes, treasure. A different layout every seed."]]
	for id in ids:
		var tpl := ZoneTemplate.load_template(id)
		opts.append(["zones", id, str(tpl.get("name", id)), str(tpl.get("description", ""))])
	opts.append(["classic", "", "Classic", "The old open land: lairs around the castle, no regions."])
	for o: Array in opts:
		var b := _toggle(str(o[2]), Vector2(140, 40))
		b.set_pressed_no_signal(gen == o[0] and (o[0] == "classic" or tid == o[1]))
		if b.button_pressed:
			_land_info.text = str(o[3])
		b.pressed.connect(func() -> void:
			_settings["generator"] = o[0]
			_settings["template"] = o[1]
			_refresh())
		_land_row.add_child(b)


func _on_start() -> void:
	if _seed_edit.text == "":
		_settings["seed"] = Session.new_seed()
	Session.start_random(_settings)
