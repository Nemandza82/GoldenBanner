class_name WaveTable
extends RefCounted
## Authored raid waves (user decision 2026-11-30): what every lair sends in every wave.
## Lairs have no guards and spawn nothing between waves; at wave time each living lair sends the
## group the table names for it, and all groups reach the town together (Kingdom coordinated
## arrival). A destroyed lair sends its group for the next wave out of the ruin at once.
##
## Map info:
##   "waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
##             "list": [{"wolf_den_1": [["wolf", 2, 1]], "wolf_den_2": [...]}, ...]}
## - A key names lairs by LairSelector: a lair id (layout den "id", e.g. "wolf_den_a"), a tag
##   (EVERY lair with that tag sends the group: "graveyard" x3), "lair:<i>", "a|b", or a marker.
## - An entry is [kind, count, level].
## - Past the end of the list the last wave repeats, all levels +1 every "repeat_level_every"
##   repeats (default 2).
## - A row is a wave actually played: a wave time that falls into a pause (Scenario pause_raids,
##   the Troll Bridge caravans) is skipped and uses no row.
## - "after_wake": {key: [groups per wave, ...]} for lairs that sleep or are sealed at first: row 0
##   is the first wave the lair takes part in after it wakes; past its end it repeats like "list".
## - A row may carry "say": a banner shown when that wave sets out ("Night of the Dead!").
## - "repeat_from" (1-based, optional): past the end the rows repeat_from..end cycle instead of
##   only the last row (zone_gen's generated tables use it).
## Every map has a table: campaign maps author theirs, zone maps get a generated one (ZoneGen),
## and the classic --skirmish start plays a campaign layout with its table.

## The wave clock: {first, interval} (seconds), or {} for a map without a wave table.
static func timing() -> Dictionary:
	var w: Dictionary = Game.map_value("waves", {})
	if w.is_empty():
		return {}
	return {"first": float(w.get("first", 120.0)), "interval": float(w.get("interval", 120.0))}


static func has_table() -> bool:
	return not (Game.map_value("waves", {}).get("list", []) as Array).is_empty()


## Does table key `key` name `den` (LairSelector, over all lairs of the game)?
static func _names(key: String, den: Building) -> bool:
	return LairSelector.lairs(key, den.get_tree()).has(den)


## What `den` sends in wave `idx` (0-based): [[kind, count, level], ...] (empty = nothing).
static func group_for(den: Building, idx: int) -> Array:
	if not has_table():
		return []
	var w: Dictionary = Game.map_value("waves", {})
	var list: Array = w["list"]
	var at := _row(idx, list.size(), w)
	var bonus := _bonus(idx, list.size(), w)
	var boss_lair := str(den.stats.get("boss", "")) != ""
	var out: Array = []
	# A lair that woke later: its own rows, counted from the first wave it took part in.
	var wake: Dictionary = w.get("after_wake", {})
	for key: String in wake:
		if _names(key, den):
			var rows: Array = wake[key]
			if rows.is_empty():
				return out
			var row := maxi(0, idx - int(den.get_meta("first_wave", idx)))
			var b2 := _bonus(row, rows.size(), w)
			for e: Array in rows[_row(row, rows.size(), w)]:
				out.append([str(e[0]), int(e[1]), int(e[2]) + b2])
			return out
	# A boss lair only sends what "after_wake" names for it (a lair the boss replaced keeps the
	# old table key, with kinds that are not its own any more).
	if boss_lair:
		return out
	var wave: Dictionary = list[at]
	for key: String in wave:
		if key != "say" and _names(key, den):
			for e: Array in wave[key]:
				out.append([str(e[0]), int(e[1]), int(e[2]) + bonus])
	return out


## Row of wave `idx` past the end of a list of `size` rows: the last row again, or with
## "repeat_from" (1-based) the rows repeat_from..end in a cycle.
static func _row(idx: int, size: int, w: Dictionary) -> int:
	if idx < size:
		return idx
	var from := int(w.get("repeat_from", size)) - 1
	from = clampi(from, 0, size - 1)
	return from + (idx - size) % (size - from)


## Levels added past the end: +1 every "repeat_level_every" waves beyond the list.
static func _bonus(idx: int, size: int, w: Dictionary) -> int:
	if idx < size:
		return 0
	return (idx - size + 1) / maxi(1, int(w.get("repeat_level_every", 2)))


## The banner of wave `idx` ("say" on its row), or "".
static func say_for(idx: int) -> String:
	if not has_table():
		return ""
	var list: Array = Game.map_value("waves", {})["list"]
	if idx >= list.size():
		return ""
	return str((list[idx] as Dictionary).get("say", ""))


## "2 wolves (Lv1), 1 dire wolf (Lv2)" for a group.
static func describe(group: Array) -> String:
	var parts: Array[String] = []
	for e: Array in group:
		var n := int(e[1])
		var label: String = Config.plural(str(e[0])).to_lower() if n != 1 else str(Config.ENEMIES[e[0]]["name"]).to_lower()
		parts.append("%d %s (Lv%d)" % [n, label, int(e[2])])
	return ", ".join(parts) if not parts.is_empty() else "nothing"


## Units of a group as [[kind, level], ...] (one per monster).
static func units(group: Array) -> Array:
	var out: Array = []
	for e: Array in group:
		for i in int(e[1]):
			out.append([str(e[0]), int(e[2])])
	return out


## A group's marching speed: its slowest member (base speeds of `units` [[kind, level]] and the
## current speed of `members`), at least 1. Waves, quest raids and lair bursts march at it.
static func group_speed(units: Array, members: Array = []) -> float:
	var speed := INF
	for m: Monster in members:
		speed = minf(speed, m.speed)
	for u: Array in units:
		speed = minf(speed, float(Config.ENEMIES[u[0]]["speed"]))
	return maxf(1.0, speed) if speed != INF else INF


## True when the table gives `den` its own "after_wake" rows.
static func has_after_wake(den: Building) -> bool:
	for key: String in (Game.map_value("waves", {}) as Dictionary).get("after_wake", {}):
		if _names(key, den):
			return true
	return false
