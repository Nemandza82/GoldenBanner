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
					{"spawn": {"kind": "forest_spirit", "count": 1, "level": 3, "at": "lair:elder_grove", "behavior": "raid", "id": "elder_spirit",
						"elite": {"hp": 4.0, "damage": 1.6, "scale": 1.4, "name": "Elder Spirit"}}},
					{"objective": {"add": "spirit"}},
					{"say": "The old wood wakes in anger. The Elder Spirit comes!", "style": "banner"}]},
		],
		"description": ("Forest spirits haunt the sacred groves of these dark woods, unseen until you are close. "
			+ "Bandits and their archers hide in a cave and wolves hunt between the old trees. "
			+ "Recruit priestesses at the Monastery: they keep your heroes on their feet."),
		"objective": "Destroy the bandit camps, then face what wakes in the old wood",
		"victory_text": "Light returns to the old woods.",
		"starting_gold": 800,
		"max_castle_level": 2,
		"guild_lv4": false,
		# Medium: mixed packs (wolves, boars, bandits), small and late.
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
			"list": [
				{"bandit_cave": [["bandit", 1, 1]], "bandit_camp_1": [["bandit", 1, 1]]},  # wave 1
				{"bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 1, 1]], "bandit_camp_2": [["bandit_archer", 1, 1]], "grove_near": [["wolf", 1, 1]]},  # wave 2
				{"bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 2, 1]], "bandit_camp_2": [["bandit", 1, 1]], "grove_near": [["forest_spirit", 1, 1]]},  # wave 3
				{"bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 1, 1]], "bandit_camp_2": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "grove_near": [["wolf", 1, 1]]},  # wave 4
				{"bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 2, 1]], "bandit_camp_2": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "grove_near": [["forest_spirit", 1, 1], ["wolf", 1, 1]]},  # wave 5
				{"bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 1]], "bandit_camp_1": [["bandit", 2, 1]], "bandit_camp_2": [["bandit", 1, 2], ["bandit_archer", 1, 1]], "grove_near": [["forest_spirit", 1, 1], ["wolf", 1, 1]]},  # wave 6
				{"bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "bandit_camp_1": [["bandit", 2, 2]], "bandit_camp_2": [["bandit", 1, 2], ["bandit_archer", 1, 1]], "grove_near": [["forest_spirit", 1, 1], ["wolf", 2, 1]]},  # wave 7
				{"bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "bandit_camp_1": [["bandit", 2, 2]], "bandit_camp_2": [["bandit", 2, 2], ["bandit_archer", 1, 1]], "grove_near": [["forest_spirit", 1, 2], ["wolf", 1, 1]]},  # wave 8
				{"bandit_cave": [["bandit", 3, 2], ["bandit_archer", 1, 2]], "bandit_camp_1": [["bandit", 2, 2]], "bandit_camp_2": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "grove_near": [["forest_spirit", 1, 2], ["wolf", 2, 1]]},  # wave 9
				{"bandit_cave": [["bandit", 3, 2], ["bandit_archer", 2, 2]], "bandit_camp_1": [["bandit", 3, 2]], "bandit_camp_2": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "grove_near": [["forest_spirit", 1, 2], ["wild_boar", 1, 1]]},  # wave 10
				{"bandit_cave": [["bandit", 3, 3], ["bandit_archer", 1, 2]], "bandit_camp_1": [["bandit", 3, 2]], "bandit_camp_2": [["bandit", 2, 3], ["bandit_archer", 1, 2]], "grove_near": [["forest_spirit", 1, 2], ["wild_boar", 1, 1], ["wolf", 1, 2]]},  # wave 11
			],
			"after_wake": {
				"grove": [
					[["wolf", 1, 1]],
					[["forest_spirit", 1, 1], ["wolf", 1, 1]],
					[["forest_spirit", 1, 1], ["wild_boar", 1, 1]],
					[["forest_spirit", 1, 2], ["wolf", 1, 2]],
					[["forest_spirit", 1, 2], ["wild_boar", 1, 1], ["wolf", 1, 2]],
				],
				"elder_grove": [
					[["forest_spirit", 1, 2], ["wolf", 2, 2]],
					[["forest_spirit", 2, 2], ["wild_boar", 1, 2]],
					[["forest_spirit", 2, 2], ["wild_boar", 1, 2], ["wolf", 1, 2]],
					[["forest_spirit", 2, 3], ["wild_boar", 1, 2], ["wolf", 1, 2]],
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


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	# Main family: the sacred groves (the first, elite one guards the farthest corner).
	# Secondary: a bandit cave and a dire wolf den.
	var dens := kit.place_dens([
		{"kind": "wolf", "name": "Elder Grove", "lair": "sacred_grove", "lair_level": 2, "spawn_interval": 44.0,
			"max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "lair": "sacred_grove", "spawn_interval": 40.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "lair": "sacred_grove", "spawn_interval": 40.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "enemies": ["bandit", "bandit_archer", "bandit"], "spawn_interval": 32.0,
			"max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 25.0, "max_alive": 1,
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
