extends RefCounted
## Map 7: Stonebridge (Hard, L). The castle sits between two rivers; outlaws and trolls hold the
## caves on the far banks and the Bandit Lord rules them from his hold (the lair farthest from
## the castle, map info "boss"). Beaten halfway, he flees and comes back with his band.


static func info() -> Dictionary:
	return {
		"name": "Stonebridge",
		"description": ("The Bandit Lord taxes every crossing of the rivers. His bandits rob your heroes and "
			+ "his trolls smash your walls. Corner him in his hold, and expect him to come back."),
		"objective": "Storm the Bandit Lord's hold and clear every cave",
		"victory_text": "The bridges are free and the Bandit Lord's band is broken.",
		"size": Vector2(3840, 2160), # L: 9600x5400 after the big-map work (Phase 2)
		"starting_gold": 700,
		"max_castle_level": 3,
		"guild_lv4": false,
		"boss": "bandit_lord_hold",
		"boss_den": {"lair_level": 2, "spawn_interval": 18.0, "max_alive": 2}, # HP and levels: the replaced den x lair level (and difficulty)
		# Hard: bandit gangs with trolls that keep growing.
		"raids": {"first": 330.0, "interval": 160.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.6,
			"pack": ["bandit", "bandit", "cave_troll", "bandit"], "size_cap": 11},
		"grace_period": 130.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 2,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace", "guild_ranger", "temple", "wizard_tower"],
		"new": [
			{"icon": "res://assets/ui/portrait_bandit_lord.png", "caption": "BOSS", "text": "The Bandit Lord: flees when beaten, returns with his band"},
			{"icon": "res://assets/ui/portrait_cave_troll.png", "caption": "ENEMIES", "text": "Bandit caves and troll caves beyond the rivers"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	kit.place_dens([
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "enemies": ["bandit", "bandit"], "spawn_interval": 24.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "troll", "name": "Troll Cave", "lair": "cave", "enemies": ["cave_troll", "bandit"], "spawn_interval": 28.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "bandit", "name": "Robbers' Cave", "lair": "cave", "spawn_interval": 24.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "bandit", "name": "Toll Cave", "lair": "cave", "enemies": ["bandit", "bandit", "cave_troll"], "spawn_interval": 24.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "troll", "name": "Deep Cave", "lair": "cave", "enemies": ["cave_troll", "cave_troll", "bandit"], "spawn_interval": 30.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(130), "min_from_dens": kit.u(105), "first_spawn": 10.0, "path_width": kit.u(22)})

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
	kit.scatter_obstacles("ruins", [1, 2])
	kit.scatter("bush", 55)
	kit.scatter("flowers", 30)
