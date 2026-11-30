extends RefCounted
## Map 6: Wolfvale (Hard, L). A wide, wild valley of dense forests ruled by the Wolf King (his den
## replaces the farthest lair, map info "boss"); dire wolves lead the packs. Secondary threats:
## a sacred grove (boars, forest spirits) and a swamp in the lowlands (drowners, leeches, toads).
## The first boss: scout the valley, find his den and bring him down. Everything unlocked.


static func info() -> Dictionary:
	return {
		"name": "Wolfvale",
		# --- Quests ---
		"story": {"intro": "The Wolf King rules this valley. His den is far, and nobody knows where.",
			"outro": "The Wolf King is dead. The valley is free of his howl."},
		"objectives": [
			{"id": "king", "kind": "kill", "target": "wolf_king", "text": "Slay the Wolf King"},
		],
		"lair_states": {"drowned_fen": "dormant"},
		"events": [
			{"id": "full_moon", "when": {"time": {"at": 1200}},
				"do": [{"reveal": {"marker": "king_den", "radius": 420}},
					{"say": "Full moon! The Wolf King howls from his den, and his packs answer.", "style": "banner"}]},
			{"id": "pack_answers", "when": {"hero_near": {"marker": "king_den", "radius": 450, "min_heroes": 3, "or_bounty_on": "wolf_king"}},
				"do": [{"rally": {"kinds": ["wolf", "dire_wolf"], "to": "king_den"}},
					{"say": "The pack answers its king! Every wolf runs to defend the den.", "style": "banner"}]},
			{"id": "shadow", "when": {"time": {"at": 1500}}, "do": [{"fx": "dragon_shadow"}]},
		],
		"description": ("Every pack in Wolfvale answers to the Wolf King. Dire wolves lead the hunts, boars and "
			+ "forest spirits guard the groves and drowners lurk in a lowland swamp. Scout the deep "
			+ "forests, find his den and end his reign."),
		"objective": "Find the Wolf King's den and slay him",
		"victory_text": "The Wolf King is dead. His packs scatter into the hills.",
		"starting_gold": 900,
		"max_castle_level": 3,
		"guild_lv4": false,
		"boss": "wolf_king_den",
		"boss_den": {"lair_level": 2, "spawn_interval": 16.0, "max_alive": 1, "boss_level": 2}, # HP and levels: the replaced den x lair level
		# Hard: more lairs and mixed packs from several sides (a fresh kingdom must still survive).
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
			"list": [
				{"wolf_den_1": [["wolf", 1, 1]], "wolf_den_2": [["wolf", 1, 1]], "howling_den": [["wolf", 1, 1]], "leech_pool": [["giant_leech", 1, 1]]},  # wave 1
				{"wolf_den_1": [["wolf", 2, 1]], "wolf_den_2": [["wolf", 1, 1]], "dire_den": [["wolf", 1, 1]], "howling_den": [["wolf", 1, 1]]},  # wave 2
				{"wolf_den_1": [["wolf", 2, 1]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["dire_wolf", 1, 1]], "howling_den": [["dire_wolf", 1, 1]], "grove": [["wolf", 1, 1]], "leech_pool": [["toad", 1, 1]]},  # wave 3
				{"wolf_den_1": [["wolf", 2, 1]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["wolf", 1, 1], ["dire_wolf", 1, 1]], "howling_den": [["wolf", 1, 1]], "grove": [["wild_boar", 1, 1]], "leech_pool": [["giant_leech", 1, 1]]},  # wave 4
				{"wolf_den_1": [["wolf", 2, 1]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["dire_wolf", 1, 1]], "howling_den": [["wolf", 1, 1], ["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 1], ["wolf", 1, 1]], "leech_pool": [["giant_leech", 1, 1], ["drowner", 1, 1]]},  # wave 5
				{"wolf_den_1": [["wolf", 2, 2]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["wolf", 1, 2], ["dire_wolf", 1, 1]], "howling_den": [["wolf", 2, 1]], "grove": [["wild_boar", 1, 1]], "leech_pool": [["toad", 1, 1]]},  # wave 6
				{"wolf_den_1": [["wolf", 3, 2]], "wolf_den_2": [["wolf", 3, 1]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "howling_den": [["wolf", 1, 2], ["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 1], ["wolf", 1, 1]], "leech_pool": [["giant_leech", 1, 1], ["toad", 1, 1]]},  # wave 7
				{"wolf_den_1": [["wolf", 2, 2]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["dire_wolf", 1, 2]], "howling_den": [["wolf", 2, 2]], "grove": [["wild_boar", 1, 1], ["wolf", 1, 1]], "leech_pool": [["drowner", 1, 1]]},  # wave 8
				{"wolf_den_1": [["wolf", 3, 2]], "wolf_den_2": [["wolf", 3, 1]], "dire_den": [["wolf", 1, 2], ["dire_wolf", 1, 2]], "howling_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 2], ["wolf", 1, 1]], "leech_pool": [["giant_leech", 1, 1], ["drowner", 1, 1]]},  # wave 9
				{"wolf_den_1": [["wolf", 4, 2], ["dire_wolf", 1, 2]], "wolf_den_2": [["wolf", 4, 1], ["dire_wolf", 1, 1]], "dire_den": [["wolf", 3, 2], ["dire_wolf", 2, 2]], "howling_den": [["wolf", 3, 2], ["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2], ["wolf", 2, 2]]},  # wave 10
				{"wolf_den_1": [["wolf", 2, 2]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["dire_wolf", 1, 2]], "howling_den": [["wolf", 1, 2], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wolf", 1, 2]], "leech_pool": [["drowner", 1, 1], ["giant_leech", 1, 1]]},  # wave 11
				{"wolf_den_1": [["wolf", 3, 2]], "wolf_den_2": [["wolf", 3, 1]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "howling_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2], ["wolf", 1, 2]], "leech_pool": [["toad", 1, 1], ["giant_leech", 1, 1]]},  # wave 12
				{"wolf_den_1": [["wolf", 3, 2]], "wolf_den_2": [["wolf", 3, 2]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "howling_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wild_boar", 1, 2]], "leech_pool": [["giant_leech", 2, 1], ["drowner", 1, 1]]},  # wave 13
				{"wolf_den_1": [["wolf", 3, 3]], "wolf_den_2": [["wolf", 3, 2]], "dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "howling_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wolf", 1, 2]], "leech_pool": [["drowner", 1, 1], ["toad", 1, 1]]},  # wave 14
				{"wolf_den_1": [["wolf", 2, 3]], "wolf_den_2": [["wolf", 3, 2]], "dire_den": [["wolf", 1, 3], ["dire_wolf", 1, 3]], "howling_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wild_boar", 1, 2], ["wolf", 1, 2]], "leech_pool": [["drowner", 1, 1], ["toad", 1, 1], ["giant_leech", 1, 1]]},  # wave 15
				{"wolf_den_1": [["wolf", 3, 3]], "wolf_den_2": [["wolf", 3, 2]], "dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 3]], "howling_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2], ["wolf", 2, 2]], "leech_pool": [["giant_leech", 2, 1], ["drowner", 1, 1]]},  # wave 16
				{"wolf_den_1": [["wolf", 2, 3]], "wolf_den_2": [["wolf", 3, 2]], "dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "howling_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wild_boar", 1, 2], ["wolf", 1, 2]], "leech_pool": [["drowner", 1, 1], ["toad", 1, 1], ["giant_leech", 1, 1]]},  # wave 17
				{"wolf_den_1": [["wolf", 3, 3]], "wolf_den_2": [["wolf", 3, 2]], "dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 3]], "howling_den": [["wolf", 2, 3], ["dire_wolf", 1, 3]], "grove": [["forest_spirit", 1, 3], ["wild_boar", 1, 2], ["wolf", 1, 2]], "leech_pool": [["drowner", 2, 1], ["toad", 1, 1]]},  # wave 18
			],
			"after_wake": {
				"drowned_fen": [
					[["drowner", 1, 1], ["giant_leech", 1, 1]],
					[["drowner", 1, 2], ["toad", 1, 1]],
					[["drowner", 1, 2], ["giant_leech", 2, 1]],
					[["drowner", 1, 2], ["toad", 1, 2], ["giant_leech", 1, 1]],
					[["drowner", 2, 2], ["toad", 1, 2], ["giant_leech", 1, 2]],
					[["drowner", 2, 2], ["toad", 1, 2], ["giant_leech", 1, 2]],
				],
			},
		},
		"grace_period": 60.0,
		"buildings": Config.BUILD_ORDER.duplicate(), # everything
		"new": [
			{"icon": "res://assets/ui/portrait_wolf_king.png", "caption": "BOSS", "text": "The Wolf King: wounded, he howls for his pack", "about": ["wolf_king"]},
			{"icon": "res://assets/ui/bounty_flag.png", "caption": "EXPLORE", "text": "A wide wild valley: his den lies far from your castle", "about": ["map_L"]},
			{"icon": "res://assets/ui/icon_swamp_lair.png", "caption": "NEW ENEMIES", "text": "Swamps: drowners pull, leeches bleed, toads spit", "about": ["drowner", "giant_leech", "toad"]},
		],
		"themes": ["autumn", "winter", "summer"],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	# The first entry takes the farthest spot and becomes the Wolf King's den; the second (an
	# elite dire den) the next farthest.
	var dens := kit.place_dens([
		{"kind": "wolf", "spawn_interval": 28.0, "max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Dire Den", "lair_level": 2, "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 33.0,
			"max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "name": "Howling Den", "enemies": ["wolf", "dire_wolf"], "spawn_interval": 30.0,
			"max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Sacred Grove", "lair": "sacred_grove", "spawn_interval": 36.0,
			"max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "swamp", "name": "Drowned Fen", "lair": "swamp_lair", "enemies": ["drowner", "giant_leech", "toad", "giant_leech"],
			"spawn_interval": 36.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "spawn_interval": 30.0, "max_alive": 1, "min_level": 1, "max_level": 1},
	], {"min_from_castle": kit.u(115), "min_from_dens": kit.u(85), "first_spawn": 10.0, "path_width": kit.u(22)})
	kit.farthest_to_first(2)

	kit.random_roads([2, 4])
	kit.random_patches([5, 8])
	# Dense forests: a wood on each side of every path in, then woods across the valley.
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]:
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(50), kit.u(34), 28)
	# Swamp lowlands: mud and pools around the swamp lairs.
	for d: Dictionary in kit.layout.dens:
		if str(d.get("lair", "")) == "swamp_lair":
			var p: Vector2 = d["pos"]
			var away := p.normalized() if p != Vector2.ZERO else Vector2.RIGHT
			kit.patch(p + away * kit.u(20), Vector2(kit.u(90), kit.u(70)), "mud")
			for i in 3:
				kit.add("pond", p + away.rotated(kit.rng.randf_range(-1.6, 1.6)) * kit.u(kit.rng.randf_range(40, 60)))
	kit.random_forests([9, 12], [kit.u(26), kit.u(52)])
	kit.scatter_obstacles("pond", [1, 2])
	kit.scatter_obstacles("ruins", [0, 2])
	kit.scatter_clusters("rock", [3, 5], [3, 6])
	kit.scatter("bush", 85)
	kit.scatter("flowers", 35)
