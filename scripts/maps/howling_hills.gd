extends RefCounted
## Map 2: Howling Hills. Two goblin dens and a wolf lair in random corners of a large land.
## Port of the prototype's TwinDens (goblin dens spawn wolves until goblins have art).


static func info() -> Dictionary:
	return {
		"name": "Howling Hills",
		"description": ("Wolves howl in the hills while raiders strike your borders. "
			+ "Clear out every lair."),
		"objective": "Destroy all monster lairs",
		"size": Vector2(2752, 1536),
		"starting_gold": 480,
		"max_castle_level": 1,
		# Wolf packs raiding the town (see Kingdom._update_raids).
		"raids": {"first": 190.0, "interval": 124.0, "size": 5, "growth": 3, "level": 1, "level_growth": 0.85, "pack": ["wolf"], "size_cap": 11},
		"grace_period": 75.0,
		"den_growth_interval": 150.0,
		"den_growth_cap": 1,
		"buildings": ["guild_warrior", "tavern", "guard_tower"],
		"new": [
			{"icon": "res://assets/buildings/blacksmith.png", "caption": "NEW BUILDING", "text": "Guard Tower: shoots monsters near town"},
			{"icon": "res://assets/buildings/tavern.png", "caption": "NEW BUILDING", "text": "Tavern: recruit Rogues, heroes rest here"},
			{"icon": "res://assets/ui/portrait_rogue.png", "caption": "NEW HERO", "text": "Rogue: greedy, bolts when crowded"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	kit.place_dens([
		{"kind": "goblin", "spawn_interval": 13.0, "max_alive": 4, "max_hp": 500.0, "min_level": 1, "max_level": 2},
		{"kind": "goblin", "spawn_interval": 13.0, "max_alive": 4, "max_hp": 500.0, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 12.0, "max_alive": 3, "max_hp": 450.0, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(140), "first_spawn": 10.0, "path_width": kit.u(22)})

	kit.random_roads([2, 4])
	kit.random_patches([4, 7])
	kit.random_forests([5, 7], [kit.u(25), kit.u(50)])
	kit.scatter_obstacles("pond", [1, 3])
	kit.scatter_obstacles("ruins", [1, 3])
	kit.scatter_clusters("rock", [2, 4], [4, 6])
	kit.scatter("bush", 60)
	kit.scatter("flowers", 55)
