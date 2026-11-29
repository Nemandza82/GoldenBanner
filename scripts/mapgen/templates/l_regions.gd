extends RefCounted
## L "Three Regions" (docs/MAPGEN-PLAN.md 5.3): the castle on an edge, a ring of tier-1 wilds,
## then a forest region, an outpost and a swamp region behind guarded passes; deeper, the
## treasure lands, a mountain and the boss zone, which opens from two sides.


static func template() -> Dictionary:
	return {
		"name": "Three Regions",
		"description": "Beyond the first wilds lie a forest, a swamp and an old outpost; the lair of power waits far beyond.",
		"sizes": ["L"],
		"start": {"anchor": "edge"},
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.3},
			{"id": "near", "type": "wild", "tier": 1, "biome": "any", "size": 1.0, "count": [3, 3]},
			{"id": "wood_a", "type": "wild", "tier": 2, "biome": "forest", "size": 1.0, "region": "forest"},
			{"id": "wood_b", "type": "wild", "tier": 3, "biome": "forest", "size": 1.0, "region": "forest"},
			{"id": "outpost", "type": "outpost", "tier": 2, "biome": "meadow", "size": 1.0},
			{"id": "fen_a", "type": "wild", "tier": 2, "biome": "swamp", "size": 1.0, "region": "swamp"},
			{"id": "fen_b", "type": "wild", "tier": 3, "biome": "swamp", "size": 1.0, "region": "swamp"},
			{"id": "treasure", "type": "treasure", "tier": 3, "biome": "graveyard", "size": 0.8},
			{"id": "peaks", "type": "wild", "tier": 3, "biome": "mountain", "size": 1.0},
			{"id": "boss", "type": "boss", "tier": 4, "biome": "any", "size": 1.2, "anchor": "far"},
		],
		"links": [
			{"a": "start", "b": "near", "gate": "open"},
			{"a": "near_1", "b": "wood_a", "gate": "guard"},
			{"a": "near_2", "b": "outpost", "gate": "guard"},
			{"a": "near_3", "b": "fen_a", "gate": "guard"},
			{"a": "wood_a", "b": "wood_b", "gate": "open"},
			{"a": "fen_a", "b": "fen_b", "gate": "open"},
			{"a": "wood_a", "b": "outpost", "gate": "guard"},
			{"a": "fen_a", "b": "outpost", "gate": "guard"},
			{"a": "wood_b", "b": "treasure", "gate": "guard"},
			{"a": "fen_b", "b": "peaks", "gate": "guard"},
			{"a": "treasure", "b": "boss", "gate": "guard"},
			{"a": "peaks", "b": "boss", "gate": "guard"},
			{"a": "outpost", "b": "boss", "gate": "guard"},
		],
	}
