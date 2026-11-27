extends RefCounted
## Map 1: Green Valley (tutorial). Two dens hidden in random corners; random forests, ponds
## and roads. Teaches: build a guild, recruit, explore with a flag, place bounties.
## Port of the prototype's GreenValley (its goblin dens spawn wolves until goblins have art).


static func info() -> Dictionary:
	return {
		"name": "Green Valley",
		"description": ("Your first castle stands in a quiet valley, but monsters are raiding from somewhere "
			+ "in the wilds. Find their dens and drive them out."),
		"objective": "Find and destroy the dens",
		"victory_text": "The valley is safe. Word of your kingdom spreads...",
		"starting_gold": 350,
		"max_building_level": 1,
		# A gentle first map: long peace, slow-growing dens, two warriors at the castle.
		"grace_period": 90.0,
		"den_growth_interval": 180.0,
		"den_growth_cap": 1,
		"starting_heroes": {"warrior": 2},
		# Campaign unlocks: what can be built here, and what the intro card introduces.
		"buildings": ["guild_warrior"],
		"new": [
			{"icon": "res://assets/buildings/guild_warrior.png", "caption": "NEW BUILDING", "text": "Warriors' Guild: recruit Warriors"},
			{"icon": "res://assets/ui/bounty_flag.png", "caption": "NEW", "text": "Bounties and explore flags"},
			{"icon": "res://assets/ui/portrait_wolf.png", "caption": "NEW ENEMY", "text": "Wolf"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(78)) # castle and build area
	kit.place_dens([
		{"kind": "goblin", "spawn_interval": 18.0, "max_alive": 2, "max_hp": 250.0},
		{"kind": "goblin", "spawn_interval": 18.0, "max_alive": 2, "max_hp": 250.0},
	], {"min_from_castle": kit.u(110), "first_spawn": 12.0})

	kit.random_roads([2, 3])
	kit.random_patches([3, 5])
	kit.random_forests([3, 5], [kit.u(22), kit.u(42)])
	kit.scatter_obstacles("pond", [0, 2])
	kit.scatter_obstacles("ruins", [0, 1])
	kit.scatter_clusters("rock", [2, 3], [3, 5])
	kit.scatter("bush", 40)
	kit.scatter("flowers", 45)
