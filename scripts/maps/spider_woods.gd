extends RefCounted
## Map 3: Spider Woods. Thick forest with two spider nests, a goblin den and a wolf lair.
## Port of the prototype's SpiderWoods (spiders and goblins spawn wolves until they have art).


static func info() -> Dictionary:
	return {
		"name": "Spider Woods",
		"description": ("Bandits hide in the caves of these woods and wolves hunt between the trees. "
			+ "Rangers and a marketplace with healing potions will help your heroes hold out."),
		"objective": "Destroy all monster lairs",
		"size": Vector2(3104, 1760),
		"starting_gold": 520,
		"max_castle_level": 2,
		# Wolf packs raiding the town (see Kingdom._update_raids).
		"raids": {"first": 180.0, "interval": 124.0, "size": 5, "growth": 3, "level": 1, "level_growth": 0.7, "pack": ["wolf", "bandit", "wolf", "bandit", "cave_troll"], "size_cap": 12},
		"grace_period": 75.0,
		"den_growth_interval": 140.0,
		"den_growth_cap": 1,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "guild_ranger", "marketplace", "blacksmith"],
		"new": [
			{"icon": "res://assets/ui/portrait_rogue.png", "caption": "NEW HERO", "text": "Rangers' Guild: archers who keep their distance"},
			{"icon": "res://assets/buildings/tavern.png", "caption": "NEW BUILDING", "text": "Marketplace: heroes buy healing potions"},
			{"icon": "res://assets/buildings/blacksmith.png", "caption": "NEW BUILDING", "text": "Blacksmith: heroes buy gear"},
			{"icon": "res://assets/buildings/guild_warrior.png", "caption": "NEW", "text": "Upgrades to level 2: Shield Wall, Backstab"},
		],
		"themes": ["spring", "summer", "autumn"], # a green or golden forest, never snowy
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	kit.place_dens([
		{"kind": "spider", "lair": "cave", "spawn_interval": 16.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "spider", "lair": "cave", "spawn_interval": 16.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "goblin", "spawn_interval": 16.0, "max_alive": 3, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "spawn_interval": 14.0, "max_alive": 3, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(140), "first_spawn": 10.0, "path_width": kit.u(20)})

	kit.random_roads([2, 3])
	kit.random_patches([3, 5])
	kit.random_forests([8, 11], [kit.u(28), kit.u(50)]) # woods everywhere
	kit.scatter_obstacles("pond", [0, 2])
	kit.scatter_obstacles("ruins", [0, 2])
	kit.scatter_clusters("rock", [1, 2], [3, 4])
	kit.scatter("bush", 80)
	kit.scatter("flowers", 30)
