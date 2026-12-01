extends RefCounted
## Map 8: King's Rest (finale, Hard, L). Every family of monsters (wolves, groves, caves,
## graveyards, swamps, roosts) and two bosses: the Three-Headed Dragon's lair replaces the
## farthest lair and the Bog Mother's the next farthest (map info "boss"). Everything unlocked,
## guilds up to level 4. Mixed land: a river, woods, barrow clearings and a marsh.


static func info() -> Dictionary:
	return {
		"name": "King's Rest",
		# --- Quests ---
		"story": {"intro": "The old king's grave. The swamp swallowed it, the dead guard the crypt, and beneath it all something breathes.",
			"outro": "The dragon is dead. King's Rest is at peace, and so is your kingdom."},
		"objectives": [
			{"id": "bog", "kind": "kill", "target": "bog_mother", "text": "Slay the Bog Mother"},
			{"id": "dragon", "kind": "kill", "target": "three_headed_dragon", "text": "Slay the Three-Headed Dragon", "hidden": true},
		],
		"lair_states": {"nest": "sealed"},
		"events": [
			{"id": "stirs", "when": {"time": {"at": 600}}, "do": [{"fx": "dragon_shadow"}, {"say": "It stirs.", "style": "banner"}]},
			{"id": "swamp_boils", "when": {"time": {"at": 2400}}, "if": {"not_killed": "bog_mother"},
				"do": [{"next_wave_now": true}, {"say": "The swamp boils!", "style": "banner"}]},
			{"id": "cage", "when": {"lairs_destroyed": {"tag": "barrow", "count": "all"}},
				"do": [{"reward": {"hero": {"kind": "knight", "name": "William", "level": 4, "at": "cage", "portrait": "res://assets/ui/portraits/warrior_08.png"}}},
					{"spawn": {"kind": "skeleton", "count": 3, "level": 3, "at": "cage", "behavior": "hunt:William"}},
					{"say": "The crypt is open! Sir William, long a prisoner, rides for your castle.", "style": "banner"}]},
			{"id": "trembles", "when": {"killed": {"id": "bog_mother"}},
				"do": [{"say": "The earth trembles beneath King's Rest...", "style": "banner"}, {"delay": 20, "set": "wake_dragon"}]},
			{"id": "dragon_wakes", "when": {"time": {"at": 0, "every": 2}}, "once": false, "if": {"flag": "wake_dragon", "not": {"flag": "dragon_out"}},
				"do": [{"set": "dragon_out"}, {"set_lair": {"id": "nest", "state": "awake"}}, {"spawn_boss": {"lair": "nest"}},
					{"boss_sortie": {"id": "three_headed_dragon", "time": 90}}, {"objective": {"add": "dragon"}},
					{"say": "The dragon wakes and flies for your castle! A bounty on it calls your heroes home.", "style": "banner"}]},
			{"id": "servants", "when": {"hp_below": {"id": "three_headed_dragon", "frac": 0.33}},
				"do": [{"next_wave_now": true}, {"say": "Its servants answer!", "style": "banner"}]},
		],
		"description": ("The old kings' resting place is besieged from every side: wolves and spirits of the "
			+ "groves, outlaws in the caves, the restless dead and the swamp brood of the Bog Mother. And "
			+ "beyond them all, the Three-Headed Dragon wakes."),
		"objective": "Slay the Bog Mother, then the Three-Headed Dragon",
		"victory_text": "The dragon has fallen and the old kingdom is free.",
		"max_castle_level": 3,
		"guild_lv4": true,
		# Farthest: the dragon, next: the Bog Mother (unique bosses: their numbers are in Config ENEMIES).
		"boss": ["dragon_lair", "bog_mother_lair"],
		# Finale: mixed raids from every family.
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 60.0, "interval": 90.0, "repeat_level_every": 2,
			# Curve rule (docs/WAVE-TABLES.md, Config.WAVE_CURVE; tools/check_maps.gd checks it).
			"curve": "hard", "minutes": 50.0,
			"list": [
				{"dire_den": [["wolf", 2, 1]], "bandit_cave": [["bandit", 1, 1]]},  # wave 1
				{"dire_den": [["wolf", 2, 1]], "bandit_cave": [["bandit", 2, 1]], "barrow": [["skeleton", 1, 1]]},  # wave 2
				{"dire_den": [["wolf", 2, 1]], "grove": [["wolf", 2, 1]], "bandit_cave": [["bandit", 1, 1]], "barrow": [["skeleton", 1, 1]], "swamp": [["giant_leech", 1, 1]]},  # wave 3
				{"dire_den": [["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 1, 1], ["ghoul", 1, 1]], "swamp": [["toad", 1, 1]]},  # wave 4
				{"dire_den": [["wolf", 2, 1], ["dire_wolf", 1, 1]], "grove": [["wild_boar", 1, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 3, 1]], "swamp": [["giant_leech", 1, 1]]},  # wave 5
				{"dire_den": [["wolf", 4, 1]], "grove": [["forest_spirit", 1, 1], ["wolf", 3, 1]], "bandit_cave": [["bandit", 3, 1], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 2, 1], ["wraith", 1, 1]], "swamp": [["drowner", 1, 1]]},  # wave 6
				{"dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "grove": [["wild_boar", 1, 1], ["wolf", 3, 1]], "bandit_cave": [["bandit", 3, 2], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 3, 1]], "swamp": [["giant_leech", 1, 1], ["bog_hag", 1, 1]]},  # wave 7
				{"dire_den": [["wolf", 4, 2]], "grove": [["forest_spirit", 1, 2], ["wolf", 4, 1]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 2, 2], ["ghoul", 1, 2]], "swamp": [["giant_leech", 2, 1]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 8
				{"dire_den": [["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2]], "bandit_cave": [["cave_troll", 1, 1], ["bandit", 4, 2]], "barrow": [["skeleton", 5, 2], ["wraith", 1, 1]], "swamp": [["toad", 2, 2]]},  # wave 9
				{"dire_den": [["wolf", 4, 2], ["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 2], ["wolf", 5, 2]], "bandit_cave": [["bandit", 4, 2], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 4, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 1, 1]]},  # wave 10
				{"dire_den": [["wolf", 4, 2], ["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2], ["wolf", 4, 2]], "bandit_cave": [["cave_troll", 1, 2], ["bandit", 3, 2]], "barrow": [["skeleton", 3, 2], ["ghoul", 1, 2], ["wraith", 1, 2]], "swamp": [["bog_hag", 1, 2], ["giant_leech", 1, 2]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 11
				{"dire_den": [["wolf", 6, 2], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wild_boar", 1, 2]], "bandit_cave": [["bandit", 6, 2], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 6, 2]], "swamp": [["drowner", 1, 2], ["toad", 1, 2]]},  # wave 12
				{"dire_den": [["wolf", 5, 2], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wolf", 6, 2]], "bandit_cave": [["cave_troll", 1, 2], ["bandit", 3, 2], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 4, 2], ["wraith", 1, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 3, 2]]},  # wave 13
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 1, 2]], "grove": [["wild_boar", 2, 2], ["forest_spirit", 1, 2]], "bandit_cave": [["bandit", 5, 3], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 3, 2], ["ghoul", 3, 2]], "swamp": [["bog_hag", 2, 2], ["toad", 1, 2]], "wyvern_roost": [["wyvern", 1, 2]]},  # wave 14
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 3], ["wolf", 6, 2]], "bandit_cave": [["cave_troll", 1, 2], ["bandit", 6, 2]], "barrow": [["skeleton", 5, 3], ["wraith", 1, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 3, 2]]},  # wave 15
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 1, 3]], "grove": [["wild_boar", 1, 3], ["wolf", 6, 2]], "bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 3]], "barrow": [["skeleton", 5, 3], ["ghoul", 5, 2]], "swamp": [["drowner", 1, 2], ["toad", 1, 2]]},  # wave 16
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 1, 3]], "grove": [["forest_spirit", 2, 3], ["wild_boar", 2, 2]], "bandit_cave": [["cave_troll", 1, 3], ["bandit", 4, 3], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 5, 3], ["wraith", 1, 2]], "swamp": [["drowner", 2, 3], ["bog_hag", 1, 2]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 17
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 3], ["wild_boar", 1, 2]], "bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 5, 3], ["ghoul", 6, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 5, 2], ["toad", 1, 2]]},  # wave 18
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 2, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 3]], "bandit_cave": [["cave_troll", 1, 3], ["bandit", 6, 3]], "barrow": [["skeleton", 6, 3], ["wraith", 1, 2]], "swamp": [["drowner", 1, 3], ["bog_hag", 2, 2]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 19
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 2]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 2]], "bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 5, 3], ["ghoul", 6, 2]], "swamp": [["drowner", 3, 2], ["toad", 2, 2]]},  # wave 20
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 2, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 2, 3]], "bandit_cave": [["cave_troll", 1, 3], ["bandit", 6, 3], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 6, 3], ["wraith", 1, 3]], "swamp": [["drowner", 2, 3], ["giant_leech", 4, 2]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 21
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 2]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 2]], "bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 6, 3], ["ghoul", 6, 2]], "swamp": [["drowner", 3, 2], ["giant_leech", 4, 2], ["toad", 1, 2]]},  # wave 22
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 3]], "bandit_cave": [["cave_troll", 2, 3], ["bandit", 6, 3]], "barrow": [["skeleton", 6, 3], ["wraith", 3, 2]], "swamp": [["drowner", 2, 3], ["bog_hag", 3, 2]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 23
				{"dire_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "grove": [["forest_spirit", 3, 4], ["wild_boar", 3, 4]], "bandit_cave": [["bandit", 6, 4], ["bandit_archer", 2, 4]], "barrow": [["skeleton", 6, 3], ["ghoul", 6, 3]], "swamp": [["drowner", 2, 3], ["toad", 3, 3]]},  # wave 24
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 3]], "bandit_cave": [["cave_troll", 2, 3], ["bandit", 6, 3], ["bandit_archer", 2, 2]], "barrow": [["skeleton", 6, 3], ["wraith", 3, 3]], "swamp": [["drowner", 3, 3], ["giant_leech", 6, 2]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 25
				{"dire_den": [["wolf", 6, 3], ["dire_wolf", 3, 3]], "grove": [["forest_spirit", 3, 3], ["wild_boar", 3, 3]], "bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 3]], "barrow": [["skeleton", 6, 3], ["ghoul", 6, 3]], "swamp": [["drowner", 3, 3], ["giant_leech", 6, 3], ["toad", 3, 2]]},  # wave 26
				{"dire_den": [["wolf", 6, 5], ["dire_wolf", 3, 4]], "grove": [["forest_spirit", 3, 5], ["wild_boar", 3, 5]], "bandit_cave": [["cave_troll", 2, 3], ["bandit", 6, 5]], "barrow": [["skeleton", 6, 4], ["wraith", 3, 4]], "swamp": [["drowner", 2, 4], ["bog_hag", 3, 4]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 27
				{"dire_den": [["wolf", 6, 5], ["dire_wolf", 3, 5]], "grove": [["forest_spirit", 3, 5], ["wild_boar", 3, 5]], "bandit_cave": [["bandit", 6, 5], ["bandit_archer", 2, 5]], "barrow": [["skeleton", 6, 5], ["ghoul", 6, 5]], "swamp": [["drowner", 2, 5], ["toad", 3, 4]]},  # wave 28
				{"dire_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "grove": [["forest_spirit", 3, 5], ["wild_boar", 3, 5]], "bandit_cave": [["cave_troll", 2, 3], ["bandit", 6, 4], ["bandit_archer", 2, 4]], "barrow": [["skeleton", 6, 4], ["wraith", 3, 4]], "swamp": [["drowner", 3, 4], ["giant_leech", 6, 4]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 29
				{"dire_den": [["wolf", 6, 4], ["dire_wolf", 3, 4]], "grove": [["forest_spirit", 3, 4], ["wild_boar", 3, 4]], "bandit_cave": [["bandit", 6, 5], ["bandit_archer", 2, 4]], "barrow": [["skeleton", 6, 4], ["ghoul", 6, 4]], "swamp": [["drowner", 3, 4], ["giant_leech", 6, 4], ["toad", 3, 4]]},  # wave 30
				{"dire_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "grove": [["forest_spirit", 3, 6], ["wild_boar", 3, 6]], "bandit_cave": [["cave_troll", 2, 3], ["bandit", 6, 6]], "barrow": [["skeleton", 6, 6], ["wraith", 3, 6]], "swamp": [["drowner", 3, 6], ["bog_hag", 3, 6]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 31
				{"dire_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "grove": [["forest_spirit", 3, 7], ["wild_boar", 3, 7]], "bandit_cave": [["bandit", 6, 7], ["bandit_archer", 2, 7]], "barrow": [["skeleton", 6, 6], ["ghoul", 6, 6]], "swamp": [["drowner", 3, 6], ["toad", 3, 6]]},  # wave 32
				{"dire_den": [["wolf", 6, 6], ["dire_wolf", 3, 6]], "grove": [["forest_spirit", 3, 6], ["wild_boar", 3, 6]], "bandit_cave": [["cave_troll", 2, 3], ["bandit", 6, 6], ["bandit_archer", 2, 5]], "barrow": [["skeleton", 6, 6], ["wraith", 3, 6]], "swamp": [["drowner", 3, 5], ["giant_leech", 6, 5]], "wyvern_roost": [["wyvern", 2, 2]]},  # wave 33
				{"dire_den": [["wolf", 6, 5], ["dire_wolf", 3, 5]], "grove": [["forest_spirit", 3, 5], ["wild_boar", 3, 5]], "bandit_cave": [["bandit", 6, 5], ["bandit_archer", 2, 5]], "barrow": [["skeleton", 6, 5], ["ghoul", 6, 5]], "swamp": [["drowner", 3, 5], ["giant_leech", 6, 5], ["toad", 3, 5]]},  # wave 34
			],
			"after_wake": {
				"nest": [
					[["wyvern", 1, 3]],
					[],
					[["wyvern", 1, 3]],
					[],
					[["wyvern", 1, 4]],
					[],
					[["wyvern", 2, 4]],
				],
			},
		},
		"grace_period": 60.0,
		"buildings": Config.BUILD_ORDER.duplicate(), # everything
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "FINALE", "text": "Everything unlocked; guilds up to level 4 (+1 hero)", "about": ["guild_lv4"]},
			{"icon": "res://assets/ui/icon_bog_mother_lair.png", "caption": "BOSS", "text": "The Bog Mother: calls her brood as she weakens", "about": ["bog_mother"]},
			{"icon": "res://assets/ui/icon_dragon_lair.png", "caption": "FINAL BOSS", "text": "The Three-Headed Dragon", "about": ["three_headed_dragon"]},
		],
	}
