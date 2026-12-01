extends MenuCard
## Random Map menu (same layout as the Campaign menu, MenuCard): Continue Random Map (the newest
## of the Save & Quit suspend and the save slots), New Random Map (-> setup screen: size,
## difficulty, seed), Load Random Map (save slots: Load, Delete; SlotPages as the campaign) and
## Back. Saves come from Save Game in the in-game Esc menu (RandomSaves).

var _slots: SlotPages


func _ready() -> void:
	super()
	_slots = SlotPages.new(_page, RandomSaves.entries, _load, RandomSaves.delete, "Save")
	# Test hook: --ui-random=load|delete opens that page, continue presses Continue.
	match str(Session.ui_args.get("ui-random", "")):
		"load": _show_load()
		"continue":
			_show_main()
			RandomSaves.resume(RandomSaves.latest())
		"delete":
			_show_load()
			var saved := RandomSaves.entries().filter(func(e: Dictionary) -> bool: return bool(e["exists"]))
			if not saved.is_empty():
				_slots.show_delete(saved[0] as Dictionary, "LOAD RANDOM MAP", _show_main)
		_: _show_main()


func _show_main() -> void:
	_clear("RANDOM MAP")
	var last := RandomSaves.latest()
	var cont := _big_button("Continue Random Map", RandomSaves.resume.bind(last))
	cont.disabled = last.is_empty()
	if last.is_empty():
		_centered("No random map in progress: start a new one.", 15, UiTheme.MUTED)
	else:
		_centered(str(last["title"]), 20, UiTheme.GOLD_BRIGHT)
		_centered(str(last["summary"]), 15, UiTheme.MUTED)
		cont.tooltip_text = "Resume the random map you played last."
	_gap(6)
	var new_b := _big_button("New Random Map", Session.go_random_setup)
	new_b.tooltip_text = "A new land every time: choose its size, difficulty and seed."
	var load_b := _big_button("Load Random Map", _show_load)
	load_b.disabled = RandomSaves.entries().all(func(e: Dictionary) -> bool: return not bool(e["exists"]))
	_big_button("Back", Session.go_main_menu)


func _show_load() -> void:
	_slots.show_load("LOAD RANDOM MAP", _show_main)


func _load(slot: int) -> void:
	Session.resume(RandomSaves.path(slot), false)
