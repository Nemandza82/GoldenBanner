extends Node
## Map check: every player-facing text of the campaign maps must match what the map really holds
## (MapFacts). Run after every change to a map, an enemy or an unlock:
##   godot --headless --path . res://tools/check_maps.tscn [-- --map=<id>]
## (a scene, not -s: the game's autoloads must be there, Config reads Game).
## Prints "MAP CHECK OK" or "MAP CHECK FAIL" (exit code 1) with one line per problem:
## - a text (description, objective, story, victory text, objectives, event messages, NEW HERE,
##   campaign tips) names an enemy / boss / building / hero the map does not have or unlock;
## - the info "objective" or "description" says to clear every lair while the map's objectives
##   say otherwise (kill, survive, caravan, ...);
## - the info "size" differs from the layout template's size;
## - a "new" item has no "about", or its "about" names something that is not new on that map
##   (enemies, buildings, heroes and mechanics such as castle levels, raids, map size: MapFacts);
## - an enemy of the map has no portrait (the map card shows one per enemy);
## - (several seeds) a lair selector, marker, kill target, objective id or caravan route that an
##   event, objective or "lair_states" uses finds nothing on the layout (BUG-AUDIT #10);
## - the wave curve (Config.WAVE_CURVE, docs/WAVE-TABLES.md): every wave's strength in wolf
##   equivalents (lairs taking part, all alive) within tolerance of WaveCurve.aim, waves 1-2 inside
##   the band, no drop except a breather flagged in "breathers" (or right after a "peak"), and a
##   list that covers the map's "minutes".

var fails: Array[String] = []


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			only = a.trim_prefix("--map=")
	_check_lair_kinds()
	var names := _name_table()
	for map_id: String in MapGen.CAMPAIGN:
		if only != "" and map_id != only:
			continue
		_check(map_id, names)
	if fails.is_empty():
		print("MAP CHECK OK")
		get_tree().quit(0)
	else:
		for f in fails:
			print("  " + f)
		print("MAP CHECK FAIL (%d problems)" % fails.size())
		get_tree().quit(1)


func _fail(map_id: String, text: String) -> void:
	fails.append("%s: %s" % [map_id, text])


