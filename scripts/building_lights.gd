class_name BuildingLights
extends Node
## Real lights for a building sprite (docs/ART-STANDARD.md, "Svetlo i senke").
## Data comes from tools/art/export_lights.py, per building kind in assets/buildings/:
##   <kind>_base.png     the building unlit (no flames, dark windows, painted glow removed),
##                       swapped in for the sprite texture,
##   <kind>_emit.png     the painted light pixels, drawn on top by building_lights.gdshader
##                       (flames move and flicker, windows glow steadily, the forge breathes),
##   <kind>_emitmap.png  which light every emission pixel belongs to (see the shader),
##   <kind>_lights.json  light points (texture px) with kind and optional radius/energy/color.
## Each light point gets a PointLight2D (soft radial falloff, no shadows/normal maps) driven by
## the same noise as its flame, so the ground and passing units flicker with it.
## Strength follows the time of day (Lighting.light_factor / Lighting.emission_factor).
##
## Usage: BuildingLights.attach(sprite, "tavern")  (Sprite2D; before or after it enters the tree)
## Returns null when the kind has no light data. set_enabled(false) switches everything off.

const DIR := "res://assets/buildings/"
const SHADER := preload("res://scripts/building_lights.gdshader")
const MAX_LIGHTS := 32
## Per light kind: color, energy (x Lighting.light_factor), radius (px), flicker amount, flicker
## speed, position jitter (px), offset of the PointLight2D from the painted light (toward the
## ground in front), emission brightness at night/day.
const PRESETS := {
	"torch": {"color": Color(1.0, 0.6, 0.27), "energy": 1.05, "radius": 84.0, "flicker": 0.22,
		"speed": 1.0, "jitter": 1.5, "offset": Vector2(0, 8), "emit_night": 1.15, "emit_day": 0.95},
	"den_torch": {"color": Color(1.0, 0.5, 0.2), "energy": 0.85, "radius": 80.0, "flicker": 0.28,
		"speed": 1.15, "jitter": 1.5, "offset": Vector2(0, 8), "emit_night": 1.15, "emit_day": 0.95},
	"candle": {"color": Color(1.0, 0.68, 0.34), "energy": 0.6, "radius": 40.0, "flicker": 0.18,
		"speed": 1.3, "jitter": 0.6, "offset": Vector2(0, 3), "emit_night": 1.1, "emit_day": 0.95},
	"lantern": {"color": Color(1.0, 0.72, 0.4), "energy": 0.8, "radius": 50.0, "flicker": 0.07,
		"speed": 0.6, "jitter": 0.0, "offset": Vector2(0, 6), "emit_night": 1.05, "emit_day": 0.8},
	"window": {"color": Color(1.0, 0.66, 0.36), "energy": 0.6, "radius": 46.0, "flicker": 0.03,
		"speed": 0.15, "jitter": 0.0, "offset": Vector2(0, 10), "emit_night": 1.0, "emit_day": 0.5},
	"forge": {"color": Color(1.0, 0.46, 0.16), "energy": 1.45, "radius": 120.0, "flicker": 0.14,
		"speed": 0.35, "jitter": 0.0, "offset": Vector2(0, 14), "emit_night": 1.1, "emit_day": 0.95},
}
const STEADY_KINDS := ["window", "lantern"]
## Steady lights closer than this (px) share one PointLight2D.
const CLUSTER_PX := 34.0

static var _light_tex: Texture2D = null
static var _noise: FastNoiseLite = null
static var _cache: Dictionary = {}

var sprite: Sprite2D
var kind: String
var enabled: bool = true
var _lights: Array[PointLight2D] = []
## Per light point of the json (drives the shader's level/seed arrays).
var _info: Array[Dictionary] = []
## Per PointLight2D: {"light", "members" (indices into _info), "home", "energy", "color"}.
var _groups: Array[Dictionary] = []
var _emit: Sprite2D
var _mat: ShaderMaterial
var _levels := PackedFloat32Array()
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


