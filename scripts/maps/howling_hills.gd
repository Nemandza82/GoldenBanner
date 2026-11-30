extends RefCounted
## Map 2: Howling Hills (Easy, S). Wolf dens in the hills, led by dire wolves, and a boar den;
## the first raids on the town. Introduces castle Lv2, the Rangers' Guild (Ranger), the
## Monastery (Monk) and the Marketplace.


static func info() -> Dictionary:
	return {
		"name": "Howling Hills",
		# --- Quests ---
		"lair_hp_mult": 2.4,
		"story": {"intro": "The hills howl every night, my lord. The villages beg you to hold until spring.",
			"outro": "Spring comes to the hills, and the howling fades."},
		"objectives": [
			{"id": "survive", "kind": "survive", "time": 1080, "text": "Hold out until spring"},
			{"id": "clear", "kind": "destroy_lairs", "tag": "*", "text": "...or destroy every lair"},
			{"id": "win", "kind": "any_of", "of": ["survive", "clear"], "hud": false},
		],
		"lair_states": {"dire_den": "dormant"},
		"events": [
			{"id": "boars", "when": {"time": {"at": 240}}, "do": [{"say": "Boars charge: let a Warrior take the hit.", "style": "hint"}]},
			{"id": "howl", "when": {"time": {"at": 480}}, "if": {"lair_alive": "dire_den"},
				"do": [{"set_lair": {"id": "dire_den", "state": "awake"}}, {"say": "The howling grows. The Dire Den wakes.", "style": "banner"}]},
			{"id": "night_pack", "when": {"time": {"at": 720}},
				"do": [{"raid_now": {"from": "all", "size": 4, "warn": 15}}, {"say": "The night pack is coming!", "style": "banner"}]},
			{"id": "dire_wolf", "when": {"time": {"at": 960}},
				"do": [{"spawn": {"kind": "dire_wolf", "count": 1, "level": 2, "at": "lair:dire_den", "behavior": "raid", "id": "pack_leader"}},
					{"say": "A Dire Wolf leads the last hunt. Put a bounty on it!", "style": "hint"}]},
		],
		"description": ("The howling never stops in these hills. Dire wolves lead the packs, wild boars root "
			+ "in the thickets and both grow bolder with every moon, raiding your town. Grow your castle "
			+ "and clear out every den."),
		"objective": "Destroy all dens",
		"victory_text": "The hills fall silent at last.",
		"size": Vector2(2752, 1536), # S
		"starting_gold": 480,
		"max_castle_level": 2,
		"guild_lv4": false,
		# Easy, but the packs now raid the town (see Kingdom._update_raids).
		"raids": {"first": 120.0, "interval": 120.0, "min": 4, "growth": 1, "level": 1, "level_growth": 0.5,
			"pack": ["wolf", "wolf", "dire_wolf", "wolf", "wild_boar"], "size_cap": 10},
		"grace_period": 60.0,
		"den_growth_interval": 160.0,
		"den_growth_cap": 1,
		# Cumulative unlocks: map 1 + Rangers' Guild, Monastery, Marketplace.
		"buildings": ["guild_warrior", "tavern", "guard_tower", "blacksmith", "guild_ranger", "monastery", "marketplace"],
		"new": [
			{"icon": "res://assets/buildings/castle.png", "caption": "NEW", "text": "Castle Lv2, and raids on your town"},
			{"icon": "res://assets/ui/portrait_ranger.png", "caption": "NEW HERO", "text": "Rangers' Guild: archers who keep their distance"},
			{"icon": "res://assets/ui/portrait_monk.png", "caption": "NEW HERO", "text": "Monastery: Monks fight bare-handed and mend themselves (the first order you recruit there stays)"},
			{"icon": "res://assets/ui/icon_marketplace.png", "caption": "NEW BUILDING", "text": "Marketplace: heroes buy healing potions"},
			{"icon": "res://assets/ui/portrait_dire_wolf.png", "caption": "NEW ENEMIES", "text": "Dire wolves lead the packs; wild boars charge"},
		],
	}


static func generate(kit: MapGen) -> void:
	kit.keep_clear(Vector2.ZERO, kit.u(80))
	kit.place_dens([
		{"kind": "wolf", "spawn_interval": 18.0, "max_alive": 3, "max_hp": 500.0, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"], "spawn_interval": 19.0, "max_alive": 2,
			"max_hp": 450.0, "min_level": 1, "max_level": 2},
		{"kind": "wolf", "name": "Boar Thicket", "lair": "sacred_grove", "enemies": ["wild_boar", "wolf"], "spawn_interval": 24.0, "max_alive": 1,
			"max_hp": 450.0, "min_level": 1, "max_level": 1},
	], {"min_from_castle": kit.u(140), "first_spawn": 10.0, "path_width": kit.u(22)})

	# Hilly land: rock fields and ruins, open slopes between small woods.
	kit.random_roads([2, 4])
	kit.random_patches([4, 7])
	kit.random_forests([4, 6], [kit.u(22), kit.u(42)])
	kit.scatter_obstacles("pond", [1, 2])
	kit.scatter_obstacles("ruins", [1, 3])
	kit.scatter_clusters("rock", [4, 6], [4, 7])
	kit.scatter("bush", 60)
	kit.scatter("flowers", 55)
