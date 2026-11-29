class_name UnitView
extends AnimatedSprite2D
## Presentation of a Unit: picks animation + facing direction from the unit's state.
## Frames come from res://assets/units/<kind>/<anim>_<dir>_<i>.png. A direction without frames
## falls back to its mirror image (W<->E, NW<->NE, SW<->SE), then to the nearest direction.

const DIRS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const MIRROR := {"E": "W", "W": "E", "NE": "NW", "NW": "NE", "SE": "SW", "SW": "SE", "N": "N", "S": "S"}
const FPS := {"walk": 10.0, "attack": 10.0, "death": 7.0, "work": 8.0, "cast": 8.0, "howl": 8.0}
## Walk animations are played at FPS.walk for a unit moving at this speed and scaled with
## the unit's actual speed, so feet don't slide.
const WALK_REF_SPEED := 60.0

static var _cache: Dictionary = {}

var unit: Unit
## Tint for stand-in art.
var _tint: Color = Color.WHITE
var _base: String = ""
var _dir: String = ""


func setup(u: Unit) -> void:
	unit = u
	sprite_frames = frames_for(u.unit_kind)
	# No art yet: borrow another unit's frames, tinted / scaled (Config "placeholder").
	if sprite_frames.get_animation_names().is_empty():
		var ph: Dictionary = u.placeholder
		sprite_frames = frames_for(ph.get("art", "wolf"))
		_tint = ph.get("tint", Color.WHITE)
		scale = Vector2.ONE * float(ph.get("scale", 1.0))
	if sprite_frames.get_animation_names().is_empty():
		sprite_frames = frames_for("wolf")  # last resort: never crash on missing art
	var first: String = sprite_frames.get_animation_names()[0]
	var tex := sprite_frames.get_frame_texture(first, 0)
	offset = Vector2(0, -tex.get_height() / 2.0 + 3.0 - u.fly_height)
	_update(true)
	# Local (0, 0) is at the feet (offset above); the shadow follows frame, flip and fade.
	if u.fly_height > 0.0:
		# Flyers: a flat, small shadow on the ground under the raised sprite.
		CastShadow.attach(self, {"contact": true, "contact_size": Vector2(14, 5) * u.shadow_scale,
			"contact_offset": Vector2(6, 3), "length": 0.1, "skew": 0.25})
	else:
		CastShadow.attach(self, {"contact": true, "contact_size": Vector2(14, 5) * u.shadow_scale, "length": 0.35})


static func frames_for(kind: String) -> SpriteFrames:
	if _cache.has(kind):
		return _cache[kind]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim: String in FPS:
		for d: String in DIRS:
			var textures: Array[Texture2D] = []
			for i in 8:
				var p := "res://assets/units/%s/%s_%s_%d.png" % [kind, anim, d, i]
				if not ResourceLoader.exists(p):
					break
				textures.append(load(p))
			if textures.is_empty():
				continue
			var n := "%s_%s" % [anim, d]
			sf.add_animation(n)
			sf.set_animation_speed(n, FPS[anim])
			sf.set_animation_loop(n, anim == "walk" or anim == "work")
			for t in textures:
				sf.add_frame(n, t)
	_cache[kind] = sf
	return sf


func _has_base(base: String) -> bool:
	for n in sprite_frames.get_animation_names():
		if String(n).begins_with(base + "_"):
			return true
	return false


static func dir_name(v: Vector2) -> String:
	var idx := int(roundf(v.angle() / (PI / 4.0)))
	return DIRS[(idx % 8 + 8) % 8]


## Returns [animation name, flip_h] for the wanted base animation and direction.
func _resolve(base: String, dir: String) -> Array:
	var idx := DIRS.find(dir)
	for step in [0, 1, -1, 2, -2, 3, -3, 4]:
		var d: String = DIRS[(idx + step + 8) % 8]
		if sprite_frames.has_animation("%s_%s" % [base, d]):
			return ["%s_%s" % [base, d], false]
		var m: String = MIRROR[d]
		if sprite_frames.has_animation("%s_%s" % [base, m]):
			return ["%s_%s" % [base, m], true]
	return [sprite_frames.get_animation_names()[0], false]


func _process(_delta: float) -> void:
	_update(false)


func _update(force: bool) -> void:
	if unit == null:
		return
	var base := "walk"
	if unit.dead:
		base = "death"
	elif unit.special_left > 0.0 and _has_base(unit.special_anim):
		# One-off animations (boss howl), played once while special_left runs.
		base = unit.special_anim
	elif unit.working:
		# Workers hammering: their own "work" animation, else the attack one.
		base = "work" if _has_base("work") else "attack"
	elif unit.attack_anim_left > 0.0:
		# Spells (healing): their own "cast" animation, else the attack one.
		base = "cast" if unit.casting and _has_base("cast") else "attack"
	var dir := dir_name(unit.facing)
	if force or base != _base or dir != _dir:
		var r := _resolve(base, dir)
		flip_h = r[1]
		var keep_frame := frame if base == _base else 0
		play(r[0])
		if base == "walk":
			frame = mini(keep_frame, sprite_frames.get_frame_count(r[0]) - 1)
		_base = base
		_dir = dir
	speed_scale = unit.speed / WALK_REF_SPEED if base == "walk" else 1.0
	if base == "walk":
		if unit.is_moving:
			if not is_playing():
				play()
		else:
			pause()
			frame = 0
	var flash := 1.0 + unit.hit_flash * 6.0
	modulate = Color(flash, flash, flash, unit.fade * (0.35 if unit.is_ghost() else 1.0)) * _tint
