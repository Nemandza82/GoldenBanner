extends RefCounted
## Map 4: Troll Bridge (Medium, M). A great river crosses the land; main family: troll caves,
## plus a wyvern roost on the cliffs, a bandit cave and a wolf den (mixed raids, an elite cave
## in the farthest corner), with bridges where roads and lair paths cross the river.
## Introduces castle Lv3 (a second guild of each type) and the Berserker Lodge.


static func info() -> Dictionary:
	return {
		"name": "Troll Bridge",
		"description": ("Cave trolls hold the crossings of the great river, a wyvern nests on the cliffs above "
			+ "and bandits and wolves raid the land beyond the bridge. Raise towers, grow your castle to a "
			+ "Stronghold and clear every lair, on both banks."),
		"objective": "Destroy all monster lairs",
		"victory_text": "The road east is open again.",
		"size": Vector2(3488, 1952), # M (4800x2700 later)
		"starting_gold": 650,
		"max_castle_level": 3,
		"guild_lv4": false,
		# Medium: mixed raids of bandits and wolves that grow slowly; trolls and wyverns join later.
		"raids": {"first": 300.0, "interval": 165.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.5,
			"pack": ["bandit", "wolf", "bandit_archer", "cave_troll", "wolf", "bandit", "wyvern"], "size_cap": 9},
		"grace_period": 110.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 1,
		# Cumulative unlocks: maps 1-3 + Berserker Lodge (castle Lv3).
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace", "temple",
			"guild_berserker"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "NEW", "text": "Castle Lv3 Stronghold: a second guild of each type"},
			{"icon": "res://assets/ui/portrait_berserker.png", "caption": "NEW HERO", "text": "Berserker Lodge: Berserkers grow fiercer when wounded"},
			{"icon": "res://assets/ui/portrait_cave_troll.png", "caption": "NEW ENEMY", "text": "Cave trolls: slow, tough, they smash buildings"},
			{"icon": "res://assets/ui/icon_wyvern_roost.png", "caption": "NEW ENEMY", "text": "Wyverns fly over walls and water"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	# Main family: troll caves (the first, elite one guards the farthest corner).
	# Secondary: a wyvern roost, a bandit cave and a wolf den.
	kit.place_dens([
		{"kind": "troll", "name": "Under the Bridge", "lair": "cave", "lair_level": 2, "enemies": ["bandit", "cave_troll", "bandit"],
			"spawn_interval": 28.0, "max_alive": 2, "max_hp": 500.0, "min_level": 1, "max_level": 1},
		{"kind": "troll", "name": "Troll Cave", "lair": "cave", "enemies": ["cave_troll", "bandit", "bandit"], "spawn_interval": 26.0,
			"max_alive": 2, "max_hp": 500.0, "min_level": 1, "max_level": 1},
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "enemies": ["bandit", "bandit_archer", "bandit"], "spawn_interval": 22.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 18.0, "max_alive": 2, "min_level": 1, "max_level": 1},
		{"kind": "wyvern", "lair": "wyvern_roost", "spawn_interval": 40.0, "max_alive": 1, "min_level": 1, "max_level": 1},
	], {"min_from_castle": kit.u(120), "min_from_dens": kit.u(85), "first_spawn": 10.0, "path_width": kit.u(22)})
	kit.farthest_to_first(1)
	_cliffs_around(kit, "wyvern_roost")

	kit.random_roads([2, 4])
	kit.random_patches([4, 6])
	# The great river runs from edge to edge on one side of the castle, outside the build area,
	# with a random bend; paths to the lairs beyond it get bridges.
	var side := 1.0 if kit.rng.randf() < 0.5 else -1.0
	var bend := kit.rng.randf_range(-kit.u(15), kit.u(15))
	var k := kit.length_scale
	var edge := kit.layout.size.y / 2.0 + kit.u(10)
	kit.river(PackedVector2Array([
		Vector2(side * kit.u(95) * k, -edge), Vector2(side * (kit.u(118) + bend) * k, -edge * 0.3),
		Vector2(side * (kit.u(100) - bend) * k, edge * 0.35), Vector2(side * kit.u(125) * k, edge),
	]), kit.u(16))
	kit.random_forests([4, 6], [kit.u(24), kit.u(42)])
	kit.scatter_clusters("rock", [4, 6], [3, 6]) # rocky banks and hills by the caves
	kit.scatter_obstacles("ruins", [1, 2])
	kit.scatter("bush", 55)
	kit.scatter("flowers", 40)


## Cliffs and rocks around every lair of `lair` kind (wyvern roosts sit on crags), leaving the
## clearing and the path in open.
static func _cliffs_around(kit: MapGen, lair: String) -> void:
	for d: Dictionary in kit.layout.dens:
		if str(d.get("lair", "")) == lair:
			kit.cluster(d["pos"], kit.u(60), 8, ["cliff", "cliff", "rock"])
