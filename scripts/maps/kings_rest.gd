extends RefCounted
## Map 8: King's Rest (finale, Hard, L). Every family of monsters (forest, cave, graveyard) and
## both bosses: their lairs replace the two dens farthest from the castle (map info "boss").
## Everything unlocked, guilds up to level 4. Mixed land: a river, woods and barrow clearings.


static func info() -> Dictionary:
	return {
		"name": "King's Rest",
		"description": ("The old kings' resting place is besieged from every side: the Wolf King's packs, "
			+ "the Bandit Lord's outlaws, the restless dead and the beasts of the groves. Both lords ride to war at once."),
		"objective": "Defeat the Wolf King and the Bandit Lord: destroy every lair",
		"victory_text": "Both lords have fallen. The old kingdom is free.",
		"size": Vector2(3840, 2160), # L: 9600x5400 after the big-map work (Phase 2)
		"starting_gold": 700,
		"max_castle_level": 3,
		"guild_lv4": true,
		"boss": ["wolf_king_den", "bandit_lord_hold"],
		"boss_den": {"lair_level": 2, "spawn_interval": 18.0, "max_alive": 2}, # HP and levels: the replaced den x lair level (and difficulty)
		# Finale: mixed raids from every family; the most lairs of the campaign.
		"raids": {"first": 330.0, "interval": 160.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.6,
			"pack": ["wolf", "bandit", "skeleton", "dire_wolf", "ghoul", "wild_boar", "cave_troll", "wraith"], "size_cap": 11},
		"grace_period": 130.0,
		"den_growth_interval": 200.0,
		"den_growth_cap": 2,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace", "guild_ranger", "temple", "wizard_tower"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "FINALE", "text": "Everything unlocked; guilds up to level 4 (+1 hero)"},
			{"icon": "res://assets/ui/portrait_wolf_king.png", "caption": "BOSS", "text": "The Wolf King, deep in the wilds"},
			{"icon": "res://assets/ui/portrait_bandit_lord.png", "caption": "BOSS", "text": "The Bandit Lord, in his hold"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(88))
	var dens := kit.place_dens([
		{"kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 22.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "spawn_interval": 24.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "graveyard", "name": "King's Barrow", "lair": "graveyard", "enemies": ["skeleton", "ghoul", "wraith"],
			"spawn_interval": 26.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Sacred Grove", "lair": "sacred_grove", "spawn_interval": 26.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "troll", "name": "Troll Cave", "lair": "cave", "enemies": ["cave_troll", "bandit"], "spawn_interval": 28.0,
			"max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "graveyard", "name": "Old Barrow", "lair": "graveyard", "enemies": ["skeleton", "skeleton", "ghoul"],
			"spawn_interval": 26.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 22.0, "max_alive": 2, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(120), "min_from_dens": kit.u(90), "first_spawn": 10.0, "path_width": kit.u(22)})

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
	# Barrows in clearings, groves deep in the woods: a wood behind every lair.
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]: # one wood on each side of the path in
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(50), kit.u(30), 22)
	kit.random_forests([6, 9], [kit.u(24), kit.u(46)])
	kit.scatter_obstacles("pond", [1, 2])
	kit.scatter_obstacles("ruins", [2, 4])
	kit.scatter_clusters("rock", [3, 5], [3, 5])
	kit.scatter("bush", 70)
	kit.scatter("flowers", 30)
