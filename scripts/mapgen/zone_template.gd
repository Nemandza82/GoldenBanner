class_name ZoneTemplate
extends RefCounted
## Zone map templates (docs/MAPGEN-PLAN.md, 3.1-3.3): loading, validation and expansion.
## A template is a Dictionary returned by `static func template()` of a script in
## scripts/mapgen/templates/<id>.gd (or of a campaign map script, scripts/maps/<id>.gd).
##
##   {
##     "id": "m_crossroads", "name": "Crossroads", "sizes": ["M"],
##     "start": {"anchor": "center" | "edge" | "corner"},
##     "zones": [{"id": "near", "type": "wild", "tier": 1, "biome": "any", "size": 1.0,
##                "count": [2, 3], "anchor": "corner" | "edge" | "far" | "near_start",
##                "lairs": [1, 2], "families": ["lair", "cave"]}, ...],
##     "links": [{"a": "start", "b": "near", "gate": "open" | "guard" | "bridge" | "ford" | "sealed",
##                "width": 300.0, "road": true}, ...],
##     "must": [{"lair": "cave", "count": 2, "zone": "bank" | {"biome": "mountain"}, ...}, ...],
##     "rules": {...}, "victory": {...},
##     "seeds": [12, 907],   # curated: the map always uses one of these (by the start seed)
##   }
## A zone may be pinned with "at": [x, y] (fractions of the playable area, -0.5..0.5, center 0):
## it stays there (no forces), so a hand-designed map can fix its whole arrangement; "hint":
## [x, y] only starts it there and pulls it there (big templates: the regions' rough places).
## "mirror": true flips all of them at random per seed. "sites":
## scripted places (quests, M3+) that the zone must hold.
##
## A zone with "count" is a group: it expands to zones "<id>_1", "<id>_2", ... A link that names a
## group connects every member (see expand()).

const DIR := "res://scripts/mapgen/templates/"
const ZONE_TYPES: Array[String] = ["start", "wild", "treasure", "outpost", "boss", "junction", "village"]
const GATES: Array[String] = ["open", "guard", "bridge", "ford", "sealed", "toll"]
const BIOMES: Array[String] = ["meadow", "forest", "mountain", "graveyard", "swamp", "any"]
const ANCHORS: Array[String] = ["", "center", "edge", "corner", "far", "near_start"]
const TEMPLATE_KEYS: Array[String] = ["id", "name", "description", "sizes", "start", "zones", "links", "must",
	"rules", "victory", "regions", "info", "seeds", "mirror",
	"auto_sites", "dormancy", "require", "camps", "alias", "edge_markers", "routes", "rivers", "budget"]
const ZONE_KEYS: Array[String] = ["id", "type", "tier", "biome", "size", "anchor", "count", "lairs", "families",
	"content", "region", "name", "boss", "at", "hint", "sites", "wake_after", "wake", "lair_tag", "camp",
	"hidden"]
const LINK_KEYS: Array[String] = ["a", "b", "gate", "width", "road", "guard", "strength", "pair"]
## "any" biome picks from these (weights by tier: wilder biomes deeper).
const ANY_BIOME := {
	"meadow": [3.0, 3.0, 1.5, 0.8, 0.5, 0.3],
	"forest": [1.0, 3.0, 2.5, 2.0, 1.5, 1.0],
	"mountain": [0.0, 1.0, 2.0, 2.5, 2.5, 2.5],
	# The dead and the swamp brood are tougher foes: not in the first wilds (tier 1).
	"graveyard": [0.0, 0.0, 1.5, 2.0, 2.5, 3.0],
	"swamp": [0.0, 0.0, 1.5, 2.0, 2.0, 2.0],
}


static func ids() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(f.get_basename())
	out.sort()
	return out


static func load_template(id: String) -> Dictionary:
	var path := DIR + id + ".gd"
	if not ResourceLoader.exists(path):
		push_error("[ZoneTemplate] no template %s" % id)
		return {}
	var tpl: Dictionary = (load(path) as GDScript).call("template")
	tpl = tpl.duplicate(true)
	if not tpl.has("id"):
		tpl["id"] = id
	return tpl


## Templates that may be used for a size ("S".."XL").
static func for_size(size_name: String) -> Array[String]:
	var out: Array[String] = []
	for id in ids():
		var tpl := load_template(id)
		if (tpl.get("sizes", []) as Array).has(size_name):
			out.append(id)
	return out