## The BuildingLights node of a sprite (or null).
static func of(s: Sprite2D) -> BuildingLights:
	if not is_instance_valid(s):
		return null
	return s.get_node_or_null("BuildingLights") as BuildingLights


static func _data(k: String) -> Array:
	if _cache.has(k):
		return _cache[k]
	var out: Array = []
	var f := FileAccess.open(DIR + k + "_lights.json", FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Array:
			for p: Variant in parsed:
				if p is Dictionary and not bool((p as Dictionary).get("off", false)) \
						and PRESETS.has(String((p as Dictionary).get("kind", ""))):
					out.append(p)
	_cache[k] = out.slice(0, MAX_LIGHTS)
	return _cache[k]


## Removes this node with its PointLight2Ds and emission sprite (they hang under the sprite),
## e.g. before attaching the lights of another look (building level change).
func remove() -> void:
	for l in _lights:
		if is_instance_valid(l):
			l.queue_free()
	_lights.clear()
	if is_instance_valid(_emit):
		_emit.queue_free()
	if get_parent():
		get_parent().remove_child(self)
	queue_free()


## Lights on/off (construction, destruction). The emission layer goes with them.
func set_enabled(on: bool) -> void:
	enabled = on
	for l in _lights:
		l.enabled = on
	if _emit:
		_emit.visible = on
	set_process(on)
	if on:
		_apply(_time)


func _ready() -> void:
	_time = randf() * 100.0
	var base := load(DIR + kind + "_base.png") as Texture2D
	if base and base.get_size() == sprite.texture.get_size():
		sprite.texture = base
	var size := sprite.texture.get_size()
	var origin := sprite.offset - (size / 2.0 if sprite.centered else Vector2.ZERO)
	var data := _data(kind)
	var seeds := PackedFloat32Array()
	seeds.resize(MAX_LIGHTS)
	_levels.resize(MAX_LIGHTS)
	for i in data.size():
		var p: Dictionary = data[i]
		var k := String(p.kind)
		var pr: Dictionary = PRESETS[k]
		var px := Vector2(p.pos[0], p.pos[1])
		if sprite.flip_h:
			px.x = size.x - px.x
		var sd := randf() * 1000.0
		seeds[i] = fmod(sd, 97.0)
		var c: Color = pr.color
		if p.has("color"):
			# the painted hue, pulled toward the preset so every light reads as fire
			c = Color(p.color[0], p.color[1], p.color[2]).lerp(c, 0.6)
		_info.append({"kind": k, "seed": sd, "home": origin + px + (pr.offset as Vector2),
			"energy": float(p.get("energy", pr.energy)), "radius": float(p.get("radius", pr.radius)),
			"color": c, "preset": pr})
	_build_groups()
	var emit_tex := load(DIR + kind + "_emit.png") as Texture2D
	var map_tex := load(DIR + kind + "_emitmap.png") as Texture2D
	if emit_tex and map_tex:
		_emit = Sprite2D.new()
		_emit.name = "Emission"
		_emit.texture = emit_tex
		_emit.centered = sprite.centered
		_emit.offset = sprite.offset
		_emit.flip_h = sprite.flip_h
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("data_tex", map_tex)
		_mat.set_shader_parameter("seed", seeds)
		_emit.material = _mat
		sprite.add_child(_emit)
	_apply(_time)
	# switched off before it entered the tree (e.g. attached to a building under construction)
	if not enabled:
		set_enabled(false)


## One PointLight2D per flame/forge; steady lights (windows, lanterns) close together share one
## (the GL Compatibility renderer lights an object with at most 8 lights, the scene with 32).
func _build_groups() -> void:
	for i in _info.size():
		var info: Dictionary = _info[i]
		var steady := String(info.kind) in STEADY_KINDS
		var joined := false
		if steady:
			for g: Dictionary in _groups:
				var lead: Dictionary = _info[(g.members as Array)[0]]
				if String(lead.kind) in STEADY_KINDS 						and (g.home as Vector2).distance_to(info.home) <= CLUSTER_PX:
					(g.members as Array).append(i)
					joined = true
					break
		if not joined:
			_groups.append({"members": [i], "home": info.home})
	for g: Dictionary in _groups:
		var members: Array = g.members
		var home := Vector2.ZERO
		var energy := 0.0
		var radius := 0.0
		var col := Color(0, 0, 0)
		for m: int in members:
			var info: Dictionary = _info[m]
			home += info.home as Vector2
			energy += float(info.energy)
			radius = maxf(radius, float(info.radius))
			col += info.color as Color
		var n := float(members.size())
		home /= n
		var spread := 0.0
		for m: int in members:
			spread = maxf(spread, home.distance_to(_info[m].home as Vector2))
		var l := PointLight2D.new()
		l.texture = _texture()
		l.texture_scale = (radius + spread) * 2.0 / 256.0
		l.color = Color(col.r / n, col.g / n, col.b / n)
		l.position = home
		l.shadow_enabled = false
		sprite.add_child(l)
		_lights.append(l)
		g.home = home
		# merged windows give more light than one, but not n times as much
		g.energy = energy / sqrt(n)
		g.color = l.color
		g.light = l


func _process(delta: float) -> void:
	_time += delta
	# Hidden (den in the fog, building off screen in a hidden parent): nothing to animate.
	if not sprite.is_visible_in_tree():
		return
	_apply(_time)


## Irregular flicker in [1 - a, 1 + a]: two noise octaves plus rare short gusts (dips).
func _flicker(info: Dictionary, t: float) -> float:
	var pr: Dictionary = info.preset
	var a: float = pr.flicker
	var sp: float = pr.speed
	var sd: float = info.seed
	var n := _n(t * 2.6 * sp, sd) * 0.6 + _n(t * 9.0 * sp, sd + 31.0) * 0.4
	var gust := minf(0.0, _n(t * 0.7 * sp, sd + 77.0) + 0.45) * 0.9
	return 1.0 + a * (n + gust)


func _apply(t: float) -> void:
	var lf := Lighting.light_factor()
	var tint := Lighting.tint_color()
	var night := 1.0 - Lighting.daylight
	var flick := PackedFloat32Array()
	flick.resize(_info.size())
	for i in _info.size():
		var info: Dictionary = _info[i]
		var pr: Dictionary = info.preset
		var f := _flicker(info, t)
		flick[i] = f
		var emit := lerpf(float(pr.emit_day), float(pr.emit_night), night) * Lighting.emission_factor()
		# the flame's brightness swings a little harder than its light
		_levels[i] = emit * (1.0 + (f - 1.0) * 1.4)
	for g: Dictionary in _groups:
		var members: Array = g.members
		var lead: Dictionary = _info[members[0]]
		var f := 0.0
		for m: int in members:
			f += flick[m]
		f /= float(members.size())
		var l: PointLight2D = g.light
		# undo the scene tint per channel: color keeps its hue, the gain goes into energy
		var base: Color = g.color
		var comp := Color(base.r / maxf(tint.r, 0.05), base.g / maxf(tint.g, 0.05), base.b / maxf(tint.b, 0.05))
		var gain := maxf(comp.r, maxf(comp.g, comp.b))
		l.color = Color(comp.r / gain, comp.g / gain, comp.b / gain)
		l.energy = float(g.energy) * lf * f * gain
		var j: float = (lead.preset as Dictionary).jitter
		if j > 0.0:
			var sd: float = lead.seed
			l.position = (g.home as Vector2) + Vector2(_n(t * 5.0, sd + 11.0), _n(t * 5.0, sd + 19.0)) * j
	if _mat:
		_mat.set_shader_parameter("level", _levels)
		_mat.set_shader_parameter("tint_comp", Lighting.tint_compensation())


static func _n(x: float, y: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
	return _noise.get_noise_2d(x, y)


static func _texture() -> Texture2D:
	if _light_tex == null:
		# Smooth falloff (no hard rim): bright core, long soft tail.
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.15, 0.4, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.38),
			Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 256
		gt.height = 256
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_light_tex = gt
	return _light_tex
