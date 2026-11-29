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
const TAVERN_GOLD_PER_SECOND := 1.5

# --- Map / building ---------------------------------------------------------------
## Defaults; each map's info() (scripts/maps/<id>.gd) can override them.
const OBJECTIVE := "Destroy all monster lairs"
const VICTORY_TEXT := "The land is safe once more."
const DEFEAT_TEXT := "Your castle has fallen."
## Peaceful time at the start: dens neither spawn nor grow.
const GRACE_PERIOD := 45.0
## Buildings must stand inside an isometric ellipse (layout.build_radius wide, this flat).
const BUILD_ELLIPSE_Y := 0.6
## The build zone grows as you build: the castle's ellipse (layout.build_radius) plus one around
## every finished building with radius BUILD_AREA_FACTOR x its lot half-width (base point = the
## building's ground anchor, never its sprite).
const BUILD_AREA_FACTOR := 1.4
## Ground gap between two building footprints (px, measured on the isometric diamonds).
const BUILD_GAP := 30.0
## Highest castle level reachable (maps override with max_castle_level). Building levels can
## not exceed the castle level, except a guild's level 4 (+1 hero slot).
const MAX_CASTLE_LEVEL := 1
## Names of the castle levels.
const CASTLE_NAMES := ["Keep", "Castle", "Stronghold"]
## Fraction of max HP a freshly placed building starts with.
const CONSTRUCTION_START_HEALTH := 0.1
const BUILD_ORDER: Array[String] = ["guild_warrior", "tavern", "guild_ranger", "guard_tower", "marketplace", "blacksmith"]
## Recruiting and upgrades take time. A guild trains one hero at a time with up to
## RECRUIT_QUEUE_MAX waiting (paid when queued, counted against capacity at once); recruiting
## pauses while the guild is being upgraded. Upgrade times are per level ("upgrade_time").
const RECRUIT_QUEUE_MAX := 2
const UPGRADE_CANCEL_REFUND := 0.75
## Heroes are few and precious: one guild per hero type; a second guild of each type becomes
## available at this castle level and costs SECOND_GUILD_COST_MULT times the first.
const SECOND_GUILD_CASTLE_LEVEL := 3
const SECOND_GUILD_COST_MULT := 2.0

