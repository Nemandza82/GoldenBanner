class_name FogOfWar
extends RefCounted
## Fog-of-war grid over the world: explored cells stay revealed, visible cells are inside a
## sight radius (castle, buildings, heroes, explore flags) right now. Pure logic; FogView draws it.
## Updates are incremental (cost follows the sight areas, not the map size) so XL maps stay cheap.

## Overlay alpha per cell as a byte (FogView uploads `shade` as an R8 texture).
const SHADE_UNEXPLORED := 255  # opaque: nothing of unexplored land shows (user 2026-11-29)
const SHADE_REMEMBERED := 115  # ~0.45
const SHADE_VISIBLE := 0

var rect: Rect2
var cell: float
var width: int
var height: int
## 1 = explored at some point. Assigning it (save load) rebuilds the shade.
var explored: PackedByteArray:
	get:
		return _explored
	set(v):
		_explored = v
		_rebuild_shade()
## 1 = inside someone's sight right now.
var seen: PackedByteArray
## Overlay alpha bytes, kept in sync with `seen`/`explored`.
var shade: PackedByteArray
## Bumped on every change so the view knows when to redraw.
var version: int = 0

var _explored: PackedByteArray
## Cells seen in the last update, and a per-cell stamp of the update that last saw them.
var _seen_list := PackedInt32Array()
var _stamp := PackedInt32Array()
var _tick: int = 0


func _init(world_rect: Rect2, cell_size: float) -> void:
	rect = world_rect
	cell = cell_size
	width = int(ceilf(rect.size.x / cell))
	height = int(ceilf(rect.size.y / cell))
	var n := width * height
	_explored.resize(n)
	seen.resize(n)
	_stamp.resize(n)
	shade.resize(n)
	shade.fill(SHADE_UNEXPLORED)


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
	return i >= 0 and _explored[i] == 1


## Cell bounds [x0, y0, x1, y1] (inclusive) of a circle, clamped to the grid.
func _box(p: Vector2, r: float) -> Array[int]:
	return [
		maxi(0, int((p.x - r - rect.position.x) / cell)),
		maxi(0, int((p.y - r - rect.position.y) / cell)),
		mini(width - 1, int((p.x + r - rect.position.x) / cell)),
		mini(height - 1, int((p.y + r - rect.position.y) / cell)),
	]


## Marks the area around `pos` as explored (seen before, shown dimmed).
func reveal(pos: Vector2, r: float) -> void:
	var b := _box(pos, r)
	var changed := false
	for y in range(b[1], b[3] + 1):
		for x in range(b[0], b[2] + 1):
			var c := rect.position + Vector2(x + 0.5, y + 0.5) * cell
			if c.distance_squared_to(pos) > r * r:
				continue
			var i := y * width + x
			if _explored[i] == 0:
				_explored[i] = 1
				if seen[i] == 0:
					shade[i] = SHADE_REMEMBERED
				changed = true
	if changed:
		version += 1


## sources: Array of [position: Vector2, radius: float]. Returns how many cells each source
## explored for the first time (same order as `sources`; scouting XP).
func update(sources: Array) -> PackedInt32Array:
	_tick += 1
	var now := PackedInt32Array()
	var changed := false
	var fresh := PackedInt32Array()
	fresh.resize(sources.size())
	for si in sources.size():
		var s: Array = sources[si]
		var p: Vector2 = s[0]
		var r: float = s[1]
		var b := _box(p, r)
		for y in range(b[1], b[3] + 1):
			for x in range(b[0], b[2] + 1):
				var i := y * width + x
				if _stamp[i] == _tick:
					continue
				var c := rect.position + Vector2(x + 0.5, y + 0.5) * cell
				if c.distance_squared_to(p) > r * r:
					continue
				_stamp[i] = _tick
				now.append(i)
				if seen[i] == 0:
					seen[i] = 1
					if _explored[i] == 0:
						fresh[si] += 1
					_explored[i] = 1
					shade[i] = SHADE_VISIBLE
					changed = true
	# Cells that dropped out of sight.
	for i in _seen_list:
		if _stamp[i] != _tick:
			seen[i] = 0
			shade[i] = SHADE_REMEMBERED
			changed = true
	_seen_list = now
	if changed:
		version += 1
	return fresh


func _rebuild_shade() -> void:
	if _explored.size() != width * height:
		_explored.resize(width * height)
	for i in shade.size():
		if seen[i] == 1:
			shade[i] = SHADE_VISIBLE
		elif _explored[i] == 1:
			shade[i] = SHADE_REMEMBERED
		else:
			shade[i] = SHADE_UNEXPLORED
