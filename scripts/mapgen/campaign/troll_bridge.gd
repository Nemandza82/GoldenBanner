extends RefCounted
## Layout of campaign map 4, Troll Bridge (docs/CAMPAIGN-DESIGN.md): M zone template. A river
## parts the castle's west bank from the east bank, crossed by two bridges (bridge_1 north,
## bridge_2 south). Bertha's caravans come in on the east edge (caravan_in) and leave on the
## west edge (caravan_out) by one of two routes: route_a over bridge_1, route_b over bridge_2.
## Ambush points (ambush_a / ambush_b) are the far ends of the bridges; the Old Troll rises at
## a bridge (river_1 / river_2 = the bridges). Troll caves, a bandit cave, a wolf den and a
## wyvern roost on the cliffs of the north-east.
## Tags: troll_cave (2), bandit_cave, wolf_den, wyvern_roost.


static func _den(zone: String, lair: String, extra: Dictionary) -> Dictionary:
	var d := {"lair": lair, "zone": zone, "min_level": 1, "max_level": 1, "max_alive": 1, "lair_level": 1}
	d.merge(extra, true)
	return d


static func template() -> Dictionary:
	return {
		"name": "Troll Bridge",
		"sizes": ["M"],
		"auto_sites": false,
		"budget": false,
		"camps": false,
		"dormancy": false,
		"rivers": [[["start", "nw", "sw"], ["ne", "se", "east"]]],
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.4, "at": [-0.36, 0.0]},
			{"id": "nw", "type": "wild", "tier": 1, "biome": "meadow", "size": 0.9, "lairs": [0, 0], "at": [-0.12, -0.3]},
			{"id": "sw", "type": "wild", "tier": 1, "biome": "forest", "size": 0.9, "lairs": [0, 0], "at": [-0.12, 0.3]},
			{"id": "ne", "type": "wild", "tier": 1, "biome": "mountain", "size": 1.0, "lairs": [0, 0], "hint": [0.14, -0.3]},
			{"id": "se", "type": "wild", "tier": 1, "biome": "forest", "size": 1.0, "lairs": [0, 0], "hint": [0.14, 0.3]},
			{"id": "east", "type": "wild", "tier": 1, "biome": "mountain", "size": 1.1, "lairs": [0, 0], "at": [0.38, 0.0]},
		],
		"links": [
			{"a": "start", "b": "nw", "gate": "open"},
			{"a": "start", "b": "sw", "gate": "open"},
			{"a": "nw", "b": "ne", "gate": "bridge"},
			{"a": "sw", "b": "se", "gate": "bridge"},
			{"a": "ne", "b": "east", "gate": "open"},
			{"a": "se", "b": "east", "gate": "open"},
		],
		"must": [
			_den("ne", "troll_cave", {"name": "Under the Bridge", "lair_level": 2, "enemies": ["bandit", "cave_troll", "bandit"],
				"max_hp": 500.0, "spawn_interval": 34.0, "tag": "troll_cave", "near": "gate"}),
			_den("east", "troll_cave", {"name": "Troll Cave", "enemies": ["cave_troll", "bandit", "bandit"], "max_hp": 500.0,
				"spawn_interval": 31.0, "tag": "troll_cave"}),
			_den("se", "cave", {"name": "Bandit Cave", "enemies": ["bandit", "bandit_archer", "bandit"], "spawn_interval": 26.0,
				"max_level": 2, "tag": "bandit_cave"}),
			_den("sw", "lair", {"kind": "wolf", "spawn_interval": 22.0, "tag": "wolf_den"}),
			_den("ne", "wyvern_roost", {"spawn_interval": 70.0, "tag": "wyvern_roost"}),
		],
		"edge_markers": {"caravan_in": {"zone": "east", "edge": "east"}, "caravan_out": {"zone": "start", "edge": "west"}},
		"alias": {"bridge_1": "gate:nw-ne", "bridge_2": "gate:sw-se", "river_1": "gate:nw-ne", "river_2": "gate:sw-se",
			"ambush_a": "rally:nw-ne", "ambush_b": "rally:sw-se"},
		"routes": {"route_a": ["caravan_in", "gate:nw-ne", "caravan_out"], "route_b": ["caravan_in", "gate:sw-se", "caravan_out"]},
		"require": {"markers": ["caravan_in", "caravan_out", "route_a", "route_b", "bridge_1", "bridge_2", "ambush_a", "ambush_b",
			"wyvern_roost"], "tags": {"troll_cave": 2, "bandit_cave": 1, "wolf_den": 1, "wyvern_roost": 1}},
	}
