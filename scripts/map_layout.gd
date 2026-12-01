class_name MapLayout
extends RefCounted
## Pure data describing one generated map (no nodes). Built by MapGen from a map script's
## generate(kit); rendered by WorldMap/terrain, played by Kingdom.
## All positions are world pixels; the world origin is the map center, so rect() is
## Rect2(-size / 2, size).

var seed: int = 0
## Map id (scripts/maps/<id>.gd).
var map_id: String = ""
## World size in pixels.
var size: Vector2 = Vector2(2752, 1536)
## Castle position.
var town: Vector2 = Vector2.ZERO
## Protected build area around the castle (kept free of obstacles).
var build_radius: float = 490.0
## {pos: Vector2, kind: String (enemy kind, e.g. "wolf", "goblin"), plus den overrides:
##  name, max_hp, min_level, max_level, lair_level, id, tag, enemies} (lairs spawn nothing between
##  waves: what they send is the map's wave table, WaveTable)
var dens: Array[Dictionary] = []
## {points: PackedVector2Array, width: float}
var roads: Array[Dictionary] = []
## {center: Vector2, radius: float}
var forests: Array[Dictionary] = []
## Dense forest ring along the map edges.
var forest_border: bool = true
## {kind: "pond", center: Vector2, radius: float} or {kind: "river", points: PackedVector2Array, width: float}
var water: Array[Dictionary] = []
## Where roads and den paths cross rivers: {pos: Vector2, dir: Vector2 (unit, along the crossing)}
var bridges: Array[Dictionary] = []
## {center: Vector2, radius: float, material: "dirt" | "meadow" | "mud"}
var patches: Array[Dictionary] = []
## {kind: "rock" | "cliff" | "ruins" | "tree" | "pine", pos: Vector2, radius: float}
var obstacles: Array[Dictionary] = []
## "spring" | "summer" | "autumn" | "winter"
var theme: String = "spring"
## Free per-map data: "decor" (visual-only bushes/flowers: {kind, pos, scale}),
## "paths" (open corridors castle -> den: {from, to, width}), plus anything a map stores.
var data: Dictionary = {}
## Zone maps (ZoneGen, docs/MAPGEN-PLAN.md); empty on classic maps.
## {id, group, type, tier, biome, center, area, depth, level: [lo, hi], dens: [den indices], gates: [link indices]}
var zones: Array[Dictionary] = []
## Gates between zones: {a, b (zone indices), gate, width, road, pos, dir (unit, a -> b), rally}
var links: Array[Dictionary] = []
## Places that are not lairs (chests, shrines, ruins, ...): {kind, pos, zone, value, data}
var sites: Array[Dictionary] = []


func rect() -> Rect2:
	return Rect2(-size / 2.0, size)
