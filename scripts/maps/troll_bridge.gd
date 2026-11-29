extends RefCounted
## Map 4: Troll Bridge. A great river crosses the land; its crossings are held by monsters.
## Port of the prototype's TrollBridge: its "river of ponds" is a real river here, with
## bridges where roads and den paths cross it (trolls, goblins and shamans spawn wolves
## until they have art).


static func info() -> Dictionary:
	return {
		"name": "Troll Bridge",
		"description": ("Wolf packs hold the crossings of the great river and raid the land beyond. "
			+ "Find every den, on both banks, and clear them out."),
		"objective": "Destroy all monster lairs",
		"size": Vector2(3840, 2160),
		"starting_gold": 700,
		"max_castle_level": 3,
		# Wolf packs raiding the town (see Kingdom._update_raids).
		"raids": {"first": 210.0, "interval": 130.0, "size": 5, "growth": 2, "level": 1, "level_growth": 0.8, "pack": ["wolf", "bandit", "skeleton", "cave_troll", "skeleton", "wraith"], "size_cap": 14},
		"grace_period": 90.0,
		"den_growth_interval": 150.0,
		"den_growth_cap": 1,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace", "guild_ranger"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "NEW", "text": "Everything unlocked; guild level 4 (+1 hero)"},
			{"icon": "res://assets/ui/portrait_wolf.png", "caption": "NEW ENEMIES", "text": "Skeletons and wraiths"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	kit.place_dens([
		{"kind": "troll", "lair": "cave", "lair_level": 2, "spawn_interval": 20.0, "max_alive": 2, "max_hp": 500.0, "min_level": 1, "max_level": 1},
		{"kind": "troll", "lair": "cave", "lair_level": 2, "spawn_interval": 20.0, "max_alive": 2, "max_hp": 500.0, "min_level": 1, "max_level": 1},
		{"kind": "goblin", "lair": "graveyard", "spawn_interval": 16.0, "max_alive": 3, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 14.0, "max_alive": 3, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(125), "min_from_dens": kit.u(110), "first_spawn": 10.0, "path_width": kit.u(22)})

	kit.random_roads([2, 4])
	kit.random_patches([4, 6])
	# The river runs from edge to edge on one side of the castle, outside the build area,
	# with a random bend; paths to the dens beyond it get bridges.
	var side := 1.0 if kit.rng.randf() < 0.5 else -1.0
	var bend := kit.rng.randf_range(-kit.u(15), kit.u(15))
	var k := kit.length_scale
	var edge := kit.layout.size.y / 2.0 + kit.u(10)
	kit.river(PackedVector2Array([
		Vector2(side * kit.u(95) * k, -edge), Vector2(side * (kit.u(118) + bend) * k, -edge * 0.3),
		Vector2(side * (kit.u(100) - bend) * k, edge * 0.35), Vector2(side * kit.u(125) * k, edge),
	]), kit.u(14))
	kit.random_forests([4, 6], [kit.u(24), kit.u(42)])
	kit.scatter_clusters("rock", [3, 5], [3, 5])
	kit.scatter_obstacles("ruins", [1, 2])
	kit.scatter("bush", 55)
	kit.scatter("flowers", 40)
