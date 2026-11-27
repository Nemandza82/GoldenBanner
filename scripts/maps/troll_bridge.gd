extends RefCounted
## Map 4: Troll Bridge. A great river crosses the land; its crossings are held by monsters.
## Port of the prototype's TrollBridge: its "river of ponds" is a real river here, with
## bridges where roads and den paths cross it (trolls, goblins and shamans spawn wolves
## until they have art).


static func info() -> Dictionary:
	return {
		"name": "Troll Bridge",
		"description": ("Brutes guard every crossing of the great river, and their wounds close by "
			+ "themselves. Burn them down."),
		"objective": "Destroy all monster lairs",
		"starting_gold": 700,
		"max_building_level": 3,
		"buildings": ["guild_warrior", "tavern", "blacksmith"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "NEW", "text": "Upgrades to level 3: Cleave, Vanish"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	kit.place_dens([
		{"kind": "troll", "spawn_interval": 18.0, "max_alive": 3, "max_hp": 700.0, "min_level": 1, "max_level": 2},
		{"kind": "troll", "spawn_interval": 18.0, "max_alive": 3, "max_hp": 700.0, "min_level": 1, "max_level": 2},
		{"kind": "goblin", "spawn_interval": 11.0, "max_alive": 5, "min_level": 2, "max_level": 3},
		{"kind": "goblin_shaman", "spawn_interval": 15.0, "max_alive": 3, "min_level": 2, "max_level": 3},
		{"kind": "wolf", "spawn_interval": 10.0, "max_alive": 4, "min_level": 2, "max_level": 3},
	], {"min_from_castle": kit.u(150), "min_from_dens": kit.u(110), "first_spawn": 10.0, "path_width": kit.u(22)})

	kit.random_roads([2, 4])
	kit.random_patches([4, 6])
	# The river runs from edge to edge on one side of the castle, outside the build area,
	# with a random bend; paths to the dens beyond it get bridges.
	var side := 1.0 if kit.rng.randf() < 0.5 else -1.0
	var bend := kit.rng.randf_range(-kit.u(15), kit.u(15))
	kit.river(PackedVector2Array([
		Vector2(side * kit.u(95), -kit.u(120)), Vector2(side * (kit.u(118) + bend), -kit.u(35)),
		Vector2(side * (kit.u(100) - bend), kit.u(40)), Vector2(side * kit.u(125), kit.u(120)),
	]), kit.u(14))
	kit.random_forests([4, 6], [kit.u(24), kit.u(42)])
	kit.scatter_clusters("rock", [3, 5], [3, 5])
	kit.scatter_obstacles("ruins", [1, 2])
	kit.scatter("bush", 55)
	kit.scatter("flowers", 40)
