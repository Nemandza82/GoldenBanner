extends RefCounted
## Map 1: Green Valley (tutorial). Two dens hidden in random corners; random forests, ponds
## and roads. Teaches: build a guild, recruit, explore with a flag, place bounties.
## Port of the prototype's GreenValley (its goblin dens spawn wolves until goblins have art).


static func info() -> Dictionary:
	return {
		"name": "Green Valley",
		"description": ("Your first castle stands in a quiet valley, but wolves are raiding from two dens "
			+ "hidden in the wilds. Plant an Explore flag to send heroes scouting, then put a bounty on "
			+ "each den you find."),
		"objective": "Find and destroy the wolf dens",
		"victory_text": "The valley is safe. Word of your kingdom spreads...",
		"size": Vector2(2752, 1536), # medium: room to explore from the first map
		"starting_gold": 450,
		"max_castle_level": 2,
		# Wolf packs raiding the town (see Kingdom._update_raids).
		"raids": {"first": 300.0, "interval": 195.0, "size": 3, "growth": 1, "level": 1, "level_growth": 0.4, "pack": ["wolf"], "size_cap": 7},
		# A gentle first map: long peace and slow-growing dens; enough gold for a guild and two
		# recruits right away (no free heroes; later maps may grant some, e.g. after a rescue).
		"grace_period": 90.0,
		"den_growth_interval": 180.0,
		"den_growth_cap": 1,
		# Campaign unlocks: what can be built here, and what the intro card introduces.
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith"],
		"new": [
			{"icon": "res://assets/buildings/guild_warrior.png", "caption": "BUILD", "text": "Warriors' Guild and Tavern: recruit Warriors and Rogues"},
			{"icon": "res://assets/buildings/blacksmith.png", "caption": "BUILD", "text": "Guard Tower and Blacksmith: defense and gear"},
			{"icon": "res://assets/ui/bounty_flag.png", "caption": "NEW", "text": "Explore flags find hidden dens; bounties send heroes in"},
			{"icon": "res://assets/ui/portrait_wolf.png", "caption": "NEW ENEMY", "text": "Wolf"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(78)) # castle and build area
	kit.place_dens([
		{"kind": "goblin", "spawn_interval": 16.0, "max_alive": 3, "max_hp": 700.0},
		{"kind": "goblin", "spawn_interval": 16.0, "max_alive": 3, "max_hp": 700.0},
	], {"min_from_castle": kit.u(110), "first_spawn": 12.0})

	kit.random_roads([2, 3])
	kit.random_patches([3, 5])
	kit.random_forests([3, 5], [kit.u(22), kit.u(42)])
	kit.scatter_obstacles("pond", [0, 2])
	kit.scatter_obstacles("ruins", [0, 1])
	kit.scatter_clusters("rock", [2, 3], [3, 5])
	kit.scatter("bush", 40)
	kit.scatter("flowers", 45)
