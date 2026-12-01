extends RefCounted
## Layout of campaign map 8, King's Rest (docs/CAMPAIGN-DESIGN.md): L zone template. A river
## between the castle and the old kingdom; King's Barrow (crypt, with William's cage beside it)
## at middle distance, the Bog Mother deep in the swamp, the dragon's nest at the far end
## (sealed while the Bog Mother lives: lair flag, map info). Every family: wolves, a grove,
## outlaws, the dead, the swamp and a wyvern roost.
## Tags: bog_mother, nest, barrow, swamp (2), dire_den, grove, bandit_cave, wyvern_roost.
## Markers: the tags, "cage" (by the barrow), "bog" (= bog_mother).


static func _den(zone: String, lair: String, extra: Dictionary) -> Dictionary:
	var d := {"lair": lair, "zone": zone, "min_level": 1, "max_level": 1, "max_alive": 1, "lair_level": 1}
	d.merge(extra, true)
	return d


static func template() -> Dictionary:
	return {
		"name": "King's Rest",
		"sizes": ["XL"],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		"mirror": true,
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.3, "at": [-0.41, 0.0]},
			{"id": "meadow", "type": "wild", "tier": 1, "biome": "meadow", "size": 1.0, "lairs": [0, 0], "hint": [-0.26, -0.32]},
			{"id": "wood", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [-0.26, 0.32]},
			{"id": "barrow", "type": "wild", "tier": 1, "biome": "graveyard", "size": 1.0, "lairs": [0, 0], "hint": [-0.03, -0.3],
				"sites": [{"marker": "cage", "near": "den"}]},
			{"id": "caves", "type": "wild", "tier": 1, "biome": "mountain", "size": 1.0, "lairs": [0, 0], "hint": [-0.05, 0.03]},
			{"id": "fen_w", "type": "wild", "tier": 1, "biome": "swamp", "size": 1.0, "lairs": [0, 0], "hint": [-0.02, 0.34]},
			{"id": "roost", "type": "wild", "tier": 2, "biome": "mountain", "size": 1.0, "lairs": [0, 0], "hint": [0.22, -0.3]},
			{"id": "bog", "type": "boss", "tier": 2, "biome": "swamp", "size": 1.2, "lairs": [0, 0], "hint": [0.22, 0.3]},
			{"id": "nest", "type": "boss", "tier": 3, "biome": "mountain", "size": 1.2, "lairs": [0, 0], "at": [0.42, -0.02]},
		],
		"links": [
			{"a": "start", "b": "meadow", "gate": "open"},
			{"a": "start", "b": "wood", "gate": "open"},
			{"a": "start", "b": "caves", "gate": "bridge"},
			{"a": "meadow", "b": "barrow", "gate": "open"},
			{"a": "wood", "b": "fen_w", "gate": "open"},
			{"a": "caves", "b": "barrow", "gate": "open"},
			{"a": "caves", "b": "fen_w", "gate": "open"},
			{"a": "barrow", "b": "roost", "gate": "open"},
			{"a": "fen_w", "b": "bog", "gate": "open"},
			{"a": "roost", "b": "nest", "gate": "open"},
			{"a": "bog", "b": "nest", "gate": "open"},
		],
		"must": [
			_den("meadow", "dire_den", {"spawn_interval": 44.0, "tag": "dire_den"}),
			_den("wood", "sacred_grove", {"kind": "wolf", "spawn_interval": 49.0, "tag": "grove"}),
			_den("caves", "cave", {"name": "Bandit Cave", "enemies": ["bandit", "bandit_archer", "cave_troll"], "spawn_interval": 49.0,
				"tag": "bandit_cave"}),
			_den("barrow", "graveyard", {"name": "King's Barrow", "enemies": ["skeleton", "ghoul", "wraith"], "spawn_interval": 49.0,
				"tag": "barrow"}),
			_den("fen_w", "swamp_lair", {"spawn_interval": 44.0, "tag": "swamp"}),
			_den("bog", "swamp_lair", {"spawn_interval": 46.0, "tag": "swamp"}),
			_den("roost", "wyvern_roost", {"spawn_interval": 97.0, "tag": "wyvern_roost"}),
			_den("bog", "swamp_lair", {"boss_slot": "bog_mother_lair", "spawn_interval": 32.0, "tag": "bog_mother"}),
			_den("nest", "wyvern_roost", {"boss_slot": "dragon_lair", "spawn_interval": 32.0, "tag": "nest"}),
		],
		"alias": {"bog": "bog_mother"},
		"require": {"markers": ["bog", "nest", "barrow", "cage"], "tags": {"bog_mother": 1, "nest": 1, "barrow": 1, "swamp": 2,
			"dire_den": 1, "grove": 1, "bandit_cave": 1, "wyvern_roost": 1}},
	}
