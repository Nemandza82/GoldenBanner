class_name Config
extends RefCounted
## Balance values and definitions (buildings, heroes, monsters, actions, abilities, gear).
## Ported from the Roblox prototype (MajestyBlox); distances and unit speeds converted at
## 5 px per stud (Roblox ratios kept: warrior 12 -> 60, rogue 15 -> 75, wolf 14 -> 70 px/s).

# --- Economy --------------------------------------------------------------------
const STARTING_GOLD := 300
## Gold the kingdom gets for every monster killed (by anyone).
const KILL_REWARD_KINGDOM := 5
## Reward choices of the bounty stepper in the selection panel.
const BOUNTY_AMOUNTS: Array[int] = [25, 50, 100, 200, 400]
const DEFAULT_BOUNTY_INDEX := 1
## Explore flags are planted from the build bar with this reward.
const EXPLORE_FLAG_REWARD := 50
## Share (%) of what heroes spend at the blacksmith that the kingdom keeps.
const SHOP_TAX := 50
## Wounded heroes with at least this much gold rest at a tavern and pay per second.
const TAVERN_MIN_GOLD := 10
const TAVERN_GOLD_PER_SECOND := 3.0

# --- Map / building ---------------------------------------------------------------
## Defaults; each map's info() (scripts/maps/<id>.gd) can override them.
const OBJECTIVE := "Destroy all monster lairs"
const VICTORY_TEXT := "The land is safe once more."
const DEFEAT_TEXT := "Your castle has fallen."
## Peaceful time at the start: dens neither spawn nor grow.
const GRACE_PERIOD := 45.0
## Buildings must stand inside an isometric ellipse (layout.build_radius wide, this flat).
const BUILD_ELLIPSE_Y := 0.6
## Highest building level reachable (maps override with max_building_level).
const MAX_BUILDING_LEVEL := 1
## Fraction of max HP a freshly placed building starts with.
const CONSTRUCTION_START_HEALTH := 0.1
const BUILD_ORDER: Array[String] = ["guild_warrior", "tavern", "blacksmith"]
## Heroes are few and precious: one guild per hero type; a second guild of each type becomes
## available at this castle level and costs SECOND_GUILD_COST_MULT times the first.
const SECOND_GUILD_CASTLE_LEVEL := 3
const SECOND_GUILD_COST_MULT := 2.0

