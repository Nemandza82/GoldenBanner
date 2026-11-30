class_name EntityOverlay
extends Node2D
## Draws HP bar, selection ring and the golden bounty banner above an Entity.

const FLAG_TEX := preload("res://assets/ui/bounty_flag.png")

var entity: Entity
var _flag: Sprite2D
var _flag_label: Label
var _t: float = 0.0


func _ready() -> void:
	z_index = 40
	_flag = Sprite2D.new()
	_flag.texture = FLAG_TEX
	_flag.visible = false
	add_child(_flag)
	_flag_label = Label.new()
	_flag_label.add_theme_font_size_override("font_size", 11)
	_flag_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	_flag_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_flag_label.add_theme_constant_override("outline_size", 4)
	_flag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flag_label.size = Vector2(60, 16)
	_flag.add_child(_flag_label)


func _process(delta: float) -> void:
	_t += delta
	var has_bounty := entity.bounty > 0 and entity.is_alive()
	_flag.visible = has_bounty
	if has_bounty:
		_flag.modulate = Color(0.7, 0.85, 1.0) if entity is ExploreFlag else Color.WHITE
		_flag.position = Vector2(0, -entity.bar_height - 30.0 + sin(_t * 3.0) * 2.0)
		_flag_label.text = "%dg" % entity.bounty
		_flag_label.position = Vector2(-30, -42)
	queue_redraw()


func _draw() -> void:
	if not entity.is_alive():
		return
	var selected := Game.selected == entity
	# The selection ring is a GroundRing (drawn below the sprite), see Unit / Building.
	# Units (heroes, monsters) always show their bar; buildings only when hurt/selected/bountied.
	if entity.show_hp_bar and (entity is Unit or entity.hp < entity.max_hp or selected or entity.bounty > 0):
		var w := clampf(entity.radius * 2.4, 22.0, 70.0)
		var y := -entity.bar_height
		draw_rect(Rect2(-w / 2.0 - 1, y - 1, w + 2, 5), Color(0, 0, 0, 0.8))
		var frac := clampf(entity.hp / entity.max_hp, 0.0, 1.0)
		var col := Color(0.75, 0.15, 0.12) if entity.is_in_group("monsters") or entity.is_in_group("lairs") \
				else Color(0.3, 0.75, 0.3)
		draw_rect(Rect2(-w / 2.0, y, w * frac, 3), col)
	# Buildings training a hero or being upgraded show a small gold progress bar above them.
	if entity is Building and (entity as Building).activity_fraction() >= 0.0:
		var bw := 60.0
		var by := -entity.bar_height - 9.0
		var af := (entity as Building).activity_fraction()
		draw_rect(Rect2(-bw / 2.0 - 1, by - 1, bw + 2, 5), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-bw / 2.0, by, bw * af, 3), Color(0.95, 0.78, 0.3) if (entity as Building).upgrading else Color(0.6, 0.8, 1.0))
	# Heroes and monsters always show their level in a small badge at the left end of the bar
	# (gold for heroes, red for monsters).
	if entity is Hero or entity is Monster:
		var lvl: int = (entity as Hero).level if entity is Hero else (entity as Monster).level
		var hero := entity is Hero
		var lw := clampf(entity.radius * 2.4, 22.0, 70.0)
		# Two-digit levels (10-30) get a wider badge.
		var bw := 11.0 if lvl < 10 else 15.0
		var p := Vector2(-lw / 2.0 - bw - 2.0, -entity.bar_height - 5.0)
		draw_rect(Rect2(p, Vector2(bw, 11)), Color(0.08, 0.07, 0.05, 0.9))
		draw_rect(Rect2(p, Vector2(bw, 11)), Color(0.9, 0.75, 0.4, 0.9) if hero else Color(0.85, 0.3, 0.25, 0.9), false, 1.0)
		var font := ThemeDB.fallback_font
		draw_string(font, p + Vector2(0, 9), str(lvl), HORIZONTAL_ALIGNMENT_CENTER, bw, 9,
				Color(1, 0.88, 0.5) if hero else Color(1, 0.62, 0.55))
