class_name Lighting
extends RefCounted
## Scene lighting in one place (docs/ART-STANDARD.md, "Svetlo i senke"):
##  - a CanvasModulate dusk tint over the world canvas (HUD layers are not affected),
##  - the strength of every warm light (BuildingLights reads light_factor()/emission_factor()),
##  - the CastShadow (sun) shadow opacity.
## set_daylight(t) drives all three together: 1 = full day (no tint, faint lamps, strong sun
## shadows), 0 = night (dark blue tint, bright lamps, almost no sun shadows).
## This only prepares an optional day/night cycle; the game uses the default dusk value.

const DEFAULT_DAYLIGHT := 0.7
const TINT_DAY := Color(1.0, 0.98, 0.95)
const TINT_NIGHT := Color(0.28, 0.31, 0.46)
const SHADOW_DAY := 0.9

static var daylight: float = DEFAULT_DAYLIGHT
static var _tint: CanvasModulate = null


## Called by WorldMap.build: adds the tint node to the world and applies the current daylight.
static func setup(root: Node2D) -> void:
	_tint = root.get_node_or_null("SceneTint") as CanvasModulate
	if _tint == null:
		_tint = CanvasModulate.new()
		_tint.name = "SceneTint"
		root.add_child(_tint)
	set_daylight(daylight)


static func set_daylight(t: float) -> void:
	daylight = clampf(t, 0.0, 1.0)
	if is_instance_valid(_tint):
		_tint.color = tint_color()
	var root := CastShadow.root_node
	if is_instance_valid(root):
		var layer := root.get_node_or_null(CastShadow.LAYER_NAME) as CanvasGroup
		if layer and layer.material is ShaderMaterial:
			(layer.material as ShaderMaterial).set_shader_parameter("opacity", shadow_opacity())


## Sun shadow strength: full through day and dusk, fading out only toward full night.
static func shadow_opacity() -> float:
	return SHADOW_DAY * smoothstep(0.0, 0.4, daylight)


## Current scene tint (CanvasModulate color).
static func tint_color() -> Color:
	return TINT_NIGHT.lerp(TINT_DAY, _curve(daylight))


## Multiplier for PointLight2D energy (lamps matter more when it is dark). The CanvasModulate
## tint also darkens (and blues) the light, so BuildingLights divides each light color by
## tint_color() on top of this (lamplight stays warm at night).
static func light_factor() -> float:
	return lerpf(1.25, 0.45, daylight)


## Overall multiplier for the emission layers (painted flames/windows); BuildingLights adds the
## per-kind day/night curve on top.
static func emission_factor() -> float:
	return 1.0


## Factor that undoes the scene tint for unshaded emission pixels (1 when the renderer already
## skips CanvasModulate for unshaded items).
static func tint_compensation() -> Vector3:
	return Vector3.ONE


static func _curve(t: float) -> float:
	# Keep dusk readable: the tint darkens slowly at first, quickly near night.
	return 1.0 - pow(1.0 - t, 1.6)
