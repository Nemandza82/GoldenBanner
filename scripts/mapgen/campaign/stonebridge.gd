extends RefCounted
## Layout of campaign map 7, Stonebridge (docs/CAMPAIGN-DESIGN.md): L zone template. Two rivers
## part the land into three bands; five bridges cross them. The three Toll Caves each hold a
## bridge of the first river (bridge_1..3, the cave right by its bridge); the Bandit Lord's hold
## sits at the far end of the east band (sealed while he lives: lair flag, map info); wyverns
## nest on the cliffs of the north-east.
## Tags: toll_cave (3), lord_hold, bandit_cave, troll_cave, wyvern_roost, wolf_den.
## Markers: bridge_1..5, toll_cave_1..3 (cave i holds bridge_i), "hold".


static func _den(zone: String, lair: String, extra: Dictionary) -> Dictionary:
	var d := {"lair": lair, "zone": zone, "min_level": 1, "max_level": 2, "max_alive": 1, "lair_level": 1}
	d.merge(extra, true)
	return d


static func template() -> Dictionary:
	return {
		"name": "Stonebridge",
		"sizes": ["XL"],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		"rivers": [[["start", "w_n", "w_s"], ["m_n", "m_c", "m_s"]], [["m_n", "m_c", "m_s"], ["e_n", "e_s", "hold"]]],
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.4, "at": [-0.38, 0.0]},
			{"id": "w_n", "type": "wild", "tier": 1, "biome": "meadow", "size": 1.0, "lairs": [0, 0], "at": [-0.3, -0.33]},
			{"id": "w_s", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "at": [-0.3, 0.33]},
			{"id": "m_n", "type": "wild", "tier": 1, "biome": "mountain", "size": 1.0, "lairs": [0, 0], "at": [0.0, -0.3]},
			{"id": "m_c", "type": "wild", "tier": 1, "biome": "meadow", "size": 1.0, "lairs": [0, 0], "at": [0.02, 0.02]},
			{"id": "m_s", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "at": [0.0, 0.33]},
			{"id": "e_n", "type": "wild", "tier": 2, "biome": "mountain", "size": 1.0, "lairs": [0, 0], "at": [0.3, -0.3]},
			{"id": "e_s", "type": "wild", "tier": 2, "biome": "mountain", "size": 1.0, "lairs": [0, 0], "at": [0.3, 0.32]},
			{"id": "hold", "type": "boss", "tier": 2, "biome": "mountain", "size": 1.1, "lairs": [0, 0], "at": [0.42, 0.0]},
		],
		"links": [
			{"a": "start", "b": "w_n", "gate": "open"},
			{"a": "start", "b": "w_s", "gate": "open"},
			{"a": "w_n", "b": "m_n", "gate": "bridge"},
			{"a": "start", "b": "m_c", "gate": "bridge"},
			{"a": "w_s", "b": "m_s", "gate": "bridge"},
			{"a": "m_n", "b": "m_c", "gate": "open"},
			{"a": "m_c", "b": "m_s", "gate": "open"},
			{"a": "m_n", "b": "e_n", "gate": "bridge"},
			{"a": "m_s", "b": "e_s", "gate": "bridge"},
			{"a": "e_n", "b": "hold", "gate": "open"},
			{"a": "e_s", "b": "hold", "gate": "open"},
		],
		"must": [
			_den("m_n", "cave", {"name": "Toll Cave", "enemies": ["bandit", "bandit", "bandit_archer"], "spawn_interval": 45.0,
				"tag": "toll_cave", "near": "gate"}),
			_den("m_c", "cave", {"name": "Toll Cave", "enemies": ["bandit", "bandit", "bandit_archer"], "spawn_interval": 45.0,
				"tag": "toll_cave", "near": "gate"}),
			_den("m_s", "cave", {"name": "Toll Cave", "enemies": ["bandit", "bandit", "bandit_archer"], "spawn_interval": 45.0,
				"tag": "toll_cave", "near": "gate"}),
			_den("e_s", "troll_cave", {"lair_level": 2, "spawn_interval": 36.0, "tag": "troll_cave"}),
			_den("m_s", "cave", {"name": "Archers' Cave", "enemies": ["bandit_archer", "bandit", "bandit_archer"], "spawn_interval": 36.0,
				"tag": "bandit_cave"}),
			_den("e_n", "wyvern_roost", {"spawn_interval": 80.0, "max_level": 1, "tag": "wyvern_roost"}),
			_den("w_s", "lair", {"kind": "wolf", "spawn_interval": 25.0, "max_level": 1, "tag": "wolf_den"}),
			_den("hold", "cave", {"kind": "bandit", "boss_slot": "bandit_lord_hold", "tag": "lord_hold"}),
		],
		"alias": {"bridge_1": "gate:w_n-m_n", "bridge_2": "gate:start-m_c", "bridge_3": "gate:w_s-m_s",
			"bridge_4": "gate:m_n-e_n", "bridge_5": "gate:m_s-e_s", "hold": "lord_hold"},
		"require": {"markers": ["bridge_1", "bridge_2", "bridge_3", "bridge_4", "bridge_5", "toll_cave_1", "toll_cave_2",
			"toll_cave_3", "hold"], "tags": {"toll_cave": 3, "lord_hold": 1, "troll_cave": 1, "bandit_cave": 1, "wyvern_roost": 1,
			"wolf_den": 1}},
	}
