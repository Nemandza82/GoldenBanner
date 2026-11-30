extends RefCounted
## Map 1: Green Valley (tutorial, Easy, S). Two wolf dens hidden in random corners; random
## forests, ponds and roads. Teaches the basic loop: build a guild, recruit, explore with a
## flag, place bounties. Castle Lv1 (Keep): Warriors' Guild, Tavern, Guard Tower, Blacksmith.


static func info() -> Dictionary:
	return {
		"name": "Green Valley",
		# --- Quests (scripts/scenario.gd, docs/CAMPAIGN-DESIGN.md) ---
		# Balance: sturdier dens so the tutorial lasts 10-15 min and sees a raid or two.
		"lair_hp_mult": 3.2,
		"story": {"intro": "My lord, wolves have bred in two dens in this valley, and outlaws camp on the north meadow. Raise a guild, hire heroes, and put bounties on what you want gone.",
			"outro": "The valley sleeps easy tonight. Word of your kingdom spreads."},
		"objectives": [
			{"id": "dens", "kind": "destroy_lairs", "tag": "wolf_den|bandit_camp", "text": "Destroy the wolf dens and the bandit camp"},
		],
		"events": [
			{"id": "guild_hint", "when": {"time": {"at": 90}}, "if": {"missing_building": "guild_warrior"},
				"do": [{"say": "Build a Warriors' Guild to recruit heroes.", "style": "hint"}]},
			{"id": "wolf_hint", "when": {"seen": "wolf"},
				"do": [{"say": "Place a bounty on the wolf: heroes hunt for gold.", "style": "hint"}]},
			{"id": "archer_hint", "when": {"seen": "bandit_archer"},
				"do": [{"say": "Bandit archers shoot from the fog, but every shot gives them away: send your heroes at them.", "style": "hint"}]},
			{"id": "den_seen", "when": {"any": [{"revealed": "wolf_den_1"}, {"revealed": "wolf_den_2"}]},
				"do": [{"say": "A den! And an old chest by the road: the land rewards those who explore."}, {"reward": {"gold": 100}}]},
			{"id": "revenge", "when": {"lairs_destroyed": {"tag": "wolf_den", "count": 1}},
				"do": [{"raid_now": {"from": "wolf_den", "size": 3, "warn": 10}},
					{"say": "The other den howls for revenge!", "style": "banner"}]},
		],
		"description": ("Your first castle stands in a quiet valley, but wolves are raiding from two dens "
			+ "hidden in the wilds and outlaws camp on the north meadow. Plant an Explore flag to send heroes scouting, then put a bounty on "
			+ "each den you find."),
		"objective": "Find and destroy the wolf dens and the bandit camp",
		"victory_text": "The valley is safe. Word of your kingdom spreads...",
		"size": Vector2(2752, 1536), # S
		# A guild (200) and two recruits right away; no free heroes.
		"starting_gold": 450,
		"max_castle_level": 1,
		"guild_lv4": false,
		# Tutorial waves: wolves; bandits join from 4:00; bandit archers are the medium tier here
		# (from 8:00, one per medium wave, at most 2).
		"raids": {"first": 120.0, "interval": 120.0, "min": 3, "growth": 1, "level": 1, "level_growth": 0.4,
			"pack": ["wolf", "wolf", "bandit"], "size_cap": 8, "kind_after": {"bandit": 240.0},
			"tier_of": {"bandit_archer": "medium"}, "tiers": {"medium": {"per_wave": 1, "grow_waves": 2, "cap": 2}}},
		"grace_period": 60.0,
		"den_growth_interval": 180.0,
		"den_growth_cap": 1,
		# Campaign unlocks: what can be built here, and what the intro card introduces.
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith"],
		"new": [
			{"icon": "res://assets/buildings/guild_warrior.png", "caption": "BUILD", "text": "Warriors' Guild and Tavern: recruit Warriors and Rogues"},
			{"icon": "res://assets/buildings/blacksmith.png", "caption": "BUILD", "text": "Guard Tower and Blacksmith: defense and gear"},
			{"icon": "res://assets/ui/bounty_flag.png", "caption": "NEW", "text": "Explore flags find hidden dens; bounties send heroes in"},
			{"icon": "res://assets/ui/portrait_wolf.png", "caption": "NEW ENEMY", "text": "Wolf"},
			{"icon": "res://assets/ui/portrait_bandit.png", "caption": "NEW ENEMIES", "text": "Bandits steal gold; bandit archers shoot from afar"},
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
