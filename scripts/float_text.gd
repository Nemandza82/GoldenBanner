class_name FloatText
extends Node2D
## Short rising text in the world (gold rewards, level ups).

var _label: Label
var _t: float = 0.0


func setup(text: String, color: Color) -> void:
	_label = Label.new()
	_label.text = text
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(80, 16)
	_label.position = Vector2(-40, -8)
	add_child(_label)


func _ready() -> void:
	z_index = 60


func _process(delta: float) -> void:
	_t += delta
	position.y -= 18.0 * delta
	modulate.a = clampf(1.6 - _t, 0.0, 1.0)
	if _t > 1.6:
		queue_free()
