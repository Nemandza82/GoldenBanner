class_name BuildRing
extends Node2D
## The golden build zone shown while placing a building: the union of the circles / ellipses
## around the castle and every finished building (Kingdom.build_areas). Only the outer outline is
## drawn (arc pieces inside another area are skipped), over a faint fill.

## [[center: Vector2, radius: float, y_scale: float], ...] (radius along x; y_scale squashes y,
## default Config.BUILD_ELLIPSE_Y).
var areas: Array = []
## Old single-ellipse API (kept for callers that set them): used when `areas` is empty.
var center: Vector2 = Vector2.ZERO
var radius: float = 490.0

## The outline is not shown (user decision 2026-11-29): the zone still applies, placement feedback
## comes from the ghost tint and the "Outside your town" message. Set true to draw it again.
const SHOW := false

const SEGMENTS := 96
const LINE := Color(0.95, 0.8, 0.4, 0.8)
const FILL := Color(0.9, 0.75, 0.35, 0.05)


func _ready() -> void:
	z_index = 25  # below the fog (30): dimmed over unexplored land


func set_areas(a: Array) -> void:
	if a != areas:
		areas = a
		queue_redraw()


func _list() -> Array:
	return areas if not areas.is_empty() else [[center, radius]]


static func inside(p: Vector2, c: Vector2, r: float, ys: float = Config.BUILD_ELLIPSE_Y) -> bool:
	var d := p - c
	d.y /= ys
	return d.length() <= r


static func _ys(a: Array) -> float:
	return float(a[2]) if a.size() > 2 else Config.BUILD_ELLIPSE_Y


func _draw() -> void:
	if not SHOW:
		return
	var list := _list()
	for a: Array in list:
		draw_set_transform(a[0], 0.0, Vector2(1.0, _ys(a)))
		draw_circle(Vector2.ZERO, float(a[1]), FILL)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Outline of the union: each ellipse's arc, skipping the parts inside another ellipse.
	for i in list.size():
		var c: Vector2 = list[i][0]
		var r: float = list[i][1]
		var ys := _ys(list[i])
		var prev := Vector2.INF
		for s in SEGMENTS + 1:
			var ang := TAU * s / SEGMENTS
			var p := c + Vector2(cos(ang) * r, sin(ang) * r * ys)
			var covered := false
			for j in list.size():
				if j != i and inside(p, list[j][0], float(list[j][1]) - 1.0, _ys(list[j])):
					covered = true
					break
			if covered:
				prev = Vector2.INF
				continue
			if prev != Vector2.INF:
				draw_line(prev, p, LINE, 3.0)
			prev = p
