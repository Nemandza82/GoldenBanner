extends RefCounted
## Map 5: Gallows Hill (Medium, M). Old graveyards in clearings of a bleak, dead wood:
## skeletons, ghouls and wraiths. Introduces the Wizard Tower and the Mage. Castle cap Lv3.


static func info() -> Dictionary:
	return {
		"name": "Gallows Hill",
		"description": ("The dead do not rest on Gallows Hill. Skeletons march from the old graveyards, "
			+ "ghouls hunt the wounded and wraiths hurl cold bolts. Raise a Wizard Tower: fire burns them all."),
		"objective": "Cleanse every graveyard",
		"victory_text": "The dead sleep again beneath Gallows Hill.",
		"size": Vector2(3488, 1952), # M (4800x2700 later)
		"starting_gold": 600,
		"max_castle_level": 3,
		"guild_lv4": false,
		"raids": {"first": 280.0, "interval": 160.0, "size": 4, "growth": 1, "level": 1, "level_growth": 0.6,
			"pack": ["skeleton", "ghoul", "skeleton", "wraith"], "size_cap": 10},
		"grace_period": 110.0,
		"den_growth_interval": 190.0,
		"den_growth_cap": 1,
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace", "guild_ranger", "temple", "wizard_tower"],
		"new": [
			{"icon": "res://assets/ui/icon_wizard_tower.png", "caption": "NEW HERO", "text": "Wizard Tower: Mages hurl fire that burns whole packs"},
			{"icon": "res://assets/ui/portrait_wraith.png", "caption": "NEW ENEMIES", "text": "Skeletons, ghouls and wraiths of the graveyards"},
		],
		"themes": ["autumn", "winter"],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(84))
	var dens := kit.place_dens([
		{"kind": "graveyard", "name": "Old Graveyard", "lair": "graveyard", "enemies": ["skeleton", "skeleton", "ghoul"],
			"spawn_interval": 20.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "graveyard", "name": "Gallows Graveyard", "lair": "graveyard",
			"enemies": ["skeleton", "ghoul", "wraith"], "spawn_interval": 20.0, "max_alive": 3, "min_level": 1, "max_level": 2},
		{"kind": "graveyard", "name": "Crypt of Whispers", "lair": "graveyard", "enemies": ["ghoul", "wraith", "skeleton"],
			"spawn_interval": 20.0, "max_alive": 2, "min_level": 1, "max_level": 2},
		{"kind": "graveyard", "name": "Hangman's Field", "lair": "graveyard", "enemies": ["skeleton", "skeleton", "wraith"],
			"spawn_interval": 22.0, "max_alive": 2, "min_level": 1, "max_level": 1},
	], {"min_from_castle": kit.u(125), "first_spawn": 10.0, "path_width": kit.u(22)})

	kit.random_roads([2, 3])
	kit.random_patches([3, 5])
	# Each graveyard lies in a clearing of a dead wood: woods on both sides of the path in (the clearing
	# and the path in stay open), with ruins and rocks nearby.
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]: # one wood on each side of the path in
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(46), kit.u(26), 18)
		kit.cluster(p, kit.u(70), 4, ["rock", "ruins"])
	kit.random_forests([3, 5], [kit.u(22), kit.u(40)])
	kit.scatter_obstacles("ruins", [2, 4])
	kit.scatter_obstacles("pond", [0, 1])
	kit.scatter_clusters("rock", [3, 5], [3, 5])
	kit.scatter("bush", 45)
	kit.scatter("flowers", 15)
