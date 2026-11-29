class_name UiScale
extends RefCounted
## UI scale for big windows. The world is always drawn at 1x (1 art px = 1 screen px, integer
## stretch, base 1280x720), so on a 1080p window the UI would look small; the UI (HUD, menus)
## is scaled instead: factor = viewport height / REFERENCE_HEIGHT, at least 1, in 0.05 steps.
## 720p -> 1.0, 1080p -> 1.25, 1440p -> 1.65.

const REFERENCE_HEIGHT := 864.0


static func factor_for(viewport_size: Vector2) -> float:
	return maxf(1.0, snappedf(viewport_size.y / REFERENCE_HEIGHT, 0.05))


static func factor(node: Node) -> float:
	return factor_for(node.get_viewport().get_visible_rect().size) if node.is_inside_tree() else 1.0


## Scales a CanvasLayer's UI: the layer is scaled and `root` (its full-screen Control) gets the
## unscaled size, so anchors keep working. Follows window resizes.
static func fit_layer(layer: CanvasLayer, root: Control) -> void:
	var apply := func() -> void:
		var vp := layer.get_viewport().get_visible_rect().size
		var s := factor_for(vp)
		layer.scale = Vector2(s, s)
		_smooth(root, s)
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = Vector2.ZERO
		root.size = vp / s
	apply.call()
	_follow(layer, apply)


## Same for a full-screen Control in the scene tree (menu screens): the control itself is scaled.
static func fit_control(root: Control) -> void:
	var apply := func() -> void:
		var vp := root.get_viewport().get_visible_rect().size
		var s := factor_for(vp)
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = Vector2.ZERO
		root.scale = Vector2(s, s)
		_smooth(root, s)
		root.size = vp / s
	apply.call()
	_follow(root, apply)


## The project filter is nearest (pixel-art world). A UI drawn at a non-integer scale with nearest
## filtering gets blurry/uneven text, so scaled UI uses linear filtering; the font is imported with
## oversampling 2 (assets/fonts/Alegreya.ttf.import), so glyphs are rasterized at 2x and stay sharp.
static func _smooth(root: Control, s: float) -> void:
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if is_equal_approx(s, roundf(s)) 			else CanvasItem.TEXTURE_FILTER_LINEAR


static func _follow(owner: Node, apply: Callable) -> void:
	var vp := owner.get_viewport()
	vp.size_changed.connect(apply)
	owner.tree_exiting.connect(func() -> void:
		if vp.size_changed.is_connected(apply):
			vp.size_changed.disconnect(apply), CONNECT_ONE_SHOT)
