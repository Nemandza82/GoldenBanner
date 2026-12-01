extends Node
## Autoload "Session": how the next game starts (set by the main menu, world map and random map
## screens, read by main.gd) and the scene flow between the menus and the game.
##
## mode "campaign": a world map node (Campaign) whose map script is played with its own tuning.
## mode "skirmish": a random map from `random_settings` (size, difficulty, seed, zone template).
## mode "" (inactive): the game was started directly from the command line (tests); main.gd then
## uses its own --map/--seed/--skirmish arguments as before.
##
## Random maps always come from the zone generator (ZoneGen; "template" "" = any of the size).

const MAIN_MENU := "res://scenes/main_menu.tscn"
const WORLD_MAP := "res://scenes/world_map_screen.tscn"
const CAMPAIGN_MENU := "res://scenes/campaign_menu.tscn"
const RANDOM_MENU := "res://scenes/random_map_menu.tscn"
const RANDOM_SETUP := "res://scenes/random_map_setup.tscn"
const GAME := "res://scenes/main.tscn"

## Random map sizes: names, px and labels live in ZoneGen (SIZES, SIZE_ORDER, SIZE_LABELS).

var mode: String = ""
## Campaign node id (Campaign) and the map script id being played.
var node_id: String = ""
var map_id: String = ""
## Random map settings: {"size": "XS".."XL" (ZoneGen.SIZE_ORDER), "difficulty": 0..4 (Difficulty.NAMES),
## "seed": int (>= 0), "template": zone template id or ""}. Kept between games (the setup screen
## shows them).
var random_settings: Dictionary = {"size": ZoneGen.DEFAULT_SIZE, "difficulty": Difficulty.NORMAL, "seed": -1, "template": ""}
## A suspended match being resumed (SaveGame data), read and cleared by main.gd.
var resume_data: Dictionary = {}
## Command-line args after "--" that only drive the menus (any other arg starts the game directly).
var ui_args: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fit_window()
	get_window().size_changed.connect(_fit_window)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ui"):
			var kv := a.trim_prefix("--").split("=", true, 1)
			ui_args[kv[0]] = kv[1] if kv.size() > 1 else ""
		# Direct (test) starts may still pick the random map size and difficulty.
		elif a.begins_with("--size=") and ZoneGen.SIZES.has(a.trim_prefix("--size=").to_upper()):
			random_settings["size"] = a.trim_prefix("--size=").to_upper()
		elif a.begins_with("--difficulty="):
			random_settings["difficulty"] = Difficulty.parse(a.trim_prefix("--difficulty="))
	# Test hook: --ui-profile-dir=<folder> keeps campaign profiles and suspend files out of user://.
	if ui_args.has("ui-profile-dir"):
		Campaign.use_profile_dir(str(ui_args["ui-profile-dir"]))
		_save_dir = str(ui_args["ui-profile-dir"])


## Pixel-perfect window scaling: the game is drawn at a whole-number scale k (1 world px = k
## screen px) and the viewport is the window size / k, so any window is filled with no black
## bars and no blurry fractional scaling. k = 1 up to 1920x1080 (1280x720 shows a smaller part
## of the world at the same 1x), 2 from 3840x2160 (4K). The UI scales separately (UiScale).
const PIXEL_BASE := Vector2(1920, 1080)


func _fit_window() -> void:
	var w := get_window()
	var ws := Vector2(w.size)
	if ws.x < 1.0 or ws.y < 1.0:
		return
	var k := maxf(1.0, floorf(minf(ws.x / PIXEL_BASE.x, ws.y / PIXEL_BASE.y)))
	w.content_scale_size = Vector2i((ws / k).floor())


## Test hook: --ui-shot=<file.png> [--ui-shot-time=<sec>] saves a screenshot of whatever
## screen is showing after that many real seconds (default 2) and quits.
var _clock: float = 0.0


func _process(delta: float) -> void:
	if not ui_args.has("ui-shot"):
		return
	_clock += delta / maxf(Engine.time_scale, 0.001)
	if _clock >= float(ui_args.get("ui-shot-time", "2")):
		var path := str(ui_args["ui-shot"])
		ui_args.erase("ui-shot")
		get_viewport().get_texture().get_image().save_png(path)
		print("screenshot saved: %s (window %s, viewport %s, ui scale %.2f)" % [path, DisplayServer.window_get_size(),
			get_viewport().get_visible_rect().size, UiScale.factor(self)])
		get_tree().quit()


## True when the menus were skipped: the command line has game arguments (--map, --autoplay,
## --shot, ...) and no --ui* menu arguments.
func direct_start() -> bool:
	return ui_args.is_empty() and not OS.get_cmdline_user_args().is_empty()


func active() -> bool:
	return mode != ""


