class_name HeroNames
extends RefCounted
## Hero names and their portraits (single source of truth: data/hero_portraits.json,
## {class: [{"name", "portrait"}]}). A portrait belongs to a NAME: Godric always has the same
## face. Without the file (or a missing picture) the class portrait is used.

const PATH := "res://data/hero_portraits.json"

static var _data: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		push_warning("HeroNames: %s missing, using class portraits" % PATH)
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if v is Dictionary:
		_data = v


## All names of a hero class (empty if the file has none).
static func names(cls: String) -> Array[String]:
	_load()
	var out: Array[String] = []
	for e: Dictionary in _data.get(cls, []):
		out.append(str(e.get("name", "")))
	return out


## Portrait path bound to this hero name, or "" (use the class portrait).
static func portrait_path(cls: String, hero_name: String) -> String:
	_load()
	for e: Dictionary in _data.get(cls, []):
		if str(e.get("name", "")) == hero_name:
			var p := str(e.get("portrait", ""))
			return p if ResourceLoader.exists(p) else ""
	return ""


## A name for a new hero of `cls`: one not used yet in this match (`used`: name -> times
## used), else the least-used one; random among equals.
static func pick(cls: String, used: Dictionary) -> String:
	var list := names(cls)
	if list.is_empty():
		return "%s %d" % [cls.capitalize(), randi_range(1, 99)]
	var best: Array[String] = []
	var low := 1 << 30
	for n in list:
		var c := int(used.get(n, 0))
		if c < low:
			low = c
			best = [n]
		elif c == low:
			best.append(n)
	return best.pick_random()
