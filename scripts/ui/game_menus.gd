class_name GameMenus
extends CanvasLayer
## In-game menus that lead back to the menu screens (kept out of hud.gd):
## - a row of buttons on the HUD's intro / result card: World Map or New Random Map, Main Menu;
## - the Esc menu (Resume / Save & Quit / Restart / World Map or Random Map Menu / Main Menu),
##   which pauses the game while open.
## main.gd adds it after the HUD and calls show_result_buttons() when the game ends.

var _hud: Hud
var _world: Node
var _row: HBoxContainer
var _menu: Control
var _was_paused: bool = false
## Esc menu pages: the main column and the Save Game page (random maps: shared SlotPages).
var _main_page: VBoxContainer
var _save_box: VBoxContainer
var _save_slots: SlotPages


func setup(hud: Hud, world: Node) -> GameMenus:
	_hud = hud
	_world = world
	return self


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_esc_menu()
	# The intro card's old campaign/skirmish switch is replaced by the menus.
	if Session.active() and _hud._mode_button != null:
		_hud._mode_button.visible = false
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 14)
	var card_box := _hud._overlay_button.get_parent()
	card_box.add_child(_row)
	_fill_row(false)
	_start_messages()
	_test_hooks()


## The game starts without an intro card: the objective and the controls appear as the first
## toasts (the world map card / random map setup showed the rest before Play).
## Campaign nodes may add "tips" (data/campaign.json), shown one by one after the objective.
func _start_messages() -> void:
	get_tree().create_timer(0.4).timeout.connect(_say_objective)
	var tips: Array = Campaign.node(Session.node_id).get("tips", []) if Session.mode == "campaign" else []
	if tips.is_empty():
		get_tree().create_timer(4.5).timeout.connect(_say_controls)
	for i in tips.size():
		get_tree().create_timer(4.5 + 4.0 * i).timeout.connect(Game.say.bind(str(tips[i])))


func _say_objective() -> void:
	var k: Kingdom = Game.kingdom
	var goal := k.scenario.summary() if k != null and k.scenario != null else str(Game.map_value("objective", Config.OBJECTIVE))
	Game.say("%s: %s" % [str(Game.map_value("name", "")), goal])


func _say_controls() -> void:
	Game.say("WASD: camera  ·  Click: select  ·  Space: pause  ·  Esc: menu")


## Buttons under the result card's main button (Play Again / Try Again stay on the HUD).
func show_result_buttons() -> void:
	_fill_row(true)


## Intro card: only Back (cancel: world map / random map setup / main menu) under Begin.
## Result card: World Map or New Random Map, and Main Menu.
func _fill_row(after_game: bool) -> void:
	for c in _row.get_children():
		c.queue_free()
	if not after_game:
		match Session.mode:
			"campaign": _row_button("Back", Session.go_world_map)
			"skirmish": _row_button("Back", Session.go_random_setup)
			_: _row_button("Back", Session.go_main_menu)
		return
	if Session.mode == "campaign":
		_row_button("World Map", Session.go_world_map)
	elif Session.mode == "skirmish":
		_row_button("New Random Map", Session.new_random_map)
	_row_button("Main Menu", Session.go_main_menu)


func _row_button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(190, 38)
	b.add_theme_font_size_override("font_size", 17)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	_row.add_child(b)


# --- Esc menu -------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_ESCAPE:
		return
	if _menu.visible:
		_close()
		get_viewport().set_input_as_handled()
		return
	# Esc first cancels a build/flag mode or the selection (main.gd); only then the menu opens.
	if _hud.overlay.visible or Game.over:
		return
	if int(_world.get("mode")) != 0 or is_instance_valid(Game.selected):
		return
	_open()
	get_viewport().set_input_as_handled()


func _open() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	_show_main_page()
	_menu.visible = true


func _close() -> void:
	_menu.visible = false
	get_tree().paused = _was_paused


