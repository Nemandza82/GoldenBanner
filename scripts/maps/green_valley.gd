extends RefCounted
## Map 1: Green Valley (tutorial, Easy, S). Three wolf dens around the castle (layout:
## scripts/mapgen/campaign/green_valley.gd); dire wolves lead the packs. Teaches the basic loop:
## build a guild, recruit, explore with a flag, place bounties. Castle up to Lv2.


static func info() -> Dictionary:
	return {
		"name": "Green Valley",
		# --- Quests (scripts/scenario.gd, docs/CAMPAIGN-DESIGN.md) ---
		# Balance: sturdier dens so the tutorial lasts 10-15 min and sees 4-6 waves.
		"lair_hp_mult": 3.2,
		"story": {"intro": "My lord, wolves have bred in three dens around this valley, and dire wolves lead their packs. Raise a guild, hire heroes, and put bounties on what you want gone.",
			"outro": "The valley sleeps easy tonight. Word of your kingdom spreads."},
		"objectives": [
			{"id": "dens", "kind": "destroy_lairs", "tag": "wolf_den", "text": "Destroy the three wolf dens"},
			{"id": "queen", "kind": "kill", "target": "wolf_queen", "text": "Slay the Wolf Queen", "hidden": true},
		],
		"events": [
			{"id": "guild_hint", "when": {"time": {"at": 30}}, "if": {"missing_building": "guild_warrior"},
				"do": [{"say": "Build a Warriors' Guild to recruit heroes.", "style": "hint"}]},
			{"id": "wolf_hint", "when": {"seen": "wolf"},
				"do": [{"say": "Place a bounty on the wolf: heroes hunt for gold.", "style": "hint"}]},
			{"id": "den_seen", "when": {"any": [{"revealed": "wolf_den_a"}, {"revealed": "wolf_den_b"}, {"revealed": "wolf_den_c"}]},
				"do": [{"say": "A den! And an old chest by the road: the land rewards those who explore."}, {"reward": {"gold": 100}}]},
			# One den falls: the others answer (whichever are left).
			{"id": "revenge", "when": {"lairs_destroyed": {"tag": "wolf_den", "count": 1}},
				"do": [{"raid_now": {"from": "wolf_den", "size": 3, "warn": 10}},
					{"say": "The other dens howl for revenge!", "style": "banner"}]},
			# Finale: the last den falls and the Wolf Queen rises from its ruin (with its burst as her
			# pack) and marches on the town; she must die to win.
			{"id": "queen", "when": {"lairs_destroyed": {"tag": "wolf_den", "count": "all"}},
				"do": [{"spawn": {"kind": "wolf_queen", "count": 1, "level": 1, "at": "last_ruin", "behavior": "raid", "now": true, "id": "wolf_queen"}},
					{"objective": {"add": "queen"}},
					{"say": "The Wolf Queen rises from the ruins of her last den!", "style": "banner"}]},
		],
		"description": ("Your first castle stands in a quiet valley, but wolves raid it from three dens "
			+ "hidden in the wilds, and dire wolves lead their packs. Plant an Explore flag to send heroes scouting, then put a bounty on "
			+ "each den you find."),
		"objective": "Find and destroy the three wolf dens",
		"victory_text": "The valley is safe. Word of your kingdom spreads...",
		# A guild (200) and two recruits right away; no free heroes.
		# Castle up to Lv2 (user decision): the player sees upgrades already on the first map.
		"max_castle_level": 2,
		"guild_lv4": false,
		# Tutorial waves: wolves led by dire wolves (~1/3). Dire wolves count as weak here, so they
		# march in the normal waves, but not in the first two (1:00 and 2:30): those are pure wolves.
		# Raid waves (scripts/wave_table.gd): what each lair sends per wave, [kind, count, level];
		# past wave 7 the last one repeats, +1 level every 2 repeats.
		"waves": {"first": 60.0, "interval": 90.0, "repeat_level_every": 2,
			# Curve rule (docs/WAVE-TABLES.md, Config.WAVE_CURVE; tools/check_maps.gd checks it).
			"curve": "easy", "minutes": 15.0,
			"list": [
				{"wolf_den_a": [["wolf", 1, 1]], "wolf_den_b": [["wolf", 1, 1]], "wolf_den_c": [["wolf", 1, 1]]},  # wave 1
				{"wolf_den_a": [["wolf", 1, 1]], "wolf_den_b": [["wolf", 2, 1]], "wolf_den_c": [["wolf", 2, 1]]},  # wave 2
				{"wolf_den_a": [["wolf", 2, 1]], "wolf_den_b": [["wolf", 3, 1]], "wolf_den_c": [["wolf", 3, 1]]},  # wave 3
				{"wolf_den_a": [["wolf", 3, 1]], "wolf_den_b": [["wolf", 4, 1]], "wolf_den_c": [["wolf", 1, 1], ["dire_wolf", 1, 1]]},  # wave 4
				{"wolf_den_a": [["wolf", 4, 1]], "wolf_den_b": [["wolf", 2, 1], ["dire_wolf", 1, 1]], "wolf_den_c": [["wolf", 2, 1], ["dire_wolf", 1, 1]]},  # wave 5
				{"wolf_den_a": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "wolf_den_b": [["wolf", 4, 2]], "wolf_den_c": [["wolf", 2, 2], ["dire_wolf", 1, 2]]},  # wave 6
				{"wolf_den_a": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "wolf_den_b": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "wolf_den_c": [["wolf", 3, 2], ["dire_wolf", 1, 2]]},  # wave 7
				{"wolf_den_a": [["wolf", 3, 2], ["dire_wolf", 1, 2]], "wolf_den_b": [["wolf", 3, 2], ["dire_wolf", 1, 2]], "wolf_den_c": [["wolf", 3, 2], ["dire_wolf", 1, 2]]},  # wave 8
				{"wolf_den_a": [["wolf", 6, 2]], "wolf_den_b": [["wolf", 4, 2], ["dire_wolf", 1, 1]], "wolf_den_c": [["wolf", 4, 2], ["dire_wolf", 1, 1]]},  # wave 9
				{"wolf_den_a": [["wolf", 5, 2], ["dire_wolf", 1, 1]], "wolf_den_b": [["wolf", 6, 2]], "wolf_den_c": [["wolf", 5, 2], ["dire_wolf", 1, 2]]},  # wave 10
				{"wolf_den_a": [["wolf", 5, 2], ["dire_wolf", 1, 2]], "wolf_den_b": [["wolf", 5, 2], ["dire_wolf", 1, 2]], "wolf_den_c": [["wolf", 5, 2], ["dire_wolf", 1, 2]]},  # wave 11
			],
		},
		"grace_period": 60.0,
		# Campaign unlocks: what can be built here, and what the intro card introduces.
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "marketplace"],
		"new": [
			{"icon": "res://assets/buildings/guild_warrior.png", "caption": "BUILD", "text": "Warriors' Guild and Tavern: recruit Warriors and Rogues", "about": ["guild_warrior", "tavern", "warrior", "rogue"]},
			{"icon": "res://assets/buildings/blacksmith.png", "caption": "BUILD", "text": "Guard Tower and Blacksmith: defense and gear", "about": ["guard_tower", "blacksmith"]},
			{"icon": "res://assets/ui/icon_marketplace.png", "caption": "NEW BUILDING", "text": "Marketplace (castle Lv2): trade brings gold, heroes buy potions", "about": ["marketplace"]},
			{"icon": "res://assets/ui/bounty_flag.png", "caption": "NEW", "text": "Explore flags find hidden dens; bounties send heroes in", "about": ["explore_flags"]},
			{"icon": "res://assets/ui/portrait_wolf.png", "caption": "NEW ENEMY", "text": "Wolf", "about": ["wolf"]},
			{"icon": "res://assets/ui/portrait_dire_wolf.png", "caption": "NEW ENEMY", "text": "Dire wolves lead the packs", "about": ["dire_wolf"]},
		],
	}
