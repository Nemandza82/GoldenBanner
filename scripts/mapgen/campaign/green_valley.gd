extends RefCounted
## Layout of campaign map 1, Green Valley (docs/CAMPAIGN-DESIGN.md): FIXED map (one curated
## seed, pinned zones). The castle in the middle of a quiet valley, a wolf den in a wood on
## either side (opposite ends), no guards (tutorial). Markers for the events: "chest_1" /
## "chest_2" (by the way into each den's wood: the chest of event 3), lairs "wolf_den_1/2".
## Objectives and events live in scripts/maps/green_valley.gd info() (mechanics agent).


static func template() -> Dictionary:
	var den := {"lair": "lair", "kind": "wolf", "spawn_interval": 16.0, "max_alive": 3, "max_hp": 700.0,
		"min_level": 1, "max_level": 1, "lair_level": 1, "tag": "wolf_den"}
	var west := den.duplicate()
	west["zone"] = "west"
	var east := den.duplicate()
	east["zone"] = "east"
	return {
		"name": "Green Valley",
		"sizes": ["S"],
		"seeds": [1000],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.9, "at": [0.0, 0.02]},
			{"id": "west", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "at": [-0.36, -0.05],
				"sites": [{"marker": "chest_1", "near": "gate"}]},
			{"id": "east", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "at": [0.36, 0.05],
				"sites": [{"marker": "chest_2", "near": "gate"}]},
			{"id": "meadow", "type": "wild", "tier": 1, "biome": "meadow", "size": 0.9, "lairs": [0, 0], "at": [0.05, -0.36]},
		],
		"links": [
			{"a": "start", "b": "west", "gate": "open", "width": 230.0},
			{"a": "start", "b": "east", "gate": "open", "width": 230.0},
			{"a": "start", "b": "meadow", "gate": "open", "width": 260.0},
		],
		"must": [west, east,
			# A small outlaw camp on the north meadow: the third side the waves come from. The
			# map is only 1536 px tall, so it sits a little closer than the wolf dens.
			{"lair": "cave", "zone": "meadow", "kind": "bandit", "name": "Bandit Camp", "enemies": ["bandit", "bandit_archer"],
				"spawn_interval": 30.0, "max_alive": 1, "max_hp": 500.0, "min_level": 1, "max_level": 1, "lair_level": 1,
				"tag": "bandit_camp", "min_town": 600.0, "near_town": true}],
		"require": {"markers": ["chest_1", "chest_2", "wolf_den_1", "wolf_den_2"], "tags": {"wolf_den": 2, "bandit_camp": 1}},
	}
