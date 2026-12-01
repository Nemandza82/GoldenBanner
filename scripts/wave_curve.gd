class_name WaveCurve
extends RefCounted
## The one wave curve rule (Config.WAVE_CURVE, docs/WAVE-TABLES.md): how strong wave n of a map
## should be, in wolf equivalents. Campaign tables are authored to it (tools/check_maps.gd checks
## them); zone maps fit their generated tables to it (ZoneGen._wave_table, "random_class").


## Strength of one monster in wolf equivalents: sqrt(HP x DPS) relative to a Lv1 wolf, with the
## level rules of Monster.setup (+30% HP / +25% damage per level up to 10, epic levels compound).
static func wolf_eq(kind: String, level: int) -> float:
	var d: Dictionary = Config.ENEMIES.get(kind, Config.ENEMIES[Config.FALLBACK_ENEMY])
	var ml: Dictionary = Config.MONSTER_LEVEL
	var lv := clampi(level, 1, Config.MONSTER_MAX_LEVEL)
	var bonus := mini(lv, 10) - 1
	var epic := maxi(0, lv - 10)
	var hp := float(d["max_hp"]) * (1.0 + float(ml["health"]) * bonus) * pow(float(ml["epic_health"]), epic)
	var dps := float(d["damage"]) * (1.0 + float(ml["damage"]) * bonus) * pow(float(ml["epic_damage"]), epic) / float(d["attack_cooldown"])
	var w: Dictionary = Config.ENEMIES["wolf"]
	return sqrt(hp * dps / (float(w["max_hp"]) * float(w["damage"]) / float(w["attack_cooldown"])))


## Strength of a group [[kind, count, level], ...].
static func group_strength(group: Array) -> float:
	var s := 0.0
	for e: Array in group:
		s += wolf_eq(str(e[0]), int(e[2])) * int(e[1])
	return s


## The curve's strength for wave `n` (1-based) of class `cls` ("easy" / "medium" / "hard"):
## wave 1 is the light opener of every map, the class curve starts at wave 2.
static func target(cls: String, n: int) -> float:
	if n <= 1:
		return float(Config.WAVE_CURVE["opener"])
	var c: Dictionary = Config.WAVE_CURVE.get(cls, Config.WAVE_CURVE["medium"])
	var k := float(n - 2)
	return float(c["base"]) * (1.0 + float(c["growth"]) * k + float(c["accel"]) * k * k)


## What wave `n` of a table should be: the curve, x "peak" on its "peaks" rows and x "breather"
## on its "breathers" rows (1-based wave numbers in the waves dict).
static func aim(waves: Dictionary, n: int) -> float:
	var t := target(str(waves.get("curve", Config.WAVE_CURVE["random_class"])), n)
	if (waves.get("peaks", []) as Array).has(n):
		return t * float(Config.WAVE_CURVE["peak"])
	if (waves.get("breathers", []) as Array).has(n):
		return t * float(Config.WAVE_CURVE["breather"])
	return t


## Fits a generated wave list (keys "lair:<i>", one lair each) to the curve of `cls`: wave w
## counts only the lairs taking part by then (`from_of`: key -> first wave, default 1); their
## counts are scaled to the aim (levels kept), every row keeps at least one monster.
static func fit_table(list: Array, cls: String, from_of: Dictionary) -> void:
	for wi in list.size():
		var row: Dictionary = list[wi]
		var entries: Array = []
		for key: String in row:
			if row[key] is Array and int(from_of.get(key, 1)) <= wi + 1:
				entries.append_array(row[key])
		if entries.is_empty():
			continue
		var aim_s := target(cls, wi + 1)
		var s := group_strength(entries)
		if s <= 0.0:
			continue
		var f := aim_s / s
		for e: Array in entries:
			e[1] = maxi(0, int(round(int(e[1]) * f)))
		# Fine steps: one monster at a time toward the aim (the biggest entry gives or takes).
		for _i in 60:
			s = group_strength(entries)
			if s < aim_s * 0.95:
				var best: Array = []
				for e: Array in entries:
					if best.is_empty() or wolf_eq(str(e[0]), int(e[2])) < wolf_eq(str(best[0]), int(best[2])):
						best = e
				best[1] = int(best[1]) + 1
			elif s > aim_s * 1.05:
				var big: Array = []
				for e: Array in entries:
					if int(e[1]) > 0 and (big.is_empty() or int(e[1]) > int(big[1])):
						big = e
				if big.is_empty() or s - wolf_eq(str(big[0]), int(big[2])) < aim_s * 0.9:
					break
				big[1] = int(big[1]) - 1
			else:
				break
		# A row never goes silent; then drop emptied entries and lairs.
		var total := 0
		for e: Array in entries:
			total += int(e[1])
		if total == 0:
			(entries[0] as Array)[1] = 1
		for key: String in row.keys():
			if not row[key] is Array:
				continue
			var kept: Array = []
			for e: Array in row[key]:
				if int(e[1]) > 0:
					kept.append(e)
			if kept.is_empty():
				row.erase(key)
			else:
				row[key] = kept
