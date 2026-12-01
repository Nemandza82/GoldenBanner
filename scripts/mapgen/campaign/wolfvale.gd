extends RefCounted
## Layout of campaign map 6, Wolfvale (docs/CAMPAIGN-DESIGN.md): L zone template. A wide valley
## of woods and hills from the castle's edge to the Wolf King's den at the far end, behind passes
## held by packs of guards (camps). A small leech pool by the way in (awake), the Drowned Fen in
## a hidden pocket off the swamp lowlands (dormant: a lair flag in the map's info), wolf dens, the Dire Den, the
## Howling Den and a sacred grove.
## Tags: wolf_king, wolf_den (2), dire_den, howling_den, grove, leech_pool, drowned_fen.
## Markers: the tags, "king_den" (= wolf_king).


static func _den(zone: String, lair: String, extra: Dictionary) -> Dictionary:
	var d := {"lair": lair, "zone": zone, "min_level": 1, "max_level": 2, "max_alive": 1, "lair_level": 1}
	d.merge(extra, true)
	return d


static func template() -> Dictionary:
	return {
		"name": "Wolfvale",
		"sizes": ["L"],
		"auto_sites": false,
		"budget": false,
		"camps": true,
		"dormancy": false,
		"mirror": true,
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.3, "at": [-0.41, 0.0]},
			{"id": "meadow_n", "type": "wild", "tier": 1, "biome": "meadow", "size": 1.0, "lairs": [0, 0], "hint": [-0.24, -0.3]},
			{"id": "meadow_s", "type": "wild", "tier": 1, "biome": "meadow", "size": 1.0, "lairs": [0, 0], "hint": [-0.24, 0.3]},
			{"id": "wood", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [-0.07, 0.0]},
			{"id": "hills", "type": "wild", "tier": 1, "biome": "meadow", "size": 1.0, "lairs": [0, 0], "hint": [0.04, -0.33]},
			# The swamp lowlands: open marsh on the way, the Drowned Fen in a hidden pocket at the far
			# south-east corner, reached only from the lowland (it starts dormant: zone_gen hides it).
			{"id": "marsh", "type": "wild", "tier": 1, "biome": "swamp", "size": 1.0, "lairs": [0, 0], "hint": [0.04, 0.33]},
			{"id": "fen", "type": "wild", "tier": 1, "biome": "swamp", "size": 0.8, "lairs": [0, 0], "hint": [0.41, 0.38]},
			{"id": "thicket", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [0.2, 0.02]},
			{"id": "ridge", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [0.27, -0.3]},
			{"id": "lowland", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [0.23, 0.3]},
			{"id": "king", "type": "boss", "tier": 2, "biome": "forest", "size": 1.2, "lairs": [0, 0], "at": [0.42, 0.0]},
		],
		"links": [
			{"a": "start", "b": "meadow_n", "gate": "open"},
			{"a": "start", "b": "meadow_s", "gate": "open"},
			{"a": "start", "b": "wood", "gate": "open"},
			{"a": "meadow_n", "b": "hills", "gate": "open"},
			{"a": "meadow_s", "b": "marsh", "gate": "open"},
			{"a": "wood", "b": "thicket", "gate": "open"},
			{"a": "hills", "b": "ridge", "gate": "open"},
			{"a": "marsh", "b": "lowland", "gate": "open"},
			{"a": "lowland", "b": "fen", "gate": "open"},
			{"a": "thicket", "b": "ridge", "gate": "open"},
			{"a": "thicket", "b": "lowland", "gate": "open"},
			{"a": "thicket", "b": "king", "gate": "guard"},
			{"a": "ridge", "b": "king", "gate": "guard"},
		],
		"must": [
			_den("meadow_n", "lair", {"kind": "wolf", "spawn_interval": 28.0, "tag": "wolf_den"}),
			_den("lowland", "lair", {"kind": "wolf", "spawn_interval": 30.0, "max_level": 1, "tag": "wolf_den"}),
			_den("ridge", "dire_den", {"lair_level": 2, "spawn_interval": 33.0, "tag": "dire_den"}),
			_den("hills", "lair", {"kind": "wolf", "name": "Howling Den", "enemies": ["wolf", "dire_wolf"], "spawn_interval": 30.0,
				"tag": "howling_den"}),
			_den("thicket", "sacred_grove", {"kind": "wolf", "spawn_interval": 36.0, "tag": "grove"}),
			_den("meadow_s", "swamp_lair", {"name": "Leech Pool", "enemies": ["giant_leech", "toad", "drowner"], "spawn_interval": 40.0,
				"max_level": 1, "tag": "leech_pool", "near": "gate"}),
			_den("fen", "swamp_lair", {"name": "Drowned Fen", "enemies": ["drowner", "giant_leech", "toad", "giant_leech"],
				"spawn_interval": 38.0, "tag": "drowned_fen"}),
			_den("king", "lair", {"kind": "wolf", "boss_slot": "wolf_king_den", "tag": "wolf_king"}),
		],
		"alias": {"king_den": "wolf_king"},
		"require": {"markers": ["king_den", "drowned_fen", "leech_pool"],
			"tags": {"wolf_king": 1, "wolf_den": 2, "dire_den": 1, "howling_den": 1, "grove": 1, "leech_pool": 1, "drowned_fen": 1}},
	}
