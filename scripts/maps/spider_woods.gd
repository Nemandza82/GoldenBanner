extends RefCounted
## Map 3: Thornwood (Medium, M; map id kept: spider_woods). Thick forest; main family: sacred groves (forest spirits,
## boars), plus a cave of bandits and bandit archers and a dire wolf den; mixed raids and an
## elite grove in the farthest corner. Introduces the Priestess (the Monastery's second order:
## the first order recruited there stays). Castle cap Lv2.


static func info() -> Dictionary:
	return {
		"name": "Thornwood",
		# --- Quests ---
		"story": {"intro": "Outlaws have dug into the old wood and rob every road. The wood itself is ancient, and asleep.",
			"outro": "The roads of Thornwood are safe, and the old wood sleeps again."},
		"objectives": [
			{"id": "camps", "kind": "destroy_lairs", "tag": "bandit_cave|bandit_camp", "text": "Destroy the bandit camps"},
			{"id": "spirit", "kind": "kill", "target": "elder_spirit", "text": "Slay the Elder Spirit", "hidden": true},
		],
		"lair_states": {"grove": "dormant", "elder_grove": "dormant"},
		"events": [
			{"id": "outlaws", "when": {"revealed": "bandit_cave"}, "not_before": 360,
				"do": [{"say": "The outlaws know you are coming.", "style": "banner"}]},
			{"id": "grove_chest", "when": {"lairs_destroyed": {"tag": "grove", "count": 1}},
				"do": [{"say": "A chest lies hidden among the old roots."}, {"reward": {"gold": 150}}]},
			{"id": "elder", "when": {"lairs_destroyed": {"tag": "bandit_cave|bandit_camp", "count": "all"}},
				"do": [{"set_lair": {"id": "elder_grove", "state": "awake"}},
					{"spawn": {"kind": "forest_spirit", "count": 1, "level": 3, "at": "lair:elder_grove", "behavior": "raid", "now": true, "id": "elder_spirit",
						"elite": {"hp": 4.0, "damage": 1.6, "scale": 1.4, "name": "Elder Spirit"}}},
					{"objective": {"add": "spirit"}},
					{"say": "The old wood wakes in anger. The Elder Spirit comes!", "style": "banner"}]},
		],
		"description": ("Forest spirits haunt the sacred groves of these dark woods, unseen until you are close. "
			+ "Bandits and their archers hide in a cave and wolves hunt between the old trees. "
			+ "Recruit priestesses at the Monastery: they keep your heroes on their feet."),
		"objective": "Destroy the bandit camps, then face what wakes in the old wood",
		"victory_text": "Light returns to the old woods.",
		"max_castle_level": 2,
		"guild_lv4": false,
		# Medium: mixed packs (wolves, boars, bandits), small and late.
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 60.0, "interval": 90.0, "repeat_level_every": 2,
			# Curve rule (docs/WAVE-TABLES.md, Config.WAVE_CURVE; tools/check_maps.gd checks it).
			"curve": "medium", "minutes": 26.0,
			"list": [
				{"bandit_cave": [["bandit", 1, 1]], "bandit_camp_1": [["bandit", 1, 1]]},  # wave 1
				{"bandit_cave": [["bandit", 2, 1]], "bandit_camp_1": [["bandit", 2, 1]]},  # wave 2
				{"bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 2, 1]], "bandit_camp_2": [["bandit_archer", 2, 1]], "grove_near": [["wolf", 2, 1]]},  # wave 3
				{"bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 2, 1]], "bandit_camp_2": [["bandit", 3, 1]], "grove_near": [["forest_spirit", 1, 1]]},  # wave 4
				{"bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 3, 1]], "bandit_camp_2": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "grove_near": [["wolf", 4, 1]]},  # wave 5
				{"bandit_cave": [["bandit", 3, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 3, 1]], "bandit_camp_2": [["bandit", 3, 1], ["bandit_archer", 1, 1]], "grove_near": [["forest_spirit", 1, 1], ["wolf", 3, 1]]},  # wave 6
				{"bandit_cave": [["bandit", 3, 2], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 4, 1]], "bandit_camp_2": [["bandit", 3, 2], ["bandit_archer", 1, 1]], "grove_near": [["forest_spirit", 1, 1], ["wolf", 4, 1]]},  # wave 7
				{"bandit_cave": [["bandit", 2, 2], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 4, 2]], "bandit_camp_2": [["bandit", 3, 2], ["bandit_archer", 2, 1]], "grove_near": [["forest_spirit", 2, 1], ["wolf", 4, 1]]},  # wave 8
				{"bandit_cave": [["bandit", 4, 2], ["bandit_archer", 1, 2]], "bandit_camp_1": [["bandit", 4, 2]], "bandit_camp_2": [["bandit", 4, 2], ["bandit_archer", 2, 1]], "grove_near": [["forest_spirit", 1, 2], ["wolf", 4, 1]]},  # wave 9
				{"bandit_cave": [["bandit", 3, 3], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 4, 3]], "bandit_camp_2": [["bandit", 4, 2], ["bandit_archer", 2, 2]], "grove_near": [["forest_spirit", 2, 3], ["wolf", 3, 2]]},  # wave 10
				{"bandit_cave": [["bandit", 3, 3], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 4, 3]], "bandit_camp_2": [["bandit", 4, 3], ["bandit_archer", 2, 2]], "grove_near": [["forest_spirit", 1, 3], ["wild_boar", 2, 3]]},  # wave 11
				{"bandit_cave": [["bandit", 4, 3], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 4, 2]], "bandit_camp_2": [["bandit", 4, 3], ["bandit_archer", 2, 2]], "grove_near": [["forest_spirit", 2, 2], ["wild_boar", 2, 2], ["wolf", 3, 2]]},  # wave 12
				{"bandit_cave": [["bandit", 6, 2], ["bandit_archer", 1, 2]], "bandit_camp_1": [["bandit", 6, 2]], "bandit_camp_2": [["bandit", 6, 2], ["bandit_archer", 2, 1]], "grove_near": [["forest_spirit", 3, 2], ["wolf", 6, 1]]},  # wave 13
				{"bandit_cave": [["bandit", 5, 3], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 6, 3]], "bandit_camp_2": [["bandit", 5, 2], ["bandit_archer", 2, 2]], "grove_near": [["forest_spirit", 2, 3], ["wolf", 6, 2]]},  # wave 14
				{"bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 6, 3]], "bandit_camp_2": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "grove_near": [["forest_spirit", 2, 3], ["wild_boar", 2, 3]]},  # wave 15
				{"bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 6, 2]], "bandit_camp_2": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "grove_near": [["forest_spirit", 2, 2], ["wild_boar", 2, 2], ["wolf", 6, 2]]},  # wave 16
				{"bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 3]], "bandit_camp_1": [["bandit", 6, 4]], "bandit_camp_2": [["bandit", 6, 3], ["bandit_archer", 2, 3]], "grove_near": [["forest_spirit", 3, 3], ["wolf", 6, 3]]},  # wave 17
				{"bandit_cave": [["bandit", 6, 4], ["bandit_archer", 2, 3]], "bandit_camp_1": [["bandit", 6, 4]], "bandit_camp_2": [["bandit", 6, 4], ["bandit_archer", 2, 3]], "grove_near": [["forest_spirit", 3, 3], ["wolf", 6, 3]]},  # wave 18
			],
			"after_wake": {
				"grove": [
					[["wolf", 2, 1]],
					[["forest_spirit", 1, 1], ["wolf", 3, 1]],
					[["forest_spirit", 2, 1], ["wild_boar", 2, 1]],
					[["forest_spirit", 1, 2], ["wolf", 3, 2]],
					[["forest_spirit", 2, 2], ["wild_boar", 1, 1], ["wolf", 4, 2]],
				],
				"elder_grove": [
					[["forest_spirit", 2, 2], ["wolf", 4, 2]],
					[["forest_spirit", 2, 4], ["wild_boar", 2, 4]],
					[["forest_spirit", 2, 3], ["wild_boar", 2, 2], ["wolf", 4, 2]],
					[["forest_spirit", 2, 3], ["wild_boar", 2, 3], ["wolf", 4, 2]],
				],
			},
		},
		"grace_period": 60.0,
		# Cumulative unlocks: maps 1-2 (the Monastery trains Monks or Priestesses).
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace"],
		"new": [
			{"icon": "res://assets/ui/icon_sacred_grove.png", "caption": "NEW ENEMY", "text": "Forest spirits: hidden until heroes come close", "about": ["forest_spirit"]},
		],
		"themes": ["spring", "summer", "autumn"], # a green or golden forest, never snowy
	}