func _build_esc_menu() -> void:
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0.02, 0.02, 0.02, 0.6)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.theme = UiTheme.make()
	_menu.visible = false
	add_child(_menu)
	UiScale.fit_layer(self, _menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size.x = 320
	card.add_child(v)
	_main_page = v
	_save_box = VBoxContainer.new()
	_save_box.add_theme_constant_override("separation", 12)
	_save_box.custom_minimum_size.x = MenuCard.CARD_WIDTH
	_save_box.visible = false
	card.add_child(_save_box)
	_save_slots = SlotPages.new(CardPage.new(_save_box, MenuCard.CARD_WIDTH), RandomSaves.entries,
		Callable(), RandomSaves.delete, "Save")
	var title := UiTheme.label("PAUSED", 36, UiTheme.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UiTheme.label(str(Game.map_value("name", "")), 17, Color(0.78, 0.62, 0.45))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var d := UiTheme.divider(240)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)
	var resume := _menu_button(v, "Resume")
	resume.pressed.connect(_close)
	# Save Game (random maps): into a save slot, the match goes on (Load in the Random Map menu).
	if Session.mode == "skirmish":
		_menu_button(v, "Save Game").pressed.connect(_show_save_page)
	# Save & Quit: the match is suspended and can be resumed later (once).
	_menu_button(v, "Save & Quit").pressed.connect(func() -> void: Session.save_and_quit(_world))
	# Restart: the same map from the beginning (as Try Again on the result card).
	_menu_button(v, "Restart Map").pressed.connect(func() -> void:
		_menu.visible = false
		_world.call("_restart", false))
	if Session.mode == "campaign":
		_menu_button(v, "World Map").pressed.connect(Session.go_world_map)
	elif Session.mode == "skirmish":
		_menu_button(v, "Random Map Menu").pressed.connect(Session.go_random_menu)
	_menu_button(v, "Main Menu").pressed.connect(Session.go_main_menu)
	var hint := UiTheme.label("Esc to resume  ·  leaving without Save & Quit loses this map's progress", 13, UiTheme.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)


func _show_main_page() -> void:
	_save_box.visible = false
	_main_page.visible = true


func _show_save_page() -> void:
	_main_page.visible = false
	_save_box.visible = true
	_save_slots.page.clear("SAVE GAME")
	_save_slots.page.centered(str(Game.map_value("name", "")), 17, Color(0.78, 0.62, 0.45))
	_save_slots.add_picker(0)
	_save_slots.page.buttons_row([["Back", _show_main_page], ["Save", _on_save]])


func _on_save() -> void:
	var slot := _save_slots.picked()
	if bool(_save_slots.entry(slot).get("exists", false)):
		_save_slots.show_replace(slot, "Saving here erases that save for good.", _show_save_page, _save_to.bind(slot))
		return
	_save_to(slot)


func _save_to(slot: int) -> void:
	var ok := RandomSaves.save(_world as Node2D, slot)
	Game.say("Game saved to slot %d." % slot if ok else "Could not save the game.")
	_show_main_page()


func _menu_button(parent: Control, text: String) -> Button:
	var b := UiTheme.button(text, 22, Vector2(260, 50))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	return b


# --- Test hooks -----------------------------------------------------------------------------

## --ui-end=win|lose: end the game after 2 s (result card); --ui-begin: press Begin;
## --ui-esc: begin and open the Esc menu; --ui-save=<slot>: also save into that random map slot;
## --ui-esc=save: open the Save Game page.
func _test_hooks() -> void:
	var args := Session.ui_args
	if args.has("ui-end"):
		# A faked result is never saved (except into a test progress file).
		if not args.has("ui-progress-path"):
			Campaign.disable_saving()
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if Game.kingdom != null:
				Game.elapsed = 754.0
				Game.kingdom.finish(str(args["ui-end"]) != "lose"))
	if args.has("ui-begin"):
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			_hud.overlay.visible = false
			_hud.begin_pressed.emit())
	if args.has("ui-esc"):
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			_hud.overlay.visible = false
			_hud.begin_pressed.emit()
			_open()
			if args.has("ui-save"):
				_save_to(int(args["ui-save"]))
			if str(args["ui-esc"]) == "save":
				_show_save_page())


## True while the Esc menu (or its save box) is open.
func menu_open() -> bool:
	return _menu.visible
