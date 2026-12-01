extends MenuCard
## Campaign menu: Continue Campaign (most recent profile -> world map), New Campaign (name +
## slot, confirmation before replacing a profile) and Load Campaign (list of profiles: Load,
## Delete with confirmation). Slot pages are shared with the random map saves (SlotPages).
## Layout shared with the Random Map menu (MenuCard).
## Profiles live in Campaign (user://campaign_<slot>.cfg).

var _new_name: LineEdit
var _slots: SlotPages


func _ready() -> void:
	super()
	_slots = SlotPages.new(_page, _entries, _load, _delete, "Campaign")
	# Test hook: --ui-campaign=new|load|confirm|delete opens that page.
	match str(Session.ui_args.get("ui-campaign", "")):
		"new": _show_new()
		"load": _show_load()
		"confirm":
			_show_new()
			_show_confirm(maxi(1, Campaign.last_slot()), "New Kingdom")
		"delete":
			_show_load()
			_slots.show_delete(_slots.entry(maxi(1, Campaign.last_slot())), "LOAD CAMPAIGN", _show_main, Campaign.last_slot())
		_: _show_main()


func _summary(p: Dictionary) -> String:
	return "Realms freed %d/%d  ·  Last played %s" % [int(p["done"]), int(p["total"]),
		Campaign.format_time(int(p["last_played"]))]


## Campaign profiles as SlotPages entries.
func _entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in Campaign.list_profiles():
		out.append({"slot": int(p["slot"]), "exists": bool(p["exists"]), "title": str(p["name"]),
			"summary": _summary(p), "short": "%d/%d" % [int(p["done"]), int(p["total"])],
			"saved": int(p["last_played"])})
	return out


func _load(slot: int) -> void:
	Campaign.select_profile(slot)
	Session.node_id = ""
	Session.go_world_map()


func _delete(slot: int) -> void:
	Campaign.delete_profile(slot)
	_drop_suspends(slot)


## The profile's unfinished matches go with it (deleted or replaced).
func _drop_suspends(slot: int) -> void:
	for p in Session.campaign_suspends(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# --- Main page ------------------------------------------------------------------------------

func _show_main() -> void:
	_clear("CAMPAIGN")
	var last := Campaign.last_slot()
	var cont := _big_button("Continue Campaign", _load.bind(last))
	cont.disabled = last == 0
	if last > 0:
		var p: Dictionary = Campaign.list_profiles()[last - 1]
		_centered(str(p["name"]), 20, UiTheme.GOLD_BRIGHT)
		_centered(_summary(p), 15, UiTheme.MUTED)
	else:
		_centered("No campaign yet: start a new one.", 15, UiTheme.MUTED)
	_gap(6)
	_big_button("New Campaign", _show_new)
	var load_b := _big_button("Load Campaign", _show_load)
	load_b.disabled = Campaign.last_slot() == 0
	_big_button("Back", Session.go_main_menu)


# --- New campaign ---------------------------------------------------------------------------

func _show_new() -> void:
	_clear("NEW CAMPAIGN")
	var slot := _slots.suggested_slot()
	_centered("NAME OF YOUR KINGDOM", 14, SlotPages.CAPTION)
	_new_name = LineEdit.new()
	_new_name.text = "Kingdom %d" % slot
	_new_name.max_length = 24
	_new_name.custom_minimum_size = Vector2(360, 46)
	_new_name.add_theme_font_size_override("font_size", 22)
	_new_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_new_name.text_submitted.connect(func(_t: String) -> void: _on_create())
	_box.add_child(_new_name)
	_slots.add_picker(slot)
	_buttons_row([["Cancel", _show_main], ["Start Campaign", _on_create]])
	_new_name.grab_focus.call_deferred()
	_new_name.select_all.call_deferred()


func _on_create() -> void:
	var slot := _slots.picked()
	var profile_name := _new_name.text.strip_edges()
	if profile_name == "":
		profile_name = "Kingdom %d" % slot
	if Campaign.profile_exists(slot):
		_show_confirm(slot, profile_name)
		return
	_create(slot, profile_name)


func _show_confirm(slot: int, profile_name: String) -> void:
	_slots.show_replace(slot, "Starting \"%s\" here erases that campaign for good." % profile_name,
		_show_new, _create.bind(slot, profile_name))


func _create(slot: int, profile_name: String) -> void:
	_drop_suspends(slot)
	Campaign.create_profile(slot, profile_name)
	Session.node_id = ""
	Session.go_world_map()


# --- Load -----------------------------------------------------------------------------------

func _show_load() -> void:
	_slots.show_load("LOAD CAMPAIGN", _show_main, Campaign.last_slot())
