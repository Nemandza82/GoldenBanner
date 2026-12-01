extends Node
## Spacing check: two buildings the game lets stand together must never overlap SIDE BY SIDE.
##   godot --headless --path . res://tools/check_spacing.tscn
## (a scene, not -s: Config needs the Game autoload). Prints "SPACING CHECK OK" or
## "SPACING CHECK FAIL" (exit code 1), one line per problem.
##
## The placement rule (Kingdom.spacing_conflict) only keeps the drawn BASES Config.BUILD_GAP
## apart. This check looks at the real sprites instead: every kind's opaque pixels (union of all
## looks it can reach, from the PNGs), per COL-px column. For every pair of town buildings (castle
## included) in DIRS directions it walks out to the closest spot the rule allows (and EXTRA steps
## beyond) and, when the two stand at about the same depth (|dy| < SAME_DEPTH), fails if their
## sprites share more than SIDE_TOLERANCE px of width. Overlap in depth (the front roof over the
## back base) is fine and not checked. Also: lairs against lairs at ZoneGen.DEN_FROM_DEN and
## against town buildings at Config.BUILD_DEN_CLEARANCE, and every look must have a meta foot.
## Each pair is checked once (a with b at p = b with a at -p: the rule and the overlap are
## symmetric); the walk goes out in STEP px and back 1 px at a time (BUG-AUDIT #27: denser and
## still fast).
##
## -- --show=<kind a>,<kind b>: print the closest allowed spot of b around a per direction.
## -- --town=<kind>,<kind>,...: place them one by one around a castle at (0, 0), each on the
##    closest allowed spot to the castle (rings of 4 px, 48 directions), print "TOWN kind x y".

const DIRS := 48
const STEP := 4.0
const EXTRA: Array[float] = [0.0, 4.0, 8.0, 16.0]
const COL := 2
const SAME_DEPTH := 40.0
const SIDE_TOLERANCE := 6.0
const ALPHA := 0.16

var fails: Array[String] = []
var _profiles: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--show="):
			var ks := arg.trim_prefix("--show=").split(",")
			for i in DIRS:
				var dir := Vector2.from_angle(TAU * i / DIRS)
				var r := _closest(ks[0], Vector2.ZERO, ks[1], dir)
				print("SHOW %d %d %.1f %.1f" % [int(360.0 * i / DIRS), int(r), dir.x * r, dir.y * r])
			get_tree().quit(0)
			return
		if arg.begins_with("--why="):
			# --why=a,b,x,y: the columns where b at (x, y) overlaps a side by side, with both spans.
			var w := arg.trim_prefix("--why=").split(",")
			var pa := _profile(w[0])
			var pb2 := _profile(w[1])
			var at := Vector2(float(w[2]), float(w[3]))
			var shift := roundi(at.x / COL)
			print("WHY base %s=%s %s=%s" % [w[0], Building.base_of(w[0]), w[1], Building.base_of(w[1])])
			for c: int in pa:
				if pb2.has(c - shift):
					var sa: Vector2 = pa[c]
					var sb: Vector2 = pb2[c - shift]
					if minf(sa.y, sb.y + at.y) > maxf(sa.x, sb.x + at.y):
						print("WHY col x=%d  %s y %d..%d  %s y %d..%d" % [c * COL, w[0], int(sa.x), int(sa.y), w[1], int(sb.x + at.y), int(sb.y + at.y)])
			get_tree().quit(0)
			return
		if arg.begins_with("--town="):
			_town(arg.trim_prefix("--town=").split(","))
			get_tree().quit(0)
			return
	var town: Array[String] = ["castle"]
	for k in Config.BUILD_ORDER:
		town.append(k)
	for k in town:
		for key in Building.art_keys_of(k):
			if Building.meta(key).get("foot") == null:
				fails.append("%s: look %s has no meta foot" % [k, key])
	var worst := 0.0
	for ia in town.size():
		for ib in range(ia, town.size()):
			var ka := town[ia]
			var kb := town[ib]
			for i in DIRS:
				var dir := Vector2.from_angle(TAU * i / DIRS)
				var r := _closest(ka, Vector2.ZERO, kb, dir)
				for extra: float in EXTRA:
					var pb := dir * (r + extra)
					if Kingdom.spacing_conflict(ka, Vector2.ZERO, kb, pb) != "":
						continue
					var w := _side_overlap(ka, Vector2.ZERO, kb, pb)
					worst = maxf(worst, w)
					if w > SIDE_TOLERANCE:
						fails.append("%s + %s at %d deg, %d px: side by side, sprites overlap %d px wide" % [
								ka, kb, int(360.0 * i / DIRS), int(r + extra), int(w)])
						break
	var lairs: Array[String] = []
	for k: String in Config.LAIRS:
		if Building.has_art(k):
			lairs.append(k)
	for ka in lairs:
		for kb in lairs:
			_check_ring(ka, kb, ZoneGen.DEN_FROM_DEN, "lairs at DEN_FROM_DEN")
		for kb in town:
			_check_ring(ka, kb, Config.BUILD_DEN_CLEARANCE, "lair and building at BUILD_DEN_CLEARANCE")
	print("spacing: worst side-by-side overlap of allowed town buildings %d px (tolerance %d)" % [int(worst), int(SIDE_TOLERANCE)])
	if fails.is_empty():
		print("SPACING CHECK OK")
		get_tree().quit(0)
	else:
		for f in fails:
			print("  " + f)
		print("SPACING CHECK FAIL (%d problems)" % fails.size())
		get_tree().quit(1)


