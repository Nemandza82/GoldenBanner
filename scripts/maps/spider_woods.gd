extends RefCounted
## Map 3: Spider Woods (Medium, M). Thick forest with sacred groves (wild boars and wolves) and a
## dire wolf den. Introduces the Temple and the Priestess. Castle cap Lv2.


static func info() -> Dictionary:
	return {
		"name": "Spider Woods",
		"description": ("Wild boars guard the sacred groves of these dark woods and wolves hunt between the "
			+ "old trees. Build a Temple: its priestesses keep your heroes on their feet."),
		"objective": "Destroy all monster lairs",
		"victory_text": "Light returns to the old woods.",
		"size": Vector2(3488, 1952), # M (4800x2700 later)
		"starting_gold": 560,
		"max_castle_level": 2,
		"guild_lv4": false,
		# Medium: boars hit hard, so the raids stay small and start late.
		"raids": {"first": 300.0, "interval": 170.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.5,
			"pack": ["wolf", "wild_boar", "wolf", "dire_wolf"], "size_cap": 8},
		"grace_period": 110.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 1,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace", "guild_ranger", "temple"],
		"new": [
			{"icon": "res://assets/ui/icon_temple.png", "caption": "NEW HERO", "text": "Temple: Priestesses heal your heroes"},
			{"icon": "res://assets/ui/portrait_wild_boar.png", "caption": "NEW ENEMIES", "text": "Wild boars of the Sacred Groves: they charge"},
		],
		"themes": ["spring", "summer", "autumn"], # a green or golden forest, never snowy
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	var dens := kit.place_dens([
		{"kind": "wolf", "lair": "sacred_grove", "spawn_interval": 22.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "lair": "sacred_grove", "spawn_interval": 22.0, "max_alive": 2, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "lair": "sacred_grove", "spawn_interval": 22.0, "max_alive": 2, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 16.0, "max_alive": 3, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(130), "first_spawn": 10.0, "path_width": kit.u(20)})

	kit.random_roads([2, 3])
	kit.random_patches([2, 4])
	# The groves sit deep in the trees: a forest around each lair (its clearing stays free).
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]: # one wood on each side of the path in
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(50), kit.u(34), 28)
	kit.random_forests([9, 12], [kit.u(28), kit.u(52)]) # woods everywhere
	kit.scatter_obstacles("pond", [0, 2])
	kit.scatter_obstacles("ruins", [0, 1])
	kit.scatter_clusters("rock", [1, 2], [3, 4])
	kit.scatter("bush", 90)
	kit.scatter("flowers", 30)
