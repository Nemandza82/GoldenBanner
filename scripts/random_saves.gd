class_name RandomSaves
extends RefCounted
## Save slots of random maps: user://random_saves/slot_<n>.save (SaveGame files, kept when
## loaded), next to the unfinished games of Save & Quit / the autosave (Session.random_suspends(),
## one file per game).
## Campaign profiles are separate (Campaign, user://campaign_<n>.cfg). Entries follow the
## SlotPages format. Tests move the folder with --ui-profile-dir (Session.save_dir()).

const MAX_SLOTS := 5
const FOLDER := "random_saves"
## Unfinished games (Session.random_suspends) are listed after the slots as AUTO_BASE + i.
const AUTO_BASE := 100


static func path(slot: int) -> String:
	if slot >= AUTO_BASE:
		var autos := Session.random_suspends()
		return autos[slot - AUTO_BASE] if slot - AUTO_BASE < autos.size() else ""
	return Session.save_dir().path_join(FOLDER).path_join("slot_%d.save" % slot)


## All slots as SlotPages entries (+ "path", "consume": false), then the unfinished games
## ("Autosave", newest first; each keeps its own file).
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in range(1, MAX_SLOTS + 1):
		var e := info(path(s))
		e["slot"] = s
		e["consume"] = false
		out.append(e)
	var autos := Session.random_suspends()
	for i in autos.size():
		var e := info(autos[i])
		e["slot"] = AUTO_BASE + i
		e["consume"] = false
		e["title"] = "Autosave  ·  " + str(e["title"])
		out.append(e)
	return out


## {exists, title, summary, short, saved (unix), path} of one save file.
static func info(file: String) -> Dictionary:
	var data := SaveGame.load_file(file)
	var e := {"exists": not data.is_empty(), "title": "", "summary": "", "short": "", "saved": 0, "path": file}
	if data.is_empty():
		return e
	var meta: Dictionary = data["meta"]
	var rs: Dictionary = meta.get("random_settings", {})
	# The name from the saved world px (old saves name sizes by the pre-2026-12-01 ladder).
	var size_id := ZoneGen.size_name(meta.get("size", Vector2.ZERO))
	if size_id == "":
		size_id = str(rs.get("size", ZoneGen.DEFAULT_SIZE))
	var diff := Difficulty.name_of(int(rs.get("difficulty", Difficulty.NORMAL)))
	var secs := int(float(meta.get("elapsed", 0.0)))
	var saved := int(FileAccess.get_modified_time(file))
	e["title"] = str(meta.get("map_name", "Random Map"))
	e["summary"] = "%s  ·  %s  ·  Seed %d\nPlayed %d:%02d  ·  Saved %s" % [ZoneGen.size_label(size_id),
		diff, int(meta.get("seed", rs.get("seed", 0))), floori(secs / 60.0), secs % 60, Campaign.format_time(saved)]
	e["short"] = "%s  ·  %s  ·  %d:%02d" % [size_id, diff, floori(secs / 60.0), secs % 60]
	e["saved"] = saved
	return e


## Writes the running match into `slot`.
static func save(main: Node2D, slot: int) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Session.save_dir().path_join(FOLDER)))
	return SaveGame.save(main, path(slot))


static func delete(slot: int) -> void:
	var p := path(slot)
	if p != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Continue: the newest of the suspend file (consumed when resumed) and the save slots; {} = none.
static func latest() -> Dictionary:
	var autos := Session.random_suspends()
	var best := info(autos[0]) if not autos.is_empty() else {"exists": false}
	best["consume"] = false
	if not bool(best["exists"]):
		best = {}
	for e in entries():
		if bool(e["exists"]) and (best.is_empty() or int(e["saved"]) > int(best["saved"])):
			best = e
	return best


static func resume(e: Dictionary) -> void:
	Session.resume(str(e["path"]), bool(e["consume"]))