func _check(map_id: String, names: Array) -> void:
	var info: Dictionary = MapGen.map_info(map_id)
	var f := MapFacts.of(map_id)
	if not f.has("enemies") or (f["enemies"] as Array).is_empty():
		_fail(map_id, "MapFacts gave no facts (script error above?)")
		return
	print("%s: %s, %d×%d tiles, enemies %s" % [map_id, f["size_name"], f["tiles"].x, f["tiles"].y, ", ".join(PackedStringArray(f["enemies"]))])
	_check_waves(map_id, info)
	_check_curve(map_id, info)
	_check_selectors(map_id, info)
	# Size: the layout template is the only truth; a second copy in info() goes stale.
	if info.has("size") and ZoneGen.campaign_size(map_id) != Vector2.ZERO:
		_fail(map_id, "info has \"size\" %s; remove it (the layout template says %s)" % [info["size"], f["size"]])
	# Starting gold: one base for every map (Config.STARTING_GOLD); a different purse needs a reason.
	if int(info.get("starting_gold", Config.STARTING_GOLD)) != Config.STARTING_GOLD and str(info.get("starting_gold_reason", "")).strip_edges() == "":
		_fail(map_id, "starting_gold %s differs from Config.STARTING_GOLD %d without \"starting_gold_reason\"" % [info["starting_gold"], Config.STARTING_GOLD])
	# Texts the player reads.
	var texts: Array = []  # [where, text]
	for key: String in ["description", "objective", "victory_text"]:
		if info.has(key):
			texts.append([key, str(info[key])])
	var story: Dictionary = info.get("story", {})
	for key: String in story:
		texts.append(["story " + key, str(story[key])])
	for o: Dictionary in info.get("objectives", []):
		if o.has("text"):
			texts.append(["objective " + str(o.get("id", "")), str(o["text"])])
	_collect_says(info.get("events", []), texts)
	for item: Dictionary in info.get("new", []):
		texts.append(["new", str(item.get("text", ""))])
	var node := Campaign.node(map_id)
	for t: Variant in node.get("tips", []):
		texts.append(["tip", str(t)])
	var have := {"castle": true}  # every map has the castle
	for k: String in f["enemies"]:
		have[k] = true
	for b: String in f["buildings"]:
		have[b] = true
	for h: String in f["heroes"]:
		have[h] = true
	for wt: Array in texts:
		for id: String in _named(str(wt[1]), names):
			if not have.has(id):
				_fail(map_id, "%s names %s, which this map does not have: \"%s\"" % [wt[0], id, str(wt[1]).left(90)])
	# "Clear every lair" texts against the real objectives.
	var objectives: Array = info.get("objectives", [])
	if not objectives.is_empty():
		var clear_all := false
		for o: Dictionary in objectives:
			if str(o.get("kind", "")) == "destroy_lairs" and str(o.get("tag", "*")) == "*":
				clear_all = true
		var re := RegEx.create_from_string("(?i)\\b(destroy|clear|clear out|storm)\\b[^.]*\\b(all|every)\\b[^.]*\\b(lairs?|dens?)\\b")
		for key: String in ["objective", "description"]:
			if info.has(key) and not clear_all and re.search(str(info[key])) != null:
				_fail(map_id, "info %s says to clear every lair, but the objectives are %s" % [key, _kinds(objectives)])
	# "new" items: "about" must name things that exist and are new here.
	var fresh := MapFacts.new_things(map_id)
	for item: Dictionary in info.get("new", []):
		if (item.get("about", []) as Array).is_empty():
			_fail(map_id, "new item \"%s\" has no \"about\" (name what it announces: ids or MapFacts.MECHANICS)" % item.get("text", ""))
		for x: String in item.get("about", []):
			if not (Config.ENEMIES.has(x) or Config.BUILDINGS.has(x) or Config.HEROES.has(x) or MapFacts.is_mechanic(x)):
				_fail(map_id, "new item \"%s\" is about unknown id %s" % [item.get("text", ""), x])
			elif not fresh.has(x):
				_fail(map_id, "new item \"%s\" is about %s, which is not new here" % [item.get("text", ""), x])
	var lines: Array[String] = []
	for item: Dictionary in MapFacts.new_lines(map_id):
		lines.append("%s %s" % [item["caption"], item["text"]])
	print("  NEW HERE: " + " | ".join(PackedStringArray(lines)))
	# Portraits for the card.
	for k: String in f["enemies"]:
		if not ResourceLoader.exists("res://assets/ui/portrait_%s.png" % k):
			_fail(map_id, "enemy %s has no portrait (assets/ui/portrait_%s.png)" % [k, k])


func _kinds(objectives: Array) -> String:
	var out: Array[String] = []
	for o: Dictionary in objectives:
		out.append(str(o.get("kind", "?")))
	return ", ".join(PackedStringArray(out))


## Every "say" text of the events (recursively).
func _collect_says(v: Variant, out: Array) -> void:
	if v is Array:
		for x: Variant in v:
			_collect_says(x, out)
	elif v is Dictionary:
		for key: String in v:
			if key == "say" and v[key] is String:
				out.append(["event", str(v[key])])
			else:
				_collect_says(v[key], out)


## [[regex, id], ...], longest phrases first: names and plurals of enemies, buildings and heroes,
## plus short aliases ("trolls", "boars", ...) that only one enemy uses.
func _name_table() -> Array:
	var phrases := {}  # lowercase phrase -> id
	for k: String in Config.ENEMIES:
		var n := str(Config.ENEMIES[k]["name"]).to_lower()
		phrases[n] = k
		phrases[Config.plural(k).to_lower()] = k
	var alias := {"troll": "cave_troll", "boar": "wild_boar", "leech": "giant_leech", "toad": "toad",
		"hag": "bog_hag", "spirit": "forest_spirit", "dragon": "three_headed_dragon", "drowner": "drowner"}
	for a: String in alias:
		phrases[a] = alias[a]
		phrases[a + ("es" if a.ends_with("h") else "s")] = alias[a]
	for b: String in Config.BUILDINGS:
		var n := str(Config.BUILDINGS[b]["name"]).to_lower()
		phrases[n] = b
	for h: String in Config.HEROES:
		var n := str(Config.HEROES[h]["name"]).to_lower()
		phrases[n] = h
		phrases[Config.hero_plural(h).to_lower()] = h
	var keys := phrases.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return x.length() > y.length())
	var out: Array = []
	for p: String in keys:
		out.append([RegEx.create_from_string("\\b" + _escape(p) + "\\b"), phrases[p]])
	return out


