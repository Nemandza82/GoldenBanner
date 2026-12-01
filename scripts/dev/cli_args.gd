class_name DevCli
extends RefCounted
## Command-line options of a direct (test) start (docs: CLAUDE.md "Run / check"): sets the
## Main flags. Dev only: split out of main.gd (docs/CODE-AUDIT.md D1).


## Reads the user args into `m`; returns {"seed": N or -1, "map": id or "", "quit": true when a
## probe already ran and the game should quit}.
static func parse(m: Main) -> Dictionary:
	var seed_value := -1
	var map_arg := ""
	for a in expand(OS.get_cmdline_user_args()):
		if a == "--bot-style" or a.begins_with("--bot-style="):
			m.bot.style = a.trim_prefix("--bot-style").trim_prefix("=")
		elif a.begins_with("--play-seed="):
			# Gameplay RNG (combat, AI choices, spawn offsets, names): a reproducible bot game.
			seed(int(a.trim_prefix("--play-seed=")))
		elif a == "--autoplay":
			m._autoplay = true
		elif a.begins_with("--shot="):
			m._shot_path = a.trim_prefix("--shot=")
		elif a.begins_with("--shot-time="):
			m._shot_time = float(a.trim_prefix("--shot-time="))
		elif a.begins_with("--cam="):
			m._cam_override = a.trim_prefix("--cam=")
		elif a.begins_with("--speed="):
			Engine.time_scale = float(a.trim_prefix("--speed="))
		elif a == "--roster":
			m._open_roster = true
		elif a.begins_with("--resume-file="):
			m._resume = SaveGame.load_file(a.trim_prefix("--resume-file="))
		elif a.begins_with("--suspend-file="):
			m._suspend_file = a.trim_prefix("--suspend-file=")
		elif a.begins_with("--suspend-at="):
			m._suspend_at = float(a.trim_prefix("--suspend-at="))
		elif a.begins_with("--probe-elder="):
			m._probe_elder = a.trim_prefix("--probe-elder=")
		elif a.begins_with("--probe-boss-save="):
			m._probe_boss = a.trim_prefix("--probe-boss-save=")
		elif a.begins_with("--time-limit="):
			m._time_limit = float(a.trim_prefix("--time-limit="))
		elif a == "--no-cadence":
			Unit.cadence_off = true
		elif a.begins_with("--probe-caravan"):
			m._probe_caravan = a.trim_prefix("--probe-caravan").trim_prefix("=")
			if m._probe_caravan == "":
				m._probe_caravan = "run"
		elif a == "--probe-scout":
			m._probe_scout = true
		elif a == "--probe-worktime":
			m.probes._probe_worktime()
			return {"quit": true}
		elif a == "--probe-coop":
			m._probe_coop = true
		elif a.begins_with("--probe-lair-state="):
			m._probe_lair_state = a.trim_prefix("--probe-lair-state=")
		elif a.begins_with("--probe-boss="):
			m._probe_boss_fight = a.trim_prefix("--probe-boss=")
		elif a == "--probe-monastery":
			m._probe_monastery = true
		elif a == "--wave-timeline":
			m._wave_timeline = true
			m._wave_timeline_on = true
		elif a == "--probe-react":
			m._probe_react = true
		elif a == "--terrain-sync":
			m._terrain_sync = true
		elif a.begins_with("--load-shot="):
			m._load_shot = a.trim_prefix("--load-shot=")
		elif a == "--soak":
			m._soak = true
		elif a.begins_with("--showcase="):
			m._showcase = a.trim_prefix("--showcase=").split(",")
		elif a == "--probe-names":
			m._probe_names = true
		elif a == "--probe-roster2":
			m._probe_roster2 = true
		elif a == "--probe-power":
			m._probe_power = true
		elif a == "--probe-roster":
			m._probe_roster = true
		elif a.begins_with("--probe-enter="):
			m._enter_dir = a.trim_prefix("--probe-enter=")
		elif a == "--probe-worker-flee":
			m._probe_flee = true
		elif a == "--probe-area":
			m._probe_area = true
		elif a == "--probe-features":
			m._probe_features = true
		elif a == "--probe-orphans":
			m._probe_orphans = true
		elif a == "--probe-door":
			m._probe_door = true
		elif a.begins_with("--result-file="):
			m._result_file = a.trim_prefix("--result-file=")
		elif a.begins_with("--select="):
			m._select = a.trim_prefix("--select=")
		elif a.begins_with("--daylight="):
			Lighting.set_daylight(float(a.trim_prefix("--daylight=")))
		elif a == "--probe-water":
			m._probe_water = true
		elif a == "--zone-check":
			m._zone_check = true
		elif a.begins_with("--layout-png="):
			m._layout_png = a.trim_prefix("--layout-png=")
		elif Main._first_start and a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
		elif Main._first_start and a.begins_with("--map="):
			map_arg = a.trim_prefix("--map=")
		elif Main._first_start and a == "--skirmish":
			Game.skirmish = true
		elif Main._first_start and a.begins_with("--template="):
			# A zone map from this template (scripts/mapgen/templates/), as a random map.
			m._template_arg = a.trim_prefix("--template=")
			Game.skirmish = true
	# Gameplay RNG of a direct start: --play-seed=N, else derived from --seed=N (campaign layouts are
	# curated, so --seed alone would not change a campaign game). Not bit-exact: frame times vary.
	if not _has(args_of(), "--play-seed=") and seed_value >= 0:
		seed(hash(["play", seed_value]))
	# Bot, probe and headless runs never write the player's progress.
	if m._autoplay or DisplayServer.get_name() == "headless":
		Campaign.disable_saving()
	return {"seed": seed_value, "map": map_arg}


## Named probes (test suite, tools/tests/run_tests.py): `--probe=<name>[:arg]`. The probes that
## have their own flag keep it (this table maps the name onto it); the others run through
## DevProbes.run_named (m._probe_elder holds the name). See DevProbes.NAMED for the list.
const PROBE_FLAGS := {
	"names": "--probe-names", "orphans": "--probe-orphans", "door": "--probe-door",
	"features": "--probe-features", "worker_flee": "--probe-worker-flee", "react": "--probe-react",
	"monastery": "--probe-monastery", "area": "--probe-area", "coop": "--probe-coop",
	"scout": "--probe-scout", "water": "--probe-water", "worktime": "--probe-worktime",
	"power": "--probe-power", "roster": "--probe-roster", "roster2": "--probe-roster2",
	"caravan": "--probe-caravan=run", "caravan_save": "--probe-caravan=save",
	"caravan_check": "--probe-caravan=check", "caravan_lose": "--probe-caravan=lose",
	"boss_save": "--probe-boss-save=save", "boss_check": "--probe-boss-save=check",
	"lair_state": "--probe-lair-state=", "boss_fight": "--probe-boss=", "enter": "--probe-enter=",
}


static func expand(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for a in args:
		if not a.begins_with("--probe="):
			out.append(a)
			continue
		var spec := a.trim_prefix("--probe=")
		var name := spec.get_slice(":", 0)
		var arg := spec.substr(name.length() + 1) if spec.contains(":") else ""
		if PROBE_FLAGS.has(name):
			var flag := str(PROBE_FLAGS[name])
			out.append(flag + arg if flag.ends_with("=") else flag)
		else:
			out.append("--probe-elder=" + spec)
	return out


static func args_of() -> PackedStringArray:
	return expand(OS.get_cmdline_user_args())


static func _has(args: PackedStringArray, prefix: String) -> bool:
	for a in args:
		if a.begins_with(prefix):
			return true
	return false
