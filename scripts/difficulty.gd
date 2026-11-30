class_name Difficulty
extends RefCounted
## Random map difficulty: one small table of multipliers applied to a generated layout and the
## map info before the game is built (main.gd calls apply()). Normal changes nothing.
## Campaign maps keep their own hand-tuned numbers (always Normal).
## A later zone-based random map generator can read the level itself (Session.random_settings)
## and use this only for the shared economy/raid scaling.

const EASY := 0
const NORMAL := 1
const HARD := 2
const EXPERT := 3
const EXTRA_HARD := 4
const NAMES: Array[String] = ["Easy", "Normal", "Hard", "Expert", "Extra Hard"]
const BLURBS: Array[String] = [
	"More gold, weaker lairs, long peace.",
	"The kingdom as intended.",
	"Tougher lairs, bigger raids, less gold.",
	"Strong lairs, early and large raids.",
	"Only for the bravest lords.",
]

## Per level (index = level):
##   gold       starting gold multiplier
##   grace      peaceful time multiplier
##   den_hp     den max HP multiplier
##   levels     extra monster levels spawned by dens and raids
##   raid_size  raid pack size multiplier
##   raid_time  time to the first raid and between raids
const TABLE: Array[Dictionary] = [
	{"gold": 1.3, "grace": 1.4, "den_hp": 0.8, "levels": 0, "raid_size": 0.6, "raid_time": 1.3},
	{"gold": 1.0, "grace": 1.0, "den_hp": 1.0, "levels": 0, "raid_size": 1.0, "raid_time": 1.0},
	{"gold": 0.9, "grace": 0.85, "den_hp": 1.25, "levels": 1, "raid_size": 1.3, "raid_time": 0.9},
	{"gold": 0.8, "grace": 0.7, "den_hp": 1.5, "levels": 2, "raid_size": 1.6, "raid_time": 0.8},
	{"gold": 0.7, "grace": 0.6, "den_hp": 1.8, "levels": 3, "raid_size": 2.0, "raid_time": 0.7},
]


static func name_of(level: int) -> String:
	return NAMES[clampi(level, 0, NAMES.size() - 1)]


## "hard", "Extra Hard", "extra_hard" or "2" -> level.
static func parse(text: String) -> int:
	var t := text.strip_edges().to_lower().replace("_", " ")
	if t.is_valid_int():
		return clampi(int(t), 0, NAMES.size() - 1)
	for i in NAMES.size():
		if NAMES[i].to_lower() == t:
			return i
	return NORMAL


## Scales the dens of `layout` and the economy/raids in `info` (the dictionary main.gd stores in
## Game.map_info) for `level`.
static func apply(layout: MapLayout, info: Dictionary, level: int) -> void:
	if level == NORMAL:
		return
	var t: Dictionary = TABLE[clampi(level, 0, TABLE.size() - 1)]
	info["difficulty"] = level
	info["starting_gold"] = int(round(float(info.get("starting_gold", Config.STARTING_GOLD)) * float(t["gold"])))
	info["grace_period"] = float(info.get("grace_period", Config.GRACE_PERIOD)) * float(t["grace"])
	var raids: Dictionary = (info.get("raids", {}) as Dictionary).duplicate()
	if not raids.is_empty():
		raids["min"] = maxi(1, int(round(float(raids.get("min", 4)) * float(t["raid_size"]))))
		raids["growth"] = float(raids.get("growth", 1)) * float(t["raid_size"])
		raids["level"] = int(raids.get("level", 1)) + int(t["levels"])
		raids["first"] = float(raids.get("first", 200.0)) * float(t["raid_time"])
		raids["interval"] = float(raids.get("interval", 100.0)) * float(t["raid_time"])
		info["raids"] = raids
	# An authored wave table: more/fewer monsters and higher levels (its timing is never scaled:
	# wave frequency is a fun rule, not a balance knob).
	if info.has("waves"):
		info["waves"] = ZoneGen.scale_waves(info["waves"], float(t["raid_size"]), int(t["levels"]))
	for d: Dictionary in layout.dens:
		d["max_hp"] = float(d.get("max_hp", Config.DEN["max_hp"])) * float(t["den_hp"])
		d["min_level"] = int(d.get("min_level", Config.DEN["min_level"])) + int(t["levels"])
		d["max_level"] = int(d.get("max_level", Config.DEN["max_level"])) + int(t["levels"])
