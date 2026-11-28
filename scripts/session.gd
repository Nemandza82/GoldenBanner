extends Node
## Autoload "Session": how the next game starts (set by the main menu, world map and random map
## screens, read by main.gd) and the scene flow between the menus and the game.
##
## mode "campaign": a world map node (Campaign) whose map script is played with its own tuning.
## mode "skirmish": a random map from `random_settings` (size, difficulty, seed, generator).
## mode "" (inactive): the game was started directly from the command line (tests); main.gd then
## uses its own --map/--seed/--skirmish arguments as before.
##
## The random map generator plugs in through `random_settings`: today "generator" is "classic"
## (a random campaign map script at the chosen size); a zone-based generator can read the same
## dictionary (and add its own keys) later.

const MAIN_MENU := "res://scenes/main_menu.tscn"
const WORLD_MAP := "res://scenes/world_map_screen.tscn"
const RANDOM_SETUP := "res://scenes/random_map_setup.tscn"
const GAME := "res://scenes/main.tscn"

## Random map sizes (world px, 16:9-ish, multiples of 32).
const SIZES := {
	"S": Vector2(2400, 1344),
	"M": Vector2(2752, 1536),
	"L": Vector2(3488, 1952),
	"XL": Vector2(4416, 2464),
}
const SIZE_ORDER: Array[String] = ["S", "M", "L", "XL"]

var mode: String = ""
## Campaign node id (Campaign) and the map script id being played.
var node_id: String = ""
var map_id: String = ""
## Random map settings: {"size": "S".."XL", "difficulty": 0..4 (Difficulty.NAMES),
## "seed": int (>= 0), "generator": "classic"}. Kept between games (the setup screen shows them).
var random_settings: Dictionary = {"size": "M", "difficulty": Difficulty.NORMAL, "seed": -1, "generator": "classic"}
## Command-line args after "--" that only drive the menus (any other arg starts the game directly).
var ui_args: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ui"):
			var kv := a.trim_prefix("--").split("=", true, 1)
			ui_args[kv[0]] = kv[1] if kv.size() > 1 else ""
		# Direct (test) starts may still pick the random map size and difficulty.
		elif a.begins_with("--size=") and SIZES.has(a.trim_prefix("--size=").to_upper()):
			random_settings["size"] = a.trim_prefix("--size=").to_upper()
		elif a.begins_with("--difficulty="):
			random_settings["difficulty"] = Difficulty.parse(a.trim_prefix("--difficulty="))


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
		print("screenshot saved: ", path)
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


## Map size for this start: the random map size in skirmish, else Vector2.ZERO (map default).
## Direct starts keep the old behavior (a seed-based skirmish size) unless --size was given.
func map_size(seed_value: int, skirmish: bool) -> Vector2:
	if not skirmish:
		return Vector2.ZERO
	if not active() and not _has_arg("--size="):
		return MapGen.skirmish_size(seed_value)
	return SIZES.get(str(random_settings.get("size", "M")), SIZES["M"])


## Difficulty level for this start (campaign maps carry their own tuning: Normal).
func difficulty(skirmish: bool) -> int:
	if skirmish and (active() or _has_arg("--difficulty=")):
		return int(random_settings.get("difficulty", Difficulty.NORMAL))
	return Difficulty.NORMAL


## A game ended (called by main.gd): campaign results are saved on the world map node.
func report_result(won: bool, seconds: float) -> void:
	if mode == "campaign":
		Campaign.record_result(node_id, won, seconds)


# --- Scene flow --------------------------------------------------------------------------

func go_main_menu() -> void:
	mode = ""
	_change(MAIN_MENU)


func go_world_map() -> void:
	_change(WORLD_MAP)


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