# --- Heroes -------------------------------------------------------------------------
const HERO_RETREAT_FRACTION := 0.3
## Free healing at the castle (HP per second).
const HERO_HEAL_PER_SECOND := 15.0
const HERO_WANDER_RADIUS := 200.0
## Heroes always fight back against monsters this close.
const SELF_DEFENSE_RANGE := 50.0
## Warriors rush to monsters attacking a building this close to them.
const DEFEND_RANGE := 450.0
## Heroes pick the bounty with the best reward * bias / (distance + this).
const BOUNTY_DISTANCE_BIAS := 300.0
## A hero this close to an explore flag claims it.
const EXPLORE_REACH := 24.0
# --- Hero levels (1-10). Levels persist for the whole map; every level matters. -----------
const HERO_MAX_LEVEL := 10
## Total XP needed to reach level i + 2 (index 0 = level 2). Additive pace (each level needs
## 40 more XP than the last) so a good hero reaches level 5 mid-map and 7-8 only as a veteran.
const XP_TO_LEVEL: Array[int] = [40, 120, 240, 400, 600, 840, 1120, 1440, 1800]
## XP for a kill: XP_PER_MONSTER_LEVEL * monster level, scaled by the level difference:
## +XP_ABOVE per level the monster is above the hero, -XP_BELOW per level below (veterans gain
## little from small fry), clamped to XP_DIFF_RANGE.
const XP_PER_MONSTER_LEVEL := 10.0
const XP_ABOVE := 0.25
const XP_BELOW := 0.3
const XP_DIFF_RANGE := [0.1, 2.0]
## Veteran pride: from VETERAN_FROM_LEVEL a hero ignores rewards below
## VETERAN_BOUNTY_PER_LEVEL gold per level above VETERAN_FROM_LEVEL - 1.
const VETERAN_FROM_LEVEL := 4
const VETERAN_BOUNTY_PER_LEVEL := 25
## A destroyed den gives this much XP to every hero within XP_SHARE_RADIUS of it.
const XP_DEN := 150
const XP_SHARE_RADIUS := 450.0
## Reaching an explore flag.
const XP_FLAG := 10
## Expertise by level (like a proficiency bonus): [from level, damage bonus, dodge chance].
const EXPERTISE := [[1, 0.0, 0.0], [5, 0.15, 0.05], [9, 0.3, 0.1]]
## Training at these levels: +STAT_BOOST of max HP (brave heroes) or damage (greedy ones).
const STAT_BOOST_LEVELS: Array[int] = [4, 8]
const STAT_BOOST := 0.15
## Personal features by class and level (stack with the guild's abilities).
const HERO_FEATURES := {
	"warrior": {
		3: {"id": "second_wind", "name": "Second Wind", "description": "Once per fight, heals 30% when below 35% HP."},
		5: {"id": "extra_attack", "name": "Extra Attack", "description": "Attacks much faster (x1.65)."},
		7: {"id": "tough", "name": "Tough as Iron", "description": "Takes 15% less damage."},
		9: {"id": "unbreakable", "name": "Unbreakable", "description": "20% chance to shrug off a hit."},
	},
	"rogue": {
		3: {"id": "quick_escape", "name": "Quick Escape", "description": "Flees much faster."},
		5: {"id": "sneak_attack", "name": "Sneak Attack", "description": "Big extra damage against foes already fighting another hero; grows every 2 levels."},
		7: {"id": "slippery", "name": "Slippery", "description": "Dodges half the bites of raiding packs."},
		9: {"id": "elusive", "name": "Elusive", "description": "15% chance to dodge any hit."},
	},
}
const SECOND_WIND_BELOW := 0.35
const SECOND_WIND_HEAL := 0.3
## Seconds without taking damage before Second Wind is ready again (a new fight).
const SECOND_WIND_RESET := 10.0
const EXTRA_ATTACK_SPEED := 1.65
const TOUGH_DAMAGE_TAKEN := 0.85
const UNBREAKABLE_CHANCE := 0.2
const QUICK_ESCAPE_SPEED := 1.6
## Sneak Attack damage per 2 hero levels (from level 5: level 5-6 = 3 steps).
const SNEAK_PER_2_LEVELS := 4.0
const SLIPPERY_DODGE := 0.5
const ELUSIVE_DODGE := 0.15
## Resting: an idle hero below this HP fraction walks (calmly) to rest; a resting or fleeing
## hero goes back out at its personal rest_until fraction (see HEROES "rest_until").
const IDLE_REST_BELOW := 0.85
## Passive regeneration (HP/s) after REGEN_DELAY seconds without taking damage.
const REGEN_PER_SECOND := 1.5
const REGEN_DELAY := 5.0
## Speed multiplier of a hero fleeing from monsters.
const FLEE_SPEED_MULT := 1.35
## Hurt heroes weigh rewards by their health: factor = HURT_MIN + (1 - HURT_MIN) * hp^2.
const HURT_MIN := 0.2
## Heroes share targets: score / (1 + pursuers), and at most this many heroes per target.
const MAX_PURSUERS := {"flags": 2, "monsters": 2, "lairs": 6}
## Rogues with nothing worth doing may go drinking at a tavern (chance per second while idle):
## they spend gold (the kingdom keeps the tavern tax), ignore raids and leave for a good bounty,
## when the time is up or the gold runs out. Time is scaled by greed and gold carried.
const ROGUE_DRINK_CHANCE := 0.06
const ROGUE_DRINK_TIME := [15.0, 40.0]
const ROGUE_DRINK_GOLD_PER_SECOND := 1.0
const ROGUE_DRINK_MIN_GOLD := 5
## Rogues bolt when this many monsters are within CROWD_RADIUS.
const ROGUE_CROWD := 2
const CROWD_RADIUS := 110.0

