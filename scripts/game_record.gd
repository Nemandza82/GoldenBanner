class_name GameRecord
extends Node
## Compact record of one match for the balance numbers (docs/ECONOMY-TEMPO.md): when the castle
## levels, the buildings and the hero classes became ALLOWED (castle level / rules), AFFORDABLE
## (allowed and the gold is there) and were BUILT / RECRUITED, plus result, time, fallen heroes,
## recruits, max hero level and waves. Watches the match once a second of game time; reads the
## game, never changes it.
##
## Used by (one tracker, one record format):
## - the autoplay bot: `--result-json=<path>` appends the record as one JSON line
##   (tools/tests/bot_batch.py runs many games and summarizes them);
## - the PLAYER'S OWN GAMES (play log): a match started from the menus, windowed, not a bot or a
##   probe, appends its record to user://playlog/<yyyy-mm>.jsonl when it ends or is left
##   (`python -X utf8 tools/tests/playlog_report.py` summarizes them next to the bot numbers).
##   The play log is a separate folder: progress, profiles and saves are never touched.
##   A resumed match starts a new record from the resume ("resumed": true, times are game time).

const PLAYLOG_DIR := "user://playlog"
const TICK := 1.0

var main: Main
var rec := {}
var _t := 0.0
var _done := false
var _seen_buildings := {}
var _json_path := ""
var _playlog := false


## Hooked by main.gd once the kingdom exists (one line). Picks where the record goes.
func setup(m: Main, resumed: bool) -> GameRecord:
	main = m
	name = "GameRecord"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--result-json="):
			_json_path = a.trim_prefix("--result-json=")
	_playlog = is_player_game(m)
	var lay := Game.layout
	rec = {
		"v": 1,
		"source": "bot" if m._autoplay else ("player" if _playlog else "direct"),
		"bot_style": m.bot.style if m._autoplay else "",
		"map": lay.map_id if lay != null else "",
		"layout_seed": lay.seed if lay != null else -1,
		"play_seed": _play_seed(),
		"mode": "skirmish" if Game.skirmish else "campaign",
		"size": ZoneGen.size_name(lay.size) if lay != null else "",
		"difficulty": Session.difficulty(Game.skirmish),
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"started": Time.get_datetime_string_from_system(),
		"resumed": resumed,
		"t0": -1,
		"starting_gold": -1,
		"result": "",
		"duration": 0,
		"fallen": 0,
		"deaths": [],
		"by_wave": [],
		"recruited": 0,
		"max_hero_level": 0,
		"peak_heroes": 0,
		"waves": 0,
		"new_here": MapFacts.new_things(lay.map_id) if lay != null and not Game.skirmish else [],
		# {kind: {"allowed": t, "affordable": t, "placed": t, "ready": t}} (first building of each kind)
		"buildings": {},
		# {"2": {"allowed": t, "affordable": t, "started": t, "done": t}, "3": {...}}
		"castle": {},
		# {class: {"allowed": t, "affordable": t, "first": t, "count": n}}
		"heroes": {},
		"guild_lv4": -1,
		"gold_income": 0,
	}
	if m.kingdom != null:
		m.kingdom.finished.connect(func(won: bool, _text: String) -> void: _finish("victory" if won else "defeat"))
	return self


## A match the player plays by hand: from the menus (Session), windowed, no bot, no probe or test
## flags, saving allowed (the test hooks set Campaign read-only).
## (Test runs with --ui-profile-dir=<folder> write the play log into that folder: tools/tests/check_playlog.gd.)
static func is_player_game(m: Main) -> bool:
	if m._autoplay or not Session.active():
		return false
	if not Session.ui_args.has("ui-profile-dir") and (DisplayServer.get_name() == "headless" or Campaign.read_only):
		return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--probe") or a.begins_with("--shot") or a == "--no-playlog":
			return false
	return true


## The gameplay RNG seed of a direct start: --play-seed=N, else the --seed=N it was derived from
## (DevCli.parse), else -1 (a random one: menus, or no seed given).
static func _play_seed() -> int:
	var from_seed := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--play-seed="):
			return int(a.trim_prefix("--play-seed="))
		if a.begins_with("--seed="):
			from_seed = int(a.trim_prefix("--seed="))
	return from_seed


func _process(delta: float) -> void:
	if _done or Game.kingdom == null or not Game.kingdom.started:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	sample()