# --- Heroes -------------------------------------------------------------------------
const HERO_RETREAT_FRACTION := 0.3
## Free healing at the castle (HP per second).
const HERO_HEAL_PER_SECOND := 4.0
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
	"ranger": {
		3: {"id": "steady_aim", "name": "Steady Aim", "description": "Shoots 20 px farther."},
		5: {"id": "double_shot", "name": "Double Shot", "description": "Shoots much faster (x1.65)."},
		7: {"id": "camouflage", "name": "Camouflage", "description": "15% chance to dodge melee attacks."},
		9: {"id": "deadeye", "name": "Deadeye", "description": "20% chance for a double-damage shot."},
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
const REGEN_PER_SECOND := 1.0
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
## Other heroes also stop by the tavern for a drink or a meal now and then (HEROES
## "drink_chance" per idle second, "drink_time"), more likely shortly after a fight or a
## level-up (x DRINK_AFTER_FIGHT_MULT within DRINK_AFTER_FIGHT seconds), never during a raid.
const DRINK_AFTER_FIGHT := 20.0
const DRINK_AFTER_FIGHT_MULT := 3.0
## Loot from fallen heroes: a bag with their gold, unused potions and LOOT_GEAR_SHARE of what
## their gear cost. It lies for LOOT_LIFETIME seconds. Who fetches it depends on the class
## (HEROES "loot_bias", "loot_max_dist", "loot_safe", "loot_no_crowd", "loot_mode"):
## greedy heroes (greed >= LOOT_GREEDY) detour for it by the reward formula.
const LOOT_GEAR_SHARE := 0.5
const LOOT_LIFETIME := 120.0
const LOOT_GREEDY := 1.6
## "Safe" means no monster within this distance of the bag.
const LOOT_SAFE_RADIUS := 150.0
const LOOT_REACH := 22.0
## Entering buildings (no flicker at the door): a hero goes in only after ENTER_CALM seconds
## without a monster in melee range, stays at least MIN_STAY seconds (unless thrown out or
## broke), and can't go back in for REENTER_COOLDOWN seconds after leaving.
const ENTER_CALM := 1.5
const MIN_STAY := 2.0
const REENTER_COOLDOWN := 3.0
## A hero kept from entering this long (monsters keep it busy at the door) fights them, or goes
## to the other healing building (tavern <-> castle) for REST_SWITCH_TIME seconds.
const ENTER_MAX_WAIT := 4.0
const REST_SWITCH_TIME := 20.0
## Town workers: the castle keeps WORKERS_BASE + castle level of them and replaces a dead one
## after WORKER_REPLACE_TIME. Buildings build/upgrade by themselves; each working worker adds
## WORK_BONUS[i] to the speed (diminishing). Workers repair WORKER_REPAIR_HP HP/s and run to the
## castle when a monster hits them.
const WORKER := {
	"name": "Worker", "max_hp": 40.0, "speed": 55.0,
	"placeholder": {"art": "warrior", "tint": Color(0.85, 0.72, 0.55), "scale": 0.85},
}
const WORKERS_BASE := 1
const WORKER_REPLACE_TIME := 30.0
const WORK_BONUS := [1.0, 0.5, 0.25, 0.125]
const WORKER_REPAIR_HP := 6.0
## Workers keep working with monsters around; they run for the castle only when hit
## (user decision). WORKER_FLEE_RADIUS > 0 would also make them flee from a monster that close.
const WORKER_FLEE_ON_DAMAGE := true
const WORKER_FLEE_RADIUS := 0.0
## A worker hiding in the castle comes out after this many seconds without a monster within
## WORKER_CALM_RADIUS of the castle and of its job.
const WORKER_HIDE_CALM := 5.0
const WORKER_CALM_RADIUS := 160.0
## Fleeing workers run this much faster (panic).
const WORKER_FLEE_SPEED := 1.35
## A fleeing worker slips into the castle from this close to its base (any side, not only the door).
const WORKER_ENTER_MARGIN := 30.0
## Monsters go for a worker this close to them.
const WORKER_AGGRO := 60.0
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
	# Mountain cave: bandits swarm and rob heroes; cave trolls are slow, tough and regenerate.
	"bandit": {
		"name": "Bandit",
		"plural": "Bandits",
		"description": "Hunts your heroes and steals their gold. Kill it to get the loot back.",
		"max_hp": 50.0, "damage": 6.0, "attack_range": 6.0, "attack_cooldown": 1.1, "attack_windup": 0.25,
		"speed": 55.0, "aggro": 200.0, "radius": 11.0, "bar_height": 52.0, "gold_reward": 14,
		"steal_gold": 8, "prefers_heroes": true,
		"placeholder": {"art": "rogue", "tint": Color(0.85, 0.7, 0.55)},
	},
	"cave_troll": {
		"name": "Cave Troll",
		"plural": "Cave Trolls",
		"description": "Huge and slow, and its wounds close by themselves.",
		"max_hp": 160.0, "damage": 14.0, "attack_range": 10.0, "attack_cooldown": 1.5, "attack_windup": 0.35,
		"speed": 40.0, "aggro": 140.0, "radius": 18.0, "bar_height": 70.0, "gold_reward": 30,
		"regen": 3.0,
		"placeholder": {"art": "warrior", "tint": Color(0.6, 0.75, 0.55), "scale": 1.3},
	},
	# Graveyard: skeletons march relentlessly; wraiths float and hurl teal bolts that ignore armor.
	"skeleton": {
		"name": "Skeleton",
		"plural": "Skeletons",
		"description": "Relentless undead warriors risen from old graves.",
		"max_hp": 55.0, "damage": 8.0, "attack_range": 6.0, "attack_cooldown": 1.2, "attack_windup": 0.3,
		"speed": 40.0, "aggro": 140.0, "radius": 11.0, "bar_height": 52.0, "gold_reward": 14,
		"undead": true,
		"placeholder": {"art": "warrior", "tint": Color(0.85, 0.85, 0.8)},
	},
	"wraith": {
		"name": "Wraith",
		"plural": "Wraiths",
		"description": "A floating ghost that hurls teal bolts; its magic ignores armor and shields.",
		"max_hp": 70.0, "damage": 11.0, "attack_range": 90.0, "attack_cooldown": 1.6, "attack_windup": 0.3,
		"speed": 60.0, "aggro": 175.0, "radius": 11.0, "bar_height": 56.0, "gold_reward": 22,
		"undead": true, "ignores_armor": true, "prefers_heroes": true,
		"ranged": true, "projectile": "bolt", "projectile_speed": 260.0,
		"placeholder": {"art": "rogue", "tint": Color(0.55, 0.9, 0.85, 0.85)},
	},
}

