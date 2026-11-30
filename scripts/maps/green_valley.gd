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
		],
		"events": [
			{"id": "guild_hint", "when": {"time": {"at": 90}}, "if": {"missing_building": "guild_warrior"},
				"do": [{"say": "Build a Warriors' Guild to recruit heroes.", "style": "hint"}]},
			{"id": "wolf_hint", "when": {"seen": "wolf"},
				"do": [{"say": "Place a bounty on the wolf: heroes hunt for gold.", "style": "hint"}]},
			{"id": "den_seen", "when": {"any": [{"revealed": "wolf_den_a"}, {"revealed": "wolf_den_b"}, {"revealed": "wolf_den_c"}]},
				"do": [{"say": "A den! And an old chest by the road: the land rewards those who explore."}, {"reward": {"gold": 100}}]},
			# One den falls: the others answer (whichever are left).
			{"id": "revenge", "when": {"lairs_destroyed": {"tag": "wolf_den", "count": 1}},
				"do": [{"raid_now": {"from": "wolf_den", "size": 3, "warn": 10}},
					{"say": "The other dens howl for revenge!", "style": "banner"}]},
			# (Room for a finale "when 2 dens fall", e.g. a Pack Leader: not decided yet.)
		],
		"description": ("Your first castle stands in a quiet valley, but wolves raid it from three dens "
			+ "hidden in the wilds, and dire wolves lead their packs. Plant an Explore flag to send heroes scouting, then put a bounty on "
			+ "each den you find."),
		"objective": "Find and destroy the three wolf dens",
		"victory_text": "The valley is safe. Word of your kingdom spreads...",
		# A guild (200) and two recruits right away; no free heroes.
		"starting_gold": 550,
		# Castle up to Lv2 (user decision): the player sees upgrades already on the first map.
		"max_castle_level": 2,
		"guild_lv4": false,
		# Tutorial waves: wolves led by dire wolves (~1/3). Dire wolves count as weak here, so they
		# march in the normal waves, but only from 3:00: the first wave (2:00) is pure wolves.
		# Raid waves (scripts/wave_table.gd): what each lair sends per wave, [kind, count, level];
		# past wave 7 the last one repeats, +1 level every 2 repeats.
		"waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
			"list": [
				{"wolf_den_a": [["wolf", 2, 1]], "wolf_den_b": [["wolf", 2, 1]], "wolf_den_c": [["wolf", 1, 1]]},  # wave 1
				{"wolf_den_a": [["wolf", 2, 1]], "wolf_den_b": [["wolf", 2, 1]], "wolf_den_c": [["wolf", 2, 1]]},  # wave 2
				{"wolf_den_a": [["wolf", 2, 1]], "wolf_den_b": [["wolf", 2, 1]], "wolf_den_c": [["wolf", 2, 1], ["dire_wolf", 1, 1]]},  # wave 3
				{"wolf_den_a": [["wolf", 2, 2]], "wolf_den_b": [["wolf", 2, 2], ["dire_wolf", 1, 1]], "wolf_den_c": [["wolf", 2, 2], ["dire_wolf", 1, 1]]},  # wave 4
				{"wolf_den_a": [["wolf", 3, 2], ["dire_wolf", 1, 1]], "wolf_den_b": [["wolf", 2, 2]], "wolf_den_c": [["wolf", 2, 2], ["dire_wolf", 1, 2]]},  # wave 5
				{"wolf_den_a": [["wolf", 3, 2], ["dire_wolf", 1, 2]], "wolf_den_b": [["wolf", 2, 2], ["dire_wolf", 1, 2]], "wolf_den_c": [["wolf", 2, 2], ["dire_wolf", 1, 2]]},  # wave 6
				{"wolf_den_a": [["wolf", 3, 3], ["dire_wolf", 1, 2]], "wolf_den_b": [["wolf", 3, 3], ["dire_wolf", 1, 2]], "wolf_den_c": [["wolf", 2, 3], ["dire_wolf", 1, 2]]},  # wave 7
			]},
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


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(78)) # castle and build area
	kit.place_dens([
		{"kind": "wolf", "spawn_interval": 16.0, "max_alive": 3, "max_hp": 700.0},
		{"kind": "wolf", "spawn_interval": 16.0, "max_alive": 3, "max_hp": 700.0},
	], {"min_from_castle": kit.u(110), "first_spawn": 12.0})

	kit.random_roads([2, 3])
	kit.random_patches([3, 5])
	kit.random_forests([3, 5], [kit.u(22), kit.u(42)])
	kit.scatter_obstacles("pond", [0, 2])
	kit.scatter_obstacles("ruins", [0, 1])
	kit.scatter_clusters("rock", [2, 3], [3, 5])
	kit.scatter("bush", 40)
	kit.scatter("flowers", 45)