func is_skirmish() -> bool:
	return mode == "skirmish"


# --- Starting games ----------------------------------------------------------------------

func start_campaign(id: String) -> void:
	var node := Campaign.node(id)
	if node.is_empty() or str(node.get("map", "")) == "":
		return
	mode = "campaign"
	node_id = id
	map_id = str(node["map"])
	suspend_tag = id
	Campaign.touch()
	_change(GAME)


func start_random(settings: Dictionary) -> void:
	random_settings = settings.duplicate()
	if int(random_settings.get("seed", -1)) < 0:
		random_settings["seed"] = new_seed()
	mode = "skirmish"
	node_id = ""
	map_id = ""
	suspend_tag = new_random_tag()  # its own file: an unfinished random game is never overwritten
	_change(GAME)


## Same random settings, a fresh seed ("New Random Map").
func new_random_map() -> void:
	var s := random_settings.duplicate()
	s["seed"] = new_seed()
	start_random(s)


func new_seed() -> int:
	return randi() % 1000000000


# --- Read by main.gd ---------------------------------------------------------------------

## Seed for this start: the random map's seed (Try Again replays the same map), -1 = random.
func seed_for_start() -> int:
	return int(random_settings.get("seed", -1)) if is_skirmish() else -1


## Map size for this start: the random map size in skirmish (direct starts: --size, default
## ZoneGen.DEFAULT_SIZE),
## else Vector2.ZERO (the map's own size).
func map_size(_seed_value: int, skirmish: bool) -> Vector2:
	if not skirmish:
		return Vector2.ZERO
	return ZoneGen.SIZES.get(str(random_settings.get("size", ZoneGen.DEFAULT_SIZE)), ZoneGen.SIZES[ZoneGen.DEFAULT_SIZE])


## Difficulty level for this start (campaign maps carry their own tuning: Normal).
func difficulty(skirmish: bool) -> int:
	if skirmish and (active() or _has_arg("--difficulty=")):
		return int(random_settings.get("difficulty", Difficulty.NORMAL))
	return Difficulty.NORMAL


## Second line of the intro card: where this map belongs and how hard it is.
func intro_tag() -> String:
	if mode == "campaign":
		var n := Campaign.node(node_id)
		return "Campaign  ·  Difficulty: %s" % str(n.get("difficulty", "Normal"))
	if mode == "skirmish":
		return "Random Map  ·  Size %s  ·  %s" % [str(random_settings.get("size", ZoneGen.DEFAULT_SIZE)),
			Difficulty.name_of(int(random_settings.get("difficulty", Difficulty.NORMAL)))]
	return "Random Map" if Game.skirmish else "Campaign"


## A game ended (called by main.gd): campaign results are saved on the world map node.
func report_result(won: bool, seconds: float) -> void:
	if mode == "campaign":
		Campaign.record_result(node_id, won, seconds)


# --- Suspend / resume (Save & Quit) -------------------------------------------------------

## Suspend files (Save & Quit and the autosave) are one per game (BUG-AUDIT #9, user decision):
## - random maps: random_auto/<tag>.save, the tag made when the game starts (seed, size,
##   difficulty, start time); starting a new one never touches an unfinished one; the newest
##   RANDOM_AUTO_KEEP are kept;
## - campaign: campaign_<profile>_suspend_<node>.save, one per world map node.
## The tag is saved in the match (meta "suspend_tag"), so a resumed game keeps writing its file.
const RANDOM_AUTO_KEEP := 5
const RANDOM_AUTO_DIR := "random_auto"
var suspend_tag: String = ""


func suspend_path() -> String:
	if mode == "skirmish" or (mode == "" and Game.skirmish):
		return random_suspend_path(suspend_tag if suspend_tag != "" else "direct")
	return campaign_suspend_path(-1, node_id)


## A new tag for a random game starting now.
func new_random_tag() -> String:
	return "%d_%s_%d_%d" % [int(random_settings.get("seed", 0)), str(random_settings.get("size", ZoneGen.DEFAULT_SIZE)),
		int(random_settings.get("difficulty", Difficulty.NORMAL)), int(Time.get_unix_time_from_system())]


## Folder of the suspend files: user://, or the test folder of --ui-profile-dir (as the profiles).
var _save_dir: String = "user://"


