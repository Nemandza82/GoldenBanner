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

## Random map sizes (world px, 16:9-ish, multiples of 32).
const SIZES := {
	"S": Vector2(3392, 1920),
	"M": Vector2(4800, 2688),
	"L": Vector2(9600, 5376),
	"XL": Vector2(14400, 8096),
}
const SIZE_ORDER: Array[String] = ["S", "M", "L", "XL"]
const SIZE_NAMES := {"S": "Small", "M": "Medium", "L": "Large", "XL": "Huge"}

var mode: String = ""
## Campaign node id (Campaign) and the map script id being played.
var node_id: String = ""
var map_id: String = ""
## Random map settings: {"size": "S".."XL", "difficulty": 0..4 (Difficulty.NAMES),
## "seed": int (>= 0), "template": zone template id or ""}. Kept between games (the setup screen
## shows them).
var random_settings: Dictionary = {"size": "M", "difficulty": Difficulty.NORMAL, "seed": -1, "template": ""}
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
		elif a.begins_with("--size=") and SIZES.has(a.trim_prefix("--size=").to_upper()):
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
	Campaign.touch()
	_change(GAME)


func start_random(settings: Dictionary) -> void:
	random_settings = settings.duplicate()
	if int(random_settings.get("seed", -1)) < 0:
		random_settings["seed"] = new_seed()
	mode = "skirmish"
	node_id = ""
	map_id = ""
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


## Map size for this start: the random map size in skirmish (direct starts: --size, default M),
## else Vector2.ZERO (the map's own size).
func map_size(_seed_value: int, skirmish: bool) -> Vector2:
	if not skirmish:
		return Vector2.ZERO
	return SIZES.get(str(random_settings.get("size", "M")), SIZES["M"])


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
		return "Random Map  ·  Size %s  ·  %s" % [str(random_settings.get("size", "M")),
			Difficulty.name_of(int(random_settings.get("difficulty", Difficulty.NORMAL)))]
	return "Random Map" if Game.skirmish else "Campaign"


## A game ended (called by main.gd): campaign results are saved on the world map node.
func report_result(won: bool, seconds: float) -> void:
	if mode == "campaign":
		Campaign.record_result(node_id, won, seconds)


# --- Suspend / resume (Save & Quit) -------------------------------------------------------

## The suspend slot of the current game: one per campaign profile, one for random maps.
func suspend_path() -> String:
	if mode == "skirmish" or (mode == "" and Game.skirmish):
		return random_suspend_path()
	return campaign_suspend_path()


## Folder of the suspend files: user://, or the test folder of --ui-profile-dir (as the profiles).
var _save_dir: String = "user://"


func random_suspend_path() -> String:
	return _save_dir.path_join("random_suspend.save")


## The suspend file of campaign profile `slot` (-1 = the active profile).
func campaign_suspend_path(slot: int = -1) -> String:
	return _save_dir.path_join("campaign_%d_suspend.save" % maxi(Campaign.slot if slot < 0 else slot, 0))


func save_dir() -> String:
	return _save_dir


## The suspended campaign match of the active profile: {} or its SaveGame data.
func campaign_suspend() -> Dictionary:
	return SaveGame.load_file(campaign_suspend_path())


## The suspended random map: {} or its SaveGame data.
func random_suspend() -> Dictionary:
	return SaveGame.load_file(random_suspend_path())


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