func _escape(s: String) -> String:
	var out := ""
	for c in s:
		out += ("\\" + c) if c in ".^$*+?()[]{}|\\" else c
	return out


## Ids named in `text` (longest names first; a matched phrase is blanked out so "bandit archer"
## does not also count as "bandit").
func _named(text: String, names: Array) -> Array[String]:
	var t := text.to_lower().replace("’", "'")
	var out: Array[String] = []
	for entry: Array in names:
		var re: RegEx = entry[0]
		var m := re.search(t)
		while m != null:
			if not out.has(str(entry[1])):
				out.append(str(entry[1]))
			t = t.left(m.get_start()) + " ".repeat(m.get_end() - m.get_start()) + t.substr(m.get_end())
			m = re.search(t, m.get_end())
	return out


## Wave table (WaveTable): every key must name at least one lair of the layout (FAIL: its groups
## would silently never march); a kind the lair's own list does not have only WARNS (a designer
## may mix in another kind on purpose, e.g. a dire wolf from a wolf den); an unknown kind FAILS.
func _check_waves(map_id: String, info: Dictionary) -> void:
	var list: Array = ((info.get("waves", {}) as Dictionary).get("list", []) as Array).duplicate()
	if list.is_empty():
		return
	# after_wake rows are checked like waves (as {key: group}).
	var wake: Dictionary = (info.get("waves", {}) as Dictionary).get("after_wake", {})
	for key: String in wake:
		for r: Variant in wake[key]:
			list.append({key: r})
	var layout := MapGen.generate_map(map_id, MapFacts._seed_of(map_id))
	var markers: Dictionary = layout.data.get("markers", {})
	var entries := LairSelector.entries_of_layout(layout)
	for wi in list.size():
		var wave: Dictionary = list[wi]
		for key: String in wave:
			if key == "say":
				continue
			var own: Array[String] = []
			var hit := LairSelector.select(key, entries, markers)
			var hits := hit.size()
			for di in hit:
				var d: Dictionary = layout.dens[di]
				own.append_array(MapFacts.den_enemies(str(d.get("lair", "lair")), d))
			if hits == 0:
				_fail(map_id, "wave %d: \"%s\" names no lair of the layout" % [wi + 1, key])
				continue
			for e: Array in wave[key]:
				var kind := str(e[0])
				if not Config.ENEMIES.has(kind):
					_fail(map_id, "wave %d: \"%s\" sends an unknown kind %s" % [wi + 1, key, kind])
				elif not own.has(kind):
					print("  WARNING %s: wave %d: \"%s\" sends %s, not on that lair's own list %s" % [map_id, wi + 1, key, kind, own])