func random_suspend_path(tag: String) -> String:
	var dir := _save_dir.path_join(RANDOM_AUTO_DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	return dir.path_join("%s.save" % tag)


## The unfinished random games, newest first (paths). Migrates the old single suspend file and
## keeps only the newest RANDOM_AUTO_KEEP.
func random_suspends() -> Array[String]:
	var legacy := _save_dir.path_join("random_suspend.save")
	if FileAccess.file_exists(legacy):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(legacy),
			ProjectSettings.globalize_path(random_suspend_path("legacy_%d" % int(FileAccess.get_modified_time(legacy)))))
	var dir := _save_dir.path_join(RANDOM_AUTO_DIR)
	var files: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".save"):
			var p := dir.path_join(f)
			files.append([int(FileAccess.get_modified_time(p)), p])
	files.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var out: Array[String] = []
	for k in files.size():
		if k < RANDOM_AUTO_KEEP:
			out.append(str(files[k][1]))
		else:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(str(files[k][1])))
	return out


## The suspend file of campaign profile `slot` (-1 = the active profile) for world map node `node`.
func campaign_suspend_path(slot: int = -1, node: String = "") -> String:
	var sl := maxi(Campaign.slot if slot < 0 else slot, 0)
	_migrate_campaign_suspend(sl)
	return _save_dir.path_join("campaign_%d_suspend_%s.save" % [sl, node if node != "" else "none"])


## The old single campaign suspend file of a profile becomes its node's file.
func _migrate_campaign_suspend(sl: int) -> void:
	var legacy := _save_dir.path_join("campaign_%d_suspend.save" % sl)
	if not FileAccess.file_exists(legacy):
		return
	var data := SaveGame.load_file(legacy)
	var node := str((data.get("meta", {}) as Dictionary).get("node_id", "none")) if not data.is_empty() else "none"
	DirAccess.rename_absolute(ProjectSettings.globalize_path(legacy),
		ProjectSettings.globalize_path(_save_dir.path_join("campaign_%d_suspend_%s.save" % [sl, node])))


## Every suspend file of campaign profile `slot` (deleting or replacing a profile drops them).
func campaign_suspends(slot: int = -1) -> Array[String]:
	var sl := maxi(Campaign.slot if slot < 0 else slot, 0)
	_migrate_campaign_suspend(sl)
	var out: Array[String] = []
	for f in DirAccess.get_files_at(_save_dir):
		if f.begins_with("campaign_%d_suspend_" % sl) and f.ends_with(".save"):
			out.append(_save_dir.path_join(f))
	return out


func save_dir() -> String:
	return _save_dir


## The suspended campaign match of world map node `node` on the active profile ("" = the newest
## of any node): {} or its SaveGame data.
func campaign_suspend(node: String = "") -> Dictionary:
	if node != "":
		return SaveGame.load_file(campaign_suspend_path(-1, node))
	var best := {}
	var best_t := -1
	for p in campaign_suspends():
		var t := int(FileAccess.get_modified_time(p))
		if t > best_t:
			best_t = t
			best = SaveGame.load_file(p)
	return best


## The newest unfinished random game: {} or its SaveGame data.
func random_suspend() -> Dictionary:
	var all := random_suspends()
	return SaveGame.load_file(all[0]) if not all.is_empty() else {}


## Resumes a saved match. A suspend file is deleted (one life, roguelike style: consume);
## a save slot (random map Load) stays.
func resume(path: String, consume: bool = true) -> void:
	var data := SaveGame.load_file(path)
	if data.is_empty():
		return
	if consume:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var meta: Dictionary = data["meta"]
	mode = str(meta["session_mode"])
	node_id = str(meta["node_id"])
	map_id = str(meta["session_map"])
	random_settings = (meta["random_settings"] as Dictionary).duplicate()
	# The size name follows the saved world px (saves from before the 2026-12-01 size ladder name
	# their size by the old names: "M" was today's S).
	var named := ZoneGen.size_name(meta.get("size", Vector2.ZERO))
	if named != "":
		random_settings["size"] = named
	suspend_tag = str(meta.get("suspend_tag", path.get_file().get_basename() if mode == "skirmish" else node_id))
	resume_data = data
	_change(GAME)


## Save & Quit from the Esc menu: suspend the match and go back to its mode's screen (campaign:
## world map, random map: Random Map menu, where Continue resumes it).
func save_and_quit(main: Node) -> void:
	if main.has_method("suspend"):
		main.call("suspend")
	get_tree().paused = false
	match mode:
		"campaign": go_world_map()
		"skirmish": go_random_menu()
		_: go_main_menu()


# --- Scene flow --------------------------------------------------------------------------

func go_main_menu() -> void:
	mode = ""
	_change(MAIN_MENU)


func go_campaign_menu() -> void:
	mode = ""
	_change(CAMPAIGN_MENU)


func go_world_map() -> void:
	_change(WORLD_MAP)


## Random Map menu: Continue (suspended match) / New Random Map / Back.
func go_random_menu() -> void:
	mode = ""
	_change(RANDOM_MENU)


func go_random_setup() -> void:
	_change(RANDOM_SETUP)


func _change(path: String) -> void:
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", path)


func _has_arg(prefix: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return true
	return false