## Distance along `dir` from a (kind ka at pa) to the first spot where kb may stand (out in STEP
## px, then back 1 px at a time to the exact spot).
func _closest(ka: String, pa: Vector2, kb: String, dir: Vector2) -> float:
	var r := 1.0
	while r < 900.0 and Kingdom.spacing_conflict(ka, pa, kb, pa + dir * r) != "":
		r += STEP
	while r > 1.0 and Kingdom.spacing_conflict(ka, pa, kb, pa + dir * (r - 1.0)) == "":
		r -= 1.0
	return r


func _check_ring(ka: String, kb: String, dist: float, what: String) -> void:
	for i in DIRS:
		var pb := Vector2.from_angle(TAU * i / DIRS) * dist
		var w := _side_overlap(ka, Vector2.ZERO, kb, pb)
		if w > SIDE_TOLERANCE:
			fails.append("%s + %s (%s) at %d deg: side by side, sprites overlap %d px wide" % [ka, kb, what, int(360.0 * i / DIRS), int(w)])
			return


## Width (px) over which the two sprites overlap when they stand at about the same depth
## (0 when one clearly stands in front of the other: that overlap is allowed).
func _side_overlap(ka: String, pa: Vector2, kb: String, pb: Vector2) -> float:
	if absf(pb.y - pa.y) >= SAME_DEPTH:
		return 0.0
	var a := _profile(ka)
	var b := _profile(kb)
	var shift := roundi((pb.x - pa.x) / COL)
	var dy := pb.y - pa.y
	var cols := 0
	for c: int in a:
		if not b.has(c - shift):
			continue
		var sa: Vector2 = a[c]
		var sb: Vector2 = b[c - shift]
		if minf(sa.y, sb.y + dy) > maxf(sa.x, sb.x + dy):
			cols += 1
	return cols * COL


## Kind k's sprite (union of its looks) per COL-px column: {column: Vector2(top, bottom)}
## relative to the anchor.
func _profile(k: String) -> Dictionary:
	if _profiles.has(k):
		return _profiles[k]
	var out: Dictionary = {}
	for key in Building.art_keys_of(k):
		var tex := Building.texture_for(key)
		var img := tex.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var anchor := tex.get_size() / 2.0 - Building.sprite_offset(tex)
		for x in img.get_width():
			var top := -1
			var bottom := -1
			for y in img.get_height():
				if img.get_pixel(x, y).a > ALPHA:
					if top < 0:
						top = y
					bottom = y + 1
			if top < 0:
				continue
			var c := floori((x - anchor.x) / COL)
			var span := Vector2(top - anchor.y, bottom - anchor.y)
			if out.has(c):
				var o: Vector2 = out[c]
				span = Vector2(minf(o.x, span.x), maxf(o.y, span.y))
			out[c] = span
	_profiles[k] = out
	return out


## --town: greedy placement around a castle, closest allowed spot first.
func _town(kinds: PackedStringArray) -> void:
	var placed: Array = [["castle", Vector2.ZERO]]
	print("TOWN castle 0 0")
	for k in kinds:
		var spot := Vector2.INF
		var r := 4.0
		while spot == Vector2.INF and r < 1200.0:
			for i in 48:
				var p := Vector2.from_angle(TAU * i / 48.0) * r
				var ok := true
				for e: Array in placed:
					if Kingdom.spacing_conflict(k, p, str(e[0]), e[1]) != "":
						ok = false
						break
				if ok:
					spot = p
					break
			r += 4.0
		placed.append([k, spot])
		print("TOWN %s %.1f %.1f" % [k, spot.x, spot.y])
