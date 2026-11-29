class_name BuildingFlags
extends Node2D
## Waving pole flags of a building sprite (presentation only), like BuildingSmoke.
## tools/art/export_buildings.py cuts each pennant's cloth out of the sprite into <key>_flags.png and
## writes meta "flags": [{"rect": [x0, y0, x1, y1], "pole": [x, y], "dir": 1|-1}] (sprite px) and
## "flags_tex". Each flag is a Sprite2D showing its region of that texture with
## building_flags.gdshader (travelling wave, whole-pixel offsets, random phase and speed). As a child
## of the building sprite it is lit and tinted like the building; the cast shadow keeps the painted
## silhouette without the cloth.
##   BuildingFlags.attach(sprite, meta) -> BuildingFlags or null (no flags)
##   set_enabled(on): still while the building is under construction or destroyed.

const ART_DIR := "res://assets/buildings/"
const SHADER := preload("res://scripts/building_flags.gdshader")
## Free border around the cloth rect so the swing is not clipped (px).
const MARGIN := 3

var _mats: Array[ShaderMaterial] = []


static func attach(sprite: Sprite2D, meta: Dictionary) -> BuildingFlags:
	var flags: Array = meta.get("flags", [])
	if flags.is_empty() or not meta.has("flags_tex"):
		return null
	var path := ART_DIR + String(meta["flags_tex"])
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var anchor: Array = meta.get("anchor", [0.0, 0.0])
	var origin := -Vector2(float(anchor[0]), float(anchor[1]))  # sprite px (0, 0) in local coords
	var bf := BuildingFlags.new()
	bf.name = "BuildingFlags"
	for f: Variant in flags:
		bf._add_flag(f as Dictionary, tex, origin)
	sprite.add_child(bf)
	return bf


static func of(sprite: Sprite2D) -> BuildingFlags:
	if not is_instance_valid(sprite):
		return null
	return sprite.get_node_or_null("BuildingFlags") as BuildingFlags


func set_enabled(on: bool) -> void:
	for m in _mats:
		m.set_shader_parameter("strength", 1.0 if on else 0.0)


func remove() -> void:
	get_parent().remove_child(self)
	queue_free()


func _add_flag(f: Dictionary, tex: Texture2D, origin: Vector2) -> void:
	var r: Array = f["rect"]
	var cloth := Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))
	var dir := float(f.get("dir", 1))
	var pole_x := float((f["pole"] as Array)[0])
	var region := cloth.grow(MARGIN)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = region
	s.position = origin + region.position
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("cloth", Vector4(cloth.position.x, cloth.position.y, cloth.end.x, cloth.end.y))
	m.set_shader_parameter("pole_x", pole_x)
	m.set_shader_parameter("dir", dir)
	# Longer cloth: a bit more swing and a longer wave. Own phase and speed per flag (not in sync).
	m.set_shader_parameter("amp", clampf(cloth.size.x / 14.0, 1.0, 2.0))
	m.set_shader_parameter("wavelength", maxf(10.0, cloth.size.x * 0.8))
	m.set_shader_parameter("speed", randf_range(0.8, 1.25))
	m.set_shader_parameter("phase", randf() * TAU)
	s.material = m
	_mats.append(m)
	add_child(s)
