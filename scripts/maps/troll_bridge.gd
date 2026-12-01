extends RefCounted
## Map 4: Troll Bridge (Medium, M). A great river crosses the land; main family: troll caves,
## plus a wyvern roost on the cliffs, a bandit cave and a wolf den (mixed raids, an elite cave
## in the farthest corner), with bridges where roads and lair paths cross the river.
## Introduces castle Lv3 (a second guild of each type) and the Berserker Lodge.


static func info() -> Dictionary:
	return {
		"name": "Troll Bridge",
		# --- Quests ---
		"story": {"intro": "Bertha's caravans are our only link to the east, and the road crosses the river. Trolls hold the crossings. Escort her caravans: put a guard bounty on each.",
			"outro": "Bertha's goods flow west again. The river road is yours."},
		"objectives": [
			{"id": "caravans", "kind": "caravan", "runs": 3, "need": 2, "max_lost": 1, "text": "Escort Bertha's caravans"},
		],
		"events": [
			{"id": "run1_warn", "when": {"time": {"at": 340}}, "do": [{"say": "Bertha's caravan reaches the {dir} road in a minute.", "style": "banner", "from": "caravan_in"}]},
			{"id": "run1", "when": {"time": {"at": 400}},
				"do": [{"caravan": {"run": 1, "routes": ["route_a", "route_b"], "reward": 120, "kingdom_gold": 300, "id": "caravan_1"}}, {"pause_raids": 60}]},
			{"id": "ambush1", "when": {"time": {"at": 460}},
				"do": [{"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "ambush_a", "behavior": "hunt:caravan"}}]},
			{"id": "run2_warn", "when": {"time": {"at": 960}}, "do": [{"say": "The second caravan is a minute out.", "style": "banner", "from": "caravan_in"}]},
			{"id": "run2", "when": {"time": {"at": 1020}},
				"do": [{"caravan": {"run": 2, "routes": ["route_a", "route_b"], "reward": 160, "kingdom_gold": 400, "id": "caravan_2"}}, {"pause_raids": 60}]},
			{"id": "ambush2", "when": {"time": {"at": 1090}},
				"do": [{"spawn": {"kind": "cave_troll", "count": 2, "level": 2, "at": "bridge_1", "behavior": "hunt:caravan"}},
					{"spawn": {"kind": "wyvern", "count": 1, "level": 2, "at": "edge", "behavior": "hunt:caravan"}},
					{"say": "Trolls climb out of the river!"}]},
			{"id": "run3_warn", "when": {"time": {"at": 1570}}, "do": [{"say": "The last caravan, Bertha's own, is a minute out.", "style": "banner", "from": "caravan_in"}]},
			{"id": "run3", "when": {"time": {"at": 1630}},
				"do": [{"caravan": {"run": 3, "routes": ["route_a", "route_b"], "reward": 200, "kingdom_gold": 500, "id": "caravan_3"}}, {"pause_raids": 60}]},
			{"id": "ambush3", "when": {"time": {"at": 1700}},
				"do": [{"spawn": {"kind": "cave_troll", "count": 1, "level": 3, "at": "bridge_2", "behavior": "hunt:caravan", "id": "old_troll",
						"elite": {"hp": 4.0, "damage": 1.5, "scale": 1.4, "name": "Old Troll"}}},
					{"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "ambush_b", "behavior": "hunt:caravan"}},
					{"say": "The Old Troll rises from the river!", "style": "banner"}]},
		],
		"description": ("Cave trolls hold the crossings of the great river, a wyvern nests on the cliffs above "
			+ "and bandits and wolves raid the land beyond the bridge. Bertha's caravans must cross: "
			+ "put a guard bounty on each and see them safely to the west edge."),
		"objective": "Escort Bertha's caravans across the river (3 runs, lose at most 1)",
		"victory_text": "The road east is open again.",
		"max_castle_level": 3,
		"guild_lv4": false,
		# Medium: mixed raids of bandits and wolves that grow slowly; trolls and wyverns join later.
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 60.0, "interval": 90.0, "repeat_level_every": 2,
			# Curve rule (docs/WAVE-TABLES.md, Config.WAVE_CURVE; tools/check_maps.gd checks it).
			"curve": "medium", "minutes": 30.0,
			"list": [
				{"troll_cave_1": [["bandit", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 1
				{"troll_cave_1": [["bandit", 1, 1]], "troll_cave_2": [["bandit", 1, 1]], "bandit_cave": [["bandit", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 2
				{"troll_cave_1": [["bandit", 1, 1]], "troll_cave_2": [["bandit", 2, 1]], "bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 3
				{"troll_cave_1": [["bandit", 2, 1]], "troll_cave_2": [["bandit", 2, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 3, 1]]},  # wave 4
				{"troll_cave_1": [["bandit", 3, 1]], "troll_cave_2": [["bandit", 3, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 4, 1]]},  # wave 5
				{"troll_cave_1": [["cave_troll", 1, 1]], "troll_cave_2": [["bandit", 4, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 2, 1]], "wolf_den": [["wolf", 4, 2]]},  # wave 6
				{"troll_cave_1": [["bandit", 3, 2]], "troll_cave_2": [["cave_troll", 1, 1]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 4, 2]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 7
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 2, 2]], "troll_cave_2": [["bandit", 4, 2]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 5, 2]]},  # wave 8
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 2, 2]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 2, 2]], "bandit_cave": [["bandit", 3, 2], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 5, 2]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 9
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 3, 2]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 3, 2]], "bandit_cave": [["bandit", 4, 2], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 6, 2]]},  # wave 10
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 2, 3]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 3, 3]], "bandit_cave": [["bandit", 3, 3], ["bandit_archer", 2, 3]], "wolf_den": [["wolf", 5, 3]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 11
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 5, 2]], "troll_cave_2": [["bandit", 6, 2]], "bandit_cave": [["bandit", 6, 2], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 6, 2]]},  # wave 12
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 4, 3]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 5, 2]], "bandit_cave": [["bandit", 4, 3], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 6, 3]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 13
				{"troll_cave_1": [["cave_troll", 2, 1], ["bandit", 5, 2]], "troll_cave_2": [["cave_troll", 2, 1], ["bandit", 5, 2]], "bandit_cave": [["bandit", 6, 2], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 6, 2]]},  # wave 14
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 5, 3]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 5, 3]], "bandit_cave": [["bandit", 4, 4], ["bandit_archer", 2, 3]], "wolf_den": [["wolf", 6, 4]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 15
				{"troll_cave_1": [["cave_troll", 2, 1], ["bandit", 5, 3]], "troll_cave_2": [["bandit", 6, 4]], "bandit_cave": [["bandit", 5, 4], ["bandit_archer", 2, 3]], "wolf_den": [["wolf", 6, 4]]},  # wave 16
				{"troll_cave_1": [["cave_troll", 2, 1], ["bandit", 5, 3]], "troll_cave_2": [["cave_troll", 2, 1], ["bandit", 6, 2]], "bandit_cave": [["bandit", 6, 3], ["bandit_archer", 2, 2]], "wolf_den": [["wolf", 6, 3]], "wyvern_roost": [["wyvern", 2, 1]]},  # wave 17
				{"troll_cave_1": [["cave_troll", 2, 1], ["bandit", 5, 4]], "troll_cave_2": [["cave_troll", 2, 1], ["bandit", 6, 4]], "bandit_cave": [["bandit", 6, 4], ["bandit_archer", 2, 4]], "wolf_den": [["wolf", 6, 4]]},  # wave 18
				{"troll_cave_1": [["cave_troll", 2, 1], ["bandit", 5, 4]], "troll_cave_2": [["cave_troll", 2, 1], ["bandit", 6, 3]], "bandit_cave": [["bandit", 6, 4], ["bandit_archer", 2, 4]], "wolf_den": [["wolf", 6, 4]], "wyvern_roost": [["wyvern", 2, 1]]},  # wave 19
				{"troll_cave_1": [["cave_troll", 2, 4], ["bandit", 5, 5]], "troll_cave_2": [["bandit", 6, 5]], "bandit_cave": [["bandit", 6, 5], ["bandit_archer", 2, 5]], "wolf_den": [["wolf", 6, 5]]},  # wave 20
				{"troll_cave_1": [["cave_troll", 2, 1], ["bandit", 6, 4]], "troll_cave_2": [["cave_troll", 2, 1], ["bandit", 6, 4]], "bandit_cave": [["bandit", 6, 4], ["bandit_archer", 2, 4]], "wolf_den": [["wolf", 6, 5]], "wyvern_roost": [["wyvern", 2, 1]]},  # wave 21
			],
		},
		"grace_period": 60.0,
		# Cumulative unlocks: maps 1-3 + Berserker Lodge (castle Lv3).
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace",
			"guild_berserker"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "NEW", "text": "Castle Lv3 Stronghold: a second guild of each type", "about": ["castle_lv3", "second_guild"]},
			{"icon": "res://assets/ui/portrait_berserker.png", "caption": "NEW HERO", "text": "Berserker Lodge: Berserkers grow fiercer when wounded", "about": ["guild_berserker", "berserker"]},
			{"icon": "res://assets/ui/portrait_cave_troll.png", "caption": "NEW ENEMY", "text": "Cave trolls: slow, tough, they smash buildings", "about": ["cave_troll"]},
			{"icon": "res://assets/ui/icon_wyvern_roost.png", "caption": "NEW ENEMY", "text": "Wyverns fly over walls and water", "about": ["wyvern"]},
		],
	}
