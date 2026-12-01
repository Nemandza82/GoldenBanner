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
					{"spawn_boss": {"lair": "abbey"}},
					{"objective": {"add": "abbot"}},
					{"say": "The abbey bells toll. The Bone Abbot rises!", "style": "banner"}]},
		],
		"description": ("The dead do not rest on Gallows Hill. The Bone Abbot raises skeletons from the old "
			+ "graveyards, ghouls hunt the wounded and wraiths hurl cold bolts, while bog hags curse from the "
			+ "marsh. Raise a Wizard Tower: fire burns them all."),
		"objective": "Destroy the three graveyards, then the Bone Abbot",
		"victory_text": "The Bone Abbot is dust and the dead sleep again beneath Gallows Hill.",
		"max_castle_level": 3,
		"guild_lv4": false,
		# Mini-boss: the farthest den becomes the Bone Abbot's abbey.
		"boss": "bone_abbot_abbey",
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 60.0, "interval": 90.0, "repeat_level_every": 2,
			# Curve rule (docs/WAVE-TABLES.md, Config.WAVE_CURVE; tools/check_maps.gd checks it).
			"curve": "medium", "minutes": 33.0, "peaks": [8], "breathers": [9],
			"list": [
				{"graveyard_1": [["skeleton", 1, 1]], "graveyard_2": [["skeleton", 1, 1]]},  # wave 1
				{"graveyard_1": [["skeleton", 2, 1]], "graveyard_2": [["skeleton", 2, 1]]},  # wave 2
				{"graveyard_1": [["skeleton", 2, 1]], "graveyard_2": [["skeleton", 2, 1]], "graveyard_3": [["ghoul", 2, 1]]},  # wave 3
				{"graveyard_1": [["skeleton", 2, 1], ["ghoul", 1, 1]], "graveyard_2": [["skeleton", 2, 1], ["wraith", 1, 1]], "graveyard_3": [["wraith", 1, 1]], "hag_marsh": [["bog_hag", 1, 1]]},  # wave 4
				{"graveyard_1": [["skeleton", 2, 1], ["ghoul", 1, 1]], "graveyard_2": [["skeleton", 3, 1]], "graveyard_3": [["ghoul", 1, 1], ["skeleton", 1, 1]], "hag_marsh": [["ghoul", 2, 1]]},  # wave 5
				{"graveyard_1": [["skeleton", 4, 1]], "graveyard_2": [["skeleton", 4, 1]], "graveyard_3": [["ghoul", 1, 1], ["skeleton", 2, 1]], "hag_marsh": [["bog_hag", 1, 1]]},  # wave 6
				{"graveyard_1": [["skeleton", 2, 1], ["ghoul", 1, 1]], "graveyard_2": [["skeleton", 3, 1], ["wraith", 1, 1]], "graveyard_3": [["ghoul", 3, 1], ["wraith", 1, 1]], "hag_marsh": [["bog_hag", 1, 1], ["ghoul", 3, 1]]},  # wave 7
				{"graveyard_1": [["skeleton", 2, 2], ["ghoul", 2, 2]], "graveyard_2": [["skeleton", 4, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 2, 2], ["wraith", 1, 2], ["skeleton", 1, 2]], "hag_marsh": [["bog_hag", 1, 1], ["ghoul", 5, 1]], "say": "Night of the Dead!"},  # wave 8
				{"graveyard_1": [["skeleton", 2, 2], ["ghoul", 2, 1]], "graveyard_2": [["skeleton", 4, 2]], "graveyard_3": [["ghoul", 4, 2]], "hag_marsh": [["bog_hag", 1, 1]]},  # wave 9
				{"graveyard_1": [["skeleton", 4, 2]], "graveyard_2": [["skeleton", 2, 2], ["wraith", 2, 2]], "graveyard_3": [["ghoul", 2, 2], ["wraith", 2, 2]], "hag_marsh": [["bog_hag", 2, 2], ["ghoul", 3, 2]]},  # wave 10
				{"graveyard_1": [["skeleton", 2, 2], ["ghoul", 2, 2]], "graveyard_2": [["skeleton", 5, 2]], "graveyard_3": [["ghoul", 3, 2], ["skeleton", 2, 2]], "hag_marsh": [["bog_hag", 1, 1], ["ghoul", 5, 1]]},  # wave 11
				{"graveyard_1": [["skeleton", 3, 2], ["ghoul", 3, 2]], "graveyard_2": [["skeleton", 6, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 4, 2], ["skeleton", 3, 2]], "hag_marsh": [["bog_hag", 2, 1]]},  # wave 12
				{"graveyard_1": [["skeleton", 3, 2], ["ghoul", 3, 2]], "graveyard_2": [["skeleton", 5, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 2, 2], ["wraith", 1, 2], ["skeleton", 3, 2]], "hag_marsh": [["bog_hag", 2, 1], ["ghoul", 5, 1]]},  # wave 13
				{"graveyard_1": [["skeleton", 4, 2], ["ghoul", 5, 2]], "graveyard_2": [["skeleton", 6, 2], ["wraith", 2, 2]], "graveyard_3": [["ghoul", 6, 2], ["wraith", 1, 2]], "hag_marsh": [["bog_hag", 2, 1]]},  # wave 14
				{"graveyard_1": [["skeleton", 4, 2], ["ghoul", 4, 2]], "graveyard_2": [["skeleton", 5, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 3, 2], ["wraith", 1, 2], ["skeleton", 4, 2]], "hag_marsh": [["bog_hag", 2, 1], ["ghoul", 6, 1]]},  # wave 15
				{"graveyard_1": [["skeleton", 5, 2], ["ghoul", 6, 2]], "graveyard_2": [["skeleton", 6, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 6, 2], ["skeleton", 5, 2]], "hag_marsh": [["bog_hag", 2, 1]]},  # wave 16
				{"graveyard_1": [["skeleton", 5, 2], ["ghoul", 4, 2]], "graveyard_2": [["skeleton", 6, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 5, 2], ["wraith", 1, 2], ["skeleton", 4, 2]], "hag_marsh": [["bog_hag", 2, 1], ["ghoul", 6, 1]]},  # wave 17
				{"graveyard_1": [["skeleton", 5, 2], ["ghoul", 6, 2]], "graveyard_2": [["skeleton", 6, 3], ["wraith", 3, 2]], "graveyard_3": [["ghoul", 6, 3], ["wraith", 3, 2]], "hag_marsh": [["bog_hag", 3, 3]]},  # wave 18
				{"graveyard_1": [["skeleton", 6, 2], ["ghoul", 6, 2]], "graveyard_2": [["skeleton", 6, 2], ["wraith", 1, 2]], "graveyard_3": [["ghoul", 5, 2], ["wraith", 1, 2], ["skeleton", 6, 2]], "hag_marsh": [["bog_hag", 2, 1], ["ghoul", 6, 1]]},  # wave 19
				{"graveyard_1": [["skeleton", 6, 3], ["ghoul", 6, 2]], "graveyard_2": [["skeleton", 6, 3], ["wraith", 3, 3]], "graveyard_3": [["ghoul", 5, 3], ["skeleton", 6, 2]], "hag_marsh": [["bog_hag", 3, 3]]},  # wave 20
				{"graveyard_1": [["skeleton", 6, 2], ["ghoul", 6, 2]], "graveyard_2": [["skeleton", 6, 2], ["wraith", 3, 2]], "graveyard_3": [["ghoul", 5, 2], ["wraith", 3, 2], ["skeleton", 6, 2]], "hag_marsh": [["bog_hag", 3, 1], ["ghoul", 6, 1]]},  # wave 21
				{"graveyard_1": [["skeleton", 5, 4], ["ghoul", 6, 3]], "graveyard_2": [["skeleton", 6, 4], ["wraith", 3, 4]], "graveyard_3": [["ghoul", 6, 4], ["wraith", 3, 4]], "hag_marsh": [["bog_hag", 3, 4]]},  # wave 22
				{"graveyard_1": [["skeleton", 6, 2], ["ghoul", 6, 2]], "graveyard_2": [["skeleton", 6, 2], ["wraith", 3, 2]], "graveyard_3": [["ghoul", 6, 2], ["wraith", 3, 2], ["skeleton", 6, 2]], "hag_marsh": [["bog_hag", 3, 3], ["ghoul", 6, 2]]},  # wave 23
			],
			"after_wake": {
				"abbey": [
					[["skeleton", 4, 3], ["ghoul", 4, 2]],
					[["skeleton", 4, 3], ["wraith", 2, 2]],
					[["skeleton", 4, 2], ["ghoul", 3, 2]],
					[["skeleton", 4, 4], ["wraith", 2, 3]],
					[["skeleton", 4, 4], ["ghoul", 4, 3], ["wraith", 2, 3]],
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
