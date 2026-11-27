extends RefCounted
## Map 3: Spider Woods. Thick forest with two spider nests, a goblin den and a wolf lair.
## Port of the prototype's SpiderWoods (spiders and goblins spawn wolves until they have art).


static func info() -> Dictionary:
	return {
		"name": "Spider Woods",
		"description": ("Monsters nest deep in these woods and wear your heroes down. "
			+ "Build a tavern where they can recover."),
		"objective": "Destroy all monster lairs",
		"starting_gold": 400,
		"max_building_level": 2,
		"buildings": ["guild_warrior", "tavern", "blacksmith"],
		"new": [
			{"icon": "res://assets/buildings/blacksmith.png", "caption": "NEW BUILDING", "text": "Blacksmith: heroes buy gear"},
			{"icon": "res://assets/buildings/guild_warrior.png", "caption": "NEW", "text": "Upgrades to level 2: Shield Wall, Backstab"},
		],
		"themes": ["spring", "summer", "autumn"], # a green or golden forest, never snowy
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	kit.place_dens([
		{"kind": "spider", "spawn_interval": 11.0, "max_alive": 4, "min_level": 1, "max_level": 2},
		{"kind": "spider", "spawn_interval": 11.0, "max_alive": 4, "min_level": 1, "max_level": 2},
		{"kind": "goblin", "spawn_interval": 13.0, "max_alive": 4, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 10.0, "max_alive": 4, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(140), "first_spawn": 10.0, "path_width": kit.u(20)})

	kit.random_roads([2, 3])
	kit.random_patches([3, 5])
	kit.random_forests([8, 11], [kit.u(28), kit.u(50)]) # woods everywhere
	kit.scatter_obstacles("pond", [0, 2])
	kit.scatter_obstacles("ruins", [0, 2])
	kit.scatter_clusters("rock", [1, 2], [3, 4])
	kit.scatter("bush", 80)
	kit.scatter("flowers", 30)
