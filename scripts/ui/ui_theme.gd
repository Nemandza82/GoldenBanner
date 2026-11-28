class_name UiTheme
extends RefCounted
## Shared look of the menu screens (same palette as the in-game HUD: Alegreya, dark panels,
## bronze borders, gold text) and small widget helpers.

const FONT := preload("res://assets/fonts/Alegreya.ttf")
const GOLD := Color(0.9, 0.78, 0.55)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.6)
const TEXT := Color(0.86, 0.84, 0.8)
const MUTED := Color(0.62, 0.58, 0.52)
const BORDER := Color(0.42, 0.33, 0.2)
const RED := Color(0.62, 0.14, 0.12)
const PANEL_BG := Color(0.07, 0.065, 0.06, 0.94)


static func make() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 18
	t.set_stylebox("panel", "PanelContainer", panel_box())
	var btn := _box(Color(0.13, 0.11, 0.09), BORDER, 2, 9)
	var hover := _box(Color(0.22, 0.17, 0.11), GOLD, 2, 9)
	var pressed := _box(Color(0.3, 0.22, 0.12), GOLD, 2, 9)
	var disabled := _box(Color(0.09, 0.085, 0.08), Color(0.25, 0.22, 0.18), 2, 9)
	for cls in ["Button"]:
		t.set_stylebox("normal", cls, btn)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, GOLD)
		t.set_color("font_hover_color", cls, GOLD_BRIGHT)
		t.set_color("font_pressed_color", cls, GOLD_BRIGHT)
		t.set_color("font_hover_pressed_color", cls, GOLD_BRIGHT)
		t.set_color("font_disabled_color", cls, Color(0.45, 0.42, 0.38))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color.BLACK)
	t.set_constant("outline_size", "Label", 4)
	var edit := _box(Color(0.04, 0.035, 0.03), BORDER, 2, 8)
	var edit_focus := _box(Color(0.05, 0.045, 0.04), GOLD, 2, 8)
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", edit_focus)
	t.set_color("font_color", "LineEdit", GOLD_BRIGHT)
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_color("selection_color", "LineEdit", Color(0.5, 0.38, 0.18, 0.6))
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.06, 0.055, 0.05, 0.96), BORDER, 1, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	return t


static func panel_box() -> StyleBoxFlat:
	var bg := _box(PANEL_BG, BORDER, 2, 16)
	bg.shadow_color = Color(0, 0, 0, 0.55)
	bg.shadow_size = 8
	return bg


static func _box(bg: Color, border: Color, width: int, margin: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(3)
	b.set_content_margin_all(margin)
	return b


static func label(text: String, size: int = 18, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, size: int = 22, min_size: Vector2 = Vector2(260, 52)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	return b


## A gold ornament line: ── ◆ ──
static func divider(width: float = 260.0) -> Control:
	var c := _Divider.new()
	c.custom_minimum_size = Vector2(width, 14)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Full-screen painted background (scaled to cover the window, smooth filtering).
static func background(path: String, dim: float = 0.0) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := TextureRect.new()
	tex.texture = load(path)
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tex)
	if dim > 0.0:
		var shade := ColorRect.new()
		shade.color = Color(0.01, 0.01, 0.012, dim)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(shade)
	return root


class _Divider extends Control:
	func _draw() -> void:
		var y := size.y * 0.5
		var cx := size.x * 0.5
		draw_line(Vector2(0, y), Vector2(cx - 12, y), UiTheme.BORDER.lerp(UiTheme.GOLD, 0.4), 1.5)
		draw_line(Vector2(cx + 12, y), Vector2(size.x, y), UiTheme.BORDER.lerp(UiTheme.GOLD, 0.4), 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(cx, y - 6), Vector2(cx + 6, y), Vector2(cx, y + 6), Vector2(cx - 6, y)]), UiTheme.GOLD)
