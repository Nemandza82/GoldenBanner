class_name BuildingSmoke
extends Node2D
## Animated chimney smoke for a building sprite (presentation only).
## Chimney mouths come from the building meta ("smoke": [[x, y], ...] in local world px relative to
## the building position; written by tools/art/export_buildings.py, which also erases the painted
## smoke from the sprite). Each mouth gets a CPUParticles2D emitting soft pixel puffs that rise,
## drift with the wind, grow and fade.
##   BuildingSmoke.attach(sprite, meta) -> BuildingSmoke or null (no chimney)
##   set_enabled(on): off during construction / after destruction (like BuildingLights).

const PUFF_SIZE := 10
## Wind: smoke leans slightly to the right as it rises (as painted in the concept).
const WIND := Vector2(4.0, 0.0)

static var _puff_tex: Texture2D = null

var _emitters: Array[CPUParticles2D] = []


static func attach(sprite: Sprite2D, meta: Dictionary) -> BuildingSmoke:
	var pts: Array = meta.get("smoke", [])
	if pts.is_empty():
		return null
	var s := BuildingSmoke.new()
	s.name = "BuildingSmoke"
	# Points are relative to the building position; the sprite sits at the building origin.
	for p: Variant in pts:
		var a := p as Array
		s._add_emitter(Vector2(float(a[0]), float(a[1])))
	sprite.add_child(s)
	return s


static func of(sprite: Sprite2D) -> BuildingSmoke:
	if not is_instance_valid(sprite):
		return null
	return sprite.get_node_or_null("BuildingSmoke") as BuildingSmoke


func set_enabled(on: bool) -> void:
	for e in _emitters:
		e.emitting = on
	visible = on


func remove() -> void:
	get_parent().remove_child(self)
	queue_free()


func _add_emitter(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.texture = _puff()
	p.amount = 22
	p.lifetime = 4.5
	p.preprocess = 4.5  # already smoking when the building appears
	p.randomness = 0.4
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.5
	p.direction = Vector2(0.15, -1.0)
	p.spread = 12.0
	p.gravity = WIND
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 11.0
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.6))
	grow.add_point(Vector2(1.0, 2.4))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.92, 0.9, 0.86, 0.0))
	fade.set_color(1, Color(0.72, 0.7, 0.68, 0.0))
	fade.add_point(0.06, Color(0.92, 0.9, 0.86, 0.9))
	fade.add_point(0.55, Color(0.82, 0.8, 0.77, 0.55))
	p.color_ramp = fade
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Smoke is drawn above the building (it rises over the roof) but under the HUD.
	p.z_index = 2
	add_child(p)
	_emitters.append(p)


## A soft round pixel puff (generated once): a filled circle with a 1-px darker rim, no blur.
static func _puff() -> Texture2D:
	if _puff_tex != null:
		return _puff_tex
	var img := Image.create(PUFF_SIZE, PUFF_SIZE, false, Image.FORMAT_RGBA8)
	var c := Vector2(PUFF_SIZE, PUFF_SIZE) / 2.0 - Vector2(0.5, 0.5)
	var r := PUFF_SIZE / 2.0 - 0.5
	for y in PUFF_SIZE:
		for x in PUFF_SIZE:
			var d := Vector2(x, y).distance_to(c)
			if d <= r - 1.0:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif d <= r:
				img.set_pixel(x, y, Color(0.85, 0.85, 0.85, 0.7))
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex
