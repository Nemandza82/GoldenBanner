extends RefCounted
## XL "Four Realms" (docs/MAPGEN-PLAN.md 5.4, 15-20 h). The castle on one side with a ring of
## tier-1 wilds and a crossing land; behind them the forest and graveyard realms (tier 2-3), and
## deeper the swamp and mountain realms (tier 3-4), each realm a loop of four zones with its own
## deep end; their far ends open onto the heart (tier 5) and the dragon's throne on the far side.
## The zones' rough places are hinted (fractions of the map, mirrored per seed); the generator
## shapes the rest.

## [prefix, biome, entry tier, deep tier, quadrant center (x, y), deep-end type, entered from]
const REALMS := [
	["f", "forest", 2, 3, Vector2(-0.10, -0.28), "treasure", "ring_1"],
	["g", "graveyard", 2, 3, Vector2(-0.10, 0.28), "boss", "ring_2"],
	["s", "swamp", 3, 4, Vector2(0.24, -0.28), "boss", "f4"],
	["m", "mountain", 3, 4, Vector2(0.24, 0.28), "treasure", "g4"],
]


static func template() -> Dictionary:
	var zones: Array = [
		{"id": "start", "type": "start", "tier": 0, "biome": "meadow", "size": 0.7, "at": [-0.45, 0.0]},
		{"id": "ring_1", "type": "wild", "tier": 1, "biome": "any", "size": 0.65, "hint": [-0.31, -0.17]},
		{"id": "ring_2", "type": "wild", "tier": 1, "biome": "any", "size": 0.65, "hint": [-0.31, 0.17]},
		{"id": "ring_3", "type": "wild", "tier": 1, "biome": "any", "size": 0.6, "hint": [-0.42, -0.37]},
		{"id": "ring_4", "type": "wild", "tier": 1, "biome": "any", "size": 0.6, "hint": [-0.42, 0.37]},
		{"id": "crossing", "type": "wild", "tier": 2, "biome": "any", "size": 1.0, "hint": [-0.16, 0.0]},
		{"id": "heart", "type": "wild", "tier": 5, "biome": "any", "size": 1.3, "hint": [0.22, 0.0]},
		{"id": "throne", "type": "boss", "tier": 5, "biome": "mountain", "size": 1.3, "hint": [0.41, 0.0],
			"boss": "dragon_lair"},
	]
	var links: Array = [
		{"a": "start", "b": "ring_1", "gate": "open"},
		{"a": "start", "b": "ring_2", "gate": "open"},
		{"a": "start", "b": "ring_3", "gate": "open"},
		{"a": "start", "b": "ring_4", "gate": "open"},
		{"a": "ring_1", "b": "crossing", "gate": "guard"},
		{"a": "ring_2", "b": "crossing", "gate": "guard"},
		{"a": "heart", "b": "throne", "gate": "guard"},
	]
	for r: Array in REALMS:
		var p: String = r[0]
		var c: Vector2 = r[4]
		var ys := signf(c.y)  # outward (toward the map edge) is +ys
		var hint := func(dx: float, dy: float) -> Array: return [c.x + dx, c.y + dy * ys]
		zones.append({"id": p + "1", "type": "wild", "tier": r[2], "biome": r[1], "size": 1.0, "region": r[1], "hint": hint.call(-0.08, 0.0)})
		# The forest and mountain realms each hold an old outpost (a second town, M5).
		zones.append({"id": p + "2", "type": "outpost" if p in ["f", "m"] else "wild", "tier": r[2], "biome": r[1], "size": 1.0,
			"region": r[1], "hint": hint.call(0.0, 0.11)})
		zones.append({"id": p + "3", "type": "wild", "tier": r[3], "biome": r[1], "size": 1.0, "region": r[1], "hint": hint.call(0.0, -0.11)})
		zones.append({"id": p + "4", "type": r[5], "tier": r[3], "biome": r[1], "size": 1.0, "region": r[1], "hint": hint.call(0.09, 0.0)})
		links.append({"a": r[6], "b": p + "1", "gate": "guard"})
		links.append({"a": p + "1", "b": p + "2", "gate": "open"})
		links.append({"a": p + "1", "b": p + "3", "gate": "guard"})
		links.append({"a": p + "2", "b": p + "4", "gate": "guard"})
		links.append({"a": p + "3", "b": p + "4", "gate": "open"})
	# The first realms touch the crossing; the deep realms open onto the heart.
	links.append({"a": "crossing", "b": "f3", "gate": "guard"})
	links.append({"a": "crossing", "b": "g3", "gate": "guard"})
	links.append({"a": "s3", "b": "heart", "gate": "guard"})
	links.append({"a": "m3", "b": "heart", "gate": "guard"})
	return {
		"name": "Four Realms",
		"description": "Four realms around your castle, each with its own master, and the dragon's throne at the heart of the land.",
		"sizes": ["XL"],
		"start": {"anchor": "edge"},
		"mirror": true,
		"zones": zones,
		"links": links,
	}
