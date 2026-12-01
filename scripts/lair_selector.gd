class_name LairSelector
extends RefCounted
## The one rule for naming lairs in map data (quest events, objectives, wave tables, check_maps):
## - "*": every lair; "a|b": the lairs of either part;
## - a lair id (layout den "id"), a tag (every lair with it) or "lair:<i>" (layout den index);
## - else a layout marker: the lairs within MARKER_REACH px of it.

const MARKER_REACH := 160.0


## Indexes into `entries` ([{id, tag, index, pos}]) that `sel` names.
static func select(sel: String, entries: Array, markers: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if sel == "*":
		for i in entries.size():
			out.append(i)
		return out
	if sel.contains("|"):
		for part in sel.split("|"):
			for i in select(part, entries, markers):
				if not out.has(i):
					out.append(i)
		return out
	for i in entries.size():
		var e: Dictionary = entries[i]
		if str(e["tag"]) == sel or str(e["id"]) == sel or "lair:%d" % int(e["index"]) == sel:
			out.append(i)
	if out.is_empty():
		var m: Variant = markers.get(sel)
		if m is Vector2:
			for i in entries.size():
				if (entries[i]["pos"] as Vector2).distance_to(m) < MARKER_REACH:
					out.append(i)
	return out


## The lairs in the game `sel` names (living or not).
static func lairs(sel: String, tree: SceneTree) -> Array[Building]:
	var all: Array[Building] = []
	var entries: Array = []
	for n in tree.get_nodes_in_group("lairs"):
		var b := n as Building
		all.append(b)
		entries.append(entry_of(b))
	var out: Array[Building] = []
	for i in select(sel, entries, markers()):
		out.append(all[i])
	return out


static func entry_of(b: Building) -> Dictionary:
	return {"id": str(b.stats.get("id", "")), "tag": str(b.stats.get("tag", "")),
		"index": int(b.get_meta("den_index", -1)), "pos": b.global_position}


## Layout den entries (for checks that run without a game).
static func entries_of_layout(layout: MapLayout) -> Array:
	var out: Array = []
	for i in layout.dens.size():
		var d: Dictionary = layout.dens[i]
		out.append({"id": str(d.get("id", "")), "tag": str(d.get("tag", "")), "index": i, "pos": d["pos"]})
	return out


static func markers() -> Dictionary:
	return Game.layout.data.get("markers", {}) if Game.layout != null else {}
