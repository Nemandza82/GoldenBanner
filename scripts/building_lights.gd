class_name BuildingLights
extends Node
## Real lights for a building sprite (docs/ART-STANDARD.md, "Svetlo i senke").
## Data comes from tools/art/export_lights.py, per building kind in assets/buildings/:
##   <kind>_base.png   sprite with the painted glow toned down (swapped in),
##   <kind>_emit.png   the glow pixels, drawn additively on top (flickers with the flames),
##   <kind>_lights.json light points (texture px) with radius, color and kind.
## Each light point gets a PointLight2D (warm, soft radial falloff, no shadows/normal maps),
## so the ground and passing units are lit. Strength follows Lighting.light_factor().
##
## Usage: BuildingLights.attach(sprite, "tavern")  (Sprite2D; before or after it enters the tree)
## Returns null when the kind has no light data.

const DIR := "res://assets/buildings/"
## Base energy per light kind (multiplied by Lighting.light_factor()).
const ENERGY := {"flame": 0.85, "window": 0.5, "forge": 1.25}
## Warm tint mixed into the sampled pixel color so every light reads as fire/lamp light.
const WARM := Color(1.0, 0.72, 0.42)

static var _light_tex: Texture2D = null
static var _cache: Dictionary = {}

var sprite: Sprite2D
var kind: String
var _lights: Array[PointLight2D] = []
var _info: Array[Dictionary] = []
var _emit: Sprite2D
var _time: float = 0.0


static func attach(s: Sprite2D, building_kind: String) -> BuildingLights:
	var data := _data(building_kind)
	if data.is_empty():
		return null
	var bl := BuildingLights.new()
	bl.name = "BuildingLights"
	bl.sprite = s
	bl.kind = building_kind
	s.add_child(bl)
	return bl


static func _data(k: String) -> Array:
	if _cache.has(k):
		return _cache[k]
	var out: Array = []
	var f := FileAccess.open(DIR + k + "_lights.json", FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Array:
			out = parsed
	_cache[k] = out
	return out


func _ready() -> void:
	_time = randf() * 10.0
	var base := load(DIR + kind + "_base.png") as Texture2D
	if base and base.get_size() == sprite.texture.get_size():
		sprite.texture = base
	var emit_tex := load(DIR + kind + "_emit.png") as Texture2D
	if emit_tex:
		_emit = Sprite2D.new()
		_emit.texture = emit_tex
		_emit.centered = sprite.centered
		_emit.offset = sprite.offset
		_emit.flip_h = sprite.flip_h
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_emit.material = m
		sprite.add_child(_emit)
	var size := sprite.texture.get_size()
	for p: Dictionary in _data(kind):
		var px := Vector2(p.pos[0], p.pos[1])
		if sprite.flip_h:
			px.x = size.x - px.x
		var local := px + sprite.offset - (size / 2.0 if sprite.centered else Vector2.ZERO)
		var l := PointLight2D.new()
		l.texture = _texture()
		var r: float = p.radius
		l.texture_scale = r * 2.0 / 128.0
		var c := Color(p.color[0], p.color[1], p.color[2])
		l.color = c.lerp(WARM, 0.55)
		l.position = local + Vector2(0, 6)  # a little toward the ground in front
		l.shadow_enabled = false
		sprite.add_child(l)
		_lights.append(l)
		_info.append({"kind": String(p.kind), "phase": randf() * 100.0, "speed": randf_range(0.8, 1.3)})
	_apply(0.0)


func _process(delta: float) -> void:
	_time += delta
	_apply(_time)


func _apply(t: float) -> void:
	var lf := Lighting.light_factor()
	var flick_sum := 0.0
	var flames := 0
	for i in _lights.size():
		var info: Dictionary = _info[i]
		var k: String = info.kind
		var f := 1.0
		if k == "flame" or k == "forge":
			var ph: float = info.phase
			var sp: float = info.speed
			f = 0.86 + 0.08 * sin(t * 7.3 * sp + ph) + 0.05 * sin(t * 13.1 * sp + ph * 1.7) + 0.03 * sin(t * 23.0 + ph * 0.3)
			flick_sum += f
			flames += 1
		else:
			f = 0.97 + 0.03 * sin(t * 0.9 + float(info.phase))
		_lights[i].energy = float(ENERGY.get(k, 0.6)) * lf * f
	if _emit:
		var ef := Lighting.emission_factor() * (flick_sum / flames if flames > 0 else 1.0)
		_emit.modulate = Color(ef, ef, ef, 1.0)


static func _texture() -> Texture2D:
	if _light_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 128
		gt.height = 128
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_light_tex = gt
	return _light_tex
