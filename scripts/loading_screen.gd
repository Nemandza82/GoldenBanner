class_name LoadingScreen
extends CanvasLayer
## Full-screen loading card shown while main.gd builds a map (layout, terrain, props, nav,
## buildings): the map's name, a progress bar, a status line and a tip, in the menus' dark and
## gold style. main.gd calls step() between build stages (yielding a frame so it is drawn) and
## finish() at the end, which fades the card out into the game.

const TIPS: Array[String] = [
	"Heroes are never commanded: put bounties on lairs and monsters to send them.",
	"Explore flags reveal hidden lairs: the first hero to reach one earns its reward.",
	"A boss guards its lair: the lair can't be destroyed while the boss lives.",
	"Wounded heroes rest in the castle for free, or in the tavern if they can pay.",
	"Workers build and repair faster than buildings do on their own: keep them safe.",
	"Guard towers shoot farther than they look, but each new tower costs more.",
	"Mages burn whole packs and ignore physical resistance: the answer to wraiths.",
	"Priestesses heal the hero they follow; holy damage burns the undead.",
	"Heroes spend their gold in your town: the tax goes back to your treasury.",
	"Guild level 4 opens one more slot and makes every hero of that guild stronger.",
]

var _bar: ProgressBar
var _status: Label
var _root: Control
var _shown := 0.0
var _target := 0.0


## map_name: shown as the title; subtitle e.g. "Random map · XL · Hard".
func setup(map_name: String, subtitle: String = "") -> LoadingScreen:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiTheme.make()
	add_child(_root)
	var bg := UiTheme.background("res://assets/ui/menu/menu_bg.png", 0.72)
	_root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(640, 0)
	center.add_child(v)
	var title := UiTheme.label(map_name.to_upper(), 40, UiTheme.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	if subtitle != "":
		var sub := UiTheme.label(subtitle, 18, UiTheme.MUTED)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)
	var d := UiTheme.divider(380)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(620, 18)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.045, 0.04, 0.95)
	back.border_color = UiTheme.BORDER
	back.set_border_width_all(2)
	back.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.GOLD
	fill.set_corner_radius_all(2)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	v.add_child(_bar)
	_status = UiTheme.label("Preparing...", 19, UiTheme.TEXT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status)
	var tip := UiTheme.label("Tip: " + TIPS.pick_random(), 16, UiTheme.MUTED)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(620, 0)
	v.add_child(tip)
	return self


func _ready() -> void:
	UiScale.fit_layer(self, _root)  # needs the viewport (in the tree)


## Sets the status line and the bar (0..1). The caller yields a frame so it gets drawn.
func step(text: String, fraction: float) -> void:
	_status.text = text
	_target = clampf(fraction, 0.0, 1.0)
	_shown = maxf(_shown, _target)
	_bar.value = _shown


## Full bar, then fade out and free.
func finish() -> void:
	step("Ready", 1.0)
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.45).set_delay(0.1)
	tw.tween_callback(queue_free)
