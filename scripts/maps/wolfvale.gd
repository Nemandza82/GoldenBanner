extends RefCounted
## Map 6: Wolfvale (Hard, L). A wide, wild valley of dense forests ruled by the Wolf King (his den
## replaces the farthest lair, map info "boss"); dire wolves lead the packs. Secondary threats:
## a sacred grove (boars, forest spirits) and a swamp in the lowlands (drowners, leeches, toads).
## The first boss: scout the valley, find his den and bring him down. Everything unlocked.


static func info() -> Dictionary:
	return {
		"name": "Wolfvale",
		# --- Quests ---
		"story": {"intro": "Word of his queen's death in the green valley has reached the Wolf King. He gathers his packs for revenge. His den is far, and nobody knows where.",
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
		"max_castle_level": 3,
		"guild_lv4": false,
		"boss": "wolf_king_den",
		"boss_den": {"lair_level": 2}, # the boss lair: the replaced den x lair level 2 HP
		# Hard: more lairs and mixed packs from several sides (a fresh kingdom must still survive).
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 60.0, "interval": 90.0, "repeat_level_every": 2,
			# Curve rule (docs/WAVE-TABLES.md, Config.WAVE_CURVE; tools/check_maps.gd checks it).
			"curve": "hard", "minutes": 45.0, "peaks": [14], "breathers": [15],
			"list": [
				{"wolf_den_1": [["wolf", 1, 1]], "wolf_den_2": [["wolf", 1, 1]], "howling_den": [["wolf", 1, 1]]},  # wave 1
				{"wolf_den_1": [["wolf", 1, 1]], "wolf_den_2": [["wolf", 2, 1]], "howling_den": [["wolf", 2, 1]], "leech_pool": [["giant_leech", 1, 1]]},  # wave 2
				{"wolf_den_1": [["wolf", 2, 1]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["wolf", 2, 1]], "howling_den": [["wolf", 3, 1]]},  # wave 3
				{"wolf_den_1": [["wolf", 2, 1]], "wolf_den_2": [["wolf", 2, 1]], "dire_den": [["dire_wolf", 1, 1]], "howling_den": [["dire_wolf", 1, 1]], "grove": [["wolf", 3, 1]], "leech_pool": [["toad", 1, 1]]},  # wave 4
				{"wolf_den_1": [["wolf", 3, 1]], "wolf_den_2": [["wolf", 3, 1]], "dire_den": [["wolf", 1, 1], ["dire_wolf", 1, 1]], "howling_den": [["wolf", 3, 1]], "grove": [["wild_boar", 1, 1]], "leech_pool": [["giant_leech", 2, 1]]},  # wave 5
				{"wolf_den_1": [["wolf", 4, 1]], "wolf_den_2": [["wolf", 4, 1]], "dire_den": [["dire_wolf", 1, 1]], "howling_den": [["wolf", 2, 1], ["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 1], ["wolf", 2, 1]], "leech_pool": [["giant_leech", 1, 1], ["drowner", 1, 1]]},  # wave 6
				{"wolf_den_1": [["wolf", 3, 2]], "wolf_den_2": [["wolf", 4, 1]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "howling_den": [["wolf", 5, 1]], "grove": [["wild_boar", 2, 1]], "leech_pool": [["toad", 2, 1]]},  # wave 7
				{"wolf_den_1": [["wolf", 4, 2]], "wolf_den_2": [["wolf", 5, 1]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "howling_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "grove": [["forest_spirit", 2, 1], ["wolf", 3, 1]], "leech_pool": [["giant_leech", 1, 1], ["toad", 2, 1]]},  # wave 8
				{"wolf_den_1": [["wolf", 5, 2]], "wolf_den_2": [["wolf", 6, 1]], "dire_den": [["dire_wolf", 2, 2]], "howling_den": [["wolf", 5, 2]], "grove": [["wild_boar", 1, 1], ["wolf", 4, 1]], "leech_pool": [["drowner", 2, 1]]},  # wave 9
				{"wolf_den_1": [["wolf", 5, 2]], "wolf_den_2": [["wolf", 6, 1]], "dire_den": [["dire_wolf", 2, 2]], "howling_den": [["wolf", 3, 2], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wolf", 4, 2]], "leech_pool": [["drowner", 1, 1], ["giant_leech", 4, 1]]},  # wave 10
				{"wolf_den_1": [["wolf", 6, 2]], "wolf_den_2": [["wolf", 6, 1]], "dire_den": [["wolf", 1, 2], ["dire_wolf", 2, 2]], "howling_den": [["wolf", 2, 2], ["dire_wolf", 2, 2]], "grove": [["wild_boar", 1, 2], ["wolf", 4, 2]], "leech_pool": [["toad", 2, 1], ["giant_leech", 3, 1]]},  # wave 11
				{"wolf_den_1": [["wolf", 6, 2]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 2, 2]], "howling_den": [["wolf", 2, 2], ["dire_wolf", 2, 2]], "grove": [["forest_spirit", 1, 2], ["wild_boar", 2, 2]], "leech_pool": [["giant_leech", 3, 2], ["drowner", 2, 1]]},  # wave 12
				{"wolf_den_1": [["wolf", 6, 2]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 2, 2]], "howling_den": [["wolf", 2, 2], ["dire_wolf", 2, 2]], "grove": [["forest_spirit", 3, 2], ["wolf", 4, 2]], "leech_pool": [["giant_leech", 3, 2], ["drowner", 3, 1]]},  # wave 13
				{"wolf_den_1": [["wolf", 6, 3], ["dire_wolf", 2, 2]], "wolf_den_2": [["wolf", 6, 2], ["dire_wolf", 3, 2]], "dire_den": [["wolf", 6, 2], ["dire_wolf", 3, 2]], "howling_den": [["wolf", 6, 2], ["dire_wolf", 3, 2]], "grove": [["wild_boar", 2, 2], ["wolf", 6, 2]]},  # wave 14
				{"wolf_den_1": [["wolf", 5, 3]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 2, 3], ["dire_wolf", 2, 2]], "howling_den": [["wolf", 4, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 3, 2], ["wolf", 3, 2]], "leech_pool": [["drowner", 2, 1], ["toad", 3, 1]]},  # wave 15
				{"wolf_den_1": [["wolf", 6, 3]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 6, 3], ["dire_wolf", 1, 3]], "howling_den": [["wolf", 5, 3], ["dire_wolf", 2, 2]], "grove": [["forest_spirit", 2, 2], ["wild_boar", 1, 2], ["wolf", 6, 2]], "leech_pool": [["drowner", 2, 1], ["toad", 1, 1], ["giant_leech", 6, 1]]},  # wave 16
				{"wolf_den_1": [["wolf", 6, 3]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 5, 3], ["dire_wolf", 2, 3]], "howling_den": [["wolf", 6, 3], ["dire_wolf", 2, 2]], "grove": [["wild_boar", 3, 2], ["wolf", 5, 2]], "leech_pool": [["giant_leech", 6, 1], ["drowner", 3, 1]]},  # wave 17
				{"wolf_den_1": [["wolf", 6, 3]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 5, 3], ["dire_wolf", 3, 2]], "howling_den": [["wolf", 5, 3], ["dire_wolf", 3, 2]], "grove": [["forest_spirit", 3, 2], ["wild_boar", 1, 2], ["wolf", 6, 2]], "leech_pool": [["drowner", 3, 1], ["toad", 2, 1], ["giant_leech", 6, 1]]},  # wave 18
				{"wolf_den_1": [["wolf", 6, 3]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "howling_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 2], ["wolf", 3, 2]], "leech_pool": [["drowner", 3, 2], ["toad", 3, 1]]},  # wave 19
				{"wolf_den_1": [["wolf", 6, 3]], "wolf_den_2": [["wolf", 6, 2]], "dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "howling_den": [["wolf", 6, 3], ["dire_wolf", 3, 2]], "grove": [["forest_spirit", 3, 2], ["wild_boar", 3, 2], ["wolf", 4, 2]], "leech_pool": [["drowner", 3, 2], ["toad", 3, 1], ["giant_leech", 6, 1]]},  # wave 20
				{"wolf_den_1": [["wolf", 6, 4]], "wolf_den_2": [["wolf", 6, 4]], "dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "howling_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "grove": [["wild_boar", 3, 3], ["wolf", 6, 3]], "leech_pool": [["giant_leech", 5, 3], ["drowner", 3, 3]]},  # wave 21
				{"wolf_den_1": [["wolf", 6, 3]], "wolf_den_2": [["wolf", 6, 3]], "dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "howling_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 3], ["wolf", 5, 2]], "leech_pool": [["drowner", 3, 3], ["toad", 3, 2], ["giant_leech", 6, 2]]},  # wave 22
				{"wolf_den_1": [["wolf", 6, 4]], "wolf_den_2": [["wolf", 6, 4]], "dire_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "howling_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 3], ["wolf", 5, 3]], "leech_pool": [["drowner", 3, 4], ["toad", 3, 4]]},  # wave 23
				{"wolf_den_1": [["wolf", 6, 4]], "wolf_den_2": [["wolf", 6, 4]], "dire_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "howling_den": [["wolf", 6, 4], ["dire_wolf", 3, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 3], ["wolf", 6, 3]], "leech_pool": [["drowner", 3, 3], ["toad", 3, 3], ["giant_leech", 5, 3]]},  # wave 24
				{"wolf_den_1": [["wolf", 6, 5]], "wolf_den_2": [["wolf", 6, 5]], "dire_den": [["wolf", 6, 5], ["dire_wolf", 3, 4]], "howling_den": [["wolf", 6, 5], ["dire_wolf", 3, 4]], "grove": [["wild_boar", 3, 5], ["wolf", 6, 4]], "leech_pool": [["giant_leech", 6, 5], ["drowner", 3, 4]]},  # wave 25
				{"wolf_den_1": [["wolf", 6, 5]], "wolf_den_2": [["wolf", 6, 4]], "dire_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "howling_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "grove": [["forest_spirit", 3, 4], ["wild_boar", 3, 4], ["wolf", 6, 4]], "leech_pool": [["drowner", 3, 4], ["toad", 3, 4], ["giant_leech", 6, 4]]},  # wave 26
				{"wolf_den_1": [["wolf", 6, 6]], "wolf_den_2": [["wolf", 6, 6]], "dire_den": [["wolf", 6, 5], ["dire_wolf", 3, 5]], "howling_den": [["wolf", 6, 5], ["dire_wolf", 3, 5]], "grove": [["forest_spirit", 3, 5], ["wild_boar", 3, 5], ["wolf", 6, 5]], "leech_pool": [["drowner", 3, 6], ["toad", 3, 5]]},  # wave 27
				{"wolf_den_1": [["wolf", 6, 5]], "wolf_den_2": [["wolf", 6, 5]], "dire_den": [["wolf", 6, 5], ["dire_wolf", 3, 5]], "howling_den": [["wolf", 6, 5], ["dire_wolf", 3, 5]], "grove": [["forest_spirit", 3, 5], ["wild_boar", 3, 5], ["wolf", 6, 4]], "leech_pool": [["drowner", 3, 5], ["toad", 3, 4], ["giant_leech", 6, 4]]},  # wave 28
				{"wolf_den_1": [["wolf", 6, 7]], "wolf_den_2": [["wolf", 6, 7]], "dire_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "howling_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "grove": [["wild_boar", 3, 6], ["wolf", 6, 6]], "leech_pool": [["giant_leech", 6, 6], ["drowner", 3, 6]]},  # wave 29
				{"wolf_den_1": [["wolf", 6, 6]], "wolf_den_2": [["wolf", 6, 6]], "dire_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "howling_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "grove": [["forest_spirit", 3, 5], ["wild_boar", 3, 5], ["wolf", 6, 5]], "leech_pool": [["drowner", 3, 5], ["toad", 3, 5], ["giant_leech", 6, 5]]},  # wave 30
				{"wolf_den_1": [["wolf", 6, 7]], "wolf_den_2": [["wolf", 6, 7]], "dire_den": [["wolf", 6, 7], ["dire_wolf", 3, 6]], "howling_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "grove": [["forest_spirit", 3, 6], ["wild_boar", 3, 6], ["wolf", 6, 6]], "leech_pool": [["drowner", 3, 7], ["toad", 3, 7]]},  # wave 31
			],
			"after_wake": {
				"drowned_fen": [
					[["drowner", 1, 1], ["giant_leech", 3, 1]],
					[["drowner", 2, 2], ["toad", 2, 1]],
					[["drowner", 2, 2], ["giant_leech", 4, 1]],
					[["drowner", 1, 2], ["toad", 1, 2], ["giant_leech", 4, 2]],
					[["drowner", 2, 2], ["toad", 2, 2], ["giant_leech", 4, 2]],
					[["drowner", 2, 2], ["toad", 2, 2], ["giant_leech", 4, 2]],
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
