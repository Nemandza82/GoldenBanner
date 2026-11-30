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
		"objective": "Storm the Bandit Lord's hold and clear every lair",
		"victory_text": "The bridges are free and the Bandit Lord's band is broken.",
		"size": Vector2(3840, 2160), # L: 9600x5400 after the big-map work (Phase 2)
		"starting_gold": 800,
		"max_castle_level": 3,
		"guild_lv4": false,
		"boss": "bandit_lord_hold",
		"boss_den": {"lair_level": 2, "spawn_interval": 18.0, "max_alive": 1, "boss_level": 2}, # HP and levels: the replaced den x lair level
		# Hard: bandit gangs with archers, trolls and wyverns from both banks.
		"raids": {"first": 120.0, "interval": 120.0, "min": 5, "growth": 1.5, "level": 1, "level_growth": 0.6,
			"pack": ["bandit", "bandit_archer", "bandit", "wolf", "cave_troll", "bandit", "wyvern"], "size_cap": 16},
		"grace_period": 60.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 2,
		"buildings": Config.BUILD_ORDER.duplicate(), # everything
		"new": [
			{"icon": "res://assets/ui/portrait_bandit_lord.png", "caption": "BOSS", "text": "The Bandit Lord: flees when beaten, returns with his band"},
			{"icon": "res://assets/ui/icon_cave.png", "caption": "ENEMIES", "text": "Caves of bandits, archers and trolls beyond the rivers"},
			{"icon": "res://assets/ui/icon_wyvern_roost.png", "caption": "ENEMIES", "text": "Wyvern roosts on the cliffs"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	# The first entry takes the farthest spot and becomes the Bandit Lord's hold; the second (an
	# elite troll cave) the next farthest.
	kit.place_dens([
		{"kind": "bandit", "lair": "cave", "spawn_interval": 33.0, "max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "troll", "name": "Troll Cave", "lair": "cave", "lair_level": 2, "enemies": ["cave_troll", "bandit", "bandit"],
			"spawn_interval": 53.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "bandit", "name": "Archers' Cave", "lair": "cave", "enemies": ["bandit_archer", "bandit", "bandit_archer"],
			"spawn_interval": 33.0, "max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "bandit", "name": "Toll Cave", "lair": "cave", "enemies": ["bandit", "bandit", "cave_troll"], "spawn_interval": 45.0,
			"max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wyvern", "lair": "wyvern_roost", "spawn_interval": 80.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "spawn_interval": 25.0, "max_alive": 1, "min_level": 1, "max_level": 1},
	], {"min_from_castle": kit.u(115), "min_from_dens": kit.u(90), "first_spawn": 10.0, "path_width": kit.u(22)})
	kit.farthest_to_first(2)
	# Wyvern roosts sit on crags: cliffs and rocks around them (the clearing and path stay open).
	for d: Dictionary in kit.layout.dens:
		if str(d.get("lair", "")) == "wyvern_roost":
			kit.cluster(d["pos"], kit.u(60), 8, ["cliff", "cliff", "rock"])

	kit.random_roads([3, 4])
	kit.random_patches([4, 6])
	# Two rivers, one on each side of the castle, edge to edge with random bends: every road
	# and lair path that crosses them gets a stone bridge.
	var k := kit.length_scale
	var edge := kit.layout.size.y / 2.0 + kit.u(10)
	for side: float in [-1.0, 1.0]:
		var bend := kit.rng.randf_range(-kit.u(15), kit.u(15))
		var x := kit.rng.randf_range(kit.u(92), kit.u(108))
		kit.river(PackedVector2Array([
			Vector2(side * x * k, -edge), Vector2(side * (x + kit.u(18) + bend) * k, -edge * 0.3),
			Vector2(side * (x - bend) * k, edge * 0.35), Vector2(side * (x + kit.u(22)) * k, edge),
		]), kit.u(14))
	kit.random_forests([4, 6], [kit.u(24), kit.u(42)])
	kit.scatter_clusters("rock", [5, 7], [3, 6]) # rocky hills around the caves
	kit.scatter_obstacles("cliff", [1, 3])
	kit.scatter_obstacles("ruins", [1, 2])
	kit.scatter("bush", 55)
	kit.scatter("flowers", 30)