## One look at the match (also called right before the record is written).
func sample() -> void:
	var k := Game.kingdom
	var now := snappedf(Game.elapsed, 1.0)
	if int(rec["t0"]) < 0:
		rec["t0"] = now  # (a resumed match: the game time it went on from)
		rec["starting_gold"] = int(Game.map_value("starting_gold", Config.STARTING_GOLD))
	# Buildings the map allows: allowed (castle level, limits) -> affordable -> placed -> ready.
	for kind: String in Game.unlocked_buildings():
		var b: Dictionary = (rec["buildings"] as Dictionary).get(kind, {})
		if not b.has("allowed") and k.build_blocked(kind) == "":
			b["allowed"] = now
		if b.has("allowed") and not b.has("affordable") and Game.gold >= k.building_cost(kind) and k.build_blocked(kind) == "":
			b["affordable"] = now
		if not b.is_empty():
			rec["buildings"][kind] = b
	for n in get_tree().get_nodes_in_group("buildings"):
		var bl := n as Building
		if bl == k.castle or bl.is_den():
			continue
		var id := bl.get_instance_id()
		var b: Dictionary = (rec["buildings"] as Dictionary).get(bl.kind, {})
		if not _seen_buildings.has(id):
			_seen_buildings[id] = true
			b["count"] = int(b.get("count", 0)) + 1
			for f: String in ["allowed", "affordable", "placed"]:
				if not b.has(f):
					b[f] = now  # (placed between two samples: it was allowed and paid then)
		if bl.is_ready() and not b.has("ready"):
			b["ready"] = now
		if bl.level >= 4 and int(rec["guild_lv4"]) < 0 and k.is_guild(bl.kind):
			rec["guild_lv4"] = now
		rec["buildings"][bl.kind] = b
	# Castle levels: allowed (requirements met) -> affordable -> upgrade started -> done.
	if is_instance_valid(k.castle):
		var c := k.castle
		var nxt := c.level + 1  # (the level goes up when the upgrade is done)
		var key := str(nxt)
		if nxt >= 2 and nxt <= k.max_castle_level():
			var e: Dictionary = (rec["castle"] as Dictionary).get(key, {})
			if c.upgrading:
				for f: String in ["allowed", "affordable", "started"]:
					if not e.has(f):
						e[f] = now
			elif k.action_blocked(c, "upgrade") == "":
				if not e.has("allowed"):
					e["allowed"] = now
				if not e.has("affordable") and Game.gold >= k.action_cost(c, "upgrade", 0):
					e["affordable"] = now
			if not e.is_empty():
				rec["castle"][key] = e
		for lv in range(2, c.level + 1):
			var e2: Dictionary = (rec["castle"] as Dictionary).get(str(lv), {})
			if not e2.has("done"):
				for f: String in ["allowed", "affordable", "started", "done"]:
					if not e2.has(f):
						e2[f] = now
				rec["castle"][str(lv)] = e2
	# Hero classes: allowed (a ready building recruits it) -> affordable -> first recruit.
	for n in get_tree().get_nodes_in_group("buildings"):
		var bl := n as Building
		if not bl.is_ready() or bl == k.castle or bl.is_den():
			continue
		for act: String in ["recruit", "recruit_alt"]:
			if not bl.actions().has(act):
				continue
			var cls := bl.recruit_class(act)
			var h: Dictionary = (rec["heroes"] as Dictionary).get(cls, {})
			if not h.has("allowed"):
				h["allowed"] = now
			if not h.has("affordable") and Game.gold >= k.action_cost(bl, act, 0):
				h["affordable"] = now
			rec["heroes"][cls] = h
	var heroes := get_tree().get_nodes_in_group("heroes")
	var counts := {}
	for n in heroes:
		var hero := n as Hero
		rec["max_hero_level"] = maxi(int(rec["max_hero_level"]), hero.level)
		counts[hero.hero_class] = int(counts.get(hero.hero_class, 0)) + 1
	for cls: String in counts:
		var h: Dictionary = (rec["heroes"] as Dictionary).get(cls, {})
		for f: String in ["allowed", "affordable", "first"]:
			if not h.has(f):
				h[f] = now  # (recruited between two samples, or a starting hero)
		h["count"] = maxi(int(h.get("count", 0)), int(counts[cls]))
		rec["heroes"][cls] = h
	rec["peak_heroes"] = maxi(int(rec["peak_heroes"]), heroes.size())
	var fallen := int(Game.stats.get("hero_deaths", 0))
	for i in fallen - int(rec["fallen"]):
		(rec["deaths"] as Array).append(now)  # (game seconds of each fallen hero)
	rec["fallen"] = fallen
	rec["killers"] = Game.stats.get("hero_killers", {})
	rec["recruited"] = int(Game.stats.get("recruited", 0))
	rec["gold_income"] = int(Game.stats.get("income", 0)) + int(Game.stats.get("taxes", 0))
	# Heroes when each wave is sent: count, average and best level (the XP curve vs the wave curve).
	if k._raids_sent > int(rec["waves"]):
		var lv := 0
		var mx := 0
		for n in heroes:
			lv += (n as Hero).level
			mx = maxi(mx, (n as Hero).level)
		(rec["by_wave"] as Array).append({"wave": k._raids_sent, "t": now, "heroes": heroes.size(),
			"lvl_avg": snappedf(float(lv) / maxf(1.0, heroes.size()), 0.1), "lvl_max": mx})
	rec["waves"] = k._raids_sent
	rec["duration"] = int(Game.elapsed)


func _finish(result: String) -> void:
	if _done:
		return
	sample()
	_done = true
	rec["result"] = result
	rec["castle_level"] = Game.kingdom.castle_level() if Game.kingdom != null else 1
	var line := JSON.stringify(rec)
	if _json_path != "":
		_append(_json_path, line)
	if _playlog:
		var dir := playlog_dir()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		var d := Time.get_datetime_dict_from_system()
		_append(dir.path_join("%04d-%02d.jsonl" % [d["year"], d["month"]]), line)


## user://playlog, or <folder>/playlog for a test run with --ui-profile-dir=<folder>.
static func playlog_dir() -> String:
	if Session.ui_args.has("ui-profile-dir"):
		return str(Session.ui_args["ui-profile-dir"]).path_join("playlog")
	return PLAYLOG_DIR


static func _append(path: String, line: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)


## The bot's time limit (DevBot) ends a match without a result.
func timeout() -> void:
	_finish("timeout")


func _notification(what: int) -> void:
	# Left mid-match (Save & Quit, World Map, Main Menu, the window closed): record what was played.
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		if not _done and Game.kingdom != null and Game.kingdom.started and is_instance_valid(Game.kingdom):
			_finish("left_suspended" if bool(main.suspended) else "left")
