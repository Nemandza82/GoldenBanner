class_name CastShadow
extends Node
## Shared projected shadows (docs/ART-STANDARD.md, "Svetlo i senke").
## Light comes from the front-right (lower right on screen, classic RTS): every standing object
## casts its own alpha silhouette onto the ground behind it, anchored at its base line, squashed
## and leaned toward the UPPER LEFT.
## All shadows draw into ONE CanvasGroup layer (z just above terrain/decals, below every y-sorted
## object); the layer shader blurs and tints the union once, so overlapping shadows never
## darken twice.
##
## Usage (Sprite2D or AnimatedSprite2D; call before or after it enters the tree):
##   CastShadow.attach(sprite)                       # tall prop / building
##   CastShadow.attach(anim_sprite, {"contact": true}) # unit: cast shadow + contact blob
## The sprite's local origin must be its ground point (feet / base), or pass "base_y".
## opts:
##   length (0.5)    shadow length as a fraction of the sprite height (thrown upward)
##   skew (0.65)     sideways lean toward the left per unit of height
##   base_y (0.0)    local y of the ground line if the origin is not at the base
##   contact (false) add a soft ellipse under the object (units)
##   contact_size (Vector2(26, 8)) ellipse radii in px
##   contact_offset (Vector2.ZERO) shift of the ellipse (buildings: up, behind the front walls)
##   foot (none)     buildings on bare terrain: half extents of the footprint diamond (local px,
##                   origin = its center). Sprite parts below the diamond's front edges cast no
##                   shadow, so nothing shows in front of the walls.
##   static (auto)   true = never moves (props): no per-frame update
## WorldMap.build calls CastShadow.set_root(world) so shadows live in the world node; otherwise
## the current scene is used.

const LAYER_NAME := "CastShadowLayer"
const Z_LAYER := -13
const LAYER_SHADER := preload("res://scripts/cast_shadow_layer.gdshader")
const CLIP_SHADER := preload("res://scripts/cast_shadow_clip.gdshader")

static var root_node: Node2D = null
static var _contact_tex: Texture2D = null

var target: CanvasItem
var opts: Dictionary = {}
var _shadow: Sprite2D
var _contact: Sprite2D


static func set_root(root: Node2D) -> void:
	root_node = root


static func attach(sprite: CanvasItem, o: Dictionary = {}) -> CastShadow:
	var c := CastShadow.new()
	c.name = "CastShadow"
	c.target = sprite
	c.opts = o
	sprite.add_child(c)
	return c


static func layer_for(node: Node) -> CanvasGroup:
	var root: Node = root_node if is_instance_valid(root_node) and root_node.is_inside_tree() else node.get_tree().current_scene
	var l := root.get_node_or_null(LAYER_NAME) as CanvasGroup
	if l == null:
		l = CanvasGroup.new()
		l.name = LAYER_NAME
		l.z_index = Z_LAYER
		l.fit_margin = 4.0
		l.clear_margin = 8.0
		var m := ShaderMaterial.new()
		m.shader = LAYER_SHADER
		l.material = m
		root.add_child(l)
	return l


func _ready() -> void:
	var l := layer_for(self)
	_shadow = Sprite2D.new()
	if opts.has("foot"):
		var m := ShaderMaterial.new()
		m.shader = CLIP_SHADER
		m.set_shader_parameter("foot", opts["foot"])
		_shadow.material = m
	l.add_child(_shadow)
	if opts.get("contact", false):
		_contact = Sprite2D.new()
		_contact.texture = _contact_texture()
		var cs: Vector2 = opts.get("contact_size", Vector2(26, 8))
		_contact.scale = cs / 32.0
		l.add_child(_contact)
	if target is AnimatedSprite2D:
		var a := target as AnimatedSprite2D
		a.frame_changed.connect(_sync)
		a.animation_changed.connect(_sync)
	_sync()
	set_process(not opts.get("static", target is Sprite2D))


func _exit_tree() -> void:
	if is_instance_valid(_shadow):
		_shadow.queue_free()
	if is_instance_valid(_contact):
		_contact.queue_free()


func _process(_delta: float) -> void:
	_place()


func _sync() -> void:
	if not is_instance_valid(target) or not is_instance_valid(_shadow):
		return
	if target is AnimatedSprite2D:
		var a := target as AnimatedSprite2D
		_shadow.texture = a.sprite_frames.get_frame_texture(a.animation, a.frame) if a.sprite_frames else null
		_shadow.centered = a.centered
		_shadow.offset = a.offset
		_shadow.flip_h = a.flip_h
	elif target is Sprite2D:
		var s := target as Sprite2D
		_shadow.texture = s.texture
		_shadow.centered = s.centered
		_shadow.offset = s.offset
		_shadow.flip_h = s.flip_h
		_shadow.region_enabled = s.region_enabled
		_shadow.region_rect = s.region_rect
	_place()


func _place() -> void:
	var t := target as Node2D
	if t == null:
		return
	var on := t.is_visible_in_tree()
	_shadow.visible = on
	var a := t.modulate.a * t.self_modulate.a
	_shadow.modulate.a = a
	var sc := t.global_scale
	var k: float = opts.get("skew", 0.65)
	var ln: float = opts.get("length", 0.5)
	var b: float = opts.get("base_y", 0.0)
	# Local (x, y) -> (x + k*(y - b), b + ln*(y - b)): anchored at the base line y = b,
	# squashed by `ln`; y is negative upward, so the top goes up and k leans it left.
	var xa := Vector2(sc.x, 0.0)
	var ya := Vector2(k * sc.y, ln * sc.y)
	var origin := t.global_position + Vector2(-k * b * sc.y, b * sc.y * (1.0 - ln))
	_shadow.global_transform = Transform2D(xa, ya, origin)
	if _contact:
		_contact.visible = on
		_contact.modulate.a = a
		_contact.global_position = t.global_position + Vector2(0, b * sc.y) + (opts.get("contact_offset", Vector2.ZERO) as Vector2) * sc


static func _contact_texture() -> Texture2D:
	if _contact_tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2((x + 0.5 - 32.0) / 32.0, (y + 0.5 - 32.0) / 32.0).length()
				img.set_pixel(x, y, Color(0, 0, 0, 1.0 if d < 0.85 else 0.0))
		_contact_tex = ImageTexture.create_from_image(img)
	return _contact_tex
