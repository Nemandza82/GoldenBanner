extends RefCounted
## M "River Valley" (docs/MAPGEN-PLAN.md 5.2): a chain of lands from the castle's edge to the far
## one; rivers part them and bridges cross them, the last passes are guarded, and a treasure
## land hangs off the side (a second way to the boss).


static func template() -> Dictionary:
	return {
		"name": "River Valley",
		"description": "Rivers cut the valley into lands; hold the bridges and push on to the far end.",
		"sizes": ["S", "M"],
		"start": {"anchor": "edge"},
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.4},
			{"id": "near", "type": "wild", "tier": 1, "biome": "any", "size": 1.0},
			{"id": "side", "type": "wild", "tier": 1, "biome": "forest", "size": 0.9},
			{"id": "bank", "type": "wild", "tier": 2, "biome": "any", "size": 1.1},
			{"id": "far", "type": "wild", "tier": 2, "biome": "any", "size": 1.1},
			{"id": "treasure", "type": "treasure", "tier": 2, "biome": "any", "size": 0.8, "lairs": [1, 1]},
			{"id": "boss", "type": "boss", "tier": 3, "biome": "any", "size": 1.2, "anchor": "far"},
		],
		"links": [
			{"a": "start", "b": "near", "gate": "open"},
			{"a": "start", "b": "side", "gate": "open"},
			{"a": "near", "b": "bank", "gate": "bridge"},
			{"a": "bank", "b": "far", "gate": "bridge"},
			{"a": "far", "b": "boss", "gate": "guard"},
			{"a": "side", "b": "treasure", "gate": "guard"},
			{"a": "treasure", "b": "boss", "gate": "guard"},
		],
	}
