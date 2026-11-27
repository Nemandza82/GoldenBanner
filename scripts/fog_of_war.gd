class_name FogOfWar
extends RefCounted
## Fog-of-war grid over the world: explored cells stay revealed, visible cells are inside a
## sight radius (castle, buildings, heroes, explore flags) right now. Pure logic; FogView draws it.

var rect: Rect2
var cell: float
var width: int
var height: int
## 1 = explored at some point.
var explored: PackedByteArray
## 1 = inside someone's sight right now.
var seen: PackedByteArray
## Bumped on every change so the view knows when to redraw.
var version: int = 0


func _init(world_rect: Rect2, cell_size: float) -> void:
	rect = world_rect
	cell = cell_size
	width = int(ceilf(rect.size.x / cell))
	height = int(ceilf(rect.size.y / cell))
	explored.resize(width * height)
	seen.resize(width * height)


func _index(pos: Vector2) -> int:
	var x := int((pos.x - rect.position.x) / cell)
	var y := int((pos.y - rect.position.y) / cell)
	if x < 0 or y < 0 or x >= width or y >= height:
		return -1
	return y * width + x


func is_visible(pos: Vector2) -> bool:
	var i := _index(pos)
	return i >= 0 and seen[i] == 1


func is_explored(pos: Vector2) -> bool:
	var i := _index(pos)
	return i >= 0 and explored[i] == 1


## Marks the area around `pos` as explored (seen before, shown dimmed).
func reveal(pos: Vector2, r: float) -> void:
	for y in height:
		for x in width:
			var c := rect.position + Vector2(x + 0.5, y + 0.5) * cell
			if c.distance_squared_to(pos) <= r * r:
				explored[y * width + x] = 1
	version += 1


## sources: Array of [position: Vector2, radius: float].
func update(sources: Array) -> void:
	var now := PackedByteArray()
	now.resize(width * height)
	for s: Array in sources:
		var p: Vector2 = s[0]
		var r: float = s[1]
		var x0 := maxi(0, int((p.x - r - rect.position.x) / cell))
		var x1 := mini(width - 1, int((p.x + r - rect.position.x) / cell))
		var y0 := maxi(0, int((p.y - r - rect.position.y) / cell))
		var y1 := mini(height - 1, int((p.y + r - rect.position.y) / cell))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var c := rect.position + Vector2(x + 0.5, y + 0.5) * cell
				if c.distance_squared_to(p) <= r * r:
					now[y * width + x] = 1
	var changed := now != seen
	seen = now
	for i in seen.size():
		if seen[i] == 1 and explored[i] == 0:
			explored[i] = 1
			changed = true
	if changed:
		version += 1
