extends Control
## Campaign world map: the painted map with the locations of data/campaign.json (Campaign)
## joined by paths. Locked locations are dimmed with a lock, conquered ones fly a golden banner.
## Clicking a location opens its card: status and best result, description, objective, what is
## new, enemies (portraits), map size and castle level, how-to-play tips; the
## details scroll, Play stays pinned at the bottom with the "Chronicle of the Fallen" link under
## it (an overlay listing the heroes lost on that map, or on all maps). Clicking the location
## again, clicking empty land or Esc closes the card. Play starts the game directly.

const CARD_WIDTH := 370.0
const CAPTION := Color(0.75, 0.6, 0.45)
const SIZE_NAMES := {"S": "Small", "M": "Medium", "L": "Large", "XL": "Huge"}

var _view: _MapView
var _card: PanelContainer
var _card_name: Label
var _card_sub: Label
var _body: VBoxContainer
var _play: Button
var _chron_link: LinkButton
var _chronicle: Control
var _chron_list: VBoxContainer
var _chron_all: CheckButton
var _chron_map: String = ""
var _selected: String = ""
## map id -> enemy kinds met there (from a sample layout; cached).
var _enemy_cache: Dictionary = {}


func _ready() -> void:
	theme = UiTheme.make()
	UiScale.fit_control(self)
	# Test hooks: --ui-progress=<id,id,...> (fake progress, not saved), --ui-progress-path=<cfg>.
	if Session.ui_args.has("ui-progress-path"):
		Campaign.use_progress_path(str(Session.ui_args["ui-progress-path"]))
	if Session.ui_args.has("ui-progress"):
		var ids: Array[String] = []
		for s in str(Session.ui_args["ui-progress"]).split(",", false):
			ids.append(s)
		Campaign.set_test_progress(ids)

	_view = _MapView.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.texture = load(Campaign.world_map_texture_path())
	_view.zoom = clampf(Campaign.map_zoom(), 1.0, _MapView.MAX_ZOOM)
	_view.node_clicked.connect(_on_node_clicked)
	_view.node_activated.connect(func(id: String) -> void:
		_select(id)
		_on_play())
	add_child(_view)
	_build_header()
	_build_card()
	_select(str(Session.ui_args.get("ui-select", "")) if Session.ui_args.has("ui-select") else _initial_node())
	# Once laid out: pan so the selected location is not hidden under the card.
	_focus_selected.call_deferred()
	if Session.ui_args.has("ui-play"):
		get_tree().create_timer(1.0).timeout.connect(_on_play)
	if Session.ui_args.has("ui-chronicle"):
		_show_chronicle.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		if _chronicle != null and _chronicle.visible:
			_chronicle.visible = false
		elif _selected != "":
			_deselect()
		else:
			Session.go_campaign_menu()


## A click on a location toggles its card; a click on empty land ("") closes it.
func _on_node_clicked(id: String) -> void:
	if id == "" or id == _selected:
		_deselect()
	else:
		_select(id)


func _deselect() -> void:
	_selected = ""
	_view.selected = ""
	_card.visible = false


## The node last played (after a game), else the suggested next one.
func _initial_node() -> String:
	# Continue: a suspended match on this profile is selected first ("Resume (in progress)").
	var sus := Session.campaign_suspend()
	if not sus.is_empty() and not Campaign.node(str(sus["meta"]["node_id"])).is_empty():
		return str(sus["meta"]["node_id"])
	if Session.node_id != "" and not Campaign.node(Session.node_id).is_empty():
		return Session.node_id
	return Campaign.suggested_node()


func _build_header() -> void:
	var p := PanelContainer.new()
	# Summary box top-right, Back bottom-right: the card sits on the left (over the western sea).
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -20.0
	p.offset_left = -20.0
	p.offset_top = 18.0
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.add_child(UiTheme.label("WORLD MAP", 30, UiTheme.GOLD))
	v.add_child(UiTheme.label("Choose a realm", 17, UiTheme.MUTED))
	var who := Campaign.active_profile_name()
	var freed := "Realms freed: %d of %d" % [Campaign.completed_count(), Campaign.playable_count()]
	v.add_child(UiTheme.label(("%s  ·  %s" % [who, freed]) if who != "" else freed, 16, Color(0.78, 0.62, 0.45)))

	var back := UiTheme.button("Back", 18, Vector2(170, 42))
	back.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	back.offset_left = -190.0
	back.offset_top = -62.0
	back.offset_bottom = -20.0
	back.offset_right = -20.0
	back.pressed.connect(Session.go_campaign_menu)
	add_child(back)