## Lair types (building kinds). Each spawns a random kind from "enemies" (repeat a kind to
## make it more common). Map den entries choose one with "lair" and its strength with
## "lair_level" (1-3: more HP, stronger and more numerous spawns per level).
const LAIRS := {
	"lair": {"name": "Wolf Den", "enemies": ["wolf"]},
	"cave": {"name": "Mountain Cave", "enemies": ["bandit", "bandit", "cave_troll"],
		"placeholder": {"art": "lair", "tint": Color(0.85, 0.78, 0.65)}},
	"graveyard": {"name": "Graveyard", "enemies": ["skeleton", "skeleton", "wraith"],
		"placeholder": {"art": "lair", "tint": Color(0.7, 0.8, 0.9)}},
}
## Per lair level above 1: extra den HP fraction, extra monster levels, extra max alive.
const LAIR_LEVEL := {"hp": 0.5, "monster_levels": 1, "max_alive": 1}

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
## its guild's heroes an ability. Optional "exclusive_with": [kinds] makes buildings mutually
## exclusive per match (building one locks the others, e.g. Temple and Monastery).
const BUILDINGS := {
	"castle": {
		"name": "Castle",
		"description": "Your seat of power. Earns gold every second; if it falls, the battle is lost.",
		"cost": 0,
		"radius": 64.0,
		"actions": ["upgrade"],
		"levels": [
			{"max_hp": 1500.0, "income": 3},
			{"upgrade_cost": 300, "upgrade_time": 90.0, "max_hp": 2000.0, "income": 5, "requires_buildings": [2, 0]},
			{"upgrade_cost": 600, "upgrade_time": 180.0, "max_hp": 2600.0, "income": 8, "requires_buildings": [4, 1]},
		],
	},
	"guild_warrior": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Warriors' Guild",
		"description": "Trains warriors: sturdy fighters who hunt monsters and defend your buildings.",
		"cost": 200,
		"build_time": 8.0,
		"radius": 56.0,
		"recruits": "warrior",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 400.0, "hero_capacity": 4},
			{"upgrade_cost": 250, "upgrade_time": 60.0, "max_hp": 600.0, "hero_capacity": 4, "ability": "shield_wall"},
			{"upgrade_cost": 450, "upgrade_time": 120.0, "max_hp": 850.0, "hero_capacity": 4, "ability": "cleave"},
			# Level 4: one more hero slot (slots grow slowly); needs a level-3 castle.
			{"upgrade_cost": 700, "upgrade_time": 180.0, "max_hp": 1100.0, "hero_capacity": 5},
		],
	},
	"tavern": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Tavern",
		"description": "Rogues are hired here. Wounded heroes with gold rest here and pay for it; you keep the tax.",
		"cost": 180,
		"build_time": 8.0,
		"radius": 56.0,
		"recruits": "rogue",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 350.0, "hero_capacity": 4, "heal_rate": 6, "tax": 60},
			{"upgrade_cost": 220, "upgrade_time": 60.0, "max_hp": 500.0, "hero_capacity": 4, "heal_rate": 9, "tax": 75, "ability": "backstab"},
			{"upgrade_cost": 400, "upgrade_time": 120.0, "max_hp": 700.0, "hero_capacity": 4, "heal_rate": 12, "tax": 90, "ability": "vanish"},
			{"upgrade_cost": 650, "upgrade_time": 180.0, "max_hp": 900.0, "hero_capacity": 5, "heal_rate": 14, "tax": 90},
		],
	},
	"blacksmith": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Blacksmith",
		"description": "Forges weapons and armor. Each level unlocks a better tier that heroes buy with their gold.",
		"cost": 250,
		"build_time": 9.0,
		"radius": 50.0,
		"shop": "gear",
		"actions": ["upgrade"],
		"levels": [
			{"max_hp": 400.0, "gear_tier": 1},
			{"upgrade_cost": 250, "upgrade_time": 60.0, "max_hp": 550.0, "gear_tier": 2},
			{"upgrade_cost": 450, "upgrade_time": 120.0, "max_hp": 750.0, "gear_tier": 3},
		],
	},
	"guild_ranger": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 2,
		"name": "Rangers' Guild",
		"description": "Trains rangers: cautious archers who keep their distance and love exploring.",
		"cost": 250,
		"build_time": 9.0,
		"radius": 54.0,
		"recruits": "ranger",
		"actions": ["recruit", "upgrade"],
		"placeholder": {"art": "guild_warrior", "tint": Color(0.7, 0.9, 0.65)},
		"levels": [
			{"max_hp": 350.0, "hero_capacity": 4},
			{"upgrade_cost": 275, "upgrade_time": 60.0, "max_hp": 500.0, "hero_capacity": 4, "ability": "eagle_eye"},
			{"upgrade_cost": 475, "upgrade_time": 120.0, "max_hp": 700.0, "hero_capacity": 4, "ability": "volley"},
			{"upgrade_cost": 700, "upgrade_time": 180.0, "max_hp": 900.0, "hero_capacity": 5},
		],
	},
	"guard_tower": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Guard Tower",
		"description": "Shoots arrows at monsters that come close. Cheap, steady defense.",
		"cost": 150,
		"build_time": 6.0,
		"radius": 30.0,
		"actions": ["upgrade"],
		"tower": true,
		"placeholder": {"art": "blacksmith", "tint": Color(0.75, 0.75, 0.8)},
		"levels": [
			{"max_hp": 300.0, "damage": 8.0, "range": 175.0, "cooldown": 1.5},
			{"upgrade_cost": 150, "upgrade_time": 45.0, "max_hp": 450.0, "damage": 13.0, "range": 190.0, "cooldown": 1.3},
			{"upgrade_cost": 300, "upgrade_time": 90.0, "max_hp": 650.0, "damage": 20.0, "range": 210.0, "cooldown": 1.1},
		],
	},
	"marketplace": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 2,
		"name": "Marketplace",
		"description": "Adds income, and heroes buy healing potions here with their own gold.",
		"cost": 200,
		"build_time": 8.0,
		"radius": 54.0,
		"shop": "potion",
		"actions": ["upgrade"],
		"placeholder": {"art": "tavern", "tint": Color(0.95, 0.85, 0.6)},
		"levels": [
			{"max_hp": 350.0, "income": 2, "potion_tier": 1},
			{"upgrade_cost": 200, "upgrade_time": 60.0, "max_hp": 500.0, "income": 3, "potion_tier": 2},
			{"upgrade_cost": 350, "upgrade_time": 120.0, "max_hp": 700.0, "income": 4, "potion_tier": 3},
		],
	},
}