## The wave curve rule (Config.WAVE_CURVE, WaveCurve): wave n of the list, counting the lairs
## that take part by then (not boss lairs, not lairs that start dormant / sealed by "lair_states"
## unless "counts_from" {selector: wave} lets them in; "after_wake" rows are extras), all alive.
func _check_curve(map_id: String, info: Dictionary) -> void:
	var waves: Dictionary = info.get("waves", {})
	var list: Array = waves.get("list", [])
	if list.is_empty():
		return
	var cls := str(waves.get("curve", ""))
	if not ["easy", "medium", "hard"].has(cls):
		_fail(map_id, "waves has no \"curve\" (easy / medium / hard; docs/WAVE-TABLES.md)")
		return
	var layout := MapGen.generate_map(map_id, MapFacts._seed_of(map_id))
	var markers: Dictionary = layout.data.get("markers", {})
	var entries := LairSelector.entries_of_layout(layout)
	var joins := {}  # den index -> first wave it counts in (absent: from wave 1)
	for di in layout.dens.size():
		if (layout.dens[di] as Dictionary).has("boss_slot"):
			joins[di] = 1 << 30
	for sel: String in info.get("lair_states", {}):
		for di: int in LairSelector.select(sel, entries, markers):
			joins[di] = 1 << 30
	var counts_from: Dictionary = waves.get("counts_from", {})
	for sel: String in counts_from:
		for di: int in LairSelector.select(sel, entries, markers):
			joins[di] = int(counts_from[sel])
	var peaks: Array = waves.get("peaks", [])
	var breathers: Array = waves.get("breathers", [])
	var c: Dictionary = Config.WAVE_CURVE
	var tol := float(c["tolerance"])
	var band: Array = c["band"]
	var prev := 0.0
	var line: Array[String] = []
	for wi in list.size():
		var n := wi + 1
		var row: Dictionary = list[wi]
		var s := 0.0
		for key: String in row:
			if not row[key] is Array:
				continue
			for di: int in LairSelector.select(key, entries, markers):
				if int(joins.get(di, 1)) <= n:
					s += WaveCurve.group_strength(row[key])
		var want := WaveCurve.aim(waves, n)
		line.append("%.1f" % s)
		if absf(s / want - 1.0) > tol:
			_fail(map_id, "wave %d: strength %.1f, the %s curve wants %.1f (±%d%%)" % [n, s, cls, want, int(tol * 100)])
		if n <= band.size() and (s < float(band[n - 1][0]) - 0.05 or s > float(band[n - 1][1]) + 0.05):
			_fail(map_id, "wave %d: strength %.1f outside the opening band %s" % [n, s, band[n - 1]])
		if n > 1 and s < prev * 0.95 and not breathers.has(n) and not peaks.has(n - 1):
			_fail(map_id, "wave %d: strength drops %.1f -> %.1f (flag it in \"breathers\" if intended)" % [n, prev, s])
		prev = s
	var minutes := float(waves.get("minutes", 0.0))
	var first := float(waves.get("first", 90.0))
	var interval := float(waves.get("interval", 90.0))
	if minutes <= 0.0:
		_fail(map_id, "waves has no \"minutes\" (how long the map runs; the list must cover it)")
	else:
		var need := int(ceilf((minutes * 60.0 - first) / interval)) + 1
		if list.size() < need:
			_fail(map_id, "waves list has %d rows, the map's %d minutes need %d" % [list.size(), int(minutes), need])
	print("  curve %s: %s" % [cls, " ".join(PackedStringArray(line))])


## Every lair kind a layout can make must be a Config.LAIRS kind with an enemies list (a kind
## missing there is built as a plain wolf den, or not as a lair at all): the zone generator's
## families, every campaign layout's dens and every zone template's generated dens.
func _check_lair_kinds() -> void:
	for fam: String in ZoneGen.FAMILIES:
		_check_lair_kind("ZoneGen family " + fam, str(ZoneGen.FAMILIES[fam].get("lair", "")), ZoneGen.FAMILIES[fam])
	for map_id: String in MapGen.CAMPAIGN:
		var layout := MapGen.generate_map(map_id, MapFacts._seed_of(map_id))
		for d: Dictionary in layout.dens:
			_check_lair_kind(map_id + " den " + str(d.get("name", "?")), str(d.get("lair", "lair")), d)
	for path: String in DirAccess.get_files_at("res://scripts/mapgen/templates"):
		if not path.ends_with(".gd"):
			continue
		var tid := "zone:" + path.get_basename()
		var layout := MapGen.generate_map(tid, 1)
		if layout == null:
			continue
		for d: Dictionary in layout.dens:
			_check_lair_kind(tid + " den " + str(d.get("name", "?")), str(d.get("lair", "lair")), d)