func _build_card() -> void:
	var p := PanelContainer.new()
	_card = p
	p.visible = false
	p.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	p.offset_left = 20.0
	p.offset_right = CARD_WIDTH + 20.0
	p.offset_top = 20.0
	p.offset_bottom = -20.0
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	_card_name = UiTheme.label("", 34, UiTheme.GOLD)
	_card_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_name)
	_card_sub = UiTheme.label("", 17, Color(0.78, 0.62, 0.45))
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_sub)
	var d := UiTheme.divider(CARD_WIDTH - 60.0)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)
	# The details scroll; Play and the chronicle link stay pinned at the bottom.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)
	_play = UiTheme.button("Play", 24, Vector2(240, 54))
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.pressed.connect(_on_play)
	v.add_child(_play)
	_chron_link = LinkButton.new()
	_chron_link.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	_chron_link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chron_link.focus_mode = Control.FOCUS_NONE
	_chron_link.add_theme_font_size_override("font_size", 15)
	_chron_link.add_theme_color_override("font_color", UiTheme.GOLD)
	_chron_link.add_theme_color_override("font_hover_color", UiTheme.GOLD_BRIGHT.lightened(0.25))
	_chron_link.add_theme_color_override("font_pressed_color", UiTheme.GOLD_BRIGHT)
	_chron_link.add_theme_color_override("font_disabled_color", UiTheme.MUTED)
	_chron_link.pressed.connect(_show_chronicle)
	v.add_child(_chron_link)


func _select(id: String) -> void:
	var n := Campaign.node(id)
	if n.is_empty():
		return
	_selected = id
	_card.visible = true
	_view.selected = id
	_view.queue_redraw()
	var unlocked := Campaign.is_unlocked(id)
	var done := Campaign.is_completed(id)
	var playable := Campaign.is_playable(n)
	var map_name := Campaign.display_name(n)
	_card_name.text = map_name
	_card_sub.text = "Difficulty: %s" % str(n.get("difficulty", "Normal"))
	for c in _body.get_children():
		c.queue_free()
	var info: Dictionary = MapGen.map_info(str(n["map"])) if playable else {}

	# Status and best result.
	var p := Campaign.progress_of(id)
	var status := ""
	var status_col := UiTheme.GOLD_BRIGHT
	if not playable:
		status = "Coming soon"
		status_col = UiTheme.MUTED
	elif done:
		var best := float(p.get("best_time", -1.0))
		var parts: Array[String] = ["Conquered"]
		if best >= 0.0:
			parts.append("Best time %d:%02d" % [int(best) / 60, int(best) % 60])
		parts.append("Wins: %d" % maxi(1, int(p.get("wins", 1))))
		status = "  ·  ".join(PackedStringArray(parts))
		status_col = Color(0.55, 0.9, 0.55)
	elif unlocked:
		status = "Not yet conquered"
	else:
		var names: Array[String] = []
		var need := Campaign.missing_requirements(id)
		for par in (need if not need.is_empty() else Campaign.parents(id)):
			names.append(Campaign.display_name(par))
		status = "Locked: free %s first" % (" and " if not need.is_empty() else " or ").join(PackedStringArray(names))
		status_col = Color(0.85, 0.45, 0.38)
	var st := _text(status, 17, status_col)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(str(n.get("description", "")), 17, UiTheme.TEXT)
	var objective := str(info.get("objective", n.get("objective", "")))
	if objective != "":
		_text("Objective: %s" % objective, 16, Color(0.86, 0.85, 0.9))

	var items := Campaign.new_items(n)
	if not items.is_empty():
		_caption("NEW HERE")
		_text("\n".join(PackedStringArray(items.map(func(s: String) -> String: return "·  " + s))), 16, UiTheme.GOLD)

	if playable:
		var enemies := _enemies_of(str(n["map"]))
		if not enemies.is_empty():
			_caption("ENEMIES")
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 8)
			flow.add_theme_constant_override("v_separation", 6)
			_body.add_child(flow)
			for k in enemies:
				var e: Dictionary = Config.ENEMIES.get(k, {})
				flow.add_child(_icon_tile(_first_existing(["res://assets/ui/portrait_%s.png" % k]),
					str(e.get("name", k.capitalize())), 44))
		# No full building list here (user decision): the "New here" list already names new buildings.
		_caption("MAP")
		var dims: Vector2 = info.get("size", MapGen.BASE_SIZE)
		var size_name := "Medium"
		for sid: String in Session.SIZES:
			if (Session.SIZES[sid] as Vector2).x <= dims.x + 1.0:
				size_name = SIZE_NAMES[sid]
		_text("%s map (%d × %d)  ·  Castle up to level %d" % [size_name, int(dims.x), int(dims.y),
			int(info.get("max_castle_level", info.get("max_building_level", 3)))], 16, UiTheme.TEXT)

	var tips: Array = n.get("tips", [])
	if not tips.is_empty():
		_caption("HOW TO PLAY")
		_text("\n".join(PackedStringArray(tips.map(func(t: Variant) -> String: return "·  " + str(t)))), 15, UiTheme.TEXT)

	_play.disabled = not (playable and unlocked)
	_play.text = "Play Again" if done else "Play"
	# A match on this node left with Save & Quit: resume it.
	var sus := Session.campaign_suspend()
	if not sus.is_empty() and str(sus["meta"]["node_id"]) == id:
		_play.text = "Resume (in progress)"
		_play.disabled = false
	# Chronicle link: the heroes who fell on this map.
	_chron_map = map_name
	var lost := _fallen_on(map_name).size()
	_chron_link.text = "Chronicle of the Fallen (%d)" % lost
	_chron_link.tooltip_text = "Heroes lost in %s (all maps inside)" % map_name