## Healing potions sold at the Marketplace (tier = marketplace level). A hero carries
## POTION_MAX and drinks one in the field below POTION_USE_AT of its HP.
const POTIONS := [
	{"name": "Minor Healing Potion", "cost": 15, "heal": 40},
	{"name": "Healing Potion", "cost": 25, "heal": 60},
	{"name": "Greater Healing Potion", "cost": 40, "heal": 80},
]
const POTION_MAX := 1
const POTION_USE_AT := 0.4
## Tower arrows and ranger arrows fly at this speed (px/s).
const ARROW_SPEED := 350.0

## Level stats in the order upgrade descriptions list them: [key, label, suffix].
const LEVEL_STATS := [
	["max_hp", "Health", ""],
	["income", "Income", "/s"],
	["hero_capacity", "Heroes", ""],
	["heal_rate", "Healing", "/s"],
	["tax", "Tax", "%"],
	["gear_tier", "Gear tier", ""],
	["potion_tier", "Potion tier", ""],
	["damage", "Damage", ""],
	["range", "Range", ""],
]

# --- Heroes -------------------------------------------------------------------------
## greed / explore scale how attractive bounties / explore flags are (1 = normal).
const HEROES := {
	"warrior": {
		"name": "Warrior",
		"description": "Sturdy melee fighter.",
		"cost": 110,
		# Seconds of training in the guild after paying.
		"train_time": 15.0,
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
		# Loot: takes a bag only when it is on the way (close by).
		"loot_bias": 0.6, "loot_max_dist": 150.0,
		# Tavern visits: chance per idle second and stay (s).
		"drink_chance": 0.015, "drink_time": [8.0, 20.0],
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
		"train_time": 12.0,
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
		# Loot: always, even mid-hunt, unless the bag sits in a crowd of monsters.
		"loot_bias": 2.5, "loot_no_crowd": true, "loot_line": "Finders keepers.",
		"drink_chance": 0.06, "drink_time": [15.0, 40.0],
		"greed_range": [1.7, 2.5],
		"retreat_range": [0.45, 0.6],
		"rest_until_range": [0.9, 1.0],
	},
	"ranger": {
		"name": "Ranger",
		"description": "Cautious archer: keeps its distance, picks easy targets, loves exploring.",
		"cost": 145,
		"train_time": 14.0,
		"max_hp": 90.0,
		"damage": 11.0,
		"attack_range": 90.0,
		"attack_cooldown": 1.3,
		"attack_windup": 0.2,
		"speed": 70.0,
		"aggro": 225.0,
		"greed": 1.0,
		"explore": 2.0,
		"retreat": 0.4,
		"hp_per_level": 8.0,
		# Loot: only when no monster is near the bag.
		"loot_bias": 1.0, "loot_safe": true,
		"drink_chance": 0.012, "drink_time": [8.0, 20.0],
		"greed_range": [0.8, 1.2],
		"retreat_range": [0.35, 0.5],
		"rest_until_range": [0.9, 1.0],
		"ranged": true,
		## Rangers back off when a foe gets this close (kiting).
		"kite_distance": 45.0,
		"placeholder": {"art": "rogue", "tint": Color(0.7, 0.95, 0.7)},
	},
}

