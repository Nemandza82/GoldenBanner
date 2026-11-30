extends Node
## Spacing check: no two buildings the game lets stand together may visibly overlap.
##   godot --headless --path . res://tools/check_spacing.tscn
## (a scene, not -s: Config needs the Game autoload). Prints "SPACING CHECK OK" or
## "SPACING CHECK FAIL" (exit code 1), one line per problem.
##
## Independent of the placement rule's own approximation (Building.silhouette, 8 px columns):
## it rebuilds every kind's drawn mask from the PNGs (union of all looks the kind can reach, at
## MASK_PX resolution) and, for every pair of town buildings (castle included) in DIRS directions,
## walks outward to the first spot Kingdom.spacing_conflict allows and to two steps beyond it, and
## measures the real overlap there (share of the back building's pixels). Also checked:
## - lairs against lairs at the generator's minimum distance (ZoneGen.DEN_FROM_DEN);
## - town buildings against lairs at Config.BUILD_DEN_CLEARANCE;
## - every look has a meta with a footprint (the rule needs it).

const DIRS := 24
const MASK_PX := 4
## The rule allows Config.BUILD_SPRITE_OVERLAP; the real masks may differ a little from the
## 8 px column profile, so the check tolerates this much on top.
const SLACK := 0.03

var fails: Array[String] = []
var _masks: Dictionary = {}


func _ready() -> void:
	# --show=<kind a>,<kind b>: print the closest allowed spot of b around a per direction, quit.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--show="):
			var ks := arg.trim_prefix("--show=").split(",")
			for i in DIRS:
				var dir := Vector2.from_angle(TAU * i / DIRS)
				var r := 1.0
				while r < 900.0 and Kingdom.spacing_conflict(ks[0], Vector2.ZERO, ks[1], dir * r) != "":
					r += 2.0
				print("SHOW %d %d %.1f %.1f" % [int(360.0 * i / DIRS), int(r), dir.x * r, dir.y * r])
			get_tree().quit(0)
			return
	var town: Array[String] = ["castle"]
	for k in Config.BUILD_ORDER:
		town.append(k)
	for k in town:
		for key in Building.art_keys_of(k):
			if Building.meta(key).get("foot") == null:
				fails.append("%s: look %s has no meta foot" % [k, key])
	var limit := Config.BUILD_SPRITE_OVERLAP + SLACK
	var worst := 0.0
	for ka in town:
		for kb in town:
			for i in DIRS:
				var dir := Vector2.from_angle(TAU * i / DIRS)
				var r := 1.0
				while r < 900.0 and Kingdom.spacing_conflict(ka, Vector2.ZERO, kb, dir * r) != "":
					r += 2.0
				for extra: float in [0.0, 6.0, 14.0]:
					var pb := dir * (r + extra)
					if Kingdom.spacing_conflict(ka, Vector2.ZERO, kb, pb) != "":
						continue
					var c := _cover(ka, Vector2.ZERO, kb, pb)
					worst = maxf(worst, c)
					if c > limit:
						fails.append("%s + %s at %d deg, %d px: sprites overlap %d%% of the back one (max %d%%)" % [
								ka, kb, int(360.0 * i / DIRS), int(r + extra), int(c * 100.0), int(limit * 100.0)])
						break
	# Lairs: the generator keeps them ZoneGen.DEN_FROM_DEN apart, the player builds
	# Config.BUILD_DEN_CLEARANCE away from them.
	var lairs: Array[String] = []
	for k: String in Config.LAIRS:
		if Building.has_art(k):
			lairs.append(k)
	for ka in lairs:
		for kb in lairs:
			_check_ring(ka, kb, ZoneGen.DEN_FROM_DEN, limit, "lairs at DEN_FROM_DEN")
		for kb in town:
			_check_ring(ka, kb, Config.BUILD_DEN_CLEARANCE, limit, "lair and building at BUILD_DEN_CLEARANCE")
	print("spacing: worst overlap between allowed town buildings %d%%" % int(worst * 100.0))
	if fails.is_empty():
		print("SPACING CHECK OK")
		get_tree().quit(0)
	else:
		for f in fails:
			print("  " + f)
		print("SPACING CHECK FAIL (%d problems)" % fails.size())
		get_tree().quit(1)


func _check_ring(ka: String, kb: String, dist: float, limit: float, what: String) -> void:
	for i in DIRS:
		var pb := Vector2.from_angle(TAU * i / DIRS) * dist
		var c := _cover(ka, Vector2.ZERO, kb, pb)
		if c > limit:
			fails.append("%s + %s (%s) at %d deg: sprites overlap %d%%" % [ka, kb, what, int(360.0 * i / DIRS), int(c * 100.0)])
			return


## [origin (anchor in mask cells), size, PackedByteArray, opaque cells] of kind k: every look's opaque pixels.
func _mask(k: String) -> Array:
	if _masks.has(k):
		return _masks[k]
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	var looks: Array = []
	for key in Building.art_keys_of(k):
		var tex := Building.texture_for(key)
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var anchor := tex.get_size() / 2.0 - Building.sprite_offset(tex)
		var a := Vector2i(roundi(anchor.x), roundi(anchor.y))
		lo = lo.min(-a)
		hi = hi.max(Vector2i(img.get_width(), img.get_height()) - a)
		looks.append([img, a])
	var size := Vector2i(ceili(float(hi.x - lo.x) / MASK_PX), ceili(float(hi.y - lo.y) / MASK_PX))
	var bits := PackedByteArray()
	bits.resize(size.x * size.y)
	for l: Array in looks:
		var img: Image = l[0]
		var a: Vector2i = l[1]
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > Building.SIL_ALPHA:
					var cx := (x - a.x - lo.x) / MASK_PX
					var cy := (y - a.y - lo.y) / MASK_PX
					bits[cy * size.x + cx] = 1
	var n := 0
	for v in bits:
		n += v
	var out := [-lo / MASK_PX, size, bits, n]
	_masks[k] = out
	return out


## Share of the back building's mask the two masks have in common.
func _cover(ka: String, pa: Vector2, kb: String, pb: Vector2) -> float:
	var ma := _mask(ka)
	var mb := _mask(kb)
	var oa: Vector2i = ma[0]
	var sa: Vector2i = ma[1]
	var ba: PackedByteArray = ma[2]
	var ob: Vector2i = mb[0]
	var sb: Vector2i = mb[1]
	var bb: PackedByteArray = mb[2]
	# b's cell (x, y) sits at a's cell (x, y) + shift
	var shift := Vector2i(roundi((pb.x - pa.x) / MASK_PX), roundi((pb.y - pa.y) / MASK_PX)) + oa - ob
	var both := 0
	for y in sb.y:
		var ya := y + shift.y
		if ya < 0 or ya >= sa.y:
			continue
		for x in sb.x:
			var xa := x + shift.x
			if xa < 0 or xa >= sa.x:
				continue
			if bb[y * sb.x + x] == 1 and ba[ya * sa.x + xa] == 1:
				both += 1
	if both == 0:
		return 0.0
	var n: int = mb[3] if pb.y < pa.y else ma[3]
	return float(both) / maxf(1.0, n)
