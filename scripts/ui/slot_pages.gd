class_name SlotPages
extends RefCounted
## Shared save-slot pages on a CardPage, used by the campaign profiles (CampaignMenu) and the
## random map saves (RandomMapMenu, Esc menu Save Game):
## - show_load(): the list of saved slots, each with Load and Delete (Delete asks inside the page);
## - add_picker() + picked(): one toggle button per slot, with a warning when the slot is taken;
## - show_replace(): "replace this slot?" confirmation inside the page.
## The store is given as callables; a slot entry is
## {slot: int, exists: bool, title: String, summary: String, short: String}
## (short: a few words for the picker button, e.g. "3/9 realms").

const WARN := Color(0.9, 0.5, 0.4)
const CAPTION := Color(0.75, 0.6, 0.45)

var page: CardPage
## () -> Array[Dictionary]: all slots (1..N), empty ones with exists = false.
var list: Callable
## (slot: int) -> void
var on_load: Callable
## (slot: int) -> void: erase the slot (after the confirmation).
var on_delete: Callable
## What one slot is called on the pages ("Campaign", "Save").
var noun: String = "Save"

var _picked: int = 1
var _pick_buttons: Array[Button] = []
var _pick_warning: Label


func _init(card_page: CardPage, list_fn: Callable, load_fn: Callable, delete_fn: Callable, slot_noun: String) -> void:
	page = card_page
	list = list_fn
	on_load = load_fn
	on_delete = delete_fn
	noun = slot_noun


func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in list.call():
		out.append(e)
	return out


func entry(slot: int) -> Dictionary:
	for e in entries():
		if int(e["slot"]) == slot:
			return e
	return {}


# --- Load / Delete ---------------------------------------------------------------------------

## Saved slots, newest first (entries with "saved" unix time), each with Load and Delete.
func show_load(title: String, back: Callable, current_slot: int = 0) -> void:
	page.clear(title)
	var saved := entries().filter(func(e: Dictionary) -> bool: return bool(e["exists"]))
	saved.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("saved", 0)) > int(b.get("saved", 0)))
	if saved.is_empty():
		page.centered("No saved %ss." % noun.to_lower(), 17, UiTheme.MUTED)
	for e: Dictionary in saved:
		var s := int(e["slot"])
		var title_text := "%d.  %s%s" % [s, str(e["title"]), "  (current)" if s == current_slot else ""]
		page.box.add_child(row(title_text, str(e["summary"]), [
			["Load", on_load.bind(s)],
			["Delete", show_delete.bind(e, title, back, current_slot)]]))
	page.buttons_row([["Back", back]])


func show_delete(e: Dictionary, title: String, back: Callable, current_slot: int = 0) -> void:
	page.clear("DELETE %s?" % noun.to_upper())
	page.centered("Slot %d holds \"%s\"" % [int(e["slot"]), str(e["title"])], 20, UiTheme.GOLD_BRIGHT)
	page.centered(str(e["summary"]), 15, UiTheme.MUTED)
	page.centered("Deleting it erases this %s for good." % noun.to_lower(), 17, WARN)
	page.buttons_row([["Cancel", show_load.bind(title, back, current_slot)],
		["Delete", func() -> void:
			on_delete.call(int(e["slot"]))
			show_load(title, back, current_slot)]])


## A list row: title + summary on the left, buttons ([[text, Callable], ...]) on the right.
static func row(title: String, summary: String, actions: Array) -> PanelContainer:
	var r := PanelContainer.new()
	var style := UiTheme.panel_box()
	style.bg_color = Color(0.1, 0.09, 0.075, 0.95)
	style.shadow_size = 0
	style.set_content_margin_all(10)
	r.add_theme_stylebox_override("panel", style)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	r.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(UiTheme.label(title, 21, UiTheme.GOLD_BRIGHT))
	var sub := UiTheme.label(summary, 15, UiTheme.MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	for a: Array in actions:
		var b := UiTheme.button(str(a[0]), 19, Vector2(96, 44))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(a[1] as Callable)
		h.add_child(b)
	return r


# --- Slot picker -----------------------------------------------------------------------------

## The slot to suggest: the first empty one, else the one saved longest ago.
func suggested_slot() -> int:
	var all := entries()
	for e in all:
		if not bool(e["exists"]):
			return int(e["slot"])
	var oldest: Dictionary = all[0]
	for e in all:
		if int(e.get("saved", 0)) < int(oldest.get("saved", 0)):
			oldest = e
	return int(oldest["slot"])


## "SLOT" caption, one toggle button per slot and the "This replaces ..." warning.
func add_picker(selected: int) -> void:
	_picked = selected if selected > 0 else suggested_slot()
	var cap := page.centered("SLOT", 14, CAPTION)
	cap.autowrap_mode = TextServer.AUTOWRAP_OFF
	var grid := GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.box.add_child(grid)
	_pick_buttons.clear()
	for e in entries():
		var s := int(e["slot"])
		var text := "%d.  %s" % [s, ("%s  (%s)" % [e["title"], e["short"]]) if bool(e["exists"]) else "Empty slot"]
		var b := UiTheme.button(text, 17, Vector2(440, 38))
		b.toggle_mode = true
		b.set_meta("slot", s)
		b.pressed.connect(func() -> void:
			_picked = s
			_refresh_picker())
		grid.add_child(b)
		_pick_buttons.append(b)
	_pick_warning = page.centered("", 15, WARN)
	_refresh_picker()


func picked() -> int:
	return _picked


func _refresh_picker() -> void:
	for b in _pick_buttons:
		b.set_pressed_no_signal(int(b.get_meta("slot")) == _picked)
	var e := entry(_picked)
	_pick_warning.text = ("This replaces \"%s\" (%s)." % [e["title"], e["short"]]) \
		if not e.is_empty() and bool(e["exists"]) else ""


## "Replace?" confirmation for a taken slot; `message` says what erases it.
func show_replace(slot: int, message: String, cancel: Callable, replace: Callable) -> void:
	var e := entry(slot)
	page.clear("REPLACE %s?" % noun.to_upper())
	page.centered("Slot %d holds \"%s\"" % [slot, str(e.get("title", ""))], 20, UiTheme.GOLD_BRIGHT)
	page.centered(str(e.get("summary", "")), 15, UiTheme.MUTED)
	page.centered(message, 17, WARN)
	page.buttons_row([["Cancel", cancel], ["Replace", replace]])