# --- Dens / monsters --------------------------------------------------------------
## A den under attack spawns its next monster within this many seconds.
const DEN_DEFENSE_SPAWN_DELAY := 3.0
## Every this many seconds all dens spawn one level higher (up to DEN_GROWTH_CAP).
const DEN_GROWTH_INTERVAL := 100.0
const DEN_GROWTH_CAP := 2
## Each monster level above 1 adds these fractions of the base stats.
const MONSTER_LEVEL := {"health": 0.3, "damage": 0.25, "reward": 0.5}

## Raid pack members only turn on heroes this close (they keep marching on the town).
const RAIDER_AGGRO := 45.0
## Den defaults; each den in a map layout can override any of these.
const DEN := {
	"name": "Wolf Den",
	"enemy": "wolf",
	"max_hp": 400.0,
	"radius": 58.0,
	"first_spawn_delay": 15.0,
	"spawn_interval": 10.0,
	"max_alive": 6,
	"gold_reward": 100,
	"min_level": 1,
	"max_level": 1,
}
## Monster kinds we have art for; dens of other kinds spawn this one until they get art.
const FALLBACK_ENEMY := "wolf"

const ENEMIES := {
	"wolf": {
		"name": "Wolf",
		"plural": "Wolves",
		"description": "Fast hunters that roam in packs.",
		"max_hp": 28.0,
		"damage": 5.0,
		"attack_range": 6.0,
		"attack_cooldown": 0.9,
		"attack_windup": 0.25,
		"speed": 70.0,
		"aggro": 160.0,
		"radius": 12.0,
		"bar_height": 40.0,
		"gold_reward": 8,
	},
}

# --- Fog of war ------------------------------------------------------------------
const FOG_CELL := 32
const FOG_UPDATE := 0.25
## Sight radii (prototype studs x MapGen.STUD).
const CASTLE_SIGHT := 420.0
const BUILDING_SIGHT := 196.0
const HERO_SIGHT := 220.0
const FLAG_SIGHT := 84.0

# --- Buildings ----------------------------------------------------------------------
## Stats that change with level live in "levels" (index 0 = level 1). A level may grant
## its guild's heroes an ability.
const BUILDINGS := {
	"castle": {
		"name": "Castle",
		"description": "Your seat of power. Earns gold every second; if it falls, the battle is lost.",
		"cost": 0,
		"radius": 64.0,
		"actions": ["upgrade"],
		"levels": [
			{"max_hp": 1500.0, "income": 3},
			{"upgrade_cost": 300, "max_hp": 2000.0, "income": 5},
			{"upgrade_cost": 600, "max_hp": 2600.0, "income": 8},
		],
	},
	"guild_warrior": {
		"name": "Warriors' Guild",
		"description": "Trains warriors: sturdy fighters who hunt monsters and defend your buildings.",
		"cost": 200,
		"build_time": 8.0,
		"radius": 56.0,
		"recruits": "warrior",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 400.0, "hero_capacity": 4},
			{"upgrade_cost": 250, "max_hp": 600.0, "hero_capacity": 4, "ability": "shield_wall"},
			{"upgrade_cost": 450, "max_hp": 850.0, "hero_capacity": 4, "ability": "cleave"},
			# Level 4: one more hero slot (slots grow slowly); needs a level-3 castle.
			{"upgrade_cost": 700, "max_hp": 1100.0, "hero_capacity": 5, "requires_castle": 3},
		],
	},
	"tavern": {
		"name": "Tavern",
		"description": "Rogues are hired here. Wounded heroes with gold rest here and pay for it; you keep the tax.",
		"cost": 180,
		"build_time": 8.0,
		"radius": 56.0,
		"recruits": "rogue",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 350.0, "hero_capacity": 4, "heal_rate": 30, "tax": 60},
			{"upgrade_cost": 220, "max_hp": 500.0, "hero_capacity": 4, "heal_rate": 45, "tax": 75, "ability": "backstab"},
			{"upgrade_cost": 400, "max_hp": 700.0, "hero_capacity": 4, "heal_rate": 60, "tax": 90, "ability": "vanish"},
			{"upgrade_cost": 650, "max_hp": 900.0, "hero_capacity": 5, "heal_rate": 70, "tax": 90, "requires_castle": 3},
		],
	},
	"blacksmith": {
		"name": "Blacksmith",
		"description": "Forges weapons and armor. Each level unlocks a better tier that heroes buy with their gold.",
		"cost": 250,
		"build_time": 9.0,
		"radius": 50.0,
		"shop": "gear",
		"actions": ["upgrade"],
		"levels": [
			{"max_hp": 400.0, "gear_tier": 1},
			{"upgrade_cost": 250, "max_hp": 550.0, "gear_tier": 2},
			{"upgrade_cost": 450, "max_hp": 750.0, "gear_tier": 3},
		],
	},
}

