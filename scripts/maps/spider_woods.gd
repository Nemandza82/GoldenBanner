extends RefCounted
## Map 3: Spider Woods (Medium, M). Thick forest; main family: sacred groves (forest spirits,
## boars), plus a cave of bandits and bandit archers and a dire wolf den; mixed raids and an
## elite grove in the farthest corner. Introduces the Temple (Priestess; exclusive with the
## Monastery: the player chooses). Castle cap Lv2.


static func info() -> Dictionary:
	return {
		"name": "Spider Woods",
		"description": ("Forest spirits haunt the sacred groves of these dark woods, unseen until you are close. "
			+ "Bandits and their archers hide in a cave and wolves hunt between the old trees. "
			+ "Build a Temple: its priestesses keep your heroes on their feet."),
		"objective": "Destroy all monster lairs",
		"victory_text": "Light returns to the old woods.",
		"size": Vector2(3488, 1952), # M (4800x2700 later)
		"starting_gold": 600,
		"max_castle_level": 2,
		"guild_lv4": false,
		# Medium: mixed packs (wolves, boars, bandits), small and late.
		"raids": {"first": 330.0, "interval": 170.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.5,
			"pack": ["wolf", "bandit", "wild_boar", "bandit_archer", "dire_wolf", "forest_spirit"], "size_cap": 8},
		"grace_period": 120.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 1,
		# Cumulative unlocks: maps 1-2 + Temple (the Temple and the Monastery exclude each other).
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace", "temple"],
		"new": [
			{"icon": "res://assets/ui/icon_temple.png", "caption": "NEW HERO", "text": "Temple: Priestesses heal your heroes (Temple or Monastery: choose one)"},
			{"icon": "res://assets/ui/icon_sacred_grove.png", "caption": "NEW ENEMY", "text": "Forest spirits: hidden until heroes come close"},
			{"icon": "res://assets/ui/portrait_bandit.png", "caption": "NEW ENEMIES", "text": "Bandits steal gold; bandit archers shoot from afar"},
		],
		"themes": ["spring", "summer", "autumn"], # a green or golden forest, never snowy
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	# Main family: the sacred groves (the first, elite one guards the farthest corner).
	# Secondary: a bandit cave and a dire wolf den.
	var dens := kit.place_dens([
		{"kind": "wolf", "name": "Elder Grove", "lair": "sacred_grove", "lair_level": 2, "spawn_interval": 30.0,
			"max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "lair": "sacred_grove", "spawn_interval": 28.0, "max_alive": 2, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "lair": "sacred_grove", "spawn_interval": 28.0, "max_alive": 2, "min_level": 1, "max_level": 1},
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "enemies": ["bandit", "bandit_archer", "bandit"], "spawn_interval": 22.0,
			"max_alive": 2, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 18.0, "max_alive": 2,
			"min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(130), "min_from_dens": kit.u(85), "first_spawn": 10.0, "path_width": kit.u(20)})
	kit.farthest_to_first(1)

	kit.random_roads([2, 3])
	kit.random_patches([2, 4])
	# Every lair sits deep in the trees: a wood on each side of the path in.
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]:
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(50), kit.u(34), 28)
	kit.random_forests([9, 12], [kit.u(28), kit.u(52)]) # woods everywhere
	kit.scatter_obstacles("pond", [0, 2])
	kit.scatter_obstacles("ruins", [0, 1])
	kit.scatter_clusters("rock", [1, 2], [3, 4])
	kit.scatter("bush", 90)
	kit.scatter("flowers", 30)
