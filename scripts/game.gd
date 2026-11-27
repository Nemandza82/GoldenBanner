extends Node
## Global game state (autoload "Game"): treasury, messages, selection and the navigation grid.

signal gold_changed(gold: int)
signal message(text: String)

const NAV_CELL := 16
const START_GOLD := 400

var gold: int = START_GOLD
var over: bool = false
## Node that world-space effects (floating text, arrows) are added to.
var world: Node2D = null
## Currently selected entity for the info card; may hold a freed instance.
var selected: Entity = null
var nav: AStarGrid2D = null
var world_rect: Rect2 = Rect2()


func reset(rect: Rect2, world_node: Node2D) -> void:
	gold = START_GOLD
	over = false
	selected = null
	world = world_node
	world_rect = rect
	nav = AStarGrid2D.new()
	var c0 := Vector2i((rect.position / NAV_CELL).floor())
	var c1 := Vector2i((rect.end / NAV_CELL).ceil())
	nav.region = Rect2i(c0, c1 - c0)
	nav.cell_size = Vector2(NAV_CELL, NAV_CELL)
	nav.offset = Vector2(NAV_CELL, NAV_CELL) * 0.5
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	gold_changed.emit(gold)


## Blocks every nav cell whose pixel in the mask is dark (1 mask pixel = 1 nav cell,
## mask covers world_rect starting at its top-left corner).
func load_nav_mask(mask: Image) -> void:
	var c0 := cell_of(world_rect.position)
	for y in mask.get_height():
		for x in mask.get_width():
			if mask.get_pixel(x, y).r < 0.5:
				var c := c0 + Vector2i(x, y)
				if _in_region(c):
					nav.set_point_solid(c, true)


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


func spend(amount: int) -> bool:
	if gold < amount:
		message.emit("Not enough gold!")
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


func say(text: String) -> void:
	message.emit(text)


func float_text(pos: Vector2, text: String, color: Color) -> void:
	if world == null:
		return
	var f := FloatText.new()
	f.setup(text, color)
	f.global_position = pos
	world.add_child(f)


# --- Navigation -----------------------------------------------------------------

func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i((pos / NAV_CELL).floor())


func _in_region(c: Vector2i) -> bool:
	return nav.region.has_point(c)


func is_open(c: Vector2i) -> bool:
	return _in_region(c) and not nav.is_point_solid(c)


func _set_diamond(center: Vector2, half: Vector2, solid: bool) -> void:
	var c0 := cell_of(center - half)
	var c1 := cell_of(center + half)
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var c := Vector2i(x, y)
			if not _in_region(c):
				continue
			var p := Vector2(c) * NAV_CELL + Vector2(NAV_CELL, NAV_CELL) * 0.5 - center
			if absf(p.x) / half.x + absf(p.y) / half.y <= 1.0:
				nav.set_point_solid(c, solid)


func block_diamond(center: Vector2, half: Vector2) -> void:
	_set_diamond(center, half, true)


func unblock_diamond(center: Vector2, half: Vector2) -> void:
	_set_diamond(center, half, false)


func block_circle(center: Vector2, r: float) -> void:
	_set_diamond(center, Vector2(r, r * 0.6), true)


func is_area_free(center: Vector2, half: Vector2) -> bool:
	if not world_rect.grow(-40.0).has_point(center):
		return false
	var c0 := cell_of(center - half)
	var c1 := cell_of(center + half)
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			if not is_open(Vector2i(x, y)):
				return false
	return true


func _nearest_open(c: Vector2i) -> Vector2i:
	if is_open(c):
		return c
	for r in range(1, 8):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var n := c + Vector2i(x, y)
				if is_open(n):
					return n
	return c


func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if nav == null:
		return PackedVector2Array([to])
	var a := _nearest_open(cell_of(from))
	var b := _nearest_open(cell_of(to))
	if not is_open(a) or not is_open(b):
		return PackedVector2Array([to])
	var path := nav.get_point_path(a, b, true)
	if path.size() > 0 and is_open(cell_of(to)):
		path[path.size() - 1] = to
	return path
