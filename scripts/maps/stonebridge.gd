extends RefCounted
## Map 7: Stonebridge (Hard, L). The castle sits between two rivers; bandits, bandit archers and
## trolls hold the caves on the far banks, wyverns nest on the cliffs and the Bandit Lord rules
## from his hold (it replaces the farthest lair, map info "boss"). Beaten halfway, he flees and
## comes back with his band. Everything unlocked.


static func info() -> Dictionary:
	return {
		"name": "Stonebridge",
		# --- Quests ---
		"story": {"intro": "Between two rivers, the Bandit Lord takes his toll on every bridge.",
			"outro": "The Bandit Lord has fallen. The bridges of Stonebridge are free."},
		"objectives": [
			{"id": "lord", "kind": "kill", "target": "bandit_lord", "text": "Slay the Bandit Lord"},
			{"id": "rich", "kind": "gold", "amount": 6000, "text": "Hold 6000 gold", "bonus": true},
		],
		"events": [
			{"id": "toll1", "when": {"lairs_destroyed": {"tag": "toll_cave", "count": 1}}, "do": [{"say": "The toll is yours: a freed bridge pays its way."}, {"set": "toll_1"}]},
			{"id": "toll2", "when": {"lairs_destroyed": {"tag": "toll_cave", "count": 2}}, "do": [{"say": "Another bridge is free."}, {"set": "toll_2"}]},
			{"id": "toll3", "when": {"lairs_destroyed": {"tag": "toll_cave", "count": 3}}, "do": [{"say": "Every toll bridge is yours."}, {"set": "toll_3"}]},
			{"id": "toll_pay1", "when": {"time": {"at": 0, "every": 30}}, "once": false, "if": {"flag": "toll_1"}, "do": [{"reward": {"gold": 10, "quiet": true}}]},
			{"id": "toll_pay2", "when": {"time": {"at": 0, "every": 30}}, "once": false, "if": {"flag": "toll_2"}, "do": [{"reward": {"gold": 10, "quiet": true}}]},
			{"id": "toll_pay3", "when": {"time": {"at": 0, "every": 30}}, "once": false, "if": {"flag": "toll_3"}, "do": [{"reward": {"gold": 10, "quiet": true}}]},
			{"id": "lord_comes", "when": {"any": [{"lairs_destroyed": {"tag": "toll_cave", "count": 1}}, {"gold_reached": {"amount": 3000}}]},
				"do": [{"boss_sortie": {"id": "bandit_lord", "time": 120}},
					{"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "lair:lord_hold", "behavior": "raid"}},
					{"say": "The Bandit Lord comes for what is his!", "style": "banner"}]},
			{"id": "robbers1", "when": {"gold_reached": {"amount": 2000}},
				"do": [{"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "lair:bandit_cave", "behavior": "raid"}}, {"say": "Your riches draw robbers!"}]},
			{"id": "robbers2", "when": {"gold_reached": {"amount": 4000}},
				"do": [{"spawn": {"kind": "bandit", "count": 4, "level": 3, "at": "lair:bandit_cave", "behavior": "raid"}}, {"say": "Robbers come for your gold again!"}]},
			{"id": "shadow", "when": {"time": {"at": 1320}}, "do": [{"fx": "dragon_shadow"}]},
		],
		"description": ("The Bandit Lord taxes every crossing of the rivers. His bandits and archers rob your "
			+ "heroes, his trolls smash your walls and wyverns from the cliffs strike over the water. Corner "
			+ "him in his hold, and expect him to come back."),
		"objective": "Slay the Bandit Lord",
		"victory_text": "The bridges are free and the Bandit Lord's band is broken.",
		"starting_gold": 1000,
		"max_castle_level": 3,
		"guild_lv4": false,
		"boss": "bandit_lord_hold",
		"boss_den": {"lair_level": 2, "spawn_interval": 18.0, "max_alive": 1, "boss_level": 2}, # HP and levels: the replaced den x lair level
		# Hard: bandit gangs with archers, trolls and wyverns from both banks.
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
			"list": [
				{"toll_cave": [["bandit", 1, 1]], "wolf_den": [["wolf", 1, 1]]},  # wave 1
				{"toll_cave": [["bandit", 1, 1]], "bandit_cave": [["bandit_archer", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 2
				{"toll_cave": [["bandit_archer", 1, 1]], "bandit_cave": [["bandit_archer", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 3
				{"toll_cave": [["bandit", 1, 1]], "bandit_cave": [["bandit_archer", 1, 1], ["bandit", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 4
				{"toll_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "bandit_cave": [["bandit_archer", 1, 1]], "troll_cave": [["bandit", 1, 1]], "wolf_den": [["wolf", 3, 1]]},  # wave 5
				{"toll_cave": [["bandit", 1, 1]], "bandit_cave": [["bandit_archer", 2, 1]], "troll_cave": [["bandit", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 6
				{"toll_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "bandit_cave": [["bandit_archer", 1, 1], ["bandit", 1, 1]], "troll_cave": [["cave_troll", 1, 1]], "wyvern_roost": [["wyvern", 1, 1]], "wolf_den": [["wolf", 3, 1]]},  # wave 7
				{"toll_cave": [["bandit", 2, 1]], "bandit_cave": [["bandit_archer", 2, 1], ["bandit", 1, 1]], "troll_cave": [["bandit", 1, 2]], "wolf_den": [["wolf", 3, 1]]},  # wave 8
				{"toll_cave": [["bandit", 1, 2], ["bandit_archer", 1, 1]], "bandit_cave": [["bandit_archer", 2, 2]], "troll_cave": [["cave_troll", 1, 1], ["bandit", 1, 1]], "wolf_den": [["wolf", 3, 1]]},  # wave 9
				{"toll_cave": [["bandit", 2, 2]], "bandit_cave": [["bandit_archer", 2, 2], ["bandit", 1, 2]], "troll_cave": [["cave_troll", 1, 1]], "wyvern_roost": [["wyvern", 1, 1]], "wolf_den": [["wolf", 4, 1]]},  # wave 10
				{"toll_cave": [["bandit", 1, 2], ["bandit_archer", 1, 1]], "bandit_cave": [["bandit_archer", 1, 2], ["bandit", 1, 2]], "troll_cave": [["cave_troll", 1, 1], ["bandit", 1, 2]], "wolf_den": [["wolf", 3, 1]]},  # wave 11
				{"toll_cave": [["bandit", 2, 2]], "bandit_cave": [["bandit_archer", 2, 2], ["bandit", 1, 2]], "troll_cave": [["cave_troll", 1, 2]], "wyvern_roost": [["wyvern", 1, 1]], "wolf_den": [["wolf", 3, 1]]},  # wave 12
				{"toll_cave": [["bandit", 2, 2], ["bandit_archer", 1, 1]], "bandit_cave": [["bandit_archer", 2, 2], ["bandit", 1, 2]], "troll_cave": [["cave_troll", 1, 2], ["bandit", 1, 2]], "wolf_den": [["wolf", 4, 1]]},  # wave 13
				{"toll_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "bandit_cave": [["bandit_archer", 2, 2], ["bandit", 2, 2]], "troll_cave": [["cave_troll", 1, 2], ["bandit", 1, 2]], "wyvern_roost": [["wyvern", 1, 1]], "wolf_den": [["wolf", 3, 2]]},  # wave 14
				{"toll_cave": [["bandit", 2, 2], ["bandit_archer", 1, 1]], "bandit_cave": [["bandit_archer", 2, 2], ["bandit", 1, 2]], "troll_cave": [["cave_troll", 2, 2]], "wolf_den": [["wolf", 3, 2]]},  # wave 15
				{"toll_cave": [["bandit", 2, 3], ["bandit_archer", 1, 2]], "bandit_cave": [["bandit_archer", 2, 3], ["bandit", 1, 2]], "troll_cave": [["cave_troll", 1, 2], ["bandit", 1, 2]], "wyvern_roost": [["wyvern", 1, 1]], "wolf_den": [["wolf", 3, 2]]},  # wave 16
				{"toll_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "bandit_cave": [["bandit_archer", 2, 2], ["bandit", 2, 2]], "troll_cave": [["cave_troll", 2, 2]], "wolf_den": [["wolf", 4, 2]]},  # wave 17
				{"toll_cave": [["bandit", 2, 3], ["bandit_archer", 1, 2]], "bandit_cave": [["bandit_archer", 2, 3], ["bandit", 2, 2]], "troll_cave": [["cave_troll", 1, 2], ["bandit", 2, 2]], "wyvern_roost": [["wyvern", 2, 1]], "wolf_den": [["wolf", 3, 2]]},  # wave 18
			],
		},
		"grace_period": 60.0,
		"buildings": Config.BUILD_ORDER.duplicate(), # everything
		"new": [
			{"icon": "res://assets/ui/portrait_bandit_lord.png", "caption": "BOSS", "text": "The Bandit Lord: flees when beaten, returns with his band", "about": ["bandit_lord"]},
		],
	}
