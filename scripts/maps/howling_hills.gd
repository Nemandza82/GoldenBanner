extends RefCounted
## Map 2: Howling Hills (Easy, S). Wolf dens in the hills, led by dire wolves, and a boar den;
## the first raids on the town. Introduces castle Lv2, the Rangers' Guild (Ranger), the
## Monastery (Monk) and the Marketplace.


static func info() -> Dictionary:
	return {
		"name": "Howling Hills",
		# --- Quests ---
		"lair_hp_mult": 2.4,
		"story": {"intro": "The hills howl every night, my lord. The villages beg you to hold until spring.",
			"outro": "Spring comes to the hills, and the howling fades."},
		"objectives": [
			{"id": "survive", "kind": "survive", "time": 1080, "text": "Hold out until spring"},
			{"id": "clear", "kind": "destroy_lairs", "tag": "*", "text": "...or destroy every lair"},
			{"id": "win", "kind": "any_of", "of": ["survive", "clear"], "hud": false},
		],
		"lair_states": {"dire_den": "dormant"},
		"events": [
			{"id": "boars", "when": {"time": {"at": 140}}, "do": [{"say": "Boars charge: let a Warrior take the hit.", "style": "hint"}]},
			{"id": "howl", "when": {"time": {"at": 480}}, "if": {"lair_dormant": "dire_den"},
				"do": [{"set_lair": {"id": "dire_den", "state": "awake"}}, {"say": "The howling grows. The Dire Den wakes.", "style": "banner"}]},
			# Fallback only: the Dire Den already fell, so a lone pack leader still leads the last hunt.
			{"id": "dire_wolf", "when": {"time": {"at": 960}}, "if": {"not": {"lair_alive": "dire_den"}},
				"do": [{"spawn": {"kind": "dire_wolf", "count": 1, "level": 2, "at": "dire_den", "behavior": "raid", "id": "pack_leader"}},
					{"say": "A Dire Wolf leads the last hunt. Put a bounty on it!", "style": "hint"}]},
		],
		"description": ("The howling never stops in these hills. Dire wolves lead the packs, wild boars root "
			+ "in the thickets and both grow bolder with every moon, raiding your town. Hold out until "
			+ "spring, or clear out every den."),
		"objective": "Hold out until spring (18 min), or destroy every den",
		"victory_text": "The hills fall silent at last.",
		"max_castle_level": 2,
		"guild_lv4": false,
		# Easy, but the packs now raid the town (see Kingdom._update_raids).
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 60.0, "interval": 90.0, "repeat_level_every": 2,
			# Curve rule (docs/WAVE-TABLES.md, Config.WAVE_CURVE; tools/check_maps.gd checks it).
			"curve": "easy", "minutes": 18.0, "peaks": [7], "breathers": [8], "counts_from": {"dire_den": 6},
			"list": [
				{"wolf_den": [["wolf", 1, 1]], "boar_thicket": [["wolf", 2, 1]], "dire_den": [["wolf", 2, 1]]},  # wave 1
				{"wolf_den": [["wolf", 2, 1]], "boar_thicket": [["wolf", 3, 1]], "dire_den": [["wolf", 2, 1]]},  # wave 2
				{"wolf_den": [["wolf", 4, 1]], "boar_thicket": [["wild_boar", 1, 1], ["wolf", 1, 1]], "dire_den": [["wolf", 1, 1], ["dire_wolf", 1, 1]]},  # wave 3
				{"wolf_den": [["wolf", 3, 1], ["dire_wolf", 1, 1]], "boar_thicket": [["wild_boar", 1, 1], ["wolf", 2, 1]], "dire_den": [["wolf", 2, 1], ["dire_wolf", 1, 1]]},  # wave 4
				{"wolf_den": [["wolf", 4, 1], ["dire_wolf", 1, 1]], "boar_thicket": [["wild_boar", 1, 1], ["wolf", 4, 1]], "dire_den": [["wolf", 2, 1], ["dire_wolf", 1, 1]]},  # wave 5
				{"wolf_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "boar_thicket": [["wild_boar", 1, 2], ["wolf", 2, 1]], "dire_den": [["wolf", 3, 1], ["dire_wolf", 1, 1]]},  # wave 6
				{"wolf_den": [["wolf", 4, 2], ["dire_wolf", 1, 2]], "boar_thicket": [["wild_boar", 1, 1], ["wolf", 4, 2]], "dire_den": [["wolf", 4, 2], ["dire_wolf", 1, 2]], "say": "The night pack is coming!"},  # wave 7
				{"wolf_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "boar_thicket": [["wild_boar", 1, 2], ["wolf", 2, 2]], "dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]]},  # wave 8
				{"wolf_den": [["wolf", 4, 2], ["dire_wolf", 1, 2]], "boar_thicket": [["wild_boar", 1, 2], ["wolf", 3, 2]], "dire_den": [["wolf", 4, 2], ["dire_wolf", 1, 2]]},  # wave 9
				{"wolf_den": [["wolf", 3, 3], ["dire_wolf", 1, 3]], "boar_thicket": [["wild_boar", 1, 3], ["wolf", 3, 3]], "dire_den": [["wolf", 3, 3], ["dire_wolf", 1, 3]]},  # wave 10
				{"wolf_den": [["wolf", 5, 2], ["dire_wolf", 1, 2]], "boar_thicket": [["wild_boar", 2, 1], ["wolf", 4, 2]], "dire_den": [["wolf", 5, 2], ["dire_wolf", 1, 2]]},  # wave 11
				{"wolf_den": [["wolf", 5, 3], ["dire_wolf", 1, 2]], "boar_thicket": [["wild_boar", 2, 2], ["wolf", 3, 2]], "dire_den": [["wolf", 6, 2], ["dire_wolf", 1, 2]]},  # wave 12
				{"wolf_den": [["wolf", 5, 3], ["dire_wolf", 1, 2]], "boar_thicket": [["wild_boar", 2, 2], ["wolf", 4, 2]], "dire_den": [["wolf", 6, 2], ["dire_wolf", 1, 3]]},  # wave 13
			],
		},
		"grace_period": 60.0,
		# Cumulative unlocks: map 1 + Rangers' Guild, Monastery, Marketplace.
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace"],
		"new": [
			{"icon": "res://assets/ui/portrait_ranger.png", "caption": "NEW HERO", "text": "Rangers' Guild: archers who keep their distance", "about": ["guild_ranger", "ranger"]},
			{"icon": "res://assets/ui/portrait_monk.png", "caption": "NEW HERO", "text": "Monastery: Monks defend the town, Priestesses heal your heroes (the first order you recruit there stays)", "about": ["monastery", "monk", "priestess"]},
			{"icon": "res://assets/ui/portrait_wild_boar.png", "caption": "NEW ENEMY", "text": "Wild boars charge: let a Warrior take the hit", "about": ["wild_boar"]},
		],
	}