func _caption(text: String) -> void:
	_body.add_child(UiTheme.label(text, 14, CAPTION))


func _text(text: String, font_size: int, color: Color) -> Label:
	var l := UiTheme.label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = CARD_WIDTH - 52.0
	_body.add_child(l)
	return l


## A small framed picture with an optional caption under it.
func _icon_tile(path: String, caption: String, px: float) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var tex := TextureRect.new()
	if path != "":
		tex.texture = load(path)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tex.custom_minimum_size = Vector2(px, px)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tex)
	if caption != "":
		var l := UiTheme.label(caption, 13, UiTheme.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = px + 16.0
		box.add_child(l)
		box.tooltip_text = caption
	return box


func _first_existing(paths: Array) -> String:
	for p: String in paths:
		if ResourceLoader.exists(p):
			return p
	return ""


## Monster kinds of a map: what its dens spawn (a sample layout, as Building.setup reads den
## specs) and its raid packs.
func _enemies_of(map_id: String) -> Array[String]:
	if _enemy_cache.has(map_id):
		return _enemy_cache[map_id]
	var out: Array[String] = []
	var add := func(k: String) -> void:
		var kind := k if Config.ENEMIES.has(k) else Config.FALLBACK_ENEMY
		if not out.has(kind):
			out.append(kind)
	var layout := MapGen.generate_map(map_id, 1)
	for d: Dictionary in layout.dens:
		var lair := str(d.get("lair", "lair"))
		if lair == "lair":
			add.call(str(d.get("kind", Config.FALLBACK_ENEMY)))
		elif Config.LAIRS.has(lair):
			for e: String in Config.LAIRS[lair]["enemies"]:
				add.call(e)
	var raids: Dictionary = MapGen.map_info(map_id).get("raids", {})
	for k: String in raids.get("pack", []):
		add.call(k)
	_enemy_cache[map_id] = out
	return out


func _fallen_on(map_name: String) -> Array:
	return Campaign.fallen().filter(func(f: Dictionary) -> bool: return str(f.get("map", "")) == map_name)


## Overlay with the fallen heroes of the selected map ("All maps" shows every map), newest
## first; Close or Esc hides it.
func _show_chronicle() -> void:
	if _chronicle == null:
		_build_chronicle()
	_chron_all.set_pressed_no_signal(_chron_map == "")
	_fill_chronicle()
	_chronicle.visible = true


func _build_chronicle() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.01, 0.012, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_chronicle = shade
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(620, 0)
	card.add_child(v)
	var title := UiTheme.label("CHRONICLE OF THE FALLEN", 30, UiTheme.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var d := UiTheme.divider(380)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)
	_chron_all = CheckButton.new()
	_chron_all.text = "All maps"
	_chron_all.focus_mode = Control.FOCUS_NONE
	_chron_all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chron_all.add_theme_color_override("font_color", UiTheme.GOLD)
	_chron_all.add_theme_color_override("font_hover_color", UiTheme.GOLD_BRIGHT)
	_chron_all.add_theme_color_override("font_pressed_color", UiTheme.GOLD_BRIGHT)
	_chron_all.toggled.connect(func(_on: bool) -> void: _fill_chronicle())
	v.add_child(_chron_all)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(600, minf(400.0, size.y - 280.0))
	v.add_child(scroll)
	_chron_list = VBoxContainer.new()
	_chron_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chron_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_chron_list)
	var close := UiTheme.button("Close", 20, Vector2(180, 46))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: _chronicle.visible = false)
	v.add_child(close)


