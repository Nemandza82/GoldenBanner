class_name Autosave
extends Node
## Periodic autosave into the match's suspend slot (Session.suspend_path), so a crash or a
## killed process on a long map can be resumed from Continue like a Save & Quit.
## The slot keeps its one-life rules: it is deleted when the match ends (victory / defeat) and
## when the player leaves without Save & Quit (World Map / Main Menu lose the map's progress).
## Writes go to a temp file first and replace the slot only when complete.
## Off in --autoplay runs unless --autosave-every=<s> is given (soak tests measure it).

const INTERVAL := 180.0

var main: Node2D
var interval := INTERVAL
## Timing of the last write (ms) and its size (bytes), for the perf report.
var last_ms := 0
var last_bytes := 0
var _left := INTERVAL
var _path := ""
var _wrote := false


func setup(m: Node2D) -> Node:
	main = m
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autosave-every="):
			interval = maxf(1.0, float(a.trim_prefix("--autosave-every=")))
	_left = interval
	return self


func _ready() -> void:
	var forced := false
	for a in OS.get_cmdline_user_args():
		forced = forced or a.begins_with("--autosave-every=")
	# Bot, probe and headless runs never touch the player's suspend file (same rule as the
	# chronicle and progress: DevCli.parse sets Campaign.read_only for them).
	if (bool(main.get("_autoplay")) or Campaign.read_only or not Session.active()) and not forced:
		set_process(false)
		return
	if Game.kingdom != null:
		Game.kingdom.finished.connect(func(_won: bool, _text: String) -> void: _drop())


func _process(delta: float) -> void:
	# Real time, not game time: the interval should not shrink at higher game speeds.
	_left -= delta / maxf(Engine.time_scale, 0.001)
	if _left > 0.0:
		return
	_left = interval
	save_now()


func save_now() -> bool:
	var k: Kingdom = Game.kingdom
	if k == null or not k.started or Game.over:
		return false
	var file := str(main.get("_suspend_file"))
	_path = file if file != "" else Session.suspend_path()
	var tmp := _path + ".tmp"
	var t0 := Time.get_ticks_usec()
	if not SaveGame.save(main, tmp):
		return false
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_path := ProjectSettings.globalize_path(_path)
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(abs_path)
	if DirAccess.rename_absolute(abs_tmp, abs_path) != OK:
		push_error("Autosave: can't replace " + _path)
		return false
	last_ms = (Time.get_ticks_usec() - t0) / 1000
	var f := FileAccess.open(_path, FileAccess.READ)
	last_bytes = f.get_length() if f != null else 0
	_wrote = true
	print("AUTOSAVE t=%d ms=%d bytes=%d -> %s" % [int(Game.elapsed), last_ms, last_bytes, _path])
	return true


## The match ended: its slot must not offer a Continue.
func _drop() -> void:
	set_process(false)
	if _wrote and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))
	_wrote = false


func _exit_tree() -> void:
	# Leaving the match without Save & Quit (or app close, which suspends): drop our autosave.
	if _wrote and not bool(main.get("suspended")):
		_drop()