## Problems with a template (empty = fine). Names every bad field so a typo is caught on load.
static func check(tpl: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	for k: String in tpl:
		if not TEMPLATE_KEYS.has(k):
			errs.append("unknown template key '%s'" % k)
	var zone_ids := {}
	var starts := 0
	for z: Dictionary in tpl.get("zones", []):
		for k: String in z:
			if not ZONE_KEYS.has(k):
				errs.append("zone %s: unknown key '%s'" % [z.get("id", "?"), k])
		var id := str(z.get("id", ""))
		if id == "" or zone_ids.has(id):
			errs.append("zone id '%s' missing or repeated" % id)
		zone_ids[id] = true
		if not ZONE_TYPES.has(str(z.get("type", ""))):
			errs.append("zone %s: bad type '%s'" % [id, z.get("type", "")])
		if str(z.get("type", "")) == "start":
			starts += 1
		if not BIOMES.has(str(z.get("biome", "any"))):
			errs.append("zone %s: bad biome '%s'" % [id, z.get("biome", "")])
		if not ANCHORS.has(str(z.get("anchor", ""))):
			errs.append("zone %s: bad anchor '%s'" % [id, z.get("anchor", "")])
		var tier := int(z.get("tier", 1))
		if tier < 0 or tier > 5:
			errs.append("zone %s: tier %d out of 0..5" % [id, tier])
	if starts != 1:
		errs.append("need exactly one start zone (found %d)" % starts)
	for l: Dictionary in tpl.get("links", []):
		for k: String in l:
			if not LINK_KEYS.has(k):
				errs.append("link %s-%s: unknown key '%s'" % [l.get("a", "?"), l.get("b", "?"), k])
		for e: String in ["a", "b"]:
			if not zone_ids.has(str(l.get(e, ""))) and not _member_id(str(l.get(e, "")), zone_ids):
				errs.append("link: unknown zone '%s'" % l.get(e, ""))
		if not GATES.has(str(l.get("gate", "open"))):
			errs.append("link %s-%s: bad gate '%s'" % [l.get("a", "?"), l.get("b", "?"), l.get("gate", "")])
	return errs


## "near_2": member 2 of group "near" (links may name single members of a group).
static func _member_id(id: String, zone_ids: Dictionary) -> bool:
	var cut := id.rfind("_")
	return cut > 0 and id.substr(cut + 1).is_valid_int() and zone_ids.has(id.substr(0, cut))


## Expands groups ("count") into single zones and links into zone-to-zone links.
## Returns {"zones": Array[Dictionary], "links": Array[Dictionary]}; every zone gets "group"
## (its template id) and a concrete biome; links get "a"/"b" as zone indices.
static func expand(tpl: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var zones: Array[Dictionary] = []
	var members := {}
	for z: Dictionary in tpl.get("zones", []):
		var gid := str(z["id"])
		var n := 1
		var c: Variant = z.get("count", 1)
		if c is Array:
			n = rng.randi_range(int(c[0]), int(c[1]))
		else:
			n = int(c)
		var list: Array[int] = []
		for i in n:
			var e := z.duplicate(true)
			e.erase("count")
			e["group"] = gid
			e["id"] = gid if n == 1 else "%s_%d" % [gid, i + 1]
			e["type"] = str(z.get("type", "wild"))
			e["tier"] = int(z.get("tier", 1))
			e["size"] = float(z.get("size", 1.0))
			e["anchor"] = str(z.get("anchor", ""))
			e["biome"] = str(z.get("biome", "any"))
			list.append(zones.size())
			if n > 1:
				members[e["id"]] = [zones.size()]
			zones.append(e)
		members[gid] = list
	# Concrete biomes: "any" by tier weights, a little variety (no two "any" siblings alike when
	# avoidable).
	var used := {}
	for z in zones:
		if z["biome"] != "any":
			continue
		var tier := clampi(int(z["tier"]), 0, 5)
		var total := 0.0
		var opts: Array = []
		for b: String in ANY_BIOME:
			var wgt: float = (ANY_BIOME[b] as Array)[tier]
			if used.get(str(z["group"]) + b, false):
				wgt *= 0.35
			if wgt > 0.0:
				opts.append([b, wgt])
				total += wgt
		var roll := rng.randf() * total
		var pick := "meadow"
		for o: Array in opts:
			roll -= float(o[1])
			if roll <= 0.0:
				pick = o[0]
				break
		z["biome"] = pick
		used[str(z["group"]) + pick] = true
	var links: Array[Dictionary] = []
	for l: Dictionary in tpl.get("links", []):
		var la: Array = members.get(str(l["a"]), [])
		var lb: Array = members.get(str(l["b"]), [])
		if la.is_empty() or lb.is_empty():
			continue
		var pairs: Array = []
		if la.size() == 1 or lb.size() == 1:
			for a: int in la:
				for b: int in lb:
					pairs.append([a, b])
		elif str(l.get("pair", "")) == "all":
			for a: int in la:
				for b: int in lb:
					pairs.append([a, b])
		else:
			# Two groups: every member of the bigger one gets one link, spread over the smaller.
			var big: Array = la if la.size() >= lb.size() else lb
			var small: Array = lb if la.size() >= lb.size() else la
			# Order-preserving: neighbours in the bigger group share a partner.
			for i in big.size():
				var p := [big[i], small[mini(small.size() - 1, i * small.size() / big.size())]]
				pairs.append(p if big == la else [p[1], p[0]])
		for p: Array in pairs:
			if int(p[0]) == int(p[1]):
				continue
			var e := l.duplicate(true)
			e["a"] = int(p[0])
			e["b"] = int(p[1])
			e["gate"] = str(l.get("gate", "open"))
			links.append(e)
	return {"zones": zones, "links": links}
