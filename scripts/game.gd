extends Node
## Global game state (autoload "Game"): treasury, messages, selection and the navigation grid.

signal gold_changed(gold: int)
signal message(text: String)

const NAV_CELL := Config.NAV_CELL
const PROGRESS_PATH := "user://progress.cfg"

var gold: int = Config.STARTING_GOLD
## The generated map being played and its info (scripts/maps/<id>.gd info()).
var layout: MapLayout = null
var map_info: Dictionary = {}
## Survive scene reloads (this is an autoload): campaign position and the seed for the next
## start (-1 = random).
var campaign_index: int = 0
## Skirmish: a random map with everything unlocked (not part of the campaign).
var skirmish: bool = false
## Campaign progress, saved in PROGRESS_PATH: how many maps are unlocked, which are completed.
var maps_unlocked: int = 1
var maps_completed: Array[String] = []
## Per-game counters (printed by the autoplay test, handy for balance).
var stats: Dictionary = {}
var over: bool = false
## Seconds of play since the map started (pauses with the game).
var elapsed: float = 0.0
## Node that world-space effects (floating text) are added to.
var world: Node2D = null
## The rules of the running map (actions, rewards, dens, victory).
var kingdom: Kingdom = null
var fog: FogOfWar = null
## Currently selected entity for the selection panel; may hold a freed instance.
var selected: Entity = null
var nav: AStarGrid2D = null
var world_rect: Rect2 = Rect2()
var _tax_buffer: float = 0.0


func reset(rect: Rect2, world_node: Node2D) -> void:
	gold = int(map_value("starting_gold", Config.STARTING_GOLD))
	over = false
	elapsed = 0.0
	_tax_buffer = 0.0
	stats = {"hero_deaths": 0, "recruited": 0, "monsters_killed": 0, "income": 0, "taxes": 0}
	kingdom = null
	selected = null
	world = world_node
	world_rect = rect
	fog = FogOfWar.new(rect, Config.FOG_CELL)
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
	# Raw bytes (L8: 0 = blocked) instead of get_pixel per cell: big maps have ~0.5 M cells.
	if mask.get_format() != Image.FORMAT_L8:
		mask = mask.duplicate()
		mask.convert(Image.FORMAT_L8)
	var data := mask.get_data()
	var mw := mask.get_width()
	for y in mask.get_height():
		var row := y * mw
		for x in mw:
			if data[row + x] < 128:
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


## Seconds of peaceful time left (0 once monsters are allowed to move). The wave clock does not
## wait for it, so the peace never outlasts the first wave (a longer grace, e.g. Easy's, ends there).
func grace_remaining() -> float:
	var grace := float(map_value("grace_period", Config.GRACE_PERIOD))
	var waves: Dictionary = map_value("waves", {})
	if waves.has("first"):
		grace = minf(grace, float(waves["first"]))
	return maxf(0.0, grace - elapsed)


## Buildings the player may build on this map (map info "buildings", campaign unlocks).
func unlocked_buildings() -> Array[String]:
	var out: Array[String] = []
	for k: String in map_value("buildings", Config.BUILD_ORDER):
		out.append(k)
	return out


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROGRESS_PATH) != OK:
		return
	maps_unlocked = clampi(int(cfg.get_value("campaign", "unlocked", 1)), 1, MapGen.CAMPAIGN.size())
	maps_completed.clear()
	for m: String in cfg.get_value("campaign", "completed", []):
		maps_completed.append(m)


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("campaign", "unlocked", maps_unlocked)
	cfg.set_value("campaign", "completed", maps_completed)
	cfg.save(PROGRESS_PATH)


## A campaign map was won: mark it completed and unlock the next one.
func complete_map(index: int, map_id: String) -> void:
	if not maps_completed.has(map_id):
		maps_completed.append(map_id)
	maps_unlocked = mini(maxi(maps_unlocked, index + 2), MapGen.CAMPAIGN.size())
	save_progress()


## A value from the current map's info, or `fallback`.
func map_value(key: String, fallback: Variant) -> Variant:
	return map_info.get(key, fallback)


## Puts `percent` % of an amount heroes spent (tavern, blacksmith) into the treasury.
func collect_tax(spent: float, percent: float) -> void:
	# Everything heroes spend passes here (shops, tavern, drinks): counted for balance runs.
	stats["hero_spent"] = float(stats.get("hero_spent", 0.0)) + spent
	_tax_buffer += spent * percent / 100.0
	if _tax_buffer >= 1.0:
		var whole := int(_tax_buffer)
		_tax_buffer -= whole
		add_gold(whole)
		stats["taxes"] = int(stats.get("taxes", 0)) + whole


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


## `pos` if its nav cell is walkable, else the center of the nearest walkable cell.
func nearest_open_point(pos: Vector2) -> Vector2:
	if nav == null or is_open(cell_of(pos)):
		return pos
	var c := _nearest_open(cell_of(pos))
	return Vector2(c) * NAV_CELL + Vector2(NAV_CELL, NAV_CELL) * 0.5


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


## True if a walker can get from `from` to `to` (find_path returns a partial path instead).
func is_reachable(from: Vector2, to: Vector2) -> bool:
	if nav == null:
		return true
	var a := _nearest_open(cell_of(from))
	var b := _nearest_open(cell_of(to))
	if not is_open(a) or not is_open(b):
		return false
	return a == b or not nav.get_id_path(a, b, false).is_empty()


## The fog frontier on a `step` grid inside `r`: walkable, unexplored points next to explored
## walkable land (where scouting continues). One scan for the Ranger's scouting
## (Kingdom.scout_spot) and the bot's explore flags (DevBot).
func frontier_points(r: Rect2, step: float = 128.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var y := r.position.y
	while y < r.end.y:
		var x := r.position.x
		while x < r.end.x:
			var p := Vector2(x, y)
			x += step
			if fog.is_explored(p) or not is_open(cell_of(p)):
				continue
			for o: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
				if fog.is_explored(p + o) and is_open(cell_of(p + o)):
					out.append(p)
					break
		y += step
	return out
