class_name WorldMap
extends RefCounted
## The demo map: one hand-made (AI-painted) ground image plus its walkability mask.
## Built by tools/art/build_map.py from art/map/ground-a.png and art/map/layout.png.

const GROUND := preload("res://assets/map/ground.png")
const NAV := preload("res://assets/map/nav.png")
## Size of the map in world pixels (= ground texture size).
const SIZE := Vector2(2752, 1536)
const RECT := Rect2(-SIZE / 2.0, SIZE)
## Fixed points of interest painted into the map.
const TOWN := Vector2(-20, 40)
const DENS: Array[Vector2] = [Vector2(-940, -528), Vector2(1054, -446), Vector2(919, 552)]


static func build(root: Node2D) -> void:
	var g := Sprite2D.new()
	g.texture = GROUND
	g.centered = false
	g.position = RECT.position
	g.z_index = -20
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(g)
	Game.load_nav_mask(NAV.get_image())
