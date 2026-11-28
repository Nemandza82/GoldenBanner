extends Node2D
## Dev tool: places REAL Building nodes (same sprite, per-level look, lights and CastShadow as in
## the game) on the demo terrain and saves 1x screenshots. Used to check shadows and new art.
## Usage:
##   godot --path . res://tools/art/building_preview.tscn -- --out=<dir> [--day=0.7] [--size=1280x720]
##     [--rows=castle,guild_warrior,blacksmith,tavern;guard_tower@1,guard_tower@2,...]
## Each row becomes one screenshot <dir>/row<N>.png (buildings side by side on the town ground,
## one row at a time).
## "kind@N" = level N (dens: lair level N).

const DEFAULT_ROWS := "castle,guild_warrior,blacksmith,tavern" \
	+ ";castle,guard_tower@1,guard_tower@2,guard_tower@3,guild_warrior" \
	+ ";marketplace@1,marketplace@2,marketplace@3,tavern" \
	+ ";guild_ranger@1,guild_ranger@2,guild_ranger@3,guild_warrior" \
	+ ";graveyard@1,graveyard@2,graveyard@3,lair" \
	+ ";cave@1,cave@2,cave@3,lair"

var _args := {}
var _frames := 0
var _built := false
var _cam: Camera2D
var _rows: PackedStringArray
var _row := 0
var _out := ""
var _world: Node2D
var _placed: Array[Building] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var sz := String(_args.get("size", "1280x720")).split("x")
	get_window().size = Vector2i(int(sz[0]), int(sz[1]))


func _build() -> void:
	var world := Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	Game.reset(WorldMap.RECT, world)
	WorldMap.build(world, null)
	Lighting.set_daylight(float(_args.get("day", str(Lighting.DEFAULT_DAYLIGHT))))
	_out = String(_args.get("out", "."))
	_rows = String(_args.get("rows", DEFAULT_ROWS)).split(";")
	_world = world
	_cam = Camera2D.new()
	world.add_child(_cam)
	_place_row(0)


## One row at a time on the town ground (the previous row is removed).
func _place_row(r: int) -> void:
	for b in _placed:
		b.queue_free()
	_placed.clear()
	var origin: Vector2 = WorldMap.TOWN + Vector2(-480, 60)
	var x := origin.x
	for it in _rows[r].split(","):
		var p := it.split("@")
		var k := p[0]
		var lvl := int(p[1]) if p.size() > 1 else 1
		var b := Building.new()
		if Config.LAIRS.has(k):
			b.setup(k, {"lair_level": lvl})
			b.discovered = true
		else:
			b.setup(k)
			b.level = lvl
		var w := float(Building.texture_for(k, lvl).get_width())
		x += w / 2.0
		b.position = Vector2(x, origin.y)
		_world.add_child(b)
		_placed.append(b)
		x += w / 2.0 + 30.0
	_cam.position = Vector2((origin.x + x) / 2.0, origin.y - 60.0)
	_frames = 0


func _process(_delta: float) -> void:
	if not _built:
		_built = true
		_build()
		return
	_frames += 1
	if _frames == 10:
		var path := "%s/row%d.png" % [_out, _row + 1]
		get_viewport().get_texture().get_image().save_png(path)
		print("saved ", path)
		_row += 1
		if _row >= _rows.size():
			get_tree().quit()
			return
		_place_row(_row)