## Abilities granted by guild upgrades to that guild's heroes.
const ABILITIES := {
	"eagle_eye": {"name": "Eagle Eye", "description": "Rangers shoot and see farther.",
		"range_bonus": 30.0, "sight_bonus": 70.0},
	"volley": {"name": "Volley", "description": "Rangers shoot up to 3 enemies at once.", "targets": 3},
	"shield_wall": {"name": "Shield Wall", "description": "Warriors take 25% less damage.", "damage_taken": 0.75},
	"cleave": {"name": "Cleave", "description": "Warrior attacks also hit nearby enemies for half damage.",
		"radius": 30.0, "fraction": 0.5},
	"backstab": {"name": "Backstab", "description": "Rogues have a 25% chance to deal triple damage.",
		"chance": 0.25, "multiplier": 3.0},
	"vanish": {"name": "Vanish", "description": "A rogue about to fall vanishes for a few seconds and slips away.",
		"at_fraction": 0.25, "duration": 5.0, "cooldown": 30.0},
}

## Gear every hero starts with (shown in the panel as "(base)"); bought tiers replace it.
const BASE_GEAR := {
	"warrior": {"weapon": "Worn Sword", "armor": "Padded Jerkin"},
	"rogue": {"weapon": "Rusty Dagger", "armor": "Leather Hood"},
	"ranger": {"weapon": "Hunting Bow", "armor": "Travel Cloak"},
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
	"recruit": {"name": "Recruit", "description": "Hire a hero: trained in the guild, walks out when ready."},
	"upgrade": {"name": "Upgrade", "description": "Improve this building."},
	"cancel_train": {"name": "Cancel Training", "description": "Stop the last hero in the queue (full refund)."},
	"cancel_upgrade": {"name": "Cancel Upgrade", "description": "Stop the upgrade (75% refund)."},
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
## Buildings a castle of `level` unlocks (castle_level == level), by name.
static func castle_unlocks(level: int) -> Array[String]:
	var out: Array[String] = []
	for k: String in BUILD_ORDER:
		if int(BUILDINGS[k].get("castle_level", 1)) == level:
			out.append(BUILDINGS[k]["name"])
	return out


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
	if kind == "castle":
		var unl := castle_unlocks(level + 1)
		text += "\nUnlocks: %s  ·  buildings up to Lv%d" % [", ".join(unl) if not unl.is_empty() else "second guilds", level + 1]
		var req: Array = levels[level].get("requires_buildings", [0, 0])
		if int(req[0]) > 0:
			text += "\nNeeds %d buildings%s" % [int(req[0]), (" (%d at Lv2+)" % int(req[1])) if int(req[1]) > 0 else ""]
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


## Shop item list for the panel (BBCode): items up to `tier` are for sale, higher tiers are
## shown greyed with the shop level they need.
static func shop_list(kind: String, tier: int) -> String:
	var lines: Array[String] = []
	if kind == "blacksmith":
		for t in GEAR["weapon"].size():
			var w: Dictionary = GEAR["weapon"][t]
			var a: Dictionary = GEAR["armor"][t]
			var row := "Tier %d: %s %dg (+%d dmg), %s %dg (+%d HP)" % [
				t + 1, w["name"], int(w["cost"]), int(w["damage"]), a["name"], int(a["cost"]), int(a["health"])]
			if t + 1 > tier:
				row = "[color=#77736b]%s  (Blacksmith Lv%d)[/color]" % [row, t + 1]
			lines.append(row)
	elif kind == "marketplace":
		for t in POTIONS.size():
			var p: Dictionary = POTIONS[t]
			var row := "%s %dg (heals %d)" % [p["name"], int(p["cost"]), int(p["heal"])]
			if t + 1 > tier:
				row = "[color=#77736b]%s  (Marketplace Lv%d)[/color]" % [row, t + 1]
			lines.append(row)
	return "\n".join(lines)


## Stand-in art for a building kind without its own sprite yet ("placeholder" in BUILDINGS or
## LAIRS), else the kind itself.
static func art_kind(kind: String) -> String:
	if Building.has_art(kind):
		return kind
	var def: Dictionary = BUILDINGS.get(kind, LAIRS.get(kind, {}))
	return def.get("placeholder", {}).get("art", kind)


## Tint for a building drawn with stand-in art (white when it has its own sprite).
static func art_tint(kind: String) -> Color:
	if Building.has_art(kind):
		return Color.WHITE
	var def: Dictionary = BUILDINGS.get(kind, LAIRS.get(kind, {}))
	return def.get("placeholder", {}).get("tint", Color.WHITE)


static func is_bounty_amount(amount: int) -> bool:
	return BOUNTY_AMOUNTS.has(amount)
