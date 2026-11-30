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
			{"id": "swamp_boils", "when": {"time": {"at": 2400}}, "if": {"lair_alive": "bog_mother"},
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
		"starting_gold": 1000,
		"max_castle_level": 3,
		"guild_lv4": true,
		# Farthest: the dragon (Config dragon_lair boss_level), next: the Bog Mother.
		"boss": ["dragon_lair", "bog_mother_lair"],
		"boss_den": {"spawn_interval": 32.0, "max_alive": 1}, # HP and levels: the replaced den's
		# The dragon's level (Config dragon_lair "boss_level" is 28): lower in the campaign finale so
		# heroes of a fresh kingdom can reach it. A tuning value; raise it with hero carry-over.
		# Boss levels follow the map's difficulty; the finale dragon gets its own numbers ("boss_stats").
		"boss_dens": {"bog_mother_lair": {"boss_level": 3},
			"dragon_lair": {"boss_level": 8, "boss_stats": {"max_hp": 2400.0, "damage": 28.0}}},
		# Finale: mixed raids from every family.
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
			"list": [
				{"dire_den": [["wolf", 1, 1]], "bandit_cave": [["bandit", 1, 1]], "barrow": [["skeleton", 1, 1]]},  # wave 1
				{"dire_den": [["wolf", 1, 1]], "grove": [["wolf", 1, 1]], "bandit_cave": [["bandit", 1, 1]], "barrow": [["skeleton", 1, 1]], "swamp": [["giant_leech", 1, 1]]},  # wave 2
				{"dire_den": [["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 1]], "bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 1, 1], ["ghoul", 1, 1]], "swamp": [["toad", 1, 1]]},  # wave 3
				{"dire_den": [["wolf", 1, 1], ["dire_wolf", 1, 1]], "grove": [["wild_boar", 1, 1]], "bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 1, 1]], "swamp": [["giant_leech", 1, 1]]},  # wave 4
				{"dire_den": [["wolf", 2, 1]], "grove": [["forest_spirit", 1, 1], ["wolf", 1, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 1, 1], ["wraith", 1, 1]], "swamp": [["drowner", 1, 1]]},  # wave 5
				{"dire_den": [["wolf", 1, 2], ["dire_wolf", 1, 1]], "grove": [["wild_boar", 1, 1], ["wolf", 1, 1]], "bandit_cave": [["bandit", 1, 2], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 2, 1]], "swamp": [["giant_leech", 1, 1], ["bog_hag", 1, 1]]},  # wave 6
				{"dire_den": [["wolf", 2, 2]], "grove": [["forest_spirit", 1, 2], ["wolf", 1, 1]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 1]], "barrow": [["skeleton", 1, 2], ["ghoul", 1, 2]], "swamp": [["drowner", 1, 1], ["giant_leech", 1, 1]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 7
				{"dire_den": [["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2]], "bandit_cave": [["cave_troll", 1, 1], ["bandit", 1, 2]], "barrow": [["skeleton", 1, 2], ["wraith", 1, 1]], "swamp": [["toad", 1, 2]]},  # wave 8
				{"dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "grove": [["forest_spirit", 1, 2], ["wolf", 1, 2]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 1, 1]]},  # wave 9
				{"dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2], ["wolf", 1, 2]], "bandit_cave": [["cave_troll", 1, 2], ["bandit", 1, 2]], "barrow": [["skeleton", 1, 2], ["ghoul", 1, 2], ["wraith", 1, 2]], "swamp": [["bog_hag", 1, 2], ["giant_leech", 1, 2]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 10
				{"dire_den": [["wolf", 1, 2], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wild_boar", 1, 2]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 2]], "swamp": [["drowner", 1, 2], ["toad", 1, 2]]},  # wave 11
				{"dire_den": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 2], ["wolf", 1, 2]], "bandit_cave": [["cave_troll", 1, 2], ["bandit", 1, 2], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 2], ["wraith", 1, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 1, 2]]},  # wave 12
				{"dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["wild_boar", 1, 2], ["forest_spirit", 1, 2]], "bandit_cave": [["bandit", 2, 3], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 2], ["ghoul", 1, 2]], "swamp": [["bog_hag", 1, 2], ["toad", 1, 2]], "wyvern_roost": [["wyvern", 1, 2]]},  # wave 13
				{"dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 3], ["wolf", 1, 2]], "bandit_cave": [["cave_troll", 1, 2], ["bandit", 2, 2]], "barrow": [["skeleton", 2, 3], ["wraith", 1, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 1, 2]]},  # wave 14
				{"dire_den": [["wolf", 1, 3], ["dire_wolf", 1, 3]], "grove": [["wild_boar", 1, 3], ["wolf", 1, 2]], "bandit_cave": [["bandit", 2, 3], ["bandit_archer", 1, 3]], "barrow": [["skeleton", 2, 3], ["ghoul", 1, 2]], "swamp": [["drowner", 1, 2], ["toad", 1, 2]]},  # wave 15
				{"dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 3]], "grove": [["forest_spirit", 1, 3], ["wild_boar", 1, 2]], "bandit_cave": [["cave_troll", 1, 3], ["bandit", 1, 3], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 3], ["wraith", 1, 2]], "swamp": [["drowner", 1, 3], ["bog_hag", 1, 2]], "wyvern_roost": [["wyvern", 1, 2]]},  # wave 16
				{"dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 3], ["wild_boar", 1, 2]], "bandit_cave": [["bandit", 2, 3], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 3], ["ghoul", 1, 2]], "swamp": [["drowner", 1, 2], ["giant_leech", 1, 2], ["toad", 1, 2]]},  # wave 17
				{"dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 3]], "grove": [["forest_spirit", 1, 3], ["wild_boar", 1, 3]], "bandit_cave": [["cave_troll", 1, 3], ["bandit", 1, 3]], "barrow": [["skeleton", 2, 3], ["wraith", 1, 2]], "swamp": [["drowner", 1, 3], ["bog_hag", 1, 2]], "wyvern_roost": [["wyvern", 1, 2]]},  # wave 18
				{"dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 2]], "grove": [["forest_spirit", 1, 3], ["wild_boar", 1, 2]], "bandit_cave": [["bandit", 2, 3], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 3], ["ghoul", 1, 2]], "swamp": [["drowner", 1, 2], ["toad", 1, 2]]},  # wave 19
				{"dire_den": [["wolf", 2, 3], ["dire_wolf", 1, 3]], "grove": [["forest_spirit", 1, 3], ["wild_boar", 1, 3]], "bandit_cave": [["cave_troll", 1, 3], ["bandit", 1, 3], ["bandit_archer", 1, 2]], "barrow": [["skeleton", 2, 3], ["wraith", 1, 3]], "swamp": [["drowner", 1, 3], ["giant_leech", 1, 2]], "wyvern_roost": [["wyvern", 1, 2]]},  # wave 20
			],
			"after_wake": {
				"nest": [
					[["wyvern", 1, 2]],
					[],
					[["wyvern", 1, 2]],
					[],
					[["wyvern", 1, 3]],
					[],
					[["wyvern", 2, 3]],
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


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(88))
	# The first two entries take the farthest spots and become the bosses' lairs.
	var dens := kit.place_dens([
		{"kind": "wyvern", "lair": "wyvern_roost", "spawn_interval": 97.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "swamp", "lair": "swamp_lair", "spawn_interval": 44.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 44.0,
			"max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "enemies": ["bandit", "bandit_archer", "cave_troll"], "spawn_interval": 49.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "graveyard", "name": "King's Barrow", "lair": "graveyard", "enemies": ["skeleton", "ghoul", "wraith"],
			"spawn_interval": 49.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "name": "Sacred Grove", "lair": "sacred_grove", "spawn_interval": 49.0, "max_alive": 1, "min_level": 1, "max_level": 1},
	], {"min_from_castle": kit.u(110), "min_from_dens": kit.u(80), "first_spawn": 10.0, "path_width": kit.u(22)})
	kit.farthest_to_first(2)

	kit.random_roads([3, 4])
	kit.random_patches([5, 8])
	# A river on one side of the castle (bridges on the roads and lair paths).
	var side := 1.0 if kit.rng.randf() < 0.5 else -1.0
	var bend := kit.rng.randf_range(-kit.u(15), kit.u(15))
	var k := kit.length_scale
	var edge := kit.layout.size.y / 2.0 + kit.u(10)
	kit.river(PackedVector2Array([
		Vector2(side * kit.u(98) * k, -edge), Vector2(side * (kit.u(116) + bend) * k, -edge * 0.3),
		Vector2(side * (kit.u(102) - bend) * k, edge * 0.35), Vector2(side * kit.u(122) * k, edge),
	]), kit.u(14))
	# Barrows in clearings, groves deep in the woods: a wood on each side of every path in;
	# mud and pools around the swamps, crags around the roost.
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]:
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(50), kit.u(30), 22)
	for d: Dictionary in kit.layout.dens:
		var p: Vector2 = d["pos"]
		var away := p.normalized() if p != Vector2.ZERO else Vector2.RIGHT
		match str(d.get("lair", "")):
			"swamp_lair":
				kit.patch(p + away * kit.u(20), Vector2(kit.u(80), kit.u(60)), "mud")
				for i in 2:
					kit.add("pond", p + away.rotated(kit.rng.randf_range(-1.6, 1.6)) * kit.u(kit.rng.randf_range(40, 60)))
			"wyvern_roost":
				kit.cluster(p, kit.u(60), 8, ["cliff", "cliff", "rock"])
	kit.random_forests([6, 9], [kit.u(24), kit.u(46)])
	kit.scatter_obstacles("pond", [1, 2])
	kit.scatter_obstacles("ruins", [2, 4])
	kit.scatter_clusters("rock", [3, 5], [3, 5])
	kit.scatter("bush", 70)
	kit.scatter("flowers", 30)
