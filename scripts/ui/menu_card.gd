class_name MenuCard
extends Control
## Shared layout of the mode menus (Campaign, Random Map): a centered card over the menu
## painting. The page itself is a CardPage (_page); the _clear/_centered/... wrappers keep the
## subclasses short. Esc calls _on_escape().

const BG := "res://assets/ui/menu/menu_bg.png"
const CARD_WIDTH := 600.0

var _box: VBoxContainer
var _page: CardPage


func _ready() -> void:
	theme = UiTheme.make()
	UiScale.fit_control(self)
	add_child(UiTheme.background(BG, 0.55))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_box.custom_minimum_size.x = CARD_WIDTH
	card.add_child(_box)
	_page = CardPage.new(_box, CARD_WIDTH)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_escape()


## Esc: back to the main menu.
func _on_escape() -> void:
	Session.go_main_menu()


func _clear(title: String) -> void:
	_page.clear(title)


func _centered(text: String, size: int, color: Color) -> Label:
	return _page.centered(text, size, color)


func _big_button(text: String, action: Callable) -> Button:
	return _page.big_button(text, action)


func _buttons_row(items: Array) -> void:
	_page.buttons_row(items)


func _gap(height: float) -> void:
	_page.gap(height)
