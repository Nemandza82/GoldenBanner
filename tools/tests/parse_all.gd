extends Node
## Parse check of EVERY script (part of the test suite, tools/tests/run_tests.py "parse"):
## `godot --headless --path . res://tools/tests/parse_all.tscn`. Loads each .gd under res://scripts
## and res://tools (a plain `--quit` only compiles what the main menu reaches) and prints
## "PARSE OK (n scripts)" or "PARSE FAIL: <files>". Godot's own "SCRIPT ERROR: Parse Error" lines
## name the line; the runner stops on the first one.

const ROOTS := ["res://scripts", "res://tools"]


func _ready() -> void:
	var files: Array[String] = []
	for r: String in ROOTS:
		_collect(r, files)
	var bad: Array[String] = []
	for f in files:
		var s := load(f) as GDScript
		if s == null or not s.can_instantiate():
			bad.append(f)
	if bad.is_empty():
		print("PARSE OK (%d scripts)" % files.size())
	else:
		print("PARSE FAIL: %s" % ", ".join(bad))
	get_tree().quit(0 if bad.is_empty() else 1)


func _collect(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "__pycache__":
			_collect(dir.path_join(d), out)