func _check_lair_kind(where: String, lair: String, spec: Dictionary) -> void:
	if not Config.LAIRS.has(lair):
		fails.append("%s: lair kind \"%s\" is not in Config.LAIRS" % [where, lair])
	elif MapFacts.den_enemies(lair, spec).is_empty():
		fails.append("%s: lair kind \"%s\" has no enemies list" % [where, lair])


# --- Selectors (BUG-AUDIT #10) ------------------------------------------------------------------

## Seeds every selector is checked on: the map's own seed and a few more (layouts vary by seed).
const SELECTOR_SEEDS := [1, 2, 3, 7]
## Places that are always there.
const ALWAYS_PLACES := ["castle", "edge", "last_ruin", ""]

var _layout_entries: Array = []
var _layout_markers: Dictionary = {}
var _known_ids: Dictionary = {}
var _objective_ids: Dictionary = {}


func _check_selectors(map_id: String, info: Dictionary) -> void:
	# Names a kill / killed / not_killed may use: enemy kinds and the ids events give units.
	_known_ids = {}
	for k: String in Config.ENEMIES:
		_known_ids[k] = true
	_walk_ids(info.get("events", []))
	_objective_ids = {}
	for o: Dictionary in info.get("objectives", []):
		_objective_ids[str(o.get("id", ""))] = true
	var seeds: Array = [MapFacts._seed_of(map_id)]
	for sd: int in SELECTOR_SEEDS:
		if not seeds.has(sd):
			seeds.append(sd)
	for sd: int in seeds:
		var layout := MapGen.generate_map(map_id, sd)
		_layout_entries = LairSelector.entries_of_layout(layout)
		_layout_markers = layout.data.get("markers", {})
		var where := "%s seed %d" % [map_id, sd]
		for key: String in info.get("lair_states", {}):
			_need_lair(where, "lair_states", key)
		for o: Dictionary in info.get("objectives", []):
			_check_objective(where, o)
		for ev: Dictionary in info.get("events", []):
			var eid := "event %s" % str(ev.get("id", "?"))
			var when: Dictionary = ev.get("when", {})
			for trig: String in when:
				_check_trigger(where, eid, trig, when[trig])
			_check_cond(where, eid, ev.get("if", {}))
			for a: Dictionary in ev.get("do", []):
				_check_action(where, eid, a)


## Unit ids that events give (spawn / caravan / spawn_boss "id", a spawned boss's kind).
func _walk_ids(v: Variant) -> void:
	if v is Array:
		for x: Variant in v:
			_walk_ids(x)
	elif v is Dictionary:
		for key: String in v:
			if key in ["spawn", "caravan", "spawn_boss"] and v[key] is Dictionary and (v[key] as Dictionary).has("id"):
				_known_ids[str(v[key]["id"])] = true
			# A reward hero is hunted by name ("hunt:William").
			if key == "hero" and v[key] is Dictionary and (v[key] as Dictionary).has("name"):
				_known_ids[str(v[key]["name"])] = true
			if key == "spawn_boss" and v[key] is Dictionary and (v[key] as Dictionary).has("kind"):
				_known_ids[str(v[key]["kind"])] = true
			_walk_ids(v[key])


func _need_lair(where: String, what: String, sel: String) -> void:
	if sel in ["all", "*"]:
		return
	if LairSelector.select(sel, _layout_entries, _layout_markers).is_empty():
		_fail(where, "%s: lair selector \"%s\" finds no lair" % [what, sel])


func _need_place(where: String, what: String, name: String) -> void:
	if name in ALWAYS_PLACES or _layout_markers.has(name):
		return
	if not LairSelector.select(name, _layout_entries, _layout_markers).is_empty():
		return
	_fail(where, "%s: place \"%s\" is no marker or lair" % [what, name])


func _need_id(where: String, what: String, id: String) -> void:
	if not _known_ids.has(id):
		_fail(where, "%s: \"%s\" is no enemy kind or unit id of an event" % [what, id])


