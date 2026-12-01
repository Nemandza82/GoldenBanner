extends RefCounted
## M "Crossroads" (docs/MAPGEN-PLAN.md 5.2): tier-1 wilds around the castle, a ring of tier-2
## wilds behind guarded passes, and the boss zone reachable from two sides (a cycle).


static func template() -> Dictionary:
	return {
		"name": "Crossroads",
		"description": "Wilds around the castle, a ring of guarded lands and a lair of power at the far end.",
		"sizes": ["S", "M"],
		"start": {"anchor": "edge"},
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.5},
			{"id": "near", "type": "wild", "tier": 1, "biome": "any", "size": 1.0, "count": [3, 3]},
			{"id": "ring", "type": "wild", "tier": 2, "biome": "any", "size": 1.1, "count": [2, 3]},
			{"id": "boss", "type": "boss", "tier": 3, "biome": "any", "size": 1.3, "anchor": "far"},
		],
		"links": [
			{"a": "start", "b": "near", "gate": "open"},
			{"a": "near", "b": "ring", "gate": "guard"},
			{"a": "ring", "b": "boss", "gate": "guard", "pair": "all"},
		],
	}