## Level stats in the order upgrade descriptions list them: [key, label, suffix].
const LEVEL_STATS := [
	["max_hp", "Health", ""],
	["income", "Income", "/s"],
	["hero_capacity", "Heroes", ""],
	["heal_rate", "Healing", "/s"],
	["tax", "Tax", "%"],
	["gear_tier", "Gear tier", ""],
]

# --- Heroes -------------------------------------------------------------------------
## greed / explore scale how attractive bounties / explore flags are (1 = normal).
const HEROES := {
	"warrior": {
		"name": "Warrior",
		"description": "Sturdy melee fighter.",
		"cost": 110,
		"max_hp": 130.0,
		"damage": 14.0,
		"attack_range": 8.0,
		"attack_cooldown": 1.0,
		"attack_windup": 0.22,
		"speed": 60.0,
		"aggro": 250.0,
		"greed": 1.0,
		"explore": 1.0,
		"retreat": 0.3,
		# Max HP gained per level (hit die).
		"hp_per_level": 11.0,
		# Personality, rolled per hero within these ranges (shown in the hero panel):
		# greed (bounty appeal), retreat (flee below this HP), rest_until (go back out at this HP).
		"greed_range": [0.8, 1.3],
		"retreat_range": [0.2, 0.35],
		"rest_until_range": [0.8, 0.95],
	},
	"rogue": {
		"name": "Rogue",
		"description": "Deadly and greedy: lives for bounties, bolts when it gets crowded.",
		"cost": 125,
		"max_hp": 85.0,
		"damage": 18.0,
		"attack_range": 6.0,
		"attack_cooldown": 0.8,
		"attack_windup": 0.15,
		"speed": 75.0,
		"aggro": 200.0,
		"greed": 2.0,
		"explore": 1.0,
		"retreat": 0.5,
		"hp_per_level": 7.0,
		"greed_range": [1.7, 2.5],
		"retreat_range": [0.45, 0.6],
		"rest_until_range": [0.9, 1.0],
	},
}

## Abilities granted by guild upgrades to that guild's heroes.
const ABILITIES := {
	"shield_wall": {"name": "Shield Wall", "description": "Warriors take 25% less damage.", "damage_taken": 0.75},
	"cleave": {"name": "Cleave", "description": "Warrior attacks also hit nearby enemies for half damage.",
		"radius": 30.0, "fraction": 0.5},
	"backstab": {"name": "Backstab", "description": "Rogues have a 25% chance to deal triple damage.",
		"chance": 0.25, "multiplier": 3.0},
	"vanish": {"name": "Vanish", "description": "A rogue about to fall vanishes for a few seconds and slips away.",
		"at_fraction": 0.25, "duration": 5.0, "cooldown": 30.0},
}

