extends RefCounted
## Map 6: Wolfvale (Hard, L). A wide, wild valley of dense forests ruled by the Wolf King; dire
## wolves lead the packs. The first boss: scout the valley, find his den and bring him down.
## The boss lair replaces the den farthest from the castle (map info "boss", see main.gd).


static func info() -> Dictionary:
	return {
		"name": "Wolfvale",
		"description": ("Every pack in Wolfvale answers to the Wolf King. Dire wolves lead the hunts and "
			+ "his howl calls more. Scout the deep forests, find his den and end his reign."),
		"objective": "Slay the Wolf King: destroy his den and every wolf lair",
		"victory_text": "The Wolf King is dead. His packs scatter into the hills.",
		"size": Vector2(3840, 2160), # L: 9600x5400 after the big-map work (Phase 2)
		"starting_gold": 700,
		"max_castle_level": 3,
		"guild_lv4": false,
		"boss": "wolf_king_den",
		"boss_den": {"lair_level": 2, "spawn_interval": 16.0, "max_alive": 2}, # HP and levels: the replaced den x lair level (and difficulty)
		# Hard: more lairs and growing packs (a fresh kingdom must still survive the start).
		"raids": {"first": 330.0, "interval": 160.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.6,
			"pack": ["wolf", "wolf", "dire_wolf", "wolf", "dire_wolf"], "size_cap": 11},
		"grace_period": 130.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 2,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace", "guild_ranger", "temple", "wizard_tower"],
		"new": [
			{"icon": "res://assets/ui/portrait_wolf_king.png", "caption": "BOSS", "text": "The Wolf King: wounded, he howls for his pack"},
			{"icon": "res://assets/ui/bounty_flag.png", "caption": "EXPLORE", "text": "A wide wild valley: his den lies far from your castle"},
			{"icon": "res://assets/ui/portrait_dire_wolf.png", "caption": "ENEMY", "text": "Dire wolves make the wolves near them bite harder"},
		],
		"themes": ["autumn", "winter", "summer"],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	var dens := kit.place_dens([
		{"kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 22.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Howling Den", "enemies": ["wolf", "dire_wolf"], "spawn_interval": 22.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 20.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 20.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Sacred Grove", "lair": "sacred_grove", "spawn_interval": 26.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "dire_wolf", "dire_wolf"], "spawn_interval": 24.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(125), "min_from_dens": kit.u(95), "first_spawn": 10.0, "path_width": kit.u(22)})

	kit.random_roads([2, 4])
	kit.random_patches([5, 8])
	# Dense forests: a wood behind every den, then woods across the valley (paths stay open).
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]: # one wood on each side of the path in
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(50), kit.u(34), 28)
	kit.random_forests([9, 12], [kit.u(26), kit.u(52)])
	kit.scatter_obstacles("pond", [1, 2])
	kit.scatter_obstacles("ruins", [0, 2])
	kit.scatter_clusters("rock", [3, 5], [3, 6])
	kit.scatter("bush", 85)
	kit.scatter("flowers", 35)
