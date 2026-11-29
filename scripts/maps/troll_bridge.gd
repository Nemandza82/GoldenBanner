extends RefCounted
## Map 4: Troll Bridge (Medium, M). A great river crosses the land; trolls and bandits hold the
## caves beyond it, with bridges where roads and lair paths cross. Introduces castle Lv3
## (a second guild of each type) and guard towers on the river.


static func info() -> Dictionary:
	return {
		"name": "Troll Bridge",
		"description": ("Trolls and bandits hold the caves along the great river and raid the land beyond the "
			+ "bridge. Raise towers, grow your castle to a Stronghold and clear every cave, on both banks."),
		"objective": "Destroy all monster lairs",
		"victory_text": "The road east is open again.",
		"size": Vector2(3488, 1952), # M (4800x2700 later)
		"starting_gold": 600,
		"max_castle_level": 3,
		"guild_lv4": false,
		# Medium: bandit raids that grow slowly; trolls come along later.
		"raids": {"first": 300.0, "interval": 165.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.5,
			"pack": ["bandit", "bandit", "bandit", "cave_troll"], "size_cap": 9},
		"grace_period": 110.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 1,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace", "guild_ranger"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "NEW", "text": "Castle Lv3 Stronghold: a second guild of each type"},
			{"icon": "res://assets/ui/icon_guard_tower.png", "caption": "TIP", "text": "Guard towers by the bridges stop raids at the river"},
			{"icon": "res://assets/ui/portrait_cave_troll.png", "caption": "NEW ENEMIES", "text": "Cave trolls and bandits (bandits steal gold)"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	kit.place_dens([
		{"kind": "troll", "name": "Troll Cave", "lair": "cave", "enemies": ["cave_troll", "bandit"], "spawn_interval": 24.0,
			"max_alive": 2, "max_hp": 500.0, "min_level": 1, "max_level": 1},
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "enemies": ["bandit", "bandit", "cave_troll"], "spawn_interval": 18.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "bandit", "name": "Smugglers' Cave", "lair": "cave", "enemies": ["bandit"], "spawn_interval": 16.0,
			"max_alive": 3, "min_level": 1, "max_level": 1},
		{"kind": "troll", "name": "Under the Bridge", "lair": "cave", "enemies": ["cave_troll", "bandit", "bandit"], "spawn_interval": 22.0,
			"max_alive": 2, "max_hp": 500.0, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(125), "min_from_dens": kit.u(100), "first_spawn": 10.0, "path_width": kit.u(22)})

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
