extends RefCounted
## Map 4: Troll Bridge (Medium, M). A great river crosses the land; main family: troll caves,
## plus a wyvern roost on the cliffs, a bandit cave and a wolf den (mixed raids, an elite cave
## in the farthest corner), with bridges where roads and lair paths cross the river.
## Introduces castle Lv3 (a second guild of each type) and the Berserker Lodge.


static func info() -> Dictionary:
	return {
		"name": "Troll Bridge",
		# --- Quests ---
		"story": {"intro": "Bertha's caravans are our only link to the east, and the road crosses the river. Trolls hold the crossings. Escort her caravans: put a guard bounty on each.",
			"outro": "Bertha's goods flow west again. The river road is yours."},
		"objectives": [
			{"id": "caravans", "kind": "caravan", "runs": 3, "need": 2, "max_lost": 1, "text": "Escort Bertha's caravans"},
		],
		"events": [
			{"id": "run1_warn", "when": {"time": {"at": 360}}, "do": [{"say": "Bertha's caravan reaches the {dir} road in a minute.", "style": "banner", "from": "caravan_in"}]},
			{"id": "run1", "when": {"time": {"at": 420}},
				"do": [{"caravan": {"run": 1, "routes": ["route_a", "route_b"], "reward": 120, "kingdom_gold": 300, "id": "caravan_1"}}, {"pause_raids": 60}]},
			{"id": "ambush1", "when": {"time": {"at": 480}},
				"do": [{"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "ambush_a", "behavior": "hunt:caravan"}}]},
			{"id": "run2_warn", "when": {"time": {"at": 960}}, "do": [{"say": "The second caravan is a minute out.", "style": "banner", "from": "caravan_in"}]},
			{"id": "run2", "when": {"time": {"at": 1020}},
				"do": [{"caravan": {"run": 2, "routes": ["route_a", "route_b"], "reward": 160, "kingdom_gold": 400, "id": "caravan_2"}}, {"pause_raids": 60}]},
			{"id": "ambush2", "when": {"time": {"at": 1090}},
				"do": [{"spawn": {"kind": "cave_troll", "count": 2, "level": 2, "at": "bridge_1", "behavior": "hunt:caravan"}},
					{"spawn": {"kind": "wyvern", "count": 1, "level": 2, "at": "edge", "behavior": "hunt:caravan"}},
					{"say": "Trolls climb out of the river!"}]},
			{"id": "run3_warn", "when": {"time": {"at": 1560}}, "do": [{"say": "The last caravan, Bertha's own, is a minute out.", "style": "banner", "from": "caravan_in"}]},
			{"id": "run3", "when": {"time": {"at": 1620}},
				"do": [{"caravan": {"run": 3, "routes": ["route_a", "route_b"], "reward": 200, "kingdom_gold": 500, "id": "caravan_3"}}, {"pause_raids": 60}]},
			{"id": "ambush3", "when": {"time": {"at": 1690}},
				"do": [{"spawn": {"kind": "cave_troll", "count": 1, "level": 3, "at": "bridge_2", "behavior": "hunt:caravan", "id": "old_troll",
						"elite": {"hp": 4.0, "damage": 1.5, "scale": 1.4, "name": "Old Troll"}}},
					{"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "ambush_b", "behavior": "hunt:caravan"}},
					{"say": "The Old Troll rises from the river!", "style": "banner"}]},
		],
		"description": ("Cave trolls hold the crossings of the great river, a wyvern nests on the cliffs above "
			+ "and bandits and wolves raid the land beyond the bridge. Bertha's caravans must cross: "
			+ "put a guard bounty on each and see them safely to the west edge."),
		"objective": "Escort Bertha's caravans across the river (3 runs, lose at most 1)",
		"victory_text": "The road east is open again.",
		"starting_gold": 850,
		"max_castle_level": 3,
		"guild_lv4": false,
		# Medium: mixed raids of bandits and wolves that grow slowly; trolls and wyverns join later.
		# Raid waves (scripts/wave_table.gd, docs/WAVE-TABLES.md): [kind, count, level] per lair per wave.
		"waves": {"first": 120.0, "interval": 120.0, "repeat_level_every": 2,
			"list": [
				{"troll_cave_1": [["bandit", 1, 1]], "troll_cave_2": [["bandit", 1, 1]], "bandit_cave": [["bandit", 1, 1]], "wolf_den": [["wolf", 1, 1]]},  # wave 1
				{"troll_cave_1": [["bandit", 1, 1]], "troll_cave_2": [["bandit", 1, 1]], "bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 2
				{"troll_cave_1": [["bandit", 2, 1]], "troll_cave_2": [["bandit", 1, 1]], "bandit_cave": [["bandit", 1, 1], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 3
				{"troll_cave_1": [["bandit", 2, 1]], "troll_cave_2": [["bandit", 2, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 2, 1]]},  # wave 4
				{"troll_cave_1": [["cave_troll", 1, 1]], "troll_cave_2": [["bandit", 2, 1]], "bandit_cave": [["bandit", 2, 1], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 3, 1]]},  # wave 5
				{"troll_cave_1": [["bandit", 2, 2]], "troll_cave_2": [["cave_troll", 1, 1]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 1]], "wolf_den": [["wolf", 2, 2]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 6
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 1, 1]], "troll_cave_2": [["bandit", 2, 2]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "wolf_den": [["wolf", 3, 2]]},  # wave 7
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 1, 2]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 1, 2]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "wolf_den": [["wolf", 3, 2]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 8
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 1, 2]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 1, 2]], "bandit_cave": [["bandit", 2, 2], ["bandit_archer", 1, 2]], "wolf_den": [["wolf", 3, 2]]},  # wave 9
				{"troll_cave_1": [["cave_troll", 1, 1], ["bandit", 2, 2]], "troll_cave_2": [["cave_troll", 1, 1], ["bandit", 2, 2]], "bandit_cave": [["bandit", 3, 2], ["bandit_archer", 1, 2]], "wolf_den": [["wolf", 3, 2]], "wyvern_roost": [["wyvern", 1, 1]]},  # wave 10
			],
		},
		"grace_period": 60.0,
		# Cumulative unlocks: maps 1-3 + Berserker Lodge (castle Lv3).
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace",
			"guild_berserker"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "NEW", "text": "Castle Lv3 Stronghold: a second guild of each type", "about": ["castle_lv3", "second_guild"]},
			{"icon": "res://assets/ui/portrait_berserker.png", "caption": "NEW HERO", "text": "Berserker Lodge: Berserkers grow fiercer when wounded", "about": ["guild_berserker", "berserker"]},
			{"icon": "res://assets/ui/portrait_cave_troll.png", "caption": "NEW ENEMY", "text": "Cave trolls: slow, tough, they smash buildings", "about": ["cave_troll"]},
			{"icon": "res://assets/ui/icon_wyvern_roost.png", "caption": "NEW ENEMY", "text": "Wyverns fly over walls and water", "about": ["wyvern"]},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(86))
	# Main family: troll caves (the first, elite one guards the farthest corner).
	# Secondary: a wyvern roost, a bandit cave and a wolf den.
	kit.place_dens([
		{"kind": "troll", "name": "Under the Bridge", "lair": "cave", "lair_level": 2, "enemies": ["bandit", "cave_troll", "bandit"],
			"spawn_interval": 34.0, "max_alive": 1, "max_hp": 500.0, "min_level": 1, "max_level": 1},
		{"kind": "troll", "name": "Troll Cave", "lair": "cave", "enemies": ["cave_troll", "bandit", "bandit"], "spawn_interval": 31.0,
			"max_alive": 1, "max_hp": 500.0, "min_level": 1, "max_level": 1},
		{"kind": "bandit", "name": "Bandit Cave", "lair": "cave", "enemies": ["bandit", "bandit_archer", "bandit"], "spawn_interval": 26.0,
			"max_alive": 1, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "spawn_interval": 22.0, "max_alive": 1, "min_level": 1, "max_level": 1},
		{"kind": "wyvern", "lair": "wyvern_roost", "spawn_interval": 70.0, "max_alive": 1, "min_level": 1, "max_level": 1},
	], {"min_from_castle": kit.u(120), "min_from_dens": kit.u(85), "first_spawn": 10.0, "path_width": kit.u(22)})
	kit.farthest_to_first(1)
	_cliffs_around(kit, "wyvern_roost")

	kit.random_roads([2, 4])
	kit.random_patches([4, 6])
	# The great river runs from edge to edge on one side of the castle, outside the build area,
	# with a random bend; paths to the lairs beyond it get bridges.
	var side := 1.0 if kit.rng.randf() < 0.5 else -1.0
	var bend := kit.rng.randf_range(-kit.u(15), kit.u(15))
	var k := kit.length_scale
	var edge := kit.layout.size.y / 2.0 + kit.u(10)
	kit.river(PackedVector2Array([
		Vector2(side * kit.u(95) * k, -edge), Vector2(side * (kit.u(118) + bend) * k, -edge * 0.3),
		Vector2(side * (kit.u(100) - bend) * k, edge * 0.35), Vector2(side * kit.u(125) * k, edge),
	]), kit.u(16))
	kit.random_forests([4, 6], [kit.u(24), kit.u(42)])
	kit.scatter_clusters("rock", [4, 6], [3, 6]) # rocky banks and hills by the caves
	kit.scatter_obstacles("ruins", [1, 2])
	kit.scatter("bush", 55)
	kit.scatter("flowers", 40)


## Cliffs and rocks around every lair of `lair` kind (wyvern roosts sit on crags), leaving the
## clearing and the path in open.
static func _cliffs_around(kit: MapGen, lair: String) -> void:
	for d: Dictionary in kit.layout.dens:
		if str(d.get("lair", "")) == lair:
			kit.cluster(d["pos"], kit.u(60), 8, ["cliff", "cliff", "rock"])
