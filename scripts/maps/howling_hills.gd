extends RefCounted
## Map 2: Howling Hills. Two goblin dens and a wolf lair in random corners of a large land.
## Port of the prototype's TwinDens (goblin dens spawn wolves until goblins have art).


static func info() -> Dictionary:
	return {
		"name": "Howling Hills",
		"description": ("Wolves howl in the hills while raiders strike your borders. "
			+ "Clear out every lair."),
		"objective": "Destroy all monster lairs",
		"starting_gold": 400,
		"max_building_level": 1,
		"buildings": ["guild_warrior", "tavern"],
		"new": [
			{"icon": "res://assets/buildings/tavern.png", "caption": "NEW BUILDING", "text": "Tavern: recruit Rogues, heroes rest here"},
			{"icon": "res://assets/ui/portrait_rogue.png", "caption": "NEW HERO", "text": "Rogue: greedy, bolts when crowded"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	kit.place_dens([
		{"kind": "goblin", "spawn_interval": 13.0, "max_alive": 4, "min_level": 1, "max_level": 2},
		{"kind": "goblin", "spawn_interval": 13.0, "max_alive": 4, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 10.0, "max_alive": 5, "max_hp": 350.0, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(140), "first_spawn": 10.0, "path_width": kit.u(22)})

	kit.random_roads([2, 4])
	kit.random_patches([4, 7])
	kit.random_forests([5, 7], [kit.u(25), kit.u(50)])
	kit.scatter_obstacles("pond", [1, 3])
	kit.scatter_obstacles("ruins", [1, 3])
	kit.scatter_clusters("rock", [2, 4], [4, 6])
	kit.scatter("bush", 60)
	kit.scatter("flowers", 55)
