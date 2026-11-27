class_name WorldMap
extends RefCounted
## Map entry point: builds the terrain (ground, props, navigation) for a MapLayout via Terrain.
## Without a layout it builds demo_layout(), the hand-made demo map.

## Fallback constants for code that does not use a MapLayout yet (= demo_layout()).
const SIZE := Vector2(2752, 1536)
const RECT := Rect2(-SIZE / 2.0, SIZE)
const TOWN := Vector2(-20, 40)
const DENS: Array[Vector2] = [Vector2(-948, -530), Vector2(1000, -441), Vector2(826, 588)]


static func build(root: Node2D, layout: MapLayout = null) -> Terrain:
	if layout == null:
		layout = demo_layout()
	var t := Terrain.new(layout)
	t.build(root)
	# Looked up at runtime (not the `Game` identifier) so dev tools running as a main-loop
	# script (scripts/terrain_preview.gd) can build maps too.
	var game := (root.get_tree() if root.is_inside_tree() else Engine.get_main_loop() as SceneTree).root.get_node("Game")
	game.load_nav_mask(t.nav_mask())
	Lighting.setup(root)
	return t


## The original hand-made demo map: town in the middle, roads into the wild, three wolf dens,
## a river east of town with two bridges, cliffs and ruins.
static func demo_layout() -> MapLayout:
	var l := MapLayout.new()
	l.seed = 1
	l.size = SIZE
	l.town = TOWN
	l.build_radius = 490.0
	for p in DENS:
		l.dens.append({"pos": p, "kind": "wolf"})
	# Roads lead away from town and end in the wild (never to a den: dens are found by exploring).
	l.roads.append({"points": PackedVector2Array([TOWN + Vector2(-240, -80), Vector2(-520, -250)]), "width": 40.0})
	l.roads.append({"points": PackedVector2Array([TOWN + Vector2(250, -110), Vector2(504, -232), Vector2(720, -300)]), "width": 40.0})
	l.roads.append({"points": PackedVector2Array([TOWN + Vector2(240, 170), Vector2(499, 404), Vector2(690, 470)]), "width": 40.0})
	l.water.append({"kind": "river", "width": 70.0, "points": PackedVector2Array([
		Vector2(614, -800), Vector2(579, -588), Vector2(519, -388), Vector2(504, -208), Vector2(539, -8),
		Vector2(524, 192), Vector2(494, 402), Vector2(459, 592), Vector2(434, 800)])})
	l.bridges.append({"pos": Vector2(506, -232), "dir": Vector2(170, -88).normalized()})
	l.bridges.append({"pos": Vector2(497, 404), "dir": Vector2(180, 105).normalized()})
	for o in [[-297, -469, 100], [380, -310, 70], [-696, -124, 85], [1151, 57, 100], [257, 540, 105]]:
		l.obstacles.append({"kind": "cliff", "pos": Vector2(o[0], o[1]), "radius": float(o[2])})
	l.obstacles.append({"kind": "ruins", "pos": Vector2(-515, 330), "radius": 95.0})
	for o in [[-820, 120, 22], [760, -60, 20], [-160, -560, 18], [980, 300, 24]]:
		l.obstacles.append({"kind": "rock", "pos": Vector2(o[0], o[1]), "radius": float(o[2])})
	l.theme = "autumn"
	return l
