class_name HeroRoster
extends PanelContainer
## Hero roster (H / top-bar button): every living hero with portrait, name, class, level, HP,
## state, carried gold and gear. Clicking a row selects the hero and moves the camera to it.

signal hero_picked(hero: Hero)

const REFRESH := 0.5

var _list: VBoxContainer
var _title: Label
var _timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 12.0
	offset_top = 60.0
	custom_minimum_size = Vector2(430, 0)
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	_title = Hud.make_label("Heroes", 20, Hud.GOLD)
	v.add_child(_title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_list)
	v.add_child(Hud.make_label("Click a hero to select it  ·  H to close", 13, Color(0.6, 0.58, 0.54)))


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta / maxf(Engine.time_scale, 0.001)
	if _timer <= 0.0:
		_timer = REFRESH
		refresh()


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var heroes: Array[Hero] = []
	for n in get_tree().get_nodes_in_group("heroes"):
		heroes.append(n as Hero)
	heroes.sort_custom(func(a: Hero, b: Hero) -> bool: return a.level > b.level)
	_title.text = "Heroes (%d)" % heroes.size()
	for h in heroes:
		_list.add_child(_row(h))
	if heroes.is_empty():
		_list.add_child(Hud.make_label("No heroes yet.", 15))


func _row(h: Hero) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(410, 58)
	b.pressed.connect(func() -> void:
		if is_instance_valid(h):
			hero_picked.emit(h))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.offset_right = -4
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var pic := TextureRect.new()
	pic.texture = SelectionPanel.portrait(h.hero_class, h.placeholder)
	pic.custom_minimum_size = Vector2(44, 50)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var top := Hud.make_label("%s  ·  %s  ·  Lv %d  ·  HP %d/%d  ·  %dg" % [
		h.hero_name, h.class_label(), h.level, int(ceilf(h.hp)), int(h.max_hp), int(h.gold)], 14, Hud.GOLD)
	col.add_child(top)
	col.add_child(Hud.make_label(h.status_text(), 12, Color(0.78, 0.76, 0.72)))
	col.add_child(Hud.make_label(h.gear_text().replace("\n", "  ·  "), 11, Color(0.6, 0.58, 0.54)))
	return b
