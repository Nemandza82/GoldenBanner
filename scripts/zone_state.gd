class_name ZoneState
extends RefCounted
## Zone states on zone maps (docs/MAPGEN-PLAN.md 4.6): dormant -> awake -> cleared.
##  - Dormant: the zone's lairs spawn and hold their ground (monsters guard home anyway), but
##    they send no raids and do not grow stronger.
##  - Awake: the zone joins the raids and grows. A zone wakes when a hero walks into it, when
##    the guard camp of a gate into it falls, or after its timer (deeper = later).
##  - Cleared: every lair of the zone is gone (a metric and a trigger).
## Pure logic: Kingdom owns it and calls update(); the layout's zones/links/sites are read only.

const DORMANT := 0
const AWAKE := 1
const CLEARED := 2
const STATE_NAMES: Array[String] = ["dormant", "awake", "cleared"]
## Seconds of game time after which a dormant zone wakes by itself, by tier (zone "wake_after"
## overrides). Tier 0-1 zones start awake.
const WAKE_AFTER := [0.0, 0.0, 1800.0, 3600.0, 5400.0, 7200.0]
const CHECK_EVERY := 1.0

var layout: MapLayout
var state := PackedInt32Array()
var woke_at := PackedFloat32Array()
## Guard camps (layout.sites index) already broken.
var camps_down: Dictionary = {}
var _index: Dictionary = {}
## Zones kept dormant until an event wakes them (zone "wake": "event", or hold()).
var held: Dictionary = {}
var _check := 0.0


func setup(l: MapLayout) -> ZoneState:
	layout = l
	var n := layout.zones.size()
	state.resize(n)
	woke_at.resize(n)
	for i in n:
		_index[str(layout.zones[i]["id"])] = i
		state[i] = AWAKE if int(layout.zones[i].get("tier", 1)) <= 1 or not bool(layout.data.get("dormancy", true)) else DORMANT
		# Zone "wake": "event" = only an event wakes it (no timer, no hero entry, no camp);
		# "awake" = awake from the start.
		match str(layout.zones[i].get("wake", "auto")):
			"event":
				state[i] = DORMANT
				held[i] = true
			"awake":
				state[i] = AWAKE
		woke_at[i] = 0.0 if state[i] == AWAKE else -1.0
	# Zones behind an open gate from an awake zone are awake too (no wall keeps them out).
	var changed := true
	while changed:
		changed = false
		for lk in layout.links:
			if str(lk["gate"]) != "open":
				continue
			var a: int = lk["a"]
			var b: int = lk["b"]
			if state[a] == AWAKE and state[b] == DORMANT and int(layout.zones[b].get("tier", 1)) <= 2:
				state[b] = AWAKE
				woke_at[b] = 0.0
				changed = true
			elif state[b] == AWAKE and state[a] == DORMANT and int(layout.zones[a].get("tier", 1)) <= 2:
				state[a] = AWAKE
				woke_at[a] = 0.0
				changed = true
	return self


func active() -> bool:
	return layout != null and not layout.zones.is_empty()


func index_of(zone_id: String) -> int:
	return int(_index.get(zone_id, -1))


func is_awake(zone_id: String) -> bool:
	var i := index_of(zone_id)
	return i < 0 or state[i] != DORMANT


## Lairs outside any zone (classic maps) count as awake.
func den_awake(den: Building) -> bool:
	return is_awake(str(den.stats.get("zone", "")))


func zone_name(i: int) -> String:
	return str(layout.zones[i].get("name", layout.zones[i]["id"]))


## Zone index at a world point (-1 outside the grid / classic maps).
func zone_at(p: Vector2) -> int:
	var g: Dictionary = layout.data.get("zone_grid", {})
	if g.is_empty():
		return -1
	var cell: float = g["cell"]
	var c := Vector2i(((p - layout.rect().position) / cell).floor())
	var w: int = g["w"]
	var h: int = g["h"]
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
		return -1
	return (g["zone"] as PackedInt32Array)[c.y * w + c.x]


## True while a guard camp still holds a gate into zone i from a shallower zone.
func _guarded(i: int) -> bool:
	for lk in layout.links:
		if not lk.has("camp") or camps_down.has(int(lk["camp"])):
			continue
		if int(lk["a"]) == i or int(lk["b"]) == i:
			var other: int = lk["b"] if int(lk["a"]) == i else lk["a"]
			if int(layout.zones[other].get("depth", 0)) < int(layout.zones[i].get("depth", 0)):
				return true
	return false


## How far into a zone (from its border) a hero must walk to wake it.
const ENTER_DEPTH := 300.0


