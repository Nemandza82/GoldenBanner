class_name Caravan
extends Unit
## A merchant caravan crossing the map along a route (a quest NPC: Troll Bridge). It does not
## fight. It waits at the map edge until a hero takes its guard bounty (at most
## Config.CARAVAN["wait"] s), then rolls along the route; monsters may attack it. When it leaves
## the map, its guard bounty plus the merchants' reward is shared by the heroes escorting it; if
## it falls, nobody is paid (the bounty goes back to the treasury).

var route := PackedVector2Array()
var _next := 1
var reward: int = 150
var _waited := 0.0
var _done := false


func setup(points: PackedVector2Array, pay: int, hp_max: float) -> Caravan:
	route = points
	reward = pay
	max_hp = hp_max
	position = points[0]
	unit_kind = "caravan"
	var def: Dictionary = Config.CARAVAN
	placeholder = def.get("placeholder", {})
	speed = float(def["speed"])
	damage = 0.0
	radius = 14.0
	bar_height = 60.0
	ring_radii = Vector2(22, 10)
	shadow_scale = 1.6
	return self


func _ready() -> void:
	# Group "caravans": how the fog, the bounty AI and the minimap find caravans.
	add_to_group("caravans")
	super()
	hp = max_hp


func display_name() -> String:
	return "Merchant Caravan"


func subtitle() -> String:
	return "Ally  ·  Escort it to the %s edge" % Game.kingdom.direction_of(route[route.size() - 1])


func describe() -> String:
	var guards := guards_now().size()
	var state := "Waiting for an escort" if _waited >= 0.0 and _next == 1 and guards == 0 else "On the road"
	return ("%s  ·  %d guard%s\nPut a guard bounty on it: heroes who take it escort the caravan and fight whatever attacks it. "
		+ "When it leaves the map they share the bounty plus the merchants' %dg. If it falls, nobody is paid.\n%s") % [
		state, guards, "" if guards == 1 else "s", reward, Config.bounty_line(bounty, self)]


func actions() -> Array[String]:
	return ["bounty"]


## Heroes escorting it now (going for it and close by).
func guards_now() -> Array[Hero]:
	var out: Array[Hero] = []
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.is_alive() and h.goal == self and h.global_position.distance_to(global_position) < float(Config.CARAVAN["guard_radius"]) * 2.5:
			out.append(h)
	return out


func think(delta: float) -> void:
	if _done:
		return
	# Waits at the start for its first guard (or gives up waiting and goes alone).
	if _next == 1 and _waited >= 0.0:
		_waited += delta
		if guards_now().is_empty() and _waited < float(Config.CARAVAN["wait"]):
			return
		_waited = -1.0
	var p := route[_next]
	_step_toward(p, delta)
	if global_position.distance_to(p) < 12.0:
		_next += 1
		if _next >= route.size():
			_arrive()


func _arrive() -> void:
	_done = true
	var guards := guards_now()
	var pot := bounty + reward
	if guards.is_empty():
		if bounty > 0:
			Game.add_gold(bounty)
	else:
		var each := int(pot / guards.size())
		for h in guards:
			h.reward(each, false)
			h.gain_xp(float(Config.CARAVAN["xp"]))
	bounty = 0
	if is_instance_valid(Game.kingdom) and Game.kingdom.scenario != null:
		Game.kingdom.scenario.on_caravan_end(self, true)
	for g in get_groups():
		remove_from_group(g)
	queue_free()


func _die() -> void:
	if not _done:
		_done = true
		if is_instance_valid(Game.kingdom) and Game.kingdom.scenario != null:
			Game.kingdom.scenario.on_caravan_end(self, false)
	super()


func save() -> Dictionary:
	return {"route": route, "next": _next, "pos": global_position, "hp": hp, "max_hp": max_hp, "reward": reward,
		"bounty": bounty, "waited": _waited, "id": get_meta("unit_id", "caravan"), "route_name": get_meta("route", ""),
		"kingdom_gold": int(get_meta("kingdom_gold", 0))}


static func restore(d: Dictionary) -> Caravan:
	var c := Caravan.new().setup(d["route"], int(d["reward"]), float(d["max_hp"]))
	c.position = d["pos"]
	c._next = int(d["next"])
	c._waited = float(d["waited"])
	c.bounty = int(d["bounty"])
	c.set_meta("unit_id", str(d.get("id", "caravan")))
	c.set_meta("route", str(d.get("route_name", "")))
	c.set_meta("kingdom_gold", int(d.get("kingdom_gold", 0)))
	c.set_meta("restore_hp", float(d["hp"]))
	c.ready.connect(func() -> void: c.hp = float(c.get_meta("restore_hp")), CONNECT_ONE_SHOT)
	return c
