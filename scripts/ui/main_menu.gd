extends Control
## Main menu (the project's main scene): Campaign, Random Map, Settings (later), Quit.
## Command-line game arguments (--map, --autoplay, --shot, ...) skip it and start the game.

const BG := "res://assets/ui/menu/menu_bg.png"


func _ready() -> void:
	if Session.direct_start():
		get_tree().call_deferred("change_scene_to_file", Session.GAME)
		return
	Session.mode = ""
	theme = UiTheme.make()
	UiScale.fit_control(self)
	add_child(UiTheme.background(BG))
	add_child(_left_shade())

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 90.0
	col.offset_right = 560.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	add_child(col)

	var title := UiTheme.label("GOLDEN BANNER", 72, UiTheme.GOLD)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	col.add_child(title)
	var sub := UiTheme.label("KINGDOM SIM", 26, UiTheme.MUTED)
	sub.add_theme_constant_override("outline_size", 6)
	col.add_child(sub)
	col.add_child(UiTheme.divider(430))
	var tag := UiTheme.label("Heroes fight for gold, not orders.", 19, Color(0.78, 0.62, 0.45))
	col.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size.y = 30
	col.add_child(gap)

	# A suspended random map can be resumed (once).
	if Session.has_random_suspend():
		var cont := _menu_button(col, "Continue Random Map")
		cont.pressed.connect(func() -> void: Session.resume(Session.RANDOM_SUSPEND))
		cont.tooltip_text = "Resume the random map you left with Save & Quit."
	var campaign := _menu_button(col, "Campaign")
	campaign.pressed.connect(Session.go_campaign_menu)
	campaign.tooltip_text = "Travel the world map and free the realms one by one."
	var random := _menu_button(col, "Random Map")
	random.pressed.connect(Session.go_random_setup)
	random.tooltip_text = "A new land every time: choose its size and difficulty."
	var settings := _menu_button(col, "Settings")
	settings.disabled = true
	settings.tooltip_text = "Coming later."
	var quit := _menu_button(col, "Quit")
	quit.pressed.connect(func() -> void: get_tree().quit())

	var foot := UiTheme.label("An original kingdom sim  ·  Godot 4", 14, Color(0.5, 0.47, 0.42))
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 90.0
	foot.offset_top = -40.0
	add_child(foot)

	# Test hook: --ui=world|random opens that screen right away.
	match str(Session.ui_args.get("ui", "")):
		"campaign": Session.go_campaign_menu()
		"world": Session.go_world_map()
		"random": Session.go_random_setup()


func _menu_button(parent: Control, text: String) -> Button:
	var b := UiTheme.button(text, 24, Vector2(300, 54))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(b)
	return b


## Darkens the left side of the painting so the title and buttons read well.
func _left_shade() -> Control:
	var tr := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.01, 0.012, 0.88))
	g.set_color(1, Color(0.01, 0.01, 0.012, 0.0))
	g.add_point(0.45, Color(0.01, 0.01, 0.012, 0.6))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	tr.texture = gt
	tr.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	tr.offset_right = 760.0
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr
