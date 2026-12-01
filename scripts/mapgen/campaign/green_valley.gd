extends RefCounted
## Layout of campaign map 1, Green Valley (docs/CAMPAIGN-DESIGN.md): FIXED map (one curated
## seed, pinned zones). The castle in the middle of a quiet valley, three wolf dens in the wilds
## around it (west, north-east, south-east), no guards (tutorial). Markers for the events:
## "chest_1..3" (by the way into each den's land), lairs "wolf_den_a/b/c" (ids: W, NE, SE).
## Objectives and events live in scripts/maps/green_valley.gd info() (mechanics agent).


static func template() -> Dictionary:
	# Three wolf dens, alike: wolves led by a dire wolf (about a third of the mix).
	var den := {"lair": "lair", "kind": "wolf", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 16.0,
		"max_alive": 3, "max_hp": 700.0, "min_level": 1, "max_level": 1, "lair_level": 1, "tag": "wolf_den"}
	var musts: Array = []
	# Each den has its own id (wave tables and events name lairs by id): a west, b north-east,
	# c south-east.
	for zd: Array in [["west", "wolf_den_a"], ["northeast", "wolf_den_b"], ["southeast", "wolf_den_c"]]:
		var d := den.duplicate()
		d["zone"] = zd[0]
		d["id"] = zd[1]
		musts.append(d)
	return {
		"name": "Green Valley",
		"sizes": ["XS"],
		"seeds": [1000],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		# The castle in the middle, the dens west, north-east and south-east: the waves come from
		# three sides, each den ~1,200-1,500 px out.
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.9, "at": [0.02, 0.0]},
			{"id": "west", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "at": [-0.38, 0.02],
				"sites": [{"marker": "chest_1", "near": "gate"}]},
			{"id": "northeast", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "at": [0.3, -0.3],
				"sites": [{"marker": "chest_2", "near": "gate"}]},
			{"id": "southeast", "type": "wild", "tier": 1, "biome": "meadow", "size": 1.0, "lairs": [0, 0], "at": [0.3, 0.3],
				"sites": [{"marker": "chest_3", "near": "gate"}]},
		],
		"links": [
			{"a": "start", "b": "west", "gate": "open", "width": 230.0},
			{"a": "start", "b": "northeast", "gate": "open", "width": 230.0},
			{"a": "start", "b": "southeast", "gate": "open", "width": 230.0},
		],
		"must": musts,
		"require": {"markers": ["chest_1", "chest_2", "chest_3", "wolf_den_a", "wolf_den_b", "wolf_den_c"], "tags": {"wolf_den": 3}},
	}
