class_name RandomSaves
extends RefCounted
## Save slots of random maps: user://random_saves/slot_<n>.save (SaveGame files, kept when
## loaded), next to the one-life suspend file of Save & Quit (Session.random_suspend_path()).
## Campaign profiles are separate (Campaign, user://campaign_<n>.cfg). Entries follow the
## SlotPages format. Tests move the folder with --ui-profile-dir (Session.save_dir()).

const MAX_SLOTS := 5
const FOLDER := "random_saves"


static func path(slot: int) -> String:
	return Session.save_dir().path_join(FOLDER).path_join("slot_%d.save" % slot)


## All slots as SlotPages entries (+ "path", "consume": false).
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in range(1, MAX_SLOTS + 1):
		var e := info(path(s))
		e["slot"] = s
		e["consume"] = false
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
	var size_id := str(rs.get("size", "M"))
	var diff := Difficulty.name_of(int(rs.get("difficulty", Difficulty.NORMAL)))
	var secs := int(float(meta.get("elapsed", 0.0)))
	var saved := int(FileAccess.get_modified_time(file))
	e["title"] = str(meta.get("map_name", "Random Map"))
	e["summary"] = "%s  ·  %s  ·  Seed %d\nPlayed %d:%02d  ·  Saved %s" % [str(Session.SIZE_NAMES.get(size_id, size_id)),
		diff, int(meta.get("seed", rs.get("seed", 0))), floori(secs / 60.0), secs % 60, Campaign.format_time(saved)]
	e["short"] = "%s  ·  %s  ·  %d:%02d" % [size_id, diff, floori(secs / 60.0), secs % 60]
	e["saved"] = saved
	return e


## Writes the running match into `slot`.
static func save(main: Node2D, slot: int) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Session.save_dir().path_join(FOLDER)))
	return SaveGame.save(main, path(slot))


static func delete(slot: int) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path(slot)))


## Continue: the newest of the suspend file (consumed when resumed) and the save slots; {} = none.
static func latest() -> Dictionary:
	var best := info(Session.random_suspend_path())
	best["consume"] = true
	if not bool(best["exists"]):
		best = {}
	for e in entries():
		if bool(e["exists"]) and (best.is_empty() or int(e["saved"]) > int(best["saved"])):
			best = e
	return best


static func resume(e: Dictionary) -> void:
	Session.resume(str(e["path"]), bool(e["consume"]))
