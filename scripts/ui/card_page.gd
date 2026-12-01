class_name CardPage
extends RefCounted
## One page of a menu card (a VBoxContainer inside a PanelContainer): title + divider, centered
## text, big buttons and a row of buttons. Used by the mode menus (MenuCard), the shared slot
## pages (SlotPages) and the in-game Esc menu, so every card page looks the same.

var box: VBoxContainer
var width: float


func _init(container: VBoxContainer, page_width: float) -> void:
	box = container
	width = page_width


func clear(title: String) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var t := UiTheme.label(title, 40, UiTheme.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var d := UiTheme.divider(minf(400.0, width - 40.0))
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(d)


func centered(text: String, size: int, color: Color) -> Label:
	var l := UiTheme.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width - 40.0
	box.add_child(l)
	return l


func big_button(text: String, action: Callable) -> Button:
	var b := UiTheme.button(text, 24, Vector2(340, 54))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	box.add_child(b)
	return b


## items: [[text, Callable], ...]
func buttons_row(items: Array) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for it: Array in items:
		var b := UiTheme.button(str(it[0]), 20, Vector2(190, 50))
		b.pressed.connect(it[1] as Callable)
		row.add_child(b)
	box.add_child(row)


func gap(height: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = height
	box.add_child(g)