func _fill_chronicle() -> void:
	for c in _chron_list.get_children():
		c.queue_free()
	var all := _chron_all.button_pressed or _chron_map == ""
	var fallen: Array = Campaign.fallen() if all else _fallen_on(_chron_map)
	if fallen.is_empty():
		var none := UiTheme.label("No hero has fallen %s yet." % ("" if all else "in " + _chron_map), 17, UiTheme.MUTED)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_chron_list.add_child(none)
	for i in range(fallen.size() - 1, -1, -1):
		var f: Dictionary = fallen[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		# The hero's own face (stored in the entry), if there is one.
		var pic_path := str(f.get("portrait", ""))
		if pic_path != "" and ResourceLoader.exists(pic_path):
			var pic := TextureRect.new()
			pic.texture = load(pic_path)
			pic.custom_minimum_size = Vector2(44, 48)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			line.add_child(pic)
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.add_child(UiTheme.label("%s the %s" % [f.get("name", "?"), str(f.get("class", "?")).capitalize()], 19, UiTheme.GOLD_BRIGHT))
		row.add_child(UiTheme.label("Level %d  ·  %d kills  ·  fell in %s" % [int(f.get("level", 1)), int(f.get("kills", 0)),
			f.get("map", "?")], 15, UiTheme.MUTED))
		line.add_child(row)
		_chron_list.add_child(line)


func _focus_selected() -> void:
	var n := Campaign.node(_selected)
	if not n.is_empty():
		_view.focus(Campaign.node_pos(n), CARD_WIDTH + 40.0)


func _on_play() -> void:
	var sus := Session.campaign_suspend()
	if not sus.is_empty() and str(sus["meta"]["node_id"]) == _selected:
		Session.resume(Session.campaign_suspend_path())
		return
	var n := Campaign.node(_selected)
	if n.is_empty() or not Campaign.is_playable(n) or not Campaign.is_unlocked(_selected):
		return
	Session.start_campaign(_selected)


## The painted map (scaled to cover the screen), paths and locations.
class _MapView extends Control:
	signal node_clicked(id: String)
	signal node_activated(id: String)

	const HIT_RADIUS := 42.0
	const ICON_HEIGHT := 70.0

	const MAX_ZOOM := 2.2
	const KEY_PAN_SPEED := 700.0

	var texture: Texture2D
	var selected: String = ""
	var zoom: float = 1.0
	var pan: Vector2 = Vector2.ZERO
	var _drag_from: Vector2 = Vector2(INF, INF)
	var _dragged: bool = false
	var _hover: String = ""
	var _icons: Dictionary = {}
	var _time: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mouse_filter = Control.MOUSE_FILTER_STOP
		for n in Campaign.region_nodes():
			var path := str(n.get("icon", ""))
			if path != "" and ResourceLoader.exists(path):
				_icons[str(n["id"])] = load(path)

	func _process(delta: float) -> void:
		_time += delta
		var dir := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		if Input.is_physical_key_pressed(KEY_A): dir.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D): dir.x += 1.0
		if Input.is_physical_key_pressed(KEY_W): dir.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S): dir.y += 1.0
		if dir != Vector2.ZERO:
			pan -= dir.normalized() * KEY_PAN_SPEED * delta
		queue_redraw()

	## Image -> screen transform: [scale, offset]. The image always covers the control; with
	## zoom > 1 (campaign.json "map_zoom") it is bigger and can be panned (drag,
	## WASD / arrows), so the map has room for many locations.
	func _fit() -> Array:
		var ts := texture.get_size()
		var s := maxf(size.x / ts.x, size.y / ts.y) * zoom
		pan = _clamp_pan(pan, ts * s)
		return [s, (size - ts * s) * 0.5 + pan]

	func _clamp_pan(p: Vector2, img: Vector2) -> Vector2:
		var room := ((img - size) * 0.5).max(Vector2.ZERO)
		return p.clamp(-room, room)

	## Pans so that a location is in view (right of the card, `left_margin` px).
	func focus(frac: Vector2, left_margin: float) -> void:
		var target := Vector2(left_margin + (size.x - left_margin) * 0.5, size.y * 0.5)
		pan += target - to_screen(frac)
		_fit()

	func to_screen(frac: Vector2) -> Vector2:
		var f := _fit()
		return f[1] + frac * texture.get_size() * float(f[0])

	func _node_at(p: Vector2) -> String:
		var best := ""
		var best_d := HIT_RADIUS
		for n in Campaign.region_nodes():
			var c := to_screen(Campaign.node_pos(n)) + Vector2(0, -ICON_HEIGHT * 0.35)
			var d := c.distance_to(p)
			if d < best_d:
				best_d = d
				best = str(n["id"])
		return best

	func _gui_input(event: InputEvent) -> void:
		var mm := event as InputEventMouseMotion
		if mm:
			if _drag_from.x != INF and (_dragged or mm.position.distance_to(_drag_from) > 6.0):
				_dragged = true
				pan += mm.relative
			_hover = _node_at(mm.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
		var mb := event as InputEventMouseButton
		if mb == null:
			return
		# No mouse-wheel zoom: the scale is fixed (region "map_zoom"); panning only when the map is
		# bigger than the screen.
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_drag_from = mb.position
				_dragged = false
				if mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
					var id2 := _node_at(mb.position)
					if id2 != "":
						node_activated.emit(id2)
			else:
				# Only a release that follows a press on the map counts as a click.
				if not _dragged and _drag_from.x != INF and mb.button_index == MOUSE_BUTTON_LEFT:
					# Empty land emits "" (closes the card).
					node_clicked.emit(_node_at(mb.position))
				_drag_from = Vector2(INF, INF)
				_dragged = false

	func _draw() -> void:
		if texture == null:
			return
		var f := _fit()
		draw_texture_rect(texture, Rect2(f[1], texture.get_size() * float(f[0])), false)
		# Soft vignette so the edges and the UI panels sit on darker ground.
		_vignette()
		for n in Campaign.region_nodes():
			for next_id: String in n.get("next", []):
				var m := Campaign.node(next_id)
				if not m.is_empty() and Campaign.region_of(m) == Campaign.region_of(n):
					_path(n, m)
		for n in Campaign.region_nodes():
			_location(n)

	func _vignette() -> void:
		var steps := 10
		for i in steps:
			var t := float(i) / steps
			var a := 0.06 * (1.0 - t)
			var inset := t * 90.0
			var r := Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0)
			draw_rect(r, Color(0, 0, 0, a), false, 18.0)

	func _path(a: Dictionary, b: Dictionary) -> void:
		var p0 := to_screen(Campaign.node_pos(a))
		var p2 := to_screen(Campaign.node_pos(b))
		var mid := (p0 + p2) * 0.5
		var normal := (p2 - p0).orthogonal().normalized()
		var bend := 0.12 if (str(a["id"]).hash() + str(b["id"]).hash()) % 2 == 0 else -0.12
		var p1 := mid + normal * p0.distance_to(p2) * bend
		var open := Campaign.is_completed(str(a["id"]))
		var col := Color(0.92, 0.76, 0.42, 0.95) if open else Color(0.42, 0.37, 0.3, 0.75)
		var pts := PackedVector2Array()
		var n := 48
		for i in n + 1:
			var t := float(i) / n
			pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
		# Dashes along the curve, skipping the ends hidden under the location icons.
		var dash := 0
		for i in range(4, n - 3):
			dash += 1
			if dash % 3 == 0:
				continue
			draw_line(pts[i], pts[i + 1], Color(0, 0, 0, 0.6), 6.0)
			draw_line(pts[i], pts[i + 1], col, 3.0)

	func _location(n: Dictionary) -> void:
		var id := str(n["id"])
		var p := to_screen(Campaign.node_pos(n))
		var playable := Campaign.is_playable(n)
		var unlocked := playable and Campaign.is_unlocked(id)
		var done := Campaign.is_completed(id)
		var font := UiTheme.FONT
		# Ground ring (selected: pulsing gold).
		var ring_col := Color(0.92, 0.76, 0.42) if unlocked else Color(0.35, 0.33, 0.3)
		var rx := 34.0
		if id == selected:
			var pulse := 0.5 + 0.5 * sin(_time * 3.5)
			_ellipse(p, rx + 8.0 + pulse * 4.0, Color(1.0, 0.82, 0.45, 0.35 + 0.35 * pulse), 3.0)
		elif id == _hover:
			_ellipse(p, rx + 6.0, Color(1.0, 0.85, 0.55, 0.5), 2.0)
		_filled_ellipse(p, rx, Color(0, 0, 0, 0.45))
		_ellipse(p, rx, ring_col, 2.0)
		# Location sprite.
		var tex: Texture2D = _icons.get(id)
		if tex != null:
			var ts := tex.get_size()
			var s := ICON_HEIGHT / ts.y
			var w := ts.x * s
			if w > ICON_HEIGHT * 1.4:
				s = ICON_HEIGHT * 1.4 / ts.x
			var r := Rect2(p - Vector2(ts.x * s * 0.5, ts.y * s - 10.0), ts * s)
			var mod := Color.WHITE if unlocked else Color(0.32, 0.31, 0.3, 0.9)
			draw_texture_rect(tex, r, false, mod)
		# State badges: conquered = golden banner, locked = padlock.
		if done:
			# Close to the location: right of its ring, standing on the ground near the path.
			_banner(p + Vector2(rx + 6.0, 4.0))
		elif not unlocked:
			_lock(p + Vector2(0, -ICON_HEIGHT * 0.45))
		# Name plate.
		var name := Campaign.display_name(n)
		var fs := 20
		var tw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base := p + Vector2(-tw * 0.5, rx * 0.6 + 26.0)
		var name_col := UiTheme.GOLD_BRIGHT if unlocked else Color(0.6, 0.57, 0.52)
		draw_string_outline(font, base, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.02, 0.015, 0.01, 0.95))
		draw_string(font, base, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, name_col)
		var tag := "Conquered" if done else ("Coming soon" if not playable else ("" if unlocked else "Locked"))
		if tag != "":
			var tw2 := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var b2 := base + Vector2((tw - tw2) * 0.5, 18.0)
			var tag_col := Color(0.6, 0.88, 0.55) if done else Color(0.62, 0.58, 0.52)
			draw_string_outline(font, b2, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0.02, 0.015, 0.01, 0.95))
			draw_string(font, b2, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tag_col)

	func _ellipse(c: Vector2, rx: float, col: Color, width: float) -> void:
		var pts := PackedVector2Array()
		for i in 41:
			var a := TAU * i / 40.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * rx * 0.42))
		draw_polyline(pts, col, width, true)

	func _filled_ellipse(c: Vector2, rx: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 40:
			var a := TAU * i / 40.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * rx * 0.42))
		draw_colored_polygon(pts, col)

	## A small golden banner on a pole (the kingdom's mark on conquered land).
	func _banner(foot: Vector2) -> void:
		var top := foot + Vector2(0, -34)
		draw_line(foot + Vector2(1, 1), top + Vector2(1, 1), Color(0, 0, 0, 0.7), 3.0)
		draw_line(foot, top, Color(0.35, 0.25, 0.15), 2.5)
		var wave := sin(_time * 2.6) * 2.2
		var flag := PackedVector2Array([top + Vector2(1, 1), top + Vector2(19, 3 + wave), top + Vector2(15, 10 + wave),
			top + Vector2(19, 17 + wave), top + Vector2(1, 19)])
		draw_colored_polygon(flag, Color(0.78, 0.58, 0.18))
		draw_polyline(flag + PackedVector2Array([flag[0]]), Color(0.3, 0.18, 0.06), 1.5)
		draw_circle(top, 2.5, Color(1.0, 0.86, 0.5))
		# Check mark on the flag.
		draw_polyline(PackedVector2Array([top + Vector2(5, 10), top + Vector2(8, 13), top + Vector2(13, 6)]), Color(0.2, 0.1, 0.02), 2.0)

	## A dark iron padlock.
	func _lock(c: Vector2) -> void:
		draw_arc(c + Vector2(0, -5), 6.5, PI, TAU, 12, Color(0.05, 0.05, 0.05), 5.0)
		draw_arc(c + Vector2(0, -5), 6.5, PI, TAU, 12, Color(0.62, 0.58, 0.5), 2.5)
		var body := Rect2(c + Vector2(-10, -5), Vector2(20, 16))
		draw_rect(body.grow(1.5), Color(0.05, 0.05, 0.05))
		draw_rect(body, Color(0.5, 0.45, 0.36))
		draw_circle(c + Vector2(0, 2), 2.5, Color(0.08, 0.07, 0.06))
		draw_line(c + Vector2(0, 2), c + Vector2(0, 7), Color(0.08, 0.07, 0.06), 2.0)
