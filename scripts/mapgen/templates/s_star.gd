extends RefCounted
## S "Star" (docs/MAPGEN-PLAN.md 5.1): the castle in the middle, 3-4 tier-1 wilds around it and
## one deeper tier-2 zone behind a guarded pass (a boss lair there on Hard and above).


static func template() -> Dictionary:
	return {
		"name": "Star",
		"description": "A small realm: open wilds all around the castle and one guarded pass.",
		"sizes": ["XS"],
		"start": {"anchor": "center"},
		"zones": [
			{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 1.6},
			{"id": "wild", "type": "wild", "tier": 1, "biome": "any", "size": 1.0, "count": [3, 4], "lairs": [1, 1]},
			{"id": "deep", "type": "wild", "tier": 2, "biome": "any", "size": 1.1, "lairs": [1, 2]},
		],
		"links": [
			{"a": "start", "b": "wild", "gate": "open"},
			{"a": "start", "b": "deep", "gate": "guard"},
		],
	}