## Blacksmith gear: a hero buys tier N (weapon and armor separately) once the smithy reaches
## level N. Bonuses replace the previous tier's.
const GEAR := {
	"weapon": [
		{"name": "Iron Sword", "cost": 40, "damage": 3.0},
		{"name": "Steel Sword", "cost": 80, "damage": 6.0},
		{"name": "Runed Blade", "cost": 140, "damage": 10.0},
	],
	"armor": [
		{"name": "Leather Armor", "cost": 40, "health": 15.0},
		{"name": "Chain Mail", "cost": 80, "health": 35.0},
		{"name": "Plate Armor", "cost": 140, "health": 60.0},
	],
}

# --- Selection-panel actions ----------------------------------------------------------
const ACTIONS := {
	"recruit": {"name": "Recruit", "description": "Hire a hero."},
	"upgrade": {"name": "Upgrade", "description": "Improve this building."},
	"bounty": {"name": "Add Reward", "description": "Bigger rewards attract heroes from farther away."},
}


## The building definition with the given level's values merged over it.
static func building_stats(kind: String, level: int) -> Dictionary:
	var def: Dictionary = BUILDINGS[kind]
	var stats := def.duplicate()
	stats.erase("levels")
	var levels: Array = def["levels"]
	if level >= 1 and level <= levels.size():
		stats.merge(levels[level - 1], true)
	return stats


static func max_level(kind: String) -> int:
	return (BUILDINGS[kind]["levels"] as Array).size()


## Cost to go from `level` to level + 1, or -1 if there is no next level.
static func upgrade_cost(kind: String, level: int) -> int:
	var levels: Array = BUILDINGS[kind]["levels"]
	if level >= levels.size():
		return -1
	return int(levels[level].get("upgrade_cost", -1))


## Abilities a guild at `level` grants its heroes (all levels up to and including it).
static func abilities_for(kind: String, level: int) -> Array[String]:
	var out: Array[String] = []
	var levels: Array = BUILDINGS[kind]["levels"]
	for i in mini(level, levels.size()):
		if levels[i].has("ability"):
			out.append(levels[i]["ability"])
	return out


## Short description of what the next level improves, e.g. "Health 400→600".
static func describe_upgrade(kind: String, level: int) -> String:
	var now := building_stats(kind, level)
	var nxt := building_stats(kind, level + 1)
	var parts: Array[String] = []
	for s: Array in LEVEL_STATS:
		var key: String = s[0]
		if now.has(key) and nxt.has(key) and now[key] != nxt[key]:
			parts.append("%s %d→%d%s" % [s[1], int(now[key]), int(nxt[key]), s[2]])
	var text := ", ".join(parts)
	var levels: Array = BUILDINGS[kind]["levels"]
	if level < levels.size() and levels[level].has("ability"):
		var a: Dictionary = ABILITIES[levels[level]["ability"]]
		text += "\nUnlocks %s: %s" % [a["name"], a["description"]]
	return text


## Plural display name of a monster kind ("wolf" -> "Wolves"); uses the "plural" field,
## else English rules on the name.
static func plural(kind: String) -> String:
	var def: Dictionary = ENEMIES.get(kind, {"name": kind.capitalize()})
	if def.has("plural"):
		return def["plural"]
	var n: String = def["name"]
	if n.ends_with("f"):
		return n.left(-1) + "ves"
	if n.ends_with("s") or n.ends_with("sh") or n.ends_with("ch") or n.ends_with("x"):
		return n + "es"
	if n.ends_with("y") and not "aeiou".contains(n[n.length() - 2]):
		return n.left(-1) + "ies"
	return n + "s"


## The player's bounty on something, as a panel line.
static func bounty_line(bounty: int) -> String:
	return "[color=#ffd250]Bounty: %dg[/color]" % bounty if bounty > 0 else "Bounty: none (add a reward below)"


static func is_bounty_amount(amount: int) -> bool:
	return BOUNTY_AMOUNTS.has(amount)