func depth_at(p: Vector2) -> float:
	var g: Dictionary = layout.data.get("zone_grid", {})
	var cell: float = g["cell"]
	var c := Vector2i(((p - layout.rect().position) / cell).floor()).clamp(Vector2i.ZERO, Vector2i(int(g["w"]) - 1, int(g["h"]) - 1))
	return (g["depth"] as PackedFloat32Array)[c.y * int(g["w"]) + c.x]


# --- API for map events (scenario / trigger system) -------------------------------------

## Wakes a zone by id now (an event action); also releases a hold. False if no such zone.
func wake_zone(zone_id: String, why: String = "") -> bool:
	var i := index_of(zone_id)
	if i < 0:
		return false
	held.erase(i)
	wake(i, why, true)
	return true


## Keeps a zone dormant (true) until wake_zone(), or lets it wake by the usual rules (false).
func hold(zone_id: String, on: bool = true) -> void:
	var i := index_of(zone_id)
	if i < 0:
		return
	if on:
		held[i] = true
	else:
		held.erase(i)


func state_of(zone_id: String) -> String:
	var i := index_of(zone_id)
	return STATE_NAMES[state[i]] if i >= 0 else ""


## Wakes zone i; `why` starts the message ("Heroes entered new lands."). A held zone wakes only
## when `forced` (wake_zone).
func wake(i: int, why: String, forced: bool = false) -> void:
	if i < 0 or state[i] != DORMANT or (held.has(i) and not forced):
		return
	state[i] = AWAKE
	woke_at[i] = Game.elapsed
	print("ZONE woke %s at %d (%s)" % [layout.zones[i]["id"], int(Game.elapsed), why if why != "" else "camp/timer"])
	Game.say(("%s " % why if why != "" else "") + "The monsters of %s stir and will join the raids." % zone_name(i))
	Game.stats["zones_woken"] = int(Game.stats.get("zones_woken", 0)) + 1


func update(delta: float, tree: SceneTree) -> void:
	if not active():
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK_EVERY
	# Heroes walking in.
	for n in tree.get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.is_alive():
			var zi := zone_at(h.global_position)
			# Well inside, not just at the gate (fighting the guards does not count), and only
			# where no guards still hold the way in (sneaking past a camp wakes nothing).
			if zi >= 0 and state[zi] == DORMANT and depth_at(h.global_position) >= ENTER_DEPTH and not _guarded(zi):
				wake(zi, "Your heroes entered new lands.")
	# Guard camps: when the last guard falls, the pass is open and the zone beyond wakes.
	var alive := {}
	for n in tree.get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.camp >= 0:
			alive[m.camp] = true
	for si in layout.sites.size():
		var s: Dictionary = layout.sites[si]
		if str(s["kind"]) != "camp" or camps_down.has(si) or alive.has(si):
			continue
		camps_down[si] = Game.elapsed
		if int(s.get("link", -1)) < 0:
			continue  # guards of a treasure (ruins), not of a pass
		var zi := index_of(str(s["zone"]))
		Game.say("The pass to %s is open!" % zone_name(zi))
		wake(zi, "")
	# Timers.
	for i in state.size():
		if state[i] != DORMANT:
			continue
		var z: Dictionary = layout.zones[i]
		var after := float(z.get("wake_after", WAKE_AFTER[clampi(int(z.get("tier", 1)), 0, WAKE_AFTER.size() - 1)]))
		if after > 0.0 and Game.elapsed >= after:
			wake(i, "")
	# Cleared zones.
	var standing := {}
	for n in tree.get_nodes_in_group("lairs"):
		var d := n as Building
		if d.is_alive():
			standing[str(d.stats.get("zone", ""))] = true
	for i in state.size():
		if state[i] == AWAKE and not standing.has(str(layout.zones[i]["id"])) and not (layout.zones[i]["dens"] as Array).is_empty():
			state[i] = CLEARED
			Game.stats["zones_cleared"] = int(Game.stats.get("zones_cleared", 0)) + 1


## One line per zone for test logs: "near_1 T1 awake@0 | deep T2 dormant".
func summary() -> String:
	var parts: Array[String] = []
	for i in state.size():
		var z: Dictionary = layout.zones[i]
		parts.append("%s T%d %s%s" % [z["id"], int(z.get("tier", 0)), STATE_NAMES[state[i]],
			("@%d" % int(woke_at[i])) if woke_at[i] > 0.0 else ""])
	return " | ".join(parts)


func save() -> Dictionary:
	return {"state": state, "woke_at": woke_at, "camps_down": camps_down.duplicate(), "held": held.keys()}


func restore(d: Dictionary) -> void:
	var st: PackedInt32Array = d.get("state", PackedInt32Array())
	if st.size() == state.size():
		state = st
		woke_at = d.get("woke_at", woke_at)
	camps_down = (d.get("camps_down", {}) as Dictionary).duplicate()
	if d.has("held"):
		held.clear()
		for i: int in d["held"]:
			held[i] = true
