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
## - an enemy of the map has no portrait (the map card shows one per enemy).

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
	# Size: the layout template is the only truth; a second copy in info() goes stale.
	if info.has("size") and ZoneGen.campaign_size(map_id) != Vector2.ZERO:
		_fail(map_id, "info has \"size\" %s; remove it (the layout template says %s)" % [info["size"], f["size"]])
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
			if not (Config.ENEMIES.has(x) or Config.BUILDINGS.has(x) or Config.HEROES.has(x) or MapFacts.MECHANICS.has(x)):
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
	for wi in list.size():
		var wave: Dictionary = list[wi]
		for key: String in wave:
			if key == "say":
				continue
			var own: Array[String] = []
			var hits := 0
			for di in layout.dens.size():
				var d: Dictionary = layout.dens[di]
				if WaveTable.key_matches(key, str(d.get("id", "")), str(d.get("tag", "")), di, d["pos"], markers):
					hits += 1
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
