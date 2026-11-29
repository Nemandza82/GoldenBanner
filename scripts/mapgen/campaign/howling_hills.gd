extends RefCounted
## Layout of campaign map 2, Howling Hills (docs/CAMPAIGN-DESIGN.md): FIXED map (one curated
## seed, pinned zones). The castle in the middle, three lair zones around it: a wolf den, the
## Boar Thicket and, always the farthest, the Dire Den (its dormant state is a lair flag set by the
## map's info, not a zone rule). Lairs: tags "wolf_den",
## "boar_thicket", "dire_den". Markers: "lair:*", the tags, "zone:*", "gate:*", "market_side"
## (open ground by the town for the Marketplace raid hint).


static func template() -> Dictionary:
	return {
		"name": "Howling Hills",
		"sizes": ["S"],
		"seeds": [2002],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.7, "at": [-0.04, 0.04]},
			{"id": "hills", "type": "wild", "tier": 1, "biome": "meadow", "size": 0.9, "lairs": [0, 0], "at": [-0.37, -0.12]},
			{"id": "thicket", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "at": [0.03, -0.32]},
			{"id": "dire", "type": "wild", "tier": 1, "biome": "forest", "size": 1.1, "lairs": [0, 0], "at": [0.37, 0.08]},
		],
		"links": [
			{"a": "start", "b": "hills", "gate": "open", "width": 230.0},
			{"a": "start", "b": "thicket", "gate": "open", "width": 230.0},
			{"a": "start", "b": "dire", "gate": "open", "width": 230.0},
		],
		"must": [
			{"lair": "lair", "zone": "hills", "kind": "wolf", "spawn_interval": 18.0, "max_alive": 3, "max_hp": 500.0,
				"min_level": 1, "max_level": 2, "lair_level": 1, "tag": "wolf_den"},
			{"lair": "sacred_grove", "zone": "thicket", "kind": "wolf", "name": "Boar Thicket", "enemies": ["wild_boar", "wolf"],
				"spawn_interval": 24.0, "max_alive": 1, "max_hp": 450.0, "min_level": 1, "max_level": 1, "lair_level": 1, "tag": "boar_thicket"},
			{"lair": "dire_den", "zone": "dire", "kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"],
				"spawn_interval": 19.0, "max_alive": 2, "max_hp": 450.0, "min_level": 1, "max_level": 2, "lair_level": 1, "tag": "dire_den"},
		],
		"require": {"tags": {"wolf_den": 1, "boar_thicket": 1, "dire_den": 1}},
	}
