extends RefCounted
## Layout of campaign map 5, Gallows Hill (docs/CAMPAIGN-DESIGN.md): M zone template. Three
## graveyards at middle distance, the abbey (the Bone Abbot's lair, sealed by a lair flag in the
## map's info) in the farthest zone behind them, Hag's Marsh off to the side.
## Tags: graveyard (3), abbey (1; never "graveyard"), hag_marsh (1). Markers: the tags, "abbey".


static func _den(zone: String, lair: String, extra: Dictionary) -> Dictionary:
	var d := {"lair": lair, "zone": zone, "min_level": 1, "max_level": 2, "max_alive": 1, "lair_level": 1}
	d.merge(extra, true)
	return d


static func template() -> Dictionary:
	return {
		"name": "Gallows Hill",
		"sizes": ["L"],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		"mirror": true,
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.4, "at": [-0.38, 0.06]},
			{"id": "graves_n", "type": "wild", "tier": 1, "biome": "graveyard", "size": 1.0, "lairs": [0, 0], "hint": [-0.1, -0.3]},
			{"id": "graves_c", "type": "wild", "tier": 1, "biome": "graveyard", "size": 1.0, "lairs": [0, 0], "hint": [0.0, 0.03]},
			{"id": "graves_s", "type": "wild", "tier": 1, "biome": "graveyard", "size": 1.0, "lairs": [0, 0], "hint": [-0.12, 0.35]},
			{"id": "marsh", "type": "wild", "tier": 1, "biome": "swamp", "size": 0.9, "lairs": [0, 0], "hint": [0.2, 0.33]},
			{"id": "abbey", "type": "boss", "tier": 2, "biome": "graveyard", "size": 1.2, "lairs": [0, 0], "at": [0.37, -0.12]},
		],
		"links": [
			{"a": "start", "b": "graves_n", "gate": "open"},
			{"a": "start", "b": "graves_c", "gate": "open"},
			{"a": "start", "b": "graves_s", "gate": "open"},
			{"a": "graves_s", "b": "marsh", "gate": "open"},
			{"a": "graves_n", "b": "abbey", "gate": "open"},
			{"a": "graves_c", "b": "abbey", "gate": "open"},
		],
		"must": [
			_den("graves_n", "graveyard", {"name": "Old Graveyard", "enemies": ["skeleton", "skeleton", "ghoul"], "spawn_interval": 32.0,
				"tag": "graveyard"}),
			_den("graves_c", "graveyard", {"spawn_interval": 29.0, "tag": "graveyard"}),
			_den("graves_s", "graveyard", {"name": "Crypt of Whispers", "enemies": ["ghoul", "wraith", "skeleton"],
				"spawn_interval": 34.0, "tag": "graveyard"}),
			_den("marsh", "swamp_lair", {"name": "Hag's Marsh", "enemies": ["bog_hag", "ghoul", "bog_hag"], "spawn_interval": 36.0,
				"max_level": 1, "tag": "hag_marsh"}),
			_den("abbey", "graveyard", {"boss_slot": "bone_abbot_abbey", "spawn_interval": 24.0, "tag": "abbey"}),
		],
		"require": {"markers": ["abbey", "hag_marsh"], "tags": {"graveyard": 3, "abbey": 1, "hag_marsh": 1}},
	}
