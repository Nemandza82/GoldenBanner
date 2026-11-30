extends RefCounted
## Map 5: Gallows Hill (Medium, M). Main family: old graveyards in clearings of a bleak, dead
## wood (skeletons, ghouls, wraiths); the Bone Abbot (mini-boss) holds the abbey farthest from
## the castle (map info "boss"). Secondary: a bog hag swamp and a raiding wolf den.
## Introduces the Wizard Tower (Mage) and the Knights' Hall (Knight). Castle cap Lv3.


static func info() -> Dictionary:
	return {
		"name": "Gallows Hill",
		# --- Quests ---
		"story": {"intro": "Three graveyards on the hill give the dead no rest. The abbey above them is a sealed ruin.",
			"outro": "The bells are silent. The dead of Gallows Hill rest at last."},
		"objectives": [
			{"id": "abbot", "kind": "kill", "target": "bone_abbot", "text": "Destroy the Bone Abbot", "hidden": true},
		],
		"lair_states": {"abbey": "sealed"},
		"events": [
			{"id": "sealed", "when": {"revealed": "abbey"}, "do": [{"say": "The abbey is sealed. The graves around it are not."}]},
			{"id": "hint", "when": {"time": {"at": 300}},
				"do": [{"say": "The dead shrug off steel: raise a Wizard Tower, and seek holy healers.", "style": "hint"}]},
			{"id": "rise", "when": {"lairs_destroyed": {"tag": "graveyard", "count": "all"}},
				"do": [{"fx": "bells"}, {"set_lair": {"id": "abbey", "state": "awake"}},
					{"spawn_boss": {"lair": "abbey", "boss_level": 2}},
					{"raid_now": {"from": "abbey", "size": 5, "warn": 5}}, {"objective": {"add": "abbot"}},
					{"say": "The abbey bells toll. The Bone Abbot rises!", "style": "banner"}]},
		],
		"description": ("The dead do not rest on Gallows Hill. The Bone Abbot raises skeletons from the old "
			+ "graveyards, ghouls hunt the wounded and wraiths hurl cold bolts, while bog hags curse from the "
			+ "marsh and wolves raid the town. Raise a Wizard Tower: fire burns them all."),
		"objective": "Destroy the three graveyards, then the Bone Abbot",
		"victory_text": "The Bone Abbot is dust and the dead sleep again beneath Gallows Hill.",
		"starting_gold": 800,
		"max_castle_level": 3,
		"guild_lv4": false,
		# Mini-boss: the farthest den becomes the Bone Abbot's abbey.
		"boss": "bone_abbot_abbey",
		"boss_den": {"spawn_interval": 24.0, "max_alive": 1, "boss_level": 2}, # HP and levels: the replaced den's
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
			"list": [
				{"graveyard_1": [["skeleton", 1, 1]], "graveyard_2": [["skeleton", 1, 1]]},  # wave 1
				{"graveyard_1": [["skeleton", 1, 1]], "graveyard_2": [["skeleton", 1, 1]], "graveyard_3": [["ghoul", 1, 1]]},  # wave 2
				{"graveyard_1": [["skeleton", 1, 1], ["ghoul", 1, 1]], "graveyard_2": [["skeleton", 1, 1], ["wraith", 1, 1]], "graveyard_3": [["wraith", 1, 1]], "hag_marsh": [["bog_hag", 1, 1]]},  # wave 3
				{"graveyard_1": [["skeleton", 1, 1], ["ghoul", 1, 1]], "graveyard_2": [["skeleton", 1, 1]], "graveyard_3": [["ghoul", 1, 1], ["skeleton", 1, 1]], "hag_marsh": [["ghoul", 1, 1]]},  # wave 4
				{"graveyard_1": [["skeleton", 2, 1]], "graveyard_2": [["skeleton", 2, 1]], "graveyard_3": [["ghoul", 1, 1], ["skeleton", 1, 1]], "hag_marsh": [["bog_hag", 1, 1]]},  # wave 5
				{"graveyard_1": [["skeleton", 2, 1], ["ghoul", 1, 1]], "graveyard_2": [["skeleton", 1, 1], ["wraith", 1, 1]], "graveyard_3": [["ghoul", 1, 1], ["wraith", 1, 1]], "hag_marsh": [["bog_hag", 1, 1], ["ghoul", 1, 1]]},  # wave 6
				{"graveyard_1": [["skeleton", 2, 2], ["ghoul", 1, 2]], "graveyard_2": [["skeleton", 2, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 1, 2], ["wraith", 1, 2], ["skeleton", 1, 2]], "hag_marsh": [["bog_hag", 1, 1], ["ghoul", 1, 1]], "say": "Night of the Dead!"},  # wave 7
				{"graveyard_1": [["skeleton", 1, 2], ["ghoul", 1, 1]], "graveyard_2": [["skeleton", 1, 2]], "graveyard_3": [["ghoul", 1, 2]], "hag_marsh": [["bog_hag", 1, 1]]},  # wave 8
				{"graveyard_1": [["skeleton", 2, 2]], "graveyard_2": [["skeleton", 2, 2], ["wraith", 1, 1]], "graveyard_3": [["ghoul", 1, 2], ["wraith", 1, 2]], "hag_marsh": [["bog_hag", 1, 1], ["ghoul", 1, 1]]},  # wave 9
				{"graveyard_1": [["skeleton", 2, 2], ["ghoul", 1, 2]], "graveyard_2": [["skeleton", 2, 2]], "graveyard_3": [["ghoul", 1, 2], ["skeleton", 1, 2]], "hag_marsh": [["bog_hag", 1, 1], ["ghoul", 1, 1]]},  # wave 10
				{"graveyard_1": [["skeleton", 2, 2], ["ghoul", 1, 2]], "graveyard_2": [["skeleton", 2, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 1, 2], ["skeleton", 1, 2]], "hag_marsh": [["bog_hag", 2, 1]]},  # wave 11
				{"graveyard_1": [["skeleton", 3, 2], ["ghoul", 1, 2]], "graveyard_2": [["skeleton", 2, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 1, 2], ["wraith", 1, 2], ["skeleton", 1, 2]], "hag_marsh": [["bog_hag", 2, 1], ["ghoul", 1, 1]]},  # wave 12
				{"graveyard_1": [["skeleton", 2, 2], ["ghoul", 1, 2]], "graveyard_2": [["skeleton", 2, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 1, 2], ["wraith", 1, 2]], "hag_marsh": [["bog_hag", 2, 1]]},  # wave 13
				{"graveyard_1": [["skeleton", 3, 2], ["ghoul", 1, 2]], "graveyard_2": [["skeleton", 2, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 1, 2], ["wraith", 1, 2], ["skeleton", 1, 2]], "hag_marsh": [["bog_hag", 2, 1], ["ghoul", 1, 1]]},  # wave 14
			],
			"after_wake": {
				"abbey": [
					[["skeleton", 3, 2], ["ghoul", 1, 2]],
					[["skeleton", 2, 2], ["wraith", 1, 2]],
					[["skeleton", 2, 2], ["ghoul", 1, 2]],
					[["skeleton", 2, 3], ["wraith", 1, 2]],
					[["skeleton", 3, 3], ["ghoul", 1, 2], ["wraith", 1, 2]],
				],
			},
		},
		"grace_period": 60.0,
		# Cumulative unlocks: maps 1-4 + Wizard Tower and Knights' Hall (castle Lv3).
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace",
			"guild_berserker", "wizard_tower", "guild_knight"],
		"new": [
			{"icon": "res://assets/ui/icon_wizard_tower.png", "caption": "NEW HERO", "text": "Wizard Tower: Mages hurl fire that burns whole packs", "about": ["wizard_tower", "mage"]},
			{"icon": "res://assets/ui/portrait_knight.png", "caption": "NEW HERO", "text": "Knights' Hall: armored Knights hold the line", "about": ["guild_knight", "knight"]},
			{"icon": "res://assets/ui/icon_bone_abbot_abbey.png", "caption": "MINI-BOSS", "text": "The Bone Abbot: raises the dead as he weakens", "about": ["bone_abbot"]},
			{"icon": "res://assets/ui/portrait_wraith.png", "caption": "NEW ENEMIES", "text": "Skeletons, ghouls and wraiths; bog hags curse and heal", "about": ["skeleton", "ghoul", "wraith", "bog_hag"]},
		],
		"themes": ["autumn", "winter"],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(84))
	# The first entry takes the farthest spot and becomes the Bone Abbot's abbey.
	var dens := kit.place_dens([
		{"kind": "graveyard", "lair": "graveyard", "spawn_interval": 29.0, "max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "graveyard", "name": "Old Graveyard", "lair": "graveyard", "enemies": ["skeleton", "skeleton", "ghoul"],
			"spawn_interval": 26.0, "max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "graveyard", "name": "Crypt of Whispers", "lair": "graveyard", "enemies": ["ghoul", "wraith", "skeleton"],
			"spawn_interval": 26.0, "max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "swamp", "name": "Hag's Marsh", "lair": "swamp_lair", "enemies": ["bog_hag", "ghoul", "bog_hag"],
			"spawn_interval": 31.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wolf", "spawn_interval": 19.0, "max_alive": 2, "min_level": 1, "max_level": 2},
	], {"min_from_castle": kit.u(120), "min_from_dens": kit.u(85), "first_spawn": 10.0, "path_width": kit.u(22)})
	kit.farthest_to_first(1)

	kit.random_roads([2, 3])
	kit.random_patches([3, 5])
	# Each lair lies in a clearing of a dead wood: woods on both sides of the path in (the
	# clearing and the path stay open), with ruins and rocks nearby; the marsh gets mud and pools.
	for p in dens:
		var home := -p.normalized() if p != Vector2.ZERO else Vector2.LEFT # toward the castle
		for s: float in [-1.0, 1.0]:
			kit.forest(p + home.rotated(s * kit.rng.randf_range(0.9, 1.6)) * kit.u(46), kit.u(26), 18)
		kit.cluster(p, kit.u(70), 4, ["rock", "ruins"])
	_marsh(kit)
	kit.random_forests([3, 5], [kit.u(22), kit.u(40)])
	kit.scatter_obstacles("ruins", [2, 4])
	kit.scatter_obstacles("pond", [0, 1])
	kit.scatter_clusters("rock", [3, 5], [3, 5])
	kit.scatter("bush", 45)
	kit.scatter("flowers", 15)


## Mud and pools around every swamp lair (behind it, away from the path in).
static func _marsh(kit: MapGen) -> void:
	for d: Dictionary in kit.layout.dens:
		if str(d.get("lair", "")) != "swamp_lair":
			continue
		var p: Vector2 = d["pos"]
		var away := p.normalized() if p != Vector2.ZERO else Vector2.RIGHT
		kit.patch(p + away * kit.u(20), Vector2(kit.u(80), kit.u(60)), "mud")
		for i in 3:
			kit.add("pond", p + away.rotated(kit.rng.randf_range(-1.6, 1.6)) * kit.u(kit.rng.randf_range(40, 60)))