func _check_objective(where: String, o: Dictionary) -> void:
	var what := "objective %s" % str(o.get("id", "?"))
	match str(o.get("kind", "")):
		"destroy_lairs":
			_need_lair(where, what, str(o.get("tag", o.get("id_lair", ""))))
		"kill":
			if o.has("targets"):
				for t: String in o["targets"]:
					_need_id(where, what, t)
			else:
				_need_id(where, what, str(o.get("target", "")))
		"any_of", "all_of":
			for part: String in o.get("of", []):
				if not _objective_ids.has(part):
					_fail(where, "%s: part \"%s\" is no objective" % [what, part])


func _check_trigger(where: String, eid: String, trig: String, p: Variant) -> void:
	var d: Dictionary = p if p is Dictionary else {}
	match trig:
		"lairs_destroyed":
			_need_lair(where, eid, str(d.get("tag", d.get("id", ""))))
		"revealed":
			_need_place(where, eid, str(d.get("marker", d.get("id", ""))) if p is Dictionary else str(p))
		"killed", "hp_below", "arrived":
			_need_id(where, eid, str(d.get("id", "")) if p is Dictionary else str(p))
		"hero_near":
			_need_place(where, eid, str(d.get("marker", "")))


func _check_cond(where: String, eid: String, c: Dictionary) -> void:
	for k: String in c:
		match k:
			"lair_alive", "lair_dormant":
				_need_lair(where, eid + " if", str(c[k]))
			"not_killed":
				_need_id(where, eid + " if", str(c[k]))
			"not":
				_check_cond(where, eid, c[k])


func _check_action(where: String, eid: String, a: Dictionary) -> void:
	if a.has("say") and str(a.get("from", "")) != "":
		_need_place(where, eid + " say from", str(a["from"]))
	if a.has("reveal"):
		var r: Variant = a["reveal"]
		_need_place(where, eid + " reveal", str((r as Dictionary).get("marker", "")) if r is Dictionary else str(r))
	if a.has("spawn"):
		var sp: Dictionary = a["spawn"]
		var at := str(sp.get("at", "edge"))
		if at.begins_with("lair:"):
			_need_lair(where, eid + " spawn", at.trim_prefix("lair:"))
		else:
			_need_place(where, eid + " spawn", at)
		var beh := str(sp.get("behavior", "raid"))
		if beh.begins_with("hunt:") and beh != "hunt:caravan":
			_need_id(where, eid + " hunt", beh.trim_prefix("hunt:"))
	if a.has("raid_now"):
		_need_lair(where, eid + " raid_now", str((a["raid_now"] as Dictionary).get("from", "all")))
	if a.has("set_lair"):
		var sl: Dictionary = a["set_lair"]
		_need_lair(where, eid + " set_lair", str(sl.get("id", sl.get("tag", ""))))
	if a.has("spawn_boss"):
		var sb: Dictionary = a["spawn_boss"]
		if sb.has("kind"):
			_need_place(where, eid + " spawn_boss", str(sb.get("lair", "")))
		else:
			_need_lair(where, eid + " spawn_boss", str(sb.get("lair", "")))
	if a.has("objective"):
		var o: Dictionary = a["objective"]
		for verb: String in ["add", "done", "fail"]:
			if o.has(verb) and not _objective_ids.has(str(o[verb])):
				_fail(where, "%s: objective %s \"%s\" is no objective" % [eid, verb, o[verb]])
	if a.has("rally"):
		_need_place(where, eid + " rally", str((a["rally"] as Dictionary).get("to", "")))
	if a.has("boss_sortie"):
		_need_id(where, eid + " boss_sortie", str((a["boss_sortie"] as Dictionary).get("id", "")))
	if a.has("caravan"):
		var c: Dictionary = a["caravan"]
		for route: String in c.get("routes", [c.get("route", "route_a")]):
			var m: Variant = _layout_markers.get(route)
			if m is PackedVector2Array and (m as PackedVector2Array).size() >= 2:
				continue
			# No route marker: the caravan walks from "from" to "to" (both must exist).
			for end: String in [str(c.get("from", "caravan_in")), str(c.get("to", "caravan_out"))]:
				if not _layout_markers.has(end):
					_fail(where, "%s caravan: route \"%s\" missing and no marker \"%s\"" % [eid, route, end])
