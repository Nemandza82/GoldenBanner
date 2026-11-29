extends RefCounted
## Layout of campaign map 3, Thornwood (map id spider_woods; docs/CAMPAIGN-DESIGN.md): M zone
## template, zones shift with the seed. The castle on the forest edge; three outlaw lairs at
## middle distance (the Bandit Cave and two camps), a small grove by the town, two sleeping
## groves deeper in and the elder grove at the far end. Lair states (dormant groves, the elder
## grove) are lair flags set by the map's info (mechanics agent).
## Tags: bandit_cave (1), bandit_camp (2), grove_near (1), grove (2), elder_grove (1).
## Markers: the tags (+ "_n"), grove_chest_1/2 (reward chests by the sleeping groves).


static func _den(zone: String, lair: String, extra: Dictionary) -> Dictionary:
	var d := {"lair": lair, "zone": zone, "min_level": 1, "max_level": 1, "max_alive": 1, "lair_level": 1}
	d.merge(extra, true)
	return d


static func template() -> Dictionary:
	return {
		"name": "Thornwood",
		"sizes": ["M"],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		"mirror": true,
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.4, "at": [-0.38, 0.04]},
			{"id": "glade", "type": "wild", "tier": 1, "biome": "forest", "size": 0.8, "lairs": [0, 0], "hint": [-0.3, 0.36]},
			{"id": "wood_n", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [-0.14, -0.3]},
			{"id": "outlaws", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [-0.05, 0.02]},
			{"id": "wood_s", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [-0.06, 0.34]},
			{"id": "grove_a", "type": "wild", "tier": 2, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [0.18, -0.28],
				"sites": [{"marker": "grove_chest_1", "near": "den"}]},
			{"id": "grove_b", "type": "wild", "tier": 2, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [0.2, 0.3],
				"sites": [{"marker": "grove_chest_2", "near": "den"}]},
			{"id": "elder", "type": "wild", "tier": 2, "biome": "forest", "size": 1.1, "lairs": [0, 0], "hint": [0.4, 0.0]},
		],
		"links": [
			{"a": "start", "b": "glade", "gate": "open"},
			{"a": "start", "b": "wood_n", "gate": "open"},
			{"a": "start", "b": "outlaws", "gate": "open"},
			{"a": "glade", "b": "wood_s", "gate": "open"},
			{"a": "outlaws", "b": "wood_s", "gate": "open"},
			{"a": "wood_n", "b": "grove_a", "gate": "open"},
			{"a": "wood_s", "b": "grove_b", "gate": "open"},
			{"a": "grove_a", "b": "elder", "gate": "open"},
			{"a": "grove_b", "b": "elder", "gate": "open"},
		],
		"must": [
			_den("outlaws", "cave", {"kind": "bandit", "name": "Bandit Cave", "enemies": ["bandit", "bandit_archer", "bandit"],
				"spawn_interval": 32.0, "tag": "bandit_cave"}),
			_den("wood_n", "cave", {"kind": "bandit", "name": "Outlaw Camp", "enemies": ["bandit", "bandit"], "spawn_interval": 36.0,
				"tag": "bandit_camp"}),
			_den("wood_s", "cave", {"kind": "bandit", "name": "Outlaw Camp", "enemies": ["bandit", "bandit_archer"],
				"spawn_interval": 36.0, "tag": "bandit_camp"}),
			_den("glade", "sacred_grove", {"kind": "wolf", "name": "Little Grove", "spawn_interval": 44.0, "tag": "grove_near"}),
			_den("grove_a", "sacred_grove", {"kind": "wolf", "spawn_interval": 40.0, "tag": "grove"}),
			_den("grove_b", "sacred_grove", {"kind": "wolf", "spawn_interval": 40.0, "tag": "grove"}),
			_den("elder", "sacred_grove", {"kind": "wolf", "name": "Elder Grove", "lair_level": 2, "spawn_interval": 44.0,
				"tag": "elder_grove"}),
		],
		"require": {"markers": ["bandit_cave", "elder_grove", "grove_near", "grove_chest_1", "grove_chest_2"],
			"tags": {"bandit_cave": 1, "bandit_camp": 2, "grove_near": 1, "grove": 2, "elder_grove": 1}},
	}
