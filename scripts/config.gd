class_name Config
extends RefCounted
## Balance values and definitions (buildings, heroes, monsters, actions, abilities, gear).
## Ported from the Roblox prototype (MajestyBlox); distances and unit speeds converted at
## 5 px per stud (Roblox ratios kept: warrior 12 -> 60, rogue 15 -> 75, wolf 14 -> 70 px/s).

# --- Economy --------------------------------------------------------------------
## ONE starting purse for every map (user 2026-12-01): difficulty comes from waves, lairs and
## bosses, not from the purse. A map may differ only with a reason the player can read:
## info "starting_gold" + "starting_gold_reason" (check_maps fails otherwise). Random maps derive
## from it (size and difficulty multipliers in main.gd / difficulty.gd).
const STARTING_GOLD := 550
## Random maps: the purse grows by this share per map size step above S (each step doubles the
## area; ZoneGen.SIZE_ORDER): S x1.0, M x1.2, L x1.4, XL x1.6 (main.gd).
const RANDOM_GOLD_PER_STEP := 0.2
## Navigation grid cell (px): Game's AStarGrid2D and the Terrain's walkable mask use the same one.
const NAV_CELL := 16
## Gold the kingdom gets for every monster killed (by anyone).
const KILL_REWARD_KINGDOM := 5
## Reward choices of the bounty stepper in the selection panel.
const BOUNTY_AMOUNTS: Array[int] = [25, 50, 100, 200, 400]
const DEFAULT_BOUNTY_INDEX := 1
## Explore flags are planted from the build bar with this reward.
const EXPLORE_FLAG_REWARD := 50
## Share (%) of what heroes spend in a building that the kingdom keeps, unless the level sets
## its own "tax" (Tavern); Building.tax_rate.
const SHOP_TAX := 50
## What a hero pays per second while healing in a tavern (it goes there only if it can pay the
## whole heal, else the castle heals it free: Hero.can_pay_tavern).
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
## The build zone follows what your buildings see: the union of the fog-of-war vision circles of
## the castle (CASTLE_SIGHT) and every finished building (BUILDING_SIGHT), shrunk to
## BUILD_AREA_OF_VISION of their radius so nothing is built right at the dark edge (centers are
## ground anchors, never sprites). Unexplored or blocked land and lair surroundings stay off.
const BUILD_AREA_OF_VISION := 0.88
## No building closer than this to a living monster lair.
## (Kept above the guard tower's longest range, so a tower never shoots into a lair's door.)
const BUILD_DEN_CLEARANCE := 320.0
## THE spacing knob (user 2026-11-30): ground gap between two buildings' BASES (px along x, half
## of it along y). A base is the drawn ground outline incl. props (Building.base_of), so side by
## side the sprites never touch, while in depth the front roof may cover the back base.
## tools/check_spacing.gd checks it after any change.
const BUILD_GAP := 32.0
## Terrain dressing on meadows (scripts/terrain.gd): multipliers for the number of single small
## details (tufts, flowers, pebbles) and of hand-made looking groups (bushes, thickets, flower
## patches). 1.0 = current look, 0.5 = half, 2.0 = double.
const TERRAIN_DETAIL_DENSITY := 0.7
const TERRAIN_GROUP_DENSITY := 0.7
## Highest castle level reachable (maps override with max_castle_level). Building levels can
## not exceed the castle level, except a guild's level 4 (+1 hero slot).
const MAX_CASTLE_LEVEL := 1
## Names of the castle levels.
const CASTLE_NAMES := ["Keep", "Castle", "Stronghold"]
## Fraction of max HP a freshly placed building starts with.
const CONSTRUCTION_START_HEALTH := 0.1
const BUILD_ORDER: Array[String] = ["guild_warrior", "tavern", "guild_ranger", "guard_tower", "marketplace", "blacksmith", "monastery", "wizard_tower", "guild_knight", "guild_berserker"]
## Recruiting and upgrades take time. A guild trains one hero at a time with up to
## RECRUIT_QUEUE_MAX waiting (paid when queued, counted against capacity at once); recruiting
## pauses while the guild is being upgraded. Upgrade times are per level ("upgrade_time").
const RECRUIT_QUEUE_MAX := 2
const UPGRADE_CANCEL_REFUND := 0.75
## Cancelling a building under construction gives back this share of what it cost.
const BUILD_CANCEL_REFUND := 0.75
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
# --- Hero levels (1-20, D&D 5e structure). Levels persist for the whole map. --------------
## Levels 1-10 keep the campaign pace; 11-20 ("epic") are steep and need strong enemies, so they
## happen only on big random maps. Power target (HP x DPS, Lanchester): level 20 ~ 15-20 level-1
## heroes in a straight fight, with big steps at 5, 11 and 17 (features + expertise).
const HERO_MAX_LEVEL := 20
## Total XP needed to reach level i + 2 (index 0 = level 2). 2-10: additive (+40 per level),
## 11-20: steep.
const XP_TO_LEVEL: Array[int] = [40, 120, 240, 400, 600, 840, 1120, 1440, 1800,
	2600, 3600, 4900, 6500, 8500, 11000, 14000, 17500, 21500, 26000]
## Level-up growth. HP: the class hit die ("hp_per_level") per level, x EPIC_HP_MULT from level
## 11. Damage: +1 per level up to 10, then + EPIC_DAMAGE_GROWTH x the class's base damage.
const EPIC_FROM_LEVEL := 11
const EPIC_HP_MULT := 2.0
const EPIC_DAMAGE_GROWTH := 0.1
## Armor: flat damage taken off every hit (min MIN_DAMAGE_FRACTION of the hit lands), so swarms
## of weak monsters barely scratch an epic hero. Heroes: ARMOR_PER_EPIC_LEVEL per level from 11
## plus features ("armor"); monsters: MONSTER_LEVEL "armor" per level above 10.
const ARMOR_PER_EPIC_LEVEL := 0.3
const MIN_DAMAGE_FRACTION := 0.1
## XP for a kill: XP_PER_MONSTER_LEVEL * monster level, whatever the hero's level (no penalty for
## weaker monsters, user 2026-12-01: XP_TO_LEVEL is the brake), +XP_ABOVE per level the monster is
## above the hero, at most x XP_ABOVE_MAX.
const XP_PER_MONSTER_LEVEL := 10.0
const XP_ABOVE := 0.25
const XP_ABOVE_MAX := 2.0
## Veteran pride: from VETERAN_FROM_LEVEL a hero ignores rewards below
## VETERAN_BOUNTY_PER_LEVEL gold per level above VETERAN_FROM_LEVEL - 1.
const VETERAN_FROM_LEVEL := 4
const VETERAN_BOUNTY_PER_LEVEL := 25
## A destroyed den gives XP_DEN x its lair level to every hero within XP_SHARE_RADIUS of it.
const XP_DEN := 150
## Unique bosses (user decision 2026-12-01): no levels. Their ENEMIES numbers are the CAMPAIGN
## numbers (balanced for the party expected there, "campaign_party": [heroes, level]); a slain boss
## gives its "xp" to every hero within XP_SHARE_RADIUS; its summons have a fixed "summon_level".
## Random maps derive a block per map size from those numbers (Config.boss_block; never written by
## hand): HP and XP x the expected party's damage on that size / the campaign party's, damage x the
## expected tank's HP / the campaign tank's (class growth of a Warrior, Config.hero_curve). A boss
## appears only on its "sizes". BOSS_SIZE_PARTY: the party a size expects at its boss ([heroes,
## level]); BOSS_SIZE_SUMMON_LEVEL: its summons' level there (size names: ZoneGen.SIZE_ORDER; the
## new M is the midpoint of S and L, rounded half up, the rule of every per-size table). Difficulty
## scales a random map's boss HP and damage separately (BOSS_DIFFICULTY_MULT, Easy..Extra Hard).
const BOSS_SIZE_PARTY := {"XS": [4, 6], "S": [5, 10], "M": [6, 12], "L": [6, 14], "XL": [7, 18]}
const BOSS_SIZE_SUMMON_LEVEL := {"XS": 4, "S": 7, "M": 9, "L": 11, "XL": 15}
const BOSS_DIFFICULTY_MULT := {"hp": [0.75, 1.0, 1.2, 1.4, 1.6], "damage": [0.85, 1.0, 1.1, 1.2, 1.3]}
const XP_SHARE_RADIUS := 450.0
## Reaching an explore flag (about 3 level-1 wolves: a flag is a long, risky walk; only the
## Ranger also earns XP for the fog he uncovers, Config.SCOUT_XP_PER_CELL).
const XP_FLAG := 30
## Expertise by level (like the proficiency bonus +2..+6 at 1/5/9/13/17):
## [from level, damage bonus, dodge chance].
const EXPERTISE := [[1, 0.0, 0.0], [5, 0.15, 0.05], [9, 0.3, 0.1], [13, 0.6, 0.12], [17, 1.0, 0.15]]
## Training at these levels (ability score improvements): +STAT_BOOST of max HP (brave heroes)
## or damage (greedy ones).
const STAT_BOOST_LEVELS: Array[int] = [4, 8, 12, 16, 19]
const STAT_BOOST := 0.15
## Personal features by class and level (stack with the guild's abilities), 3/5/7/9 and the
## epic 11/13/15/17/20. Besides the named ids handled in hero.gd, a feature may carry generic
## effects: "attack_speed" (x attack rate), "damage_mult" / "hp_mult" (once, at level-up),
## "armor" (flat per hit), "dodge", "targets" (extra missiles / cleave targets), "cleave"
## ({radius, fraction}), "sneak_mult", "heal_mult", "mass_heal" (radius), "revive_cooldown",
## "aoe_bonus" (px), "meteor_every" (every Nth bolt x3 damage, x2 radius), "range_bonus".
const HERO_FEATURES := {
	"warrior": {
		3: {"id": "second_wind", "name": "Second Wind", "description": "Once per fight, heals 30% when below 35% HP."},
		5: {"id": "extra_attack", "name": "Extra Attack", "description": "Attacks much faster (x1.5)."},
		7: {"id": "tough", "name": "Tough as Iron", "description": "Takes 15% less damage."},
		9: {"id": "unbreakable", "name": "Unbreakable", "description": "20% chance to shrug off a hit."},
		11: {"id": "extra_attack_2", "name": "Extra Attack (2)", "description": "Attacks even faster (x1.45).", "attack_speed": 1.45},
		13: {"id": "indomitable", "name": "Indomitable", "description": "+2 armor.", "armor": 2.0},
		15: {"id": "great_cleave", "name": "Great Cleave", "description": "Every blow also hits up to 3 nearby foes for half damage.",
			"cleave": {"radius": 40.0, "fraction": 0.5, "targets": 3}},
		17: {"id": "champion", "name": "Champion", "description": "+25% damage, +10% health.", "damage_mult": 1.25, "hp_mult": 1.1},
		20: {"id": "extra_attack_3", "name": "Extra Attack (3)", "description": "Attacks faster still (x1.2).", "attack_speed": 1.2},
	},
	"ranger": {
		3: {"id": "steady_aim", "name": "Steady Aim", "description": "Shoots 20 px farther."},
		5: {"id": "double_shot", "name": "Double Shot", "description": "Shoots much faster (x1.65)."},
		7: {"id": "camouflage", "name": "Camouflage", "description": "15% chance to dodge melee attacks."},
		9: {"id": "deadeye", "name": "Deadeye", "description": "20% chance for a double-damage shot."},
		11: {"id": "multishot", "name": "Multishot", "description": "Every shot also hits another foe in range.", "targets": 1},
		13: {"id": "hunters_hide", "name": "Hunter's Hide", "description": "+3 armor, +15% health.", "armor": 3.0, "hp_mult": 1.15},
		15: {"id": "quick_draw", "name": "Quick Draw", "description": "Shoots faster (x1.4).", "attack_speed": 1.4},
		17: {"id": "slayer", "name": "Slayer", "description": "+30% damage.", "damage_mult": 1.3},
		20: {"id": "foe_slayer", "name": "Foe Slayer", "description": "One more target, +10% damage.", "targets": 1, "damage_mult": 1.1},
	},
	"rogue": {
		3: {"id": "quick_escape", "name": "Quick Escape", "description": "Flees much faster."},
		5: {"id": "sneak_attack", "name": "Sneak Attack", "description": "Big extra damage against foes already fighting another hero; grows every 2 levels."},
		7: {"id": "slippery", "name": "Slippery", "description": "Dodges half the bites of raiding packs."},
		9: {"id": "elusive", "name": "Elusive", "description": "15% chance to dodge any hit."},
		11: {"id": "reliable_talent", "name": "Reliable Talent", "description": "+30% damage, attacks faster (x1.2).", "damage_mult": 1.3, "attack_speed": 1.2},
		13: {"id": "evasion", "name": "Evasion", "description": "+15% dodge, +2 armor.", "dodge": 0.15, "armor": 2.0},
		15: {"id": "assassinate", "name": "Assassinate", "description": "Sneak Attack deals double.", "sneak_mult": 2.0},
		17: {"id": "shadow_strike", "name": "Shadow Strike", "description": "+50% damage.", "damage_mult": 1.5},
		20: {"id": "stroke_of_luck", "name": "Stroke of Luck", "description": "Attacks much faster (x1.6).", "attack_speed": 1.6},
	},
	"priestess": {
		3: {"id": "mend", "name": "Mend", "description": "Her heals also mend herself.", "heal_self": true},
		5: {"id": "prayer", "name": "Prayer of Healing", "description": "Heals every hero within 80 px of the patient.", "mass_heal": 80.0},
		7: {"id": "blessed", "name": "Blessed Hands", "description": "Heals 30% more.", "heal_mult": 1.3},
		9: {"id": "martyr", "name": "Martyr", "description": "Once a minute saves a hero near her from death.", "revive_cooldown": 60.0},
		11: {"id": "divine_light", "name": "Divine Light", "description": "Heals 60% more; holy bolts hit 25% harder.", "heal_mult": 1.6, "damage_mult": 1.25},
		13: {"id": "sanctuary", "name": "Sanctuary", "description": "+2 armor.", "armor": 2.0},
		15: {"id": "mass_prayer", "name": "Mass Prayer", "description": "Heals every hero within 160 px of the patient.", "mass_heal": 160.0},
		17: {"id": "resurrection", "name": "Resurrection", "description": "Saves a dying hero every 30 s.", "revive_cooldown": 30.0},
		20: {"id": "saint", "name": "Saint", "description": "Heals 60% more, +10% health.", "heal_mult": 1.6, "hp_mult": 1.1},
	},
	"mage": {
		3: {"id": "spark", "name": "Spark", "description": "Each cast also hurls a bolt at a second foe.", "targets": 1},
		5: {"id": "arcane_reach", "name": "Arcane Reach", "description": "+20 range, +25% damage.", "range_bonus": 20.0, "damage_mult": 1.25},
		7: {"id": "mana_shield", "name": "Mana Shield", "description": "+3 armor.", "armor": 3.0},
		9: {"id": "meteor", "name": "Meteor", "description": "Every 5th cast hits 3x as hard in a double area.", "meteor_every": 5},
		11: {"id": "fireball", "name": "Fireball", "description": "+30 px area, +25% damage.", "aoe_bonus": 30.0, "damage_mult": 1.25},
		13: {"id": "arcane_armor", "name": "Arcane Armor", "description": "+4 armor, +15% health.", "armor": 4.0, "hp_mult": 1.15},
		15: {"id": "chain_fire", "name": "Chain Fire", "description": "One more bolt at another foe.", "targets": 1},
		17: {"id": "inferno", "name": "Inferno", "description": "+30% damage, +20 px area.", "damage_mult": 1.3, "aoe_bonus": 20.0},
		20: {"id": "archmage", "name": "Archmage", "description": "Casts faster (x1.3); every 3rd cast is a meteor.", "attack_speed": 1.3, "meteor_every": 3},
	},
	# Dynamic effects (checked in every fight, also from guild abilities): "dmg_bonus" (+x
	# damage), "rally" ({radius, bonus}: other heroes near it hit harder), "charge_bonus",
	# "kill_heal" (fraction of max HP per kill), "undying" (once per fight survives at 1 HP),
	# "rage_bonus", "aura_heal" (HP/s to heroes within the class's aura radius).
	"knight": {
		3: {"id": "rally", "name": "Rally", "description": "Heroes within 100 px hit 10% harder.", "rally": {"radius": 100.0, "bonus": 0.1}},
		5: {"id": "knight_extra_attack", "name": "Extra Attack", "description": "Attacks faster (x1.4).", "attack_speed": 1.4},
		7: {"id": "bulwark", "name": "Bulwark", "description": "+3 armor.", "armor": 3.0},
		9: {"id": "vanguard", "name": "Vanguard", "description": "+20% damage.", "damage_mult": 1.2},
		11: {"id": "ride_down", "name": "Ride Down", "description": "Charges hit 50% harder; attacks faster (x1.2).", "charge_bonus": 0.5, "attack_speed": 1.2},
		13: {"id": "shield_of_faith", "name": "Shield of Faith", "description": "+2 armor, +15% health.", "armor": 2.0, "hp_mult": 1.15},
		15: {"id": "lance_master", "name": "Lance Master", "description": "Charges hit 50% harder again, +15% damage.", "charge_bonus": 0.5, "damage_mult": 1.15},
		17: {"id": "paladin_oath", "name": "Paladin's Oath", "description": "+20% health, +25% damage.", "hp_mult": 1.2, "damage_mult": 1.25},
		20: {"id": "exalted", "name": "Exalted", "description": "Attacks faster (x1.25).", "attack_speed": 1.25},
	},
	"berserker": {
		3: {"id": "thick_hide", "name": "Thick Hide", "description": "+15% health.", "hp_mult": 1.15},
		5: {"id": "frenzy", "name": "Frenzy", "description": "Attacks much faster (x1.5).", "attack_speed": 1.5},
		7: {"id": "bloodlust", "name": "Bloodlust", "description": "Every kill heals 10% of max HP.", "kill_heal": 0.1},
		9: {"id": "undying", "name": "Undying", "description": "Once per fight survives a killing blow at 1 HP.", "undying": true},
		11: {"id": "rampage", "name": "Rampage", "description": "Attacks faster (x1.3), +20% damage.", "attack_speed": 1.3, "damage_mult": 1.2},
		13: {"id": "iron_skin", "name": "Iron Skin", "description": "+3 armor.", "armor": 3.0},
		15: {"id": "whirlwind", "name": "Whirlwind", "description": "Every blow also hits up to 3 nearby foes for 60%.",
			"cleave": {"radius": 40.0, "fraction": 0.6, "targets": 3}},
		17: {"id": "titan", "name": "Titan", "description": "+25% health, +30% damage.", "hp_mult": 1.25, "damage_mult": 1.3},
		20: {"id": "avatar_of_war", "name": "Avatar of War", "description": "Attacks faster (x1.25); rage grows 50% more.", "attack_speed": 1.25, "rage_bonus": 0.5},
	},
	"monk": {
		3: {"id": "calm", "name": "Calm", "description": "+10% dodge.", "dodge": 0.1},
		5: {"id": "palm_strike", "name": "Palm Strike", "description": "+20% damage.", "damage_mult": 1.2},
		7: {"id": "inner_fire", "name": "Inner Fire", "description": "Its aura heals 1 HP/s more.", "aura_heal": 1.0},
		9: {"id": "ascetic", "name": "Ascetic", "description": "+1 armor, +5% dodge.", "armor": 1.0, "dodge": 0.05},
		11: {"id": "flurry", "name": "Flurry of Blows", "description": "Attacks faster (x1.25).", "attack_speed": 1.25},
		13: {"id": "diamond_body", "name": "Diamond Body", "description": "+1 armor, +15% health.", "armor": 1.0, "hp_mult": 1.15},
		15: {"id": "quivering_palm", "name": "Quivering Palm", "description": "+15% damage.", "damage_mult": 1.15},
		17: {"id": "perfect_self", "name": "Perfect Self", "description": "+20% health; aura heals 2 HP/s more.", "hp_mult": 1.2, "aura_heal": 2.0},
		20: {"id": "enlightened", "name": "Enlightened", "description": "Attacks faster (x1.15).", "attack_speed": 1.15},
	},
}
const SECOND_WIND_BELOW := 0.35
const SECOND_WIND_HEAL := 0.3
## Seconds without taking damage before Second Wind is ready again (a new fight).
const SECOND_WIND_RESET := 10.0
const EXTRA_ATTACK_SPEED := 1.65
## The Warrior's Extra Attack at level 5 (was EXTRA_ATTACK_SPEED: the warrior outclassed every
## other class at levels 5-9).
const WARRIOR_EXTRA_ATTACK := 1.5
const TOUGH_DAMAGE_TAKEN := 0.85
const UNBREAKABLE_CHANCE := 0.2
const QUICK_ESCAPE_SPEED := 1.6
## Sneak Attack damage per 2 hero levels (from level 5: level 5-6 = 3 steps).
const SNEAK_PER_2_LEVELS := 4.0
const SLIPPERY_DODGE := 0.5
const ELUSIVE_DODGE := 0.15
## Ranger: Steady Aim (+px range), Camouflage (dodge vs melee), Deadeye (chance of a x mult shot).
const STEADY_AIM_RANGE := 20.0
const CAMOUFLAGE_DODGE := 0.15
const DEADEYE_CHANCE := 0.2
const DEADEYE_MULT := 2.0
## Priestess: Mend (she heals herself this share of each heal), Prayer of Healing (heroes near the
## patient get this share), Martyr / Resurrection (saves a hero within MARTYR_RADIUS px, who
## gets back MARTYR_HP of max HP).
const MEND_SELF := 0.5
const PRAYER_SHARE := 0.6
const MARTYR_RADIUS := 220.0
const MARTYR_HP := 0.3
## Mage: a meteor (every "meteor_every"-th cast) hits METEOR_DAMAGE x as hard, METEOR_AREA x wide.
const METEOR_DAMAGE := 3.0
const METEOR_AREA := 2.0
## A fled boss hiding in its lair heals this fraction of max HP per second.
const BOSS_HIDE_HEAL := 0.01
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
## Shared payout of a kill (bounty + gold): a participant is a hero who damaged the target (or
## healed such a hero) in the last BOUNTY_SHARE_WINDOW s and is within BOUNTY_SHARE_RADIUS when it
## falls; BOUNTY_SHARE_EQUAL of the pot is split equally, the rest by contribution (damage; a
## healer's healing counts x HEAL_CREDIT). Other participants get SHARE_XP of the kill's XP; when a
## tower kills, every participant gets SHARE_XP (Kingdom._tower_kill_xp; no gold).
const BOUNTY_SHARE_WINDOW := 20.0
const BOUNTY_SHARE_RADIUS := 600.0
const BOUNTY_SHARE_EQUAL := 0.5
const HEAL_CREDIT := 0.5
const SHARE_XP := 0.5
## Quest caravan (Troll Bridge): waits up to "wait" s at the edge for a guard, guards stay within
## "guard_radius" and share its bounty + reward when it leaves the map (and "xp" each).
const CARAVAN := {"max_hp": 600.0, "speed": 32.0, "wait": 90.0, "guard_radius": 160.0, "xp": 60.0,
	"placeholder": {"art": "worker", "tint": Color(0.95, 0.82, 0.6), "scale": 1.5}}
## Explore flags: one hero per flag (user 2026-12-01: the first taker goes, the rest stay).
const MAX_PURSUERS := {"caravans": 4, "flags": 1, "monsters": 2, "lairs": 6}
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
## Personality thresholds (one source for the AI, the hero card and the guide):
## training at STAT_BOOST_LEVELS goes to damage from this greed up, else to HP.
const TRAIN_GREEDY := 1.3
## Hero card labels: "Dutiful" below this greed ("Greedy" from LOOT_GREEDY, "Fair" between);
## "Brave" below BRAVE_BELOW retreat fraction, "Cautious" from CAUTIOUS_FROM, "Steady" between.
const DUTIFUL_BELOW := 1.0
const BRAVE_BELOW := 0.3
const CAUTIOUS_FROM := 0.45
## Danger assessment (user 2026-12-01): before going for a monster (a bounty or a free hunt) a
## hero weighs its party against it. Strength = HP x damage per second (Lanchester: a party is
## total HP x total DPS); the party is the hero, heroes already going for it and free heroes
## within "party_radius" (not resting, above "helper_hp" HP; they join through the coop gather).
## Bosses count "boss_mult" stronger (summons, phases); ranged heroes "ranged_mult" (they kite and
## hit from range, which HP x DPS misses). The hero goes when
## party / foe >= "odds" / appetite, appetite = 1 + "greed_pull" x (greed - 1) x min(1, reward /
## "reward_full") + "brave_pull" x ("brave_ref" - flee threshold), at least "min_appetite":
## greedy heroes risk more for big rewards, brave ones more always, cautious ones less.
## Self-defense and defending the town are duty, not judged.
const DANGER := {"odds": 1.0, "boss_mult": 1.5, "ranged_mult": 1.5, "party_radius": 500.0, "helper_hp": 0.5,
	"greed_pull": 0.6, "reward_full": 400.0, "brave_pull": 2.0, "brave_ref": 0.4, "min_appetite": 0.5,
	"note_time": 12.0}
## Barks: very short lines over a hero's head (1.6 s), only on decisions (Hero.bark): "accept" a
## bounty, "wait" for the party, "refuse" a foe too strong, "flee" to rest, "drink", "leave" the
## tavern for a reward. Per event: the class's own lines, else "greedy" lines for greedy heroes
## (greed >= LOOT_GREEDY), else "default". BARK_COOLDOWN s per hero, and at most BARK_GLOBAL[0]
## barks in BARK_GLOBAL[1] s on the whole map (a crowd does not spam).
const BARKS := {
	"accept": {
		"default": ["On my way.", "Leave it to me.", "Consider it done."],
		"greedy": ["Gold!", "Mine!", "Easy money."],
		"rogue": ["Gold!", "Mine!", "Easy money.", "Shiny!"],
		"warrior": ["Steel's ready.", "Leave it to me.", "I'll go."],
		"knight": ["For the banner!", "Ride on!", "With honour."],
		"berserker": ["At last!", "Blood!", "Mine to break!"],
		"ranger": ["I have its trail.", "In my sights.", "Tracking it."],
		"mage": ["It will burn.", "Ashes, then.", "A worthy flame."],
	},
	"wait": {
		"default": ["Waiting for the others.", "Hold here.", "Not alone."],
		"rogue": ["You first.", "After you, big one."],
		"knight": ["Form up!", "To me!"],
		"berserker": ["Hurry up!", "Slowpokes..."],
	},
	"refuse": {
		"default": ["Too strong for me!", "Not alone!", "I'd need help."],
		"greedy": ["Not for that price.", "Pay me more."],
		"rogue": ["Not worth it.", "Not for that price.", "Ha! No."],
		"knight": ["Not without the others.", "We go together."],
		"berserker": ["Next time...", "Later, beast."],
	},
	"flee": {
		"default": ["Fall back!", "I need rest!", "Too hot!"],
		"rogue": ["Not worth it!", "I'm out!", "Too many!", "Run!", "Nope!", "My gold!"],
		"knight": ["Regroup!", "Fall back, all!"],
		"mage": ["Too close!", "Out of mana!"],
		"priestess": ["I must withdraw.", "Light, guide me home."],
	},
	"drink": {
		"default": ["A drink, then.", "Ale!"],
		"rogue": ["Another round!", "Not my problem.", "Pay me and I'll go.", "Where's my ale?"],
	},
	"leave": {
		"default": ["Duty calls."],
		"rogue": ["Pay me and I'll go."],
	},
	"broke": {
		"rogue": ["Out of coin..."],
	},
	"defend": {
		"default": ["To the walls!", "For the town!", "Defend the town!"],
		"knight": ["To the walls!", "Hold the gate!"],
		"berserker": ["They're mine!", "Blood at the gate!"],
		"mage": ["Burn them off the walls!"],
		"priestess": ["I'm coming!"],
	},
}
const BARK_COOLDOWN := 4.0
const BARK_GLOBAL := [2, 2.0]
## A healer only tends heroes below this HP fraction.
const HEAL_BELOW := 0.95
## The least bounty score (Hero._best_bounty) that gets a resting hero out of the tavern, and a
## drinking rogue up from its drink.
const BOUNTY_LEAVE_REST := 0.05
const BOUNTY_LEAVE_DRINK := 0.08
## "Safe" means no monster within this distance of the bag.
const LOOT_SAFE_RADIUS := 150.0
const LOOT_REACH := 22.0
## Entering buildings (no flicker at the door): a hero goes in only after ENTER_CALM seconds
## without a monster in melee range, stays at least MIN_STAY seconds (unless thrown out or
## broke), and can't go back in for REENTER_COOLDOWN seconds after leaving.
const ENTER_CALM := 1.5
const MIN_STAY := 2.0
## The town under attack (Kingdom.town_attackers): a resting hero of these fierce classes comes out
## to defend at retreat_at + RAID_LEAVE_MARGIN of its HP; the others at a third of the way from
## retreat_at to rest_until (never below retreat_at + RAID_LEAVE_MARGIN). Rogues ignore raids.
const RAID_FIERCE: Array[String] = ["warrior", "knight", "berserker"]
const RAID_LEAVE_MARGIN := 0.12
## ... but not into attackers at its own door (within this many px of the building's entrance):
## then the third-of-the-way line stays (no ping-pong in and out of the door).
const RAID_DOOR_CLEAR := 120.0
const REENTER_COOLDOWN := 3.0
## A hero kept from entering this long (monsters keep it busy at the door) fights them, or goes
## to the other healing building (tavern <-> castle) for REST_SWITCH_TIME seconds.
const ENTER_MAX_WAIT := 4.0
const REST_SWITCH_TIME := 20.0
## Town workers: the castle keeps WORKERS_BASE + castle level of them and replaces a dead one
## after WORKER_REPLACE_TIME. Buildings build/upgrade ONLY while workers work on them (WORK_RATE);
## workers spread over the open sites (Worker._pick_job). Workers repair WORKER_REPAIR_HP HP/s and run to the
## castle when a monster hits them.
const WORKER := {
	"name": "Worker", "max_hp": 40.0, "speed": 55.0,
	"placeholder": {"art": "warrior", "tint": Color(0.85, 0.72, 0.55), "scale": 0.85},
}
const WORKERS_BASE := 1
const WORKER_REPLACE_TIME := 30.0
## Construction and upgrades need workers (user decision 2026-11-30): with none on site nothing
## happens ("Waiting for workers"); the i-th worker on a site adds WORK_RATE[i] x the speed.
## 1 worker = exactly the time written in "build_time" / "upgrade_time" (GUILD_UPGRADE "time");
## more workers add less and less (2 = 1.3x, 3 = 1.45x, 4 = 1.525x as fast).
const WORK_RATE := [1.0, 0.3, 0.15, 0.075]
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

## Role cooperation on a shared bounty (docs/MAPGEN-PLAN.md 13.3, user decision 2026-11-30): no
## party entity; heroes going for the same bounty ("mates") play their roles. HERO_ROLE per class.
## - support (Monk): goes along with a bounty party as melee support (its aura heals them);
## - healer: heals and follows mates on a bounty first ("healer_mate_bonus" HP fraction), staying
##   "healer_behind" px behind the one it follows, and keeps up with that party up to "healer_leash" x
##   its follow range (it counts as their mate, so they wait for it at the rally point);
## - tank: goes first; guards (lair monsters, bosses) prefer it ("tank_aggro" x their score);
## - ranged / rogue: wait "lead_margin" px behind a tank mate within "lead_wait_radius" while
##   closing in on the target (inside "lead_zone" px of it);
## - rogue: no crowd panic with a tank mate within "rogue_safe_radius";
## - far / dangerous targets (a lair "gather_distance"+ px from the castle, a boss or its lair):
##   mates gather at a rally point "rally_back" px short of the target (on the castle side) and set
##   off when all mates are within "gather_radius" of it, after at least "gather_min_wait" s, at
##   most "gather_wait" s x the class's "gather_mult";
## - retreat together: when the mates' total HP drops under "group_retreat_at", each mate below
##   "group_retreat_self" of its own HP falls back too.
const HERO_ROLE := {"warrior": "tank", "knight": "tank", "berserker": "tank", "ranger": "ranged", "mage": "ranged",
	"rogue": "rogue", "priestess": "healer", "monk": "support"}
const COOP := {
	"mates_refresh": 0.5, "healer_mate_bonus": 0.25, "healer_behind": 60.0, "healer_leash": 4.0, "tank_aggro": 1.6,
	"lead_margin": 40.0, "lead_wait_radius": 600.0, "lead_zone": 450.0, "lead_wait_max": 6.0, "rogue_safe_radius": 150.0,
	"gather_distance": 1500.0, "rally_back": 650.0, "gather_radius": 250.0, "gather_min_wait": 8.0, "gather_wait": 45.0,
	"gather_mult": {"knight": 0.6, "berserker": 0.6, "rogue": 1.3, "mage": 1.3},
	"group_retreat_at": 0.4, "group_retreat_self": 0.7,
	# No gathering against a foe that attacks the town: one marching on it (a raider) or within
	# "town_threat_radius" px of one of our buildings.
	"town_threat_radius": 450.0,
	# Monk (role "support"): with no foe in town it joins the nearest bounty party (at least
	# "monk_party_min" heroes on one bounty, or one going for a far / dangerous target), walks
	# "monk_behind" px behind its lead and fights foes within "monk_assist" px of the party; while a
	# raid is on and it is within "monk_town_radius" px of the castle it stays to defend.
	"monk_party_min": 2, "monk_behind": 40.0, "monk_assist": 220.0, "monk_town_radius": 900.0,
}


static func hero_role(cls: String) -> String:
	return str(HERO_ROLE.get(cls, "tank"))
const CROWD_RADIUS := 110.0

# --- Dens / monsters --------------------------------------------------------------
## Holy damage (Priestess, Monk) against undead monsters (skeleton, ghoul, wraith, Bone Abbot).
const HOLY_VS_UNDEAD := 1.5
## Monster levels 1-30. Up to level 10 each level adds these fractions of the base stats
## (the campaign range); above 10 ("epic") health and damage grow by "epic_health" /
## "epic_damage" per level (compounding, so a level-M monster keeps pace with a level-M hero),
## and the monster gains "armor" per level above 10. XP and gold follow the level.
const MONSTER_MAX_LEVEL := 30
const MONSTER_LEVEL := {"health": 0.3, "damage": 0.25, "reward": 0.5,
	"epic_health": 1.2, "epic_damage": 1.17, "armor": 0.6}

## Wave curve (user principle 2026-12-01, docs/WAVE-TABLES.md): harder maps are harder through a
## STEEPER curve, not stronger first waves. Strength of wave n (1-based, all lairs that take part
## alive), in wolf equivalents (WaveCurve.wolf_eq: sqrt(HP x DPS) of a Lv1 wolf = 1):
##   wave 1 (at 1:00, the player has had a minute to build a guild) = "opener" on every map;
##   wave n >= 2: target(n) = base x (1 + growth x (n - 2) + accel x (n - 2)^2)
## Waves 1-2 of every map stay inside "band" (the opener and Green Valley's base, x 1.0-1.25). A row flagged as a peak
## (waves "peaks") aims at target x "peak", a breather after it at target x "breather"; every
## wave must land within "tolerance" of its aim (tools/check_maps.gd). Random maps fit their
## generated tables to "random_class" (difficulty scales them afterwards).
const WAVE_CURVE := {
	"easy": {"base": 5.0, "growth": 0.5, "accel": 0.0},
	"medium": {"base": 5.5, "growth": 0.55, "accel": 0.008},
	"hard": {"base": 5.8, "growth": 0.6, "accel": 0.012},
	"opener": 3.0,
	"band": [[2.5, 3.75], [5.0, 6.25]],
	"peak": 1.35, "breather": 0.8, "tolerance": 0.15,
	"random_class": "medium",
}

## Coordinated arrival (Kingdom._plan_arrival): each lair group leaves so that all groups of a
## wave reach the town together. On the way a group ahead of plan by more than
## WAVE_ARRIVAL_SLACK s slows down (down to WAVE_ARRIVAL_MIN_PACE of its speed); delays from fights
## are not made up. Within WAVE_ARRIVAL_DONE px of the castle the plan ends.
const WAVE_ARRIVAL_SLACK := 2.0
const WAVE_ARRIVAL_MIN_PACE := 0.6
const WAVE_ARRIVAL_DONE := 300.0
## Creep tiers (weak / medium / strong; bosses "elite"): the guide and map cards order enemies by
## them, the wave warning names trolls and wyverns, and the TEMPORARY wave generator (WaveTable,
## maps without a "waves" table) holds medium and strong kinds back until later waves. Kinds not
## listed are "weak".
const CREEP_TIER := {
	"dire_wolf": "medium", "wild_boar": "medium", "drowner": "medium", "toad": "medium",
	"cave_troll": "strong", "wyvern": "strong",
}
## A random map's boss numbers for a map size (see BOSS_SIZE_PARTY): {max_hp, damage, xp, gold,
## summon_level}, derived from the boss's campaign numbers; {} for a size it does not appear on.
static func boss_block(kind: String, size_name: String) -> Dictionary:
	var d: Dictionary = ENEMIES[kind]
	if not (d.get("sizes", []) as Array).has(size_name) or not BOSS_SIZE_PARTY.has(size_name):
		return {}
	var camp: Array = d.get("campaign_party", [4, 5])
	var party: Array = BOSS_SIZE_PARTY[size_name]
	var here := hero_curve("warrior", int(party[1]))
	var there := hero_curve("warrior", int(camp[1]))
	var hp_mult := (int(party[0]) * float(here["dps"])) / (int(camp[0]) * float(there["dps"]))
	var dmg_mult := float(here["hp"]) / float(there["hp"])
	return {"max_hp": roundf(float(d["max_hp"]) * hp_mult / 100.0) * 100.0, "damage": roundf(float(d["damage"]) * dmg_mult),
		"xp": int(roundf(float(d.get("xp", 0)) * hp_mult / 50.0) * 50.0), "gold": int(d["gold_reward"]),
		"summon_level": int(BOSS_SIZE_SUMMON_LEVEL[size_name])}


## A class's base growth at `level` (HP and damage per second, without features, gear or stat
## boosts): the yardstick boss_block compares parties with.
static func hero_curve(cls: String, level: int) -> Dictionary:
	var h: Dictionary = HEROES[cls]
	var hp := float(h["max_hp"])
	var dmg := float(h["damage"])
	for l in range(2, level + 1):
		var epic := l >= EPIC_FROM_LEVEL
		hp += float(h["hp_per_level"]) * (EPIC_HP_MULT if epic else 1.0)
		dmg += float(h["damage"]) * EPIC_DAMAGE_GROWTH if epic else 1.0
	return {"hp": hp, "dps": dmg / float(h["attack_cooldown"])}


## "m:ss" for a game time in seconds (HUD clock, result card, objectives, world map); the one
## format for every player-facing time.
static func mmss(seconds: float) -> String:
	var s := maxi(0, int(seconds))
	return "%d:%02d" % [s / 60, s % 60]


static func creep_tier(kind: String) -> String:
	if bool((ENEMIES.get(kind, {}) as Dictionary).get("boss", false)):
		return "elite"
	return str(CREEP_TIER.get(kind, "weak"))

## Monster targeting (classic): heroes it notices > a building close by > a worker, else it
## marches on the nearest building. Bosses and their summoned brood ("guardian") instead guard
## their lair: they fight within MONSTER_LEASH of it, chase up to MONSTER_CHASE x that, then walk
## home healing MONSTER_LEASH_REGEN of their HP per second.
const MONSTER_LEASH := 350.0
const MONSTER_CHASE := 1.5
const MONSTER_LEASH_REGEN := 0.25
## How much a kind wants a target group (x its "ai" tastes, / distance): used to compare targets.
const MONSTER_TARGET_WEIGHT := {"heroes": 3.0, "buildings": 2.0, "workers": 1.0}
## Towers first among buildings: a tower scores this many times a plain building (one up to
## ~300 px farther than the nearest building is still picked first; heroes come before any).
const MONSTER_TOWER_PRIORITY := 3.0

# --- Decision cadence (stops frame-by-frame flip-flopping) ---------------------------------
## Units re-plan (pick a target / bounty / job) every *_PLAN_INTERVAL s, each with its own random
## offset; moving and attacking still run every frame. A new target only replaces the current
## one within *_STICKY s if it scores *_SWITCH_FACTOR x better. Interrupts re-plan at once:
## being hit, the target dead / gone / untargetable, HP below the retreat line, a raider hitting
## a building near a defender.
const MONSTER_PLAN_INTERVAL := 0.5
const MONSTER_STICKY := 3.0
const MONSTER_SWITCH_FACTOR := 1.5
const HERO_PLAN_INTERVAL := 1.0
const HERO_STICKY := 4.5
const HERO_SWITCH_FACTOR := 1.5
## Den defaults; each den in a map layout can override any of these.
const DEN := {
	"name": "Wolf Den",
	"enemy": "wolf",
	"max_hp": 400.0,
	"radius": 58.0,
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
		"max_hp": 45.0,
		"damage": 7.0,
		"attack_range": 6.0,
		"attack_cooldown": 0.9,
		"attack_windup": 0.25,
		"speed": 70.0,
		"aggro": 160.0,
		"radius": 12.0,
		"bar_height": 40.0,
		"gold_reward": 11,
		# Natural AI tastes: score multipliers (1 + value x how much it applies).
		"ai": {"wounded": 2.0},
	},
	# Mountain cave: bandits swarm and rob heroes; cave trolls are slow, tough and regenerate.
	"bandit": {
		"name": "Bandit",
		"plural": "Bandits",
		"description": "Hunts your heroes and steals their gold. Kill it to get the loot back.",
		"max_hp": 80.0, "damage": 8.0, "attack_range": 6.0, "attack_cooldown": 1.1, "attack_windup": 0.25,
		"speed": 55.0, "aggro": 200.0, "radius": 11.0, "bar_height": 52.0, "gold_reward": 18,
		"steal_gold": 8, "prefers_heroes": true,
		"ai": {"gold": 2.0, "workers": 2.0},
		"placeholder": {"art": "rogue", "tint": Color(0.85, 0.7, 0.55)},
	},
	"cave_troll": {
		"name": "Cave Troll",
		"plural": "Cave Trolls",
		"description": "Huge and slow, and its wounds close by themselves.",
		"max_hp": 300.0, "damage": 18.0, "attack_range": 10.0, "attack_cooldown": 1.5, "attack_windup": 0.35,
		"speed": 40.0, "aggro": 140.0, "radius": 18.0, "bar_height": 70.0, "gold_reward": 55,
		"regen": 5.0, "armor": 3.0,
		"ai": {"buildings": 1.5, "towers": 1.0},
		"placeholder": {"art": "warrior", "tint": Color(0.6, 0.75, 0.55), "scale": 1.3},
	},
	# Graveyard: skeletons march relentlessly; wraiths float and hurl teal bolts that ignore armor.
	"skeleton": {
		"name": "Skeleton",
		"plural": "Skeletons",
		"description": "Relentless undead warriors risen from old graves.",
		"max_hp": 85.0, "damage": 11.0, "attack_range": 6.0, "attack_cooldown": 1.2, "attack_windup": 0.3,
		"speed": 40.0, "aggro": 140.0, "radius": 11.0, "bar_height": 52.0, "gold_reward": 18,
		"undead": true, "armor": 1.0,
		"placeholder": {"art": "warrior", "tint": Color(0.85, 0.85, 0.8)},
	},
	"wraith": {
		"name": "Wraith",
		"plural": "Wraiths",
		"description": "A floating ghost that hurls teal bolts; its magic ignores armor and shields.",
		"max_hp": 100.0, "damage": 12.0, "attack_range": 90.0, "attack_cooldown": 1.6, "attack_windup": 0.3,
		"speed": 60.0, "aggro": 175.0, "radius": 11.0, "bar_height": 56.0, "gold_reward": 30,
		"undead": true, "ignores_armor": true, "prefers_heroes": true, "resist": {"physical": 0.25},
		"ranged": true, "projectile": "bolt", "projectile_speed": 260.0,
		"ai": {"no_magic": 1.0},
		"placeholder": {"art": "rogue", "tint": Color(0.55, 0.9, 0.85, 0.85)},
	},
	# Forest: the dire wolf leads the pack (wolves near it hit harder); the wild boar charges.
	"dire_wolf": {
		"name": "Dire Wolf",
		"plural": "Dire Wolves",
		"description": "A huge pack leader: wolves near it bite harder.",
		"max_hp": 140.0, "damage": 12.0, "attack_range": 7.0, "attack_cooldown": 1.0, "attack_windup": 0.25,
		"speed": 72.0, "aggro": 180.0, "radius": 14.0, "bar_height": 46.0, "gold_reward": 35,
		"pack_leader": {"kinds": ["wolf"], "radius": 120.0, "bonus": 0.2},
		"ai": {"wounded": 2.0},
		"shadow_scale": 1.3,
	},
	"wild_boar": {
		"name": "Wild Boar",
		"plural": "Wild Boars",
		"description": "Tough and stubborn: charges from a distance, and its first blow hits twice as hard.",
		"max_hp": 180.0, "damage": 15.0, "attack_range": 7.0, "attack_cooldown": 1.4, "attack_windup": 0.3,
		"speed": 55.0, "aggro": 140.0, "radius": 14.0, "bar_height": 44.0, "gold_reward": 32,
		"charge": {"min_dist": 70.0, "speed": 1.8, "damage": 2.0}, "armor": 1.0,
		"shadow_scale": 1.2,
	},
	# Graveyard: ghouls are fast and heal from the flesh they tear.
	"ghoul": {
		"name": "Ghoul",
		"plural": "Ghouls",
		"description": "Fast, hungry undead that heal from every bite.",
		"max_hp": 70.0, "damage": 9.0, "attack_range": 6.0, "attack_cooldown": 0.8, "attack_windup": 0.2,
		"speed": 75.0, "aggro": 170.0, "radius": 11.0, "bar_height": 50.0, "gold_reward": 16,
		"undead": true, "lifesteal": 0.3,
		"ai": {"wounded": 1.0},
	},
	# Bosses (one per boss lair; "phases" fire once each at the HP fraction "at").
	# Green Valley's finale (scripts/maps/green_valley.gd): rises from the ruin of the last wolf den
	# and marches on the town with that den's pack. A tutorial boss: one ability, at half health
	# she howls and calls wolves of her level. Numbers are a first proposal (user balances by play).
	"wolf_queen": {
		"name": "Wolf Queen",
		"plural": "Wolf Queens",
		"description": "The mother of the valley's packs. At half health she howls for her wolves.",
		"max_hp": 2000.0, "damage": 22.0, "attack_range": 9.0, "attack_cooldown": 1.4,
		"abilities": [
			{"id": "hamstring_bite", "name": "Hamstring Bite", "every": 10.0, "slow": {"mult": 0.6, "time": 3.0},
				"dot": {"dps": 3.0, "time": 4.0}, "pick": {"kind": "top_damager", "reach": 60.0}},
			{"id": "moon_howl", "name": "Moon Howl", "at_hp": [0.5], "every": 20.0, "after_hp": true, "tell": 0.8,
				"radius": 200.0, "color": Color(0.75, 0.8, 1.0), "pick": {"kind": "self"},
				"pack_buff": {"radius": 200.0, "kinds": ["wolf", "dire_wolf"], "dmg": 0.25, "speed": 0.2, "time": 8.0}},
		], "attack_windup": 0.3,
		"speed": 70.0, "aggro": 200.0, "radius": 18.0, "bar_height": 60.0, "gold_reward": 200, "armor": 1.0,
		"boss": true, "xp": 150, "summon_level": 2, "campaign_party": [3, 3], "sizes": ["XS", "S"],
		"summon_cap": 3, "phase_cooldown": 10.0,
		"phases": [{"at": 0.5, "summon": ["wolf", "wolf", "wolf"], "anim": "howl"}],
		"ai": {"wounded": 1.5},
		"shadow_scale": 2.0, "ring_scale": 1.7,
	},
	"wolf_king": {
		"name": "Wolf King",
		"plural": "Wolf Kings",
		"description": "The old king of the wolves. Wounded, it howls for its pack.",
		"max_hp": 4800.0, "damage": 36.0, "attack_range": 9.0, "attack_cooldown": 1.5,
		# Special abilities (BossAbilities; proposals "bosses", user 2026-12-01).
		"abilities": [
			{"id": "leap", "name": "Leap", "every": 12.0, "tell": 0.6, "leap": true, "hit_mult": 1.5, "stun": 1.0,
				"radius": 28.0, "color": Color(1.0, 0.55, 0.2),
				"pick": {"kind": "classes", "classes": ["ranger", "mage", "priestess"], "min": 120.0, "max": 300.0}},
			{"id": "fear_howl", "name": "Fear Howl", "at_hp": [0.5], "every": 20.0, "after_hp": true, "tell": 0.5,
				"radius": 150.0, "color": Color(0.7, 0.5, 1.0), "pick": {"kind": "self"},
				"fear": {"dmg": -0.25, "time": 6.0, "flee_below": 0.3, "flee_time": 3.0}},
		], "attack_windup": 0.3,
		"speed": 70.0, "aggro": 200.0, "radius": 20.0, "bar_height": 64.0, "gold_reward": 300, "armor": 2.0,
		"boss": true, "xp": 400, "summon_level": 5, "campaign_party": [4, 5], "sizes": ["XS", "S"],
		"summon_cap": 6, "phase_cooldown": 10.0,
		"phases": [{"at": 0.66, "summon": ["wolf", "wolf", "wolf"]}, {"at": 0.33, "summon": ["wolf", "wolf", "wolf"]}],
		"ai": {"wounded": 2.0},
		"shadow_scale": 2.2, "ring_scale": 1.8,
	},
	"bandit_lord": {
		"name": "Bandit Lord",
		"plural": "Bandit Lords",
		"description": "Master of the outlaws. Beaten halfway, he runs, and comes back with his band.",
		"max_hp": 4200.0, "damage": 42.0, "attack_range": 8.0, "attack_cooldown": 1.6,
		"abilities": [
			{"id": "smoke_bomb", "name": "Smoke Bomb", "at_hp": [0.75, 0.25], "every": 25.0,
				"pick": {"kind": "crowd", "radius": 80.0, "min": 3}, "pick_hp": {"kind": "self"},
				"vanish": {"time": 3.0, "move": 150.0, "next_hit_mult": 1.5}},
			{"id": "arrow_rain", "name": "Arrow Rain", "every": 18.0, "tell": 2.0, "damage": 12.0, "radius": 80.0,
				"waves": 3, "wave_gap": 0.5, "color": Color(1.0, 0.35, 0.25),
				"pick": {"kind": "group", "radius": 80.0, "min": 3, "range": 500.0}},
			{"id": "bribe", "name": "Bribe", "every": 40.0, "bribe": {"gold": 50, "time": 8.0},
				"pick": {"kind": "greedy_poor", "greed": 1.6, "gold_below": 100.0, "range": 500.0}},
		], "attack_windup": 0.3,
		"speed": 60.0, "aggro": 200.0, "radius": 16.0, "bar_height": 72.0, "gold_reward": 450, "armor": 2.0,
		"boss": true, "steal_gold": 20, "xp": 450, "campaign_party": [5, 5], "sizes": ["S", "M", "L"],
		# Hiding after its flight it heals (Config.BOSS_HIDE_HEAL) up to "hide_heal_cap" of its HP.
		"hide_heal_cap": 0.75,
		"phases": [{"at": 0.5, "flee": true, "return_after": 90.0,
			"return_with": ["bandit", "bandit", "bandit", "cave_troll", "cave_troll"],
			"return_level": {"bandit": 4, "cave_troll": 3}}],
		"ai": {"gold": 2.0},
		"shadow_scale": 1.4, "ring_scale": 1.3,
	},
	# --- Cave: archers. Forest: spirits. Roost: wyverns. Swamp: drowners, hags, leeches, toads.
	# On-hit effects (data): "pull" px toward the attacker, "slow" {mult, time}, "dot" {dps, time},
	# "curse" {armor, time} (lowers the hero's armor), "heals_allies" {amount, every, radius}.
	# "stealth": hidden and untargetable unless a hero is this close. "flying": flies over
	# everything; melee hits only land in full while it bites ("flying_melee_taken" otherwise).
	"bandit_archer": {
		"name": "Bandit Archer", "plural": "Bandit Archers",
		"description": "Shoots your heroes from behind the bandits.",
		"max_hp": 60.0, "damage": 7.0, "attack_range": 100.0, "attack_cooldown": 1.4, "attack_windup": 0.3,
		"speed": 55.0, "aggro": 200.0, "radius": 11.0, "bar_height": 52.0, "gold_reward": 18,
		"ranged": true, "projectile": "arrow", "projectile_speed": 350.0, "prefers_heroes": true,
		"ai": {"gold": 1.0},
	},
	"forest_spirit": {
		"name": "Forest Spirit", "plural": "Forest Spirits",
		"description": "Hidden among the trees until you are close; its spirit bolts ignore armor.",
		"max_hp": 100.0, "damage": 10.0, "attack_range": 100.0, "attack_cooldown": 1.6, "attack_windup": 0.3,
		"speed": 50.0, "aggro": 170.0, "radius": 11.0, "bar_height": 54.0, "gold_reward": 28,
		"ranged": true, "projectile": "spirit_bolt", "projectile_speed": 240.0, "ignores_armor": true,
		"stealth": 90.0,
	},
	"wyvern": {
		"name": "Wyvern", "plural": "Wyverns",
		"description": "Flies over walls and rivers to burn your buildings. Arrows, magic and towers bring it down.",
		"max_hp": 220.0, "damage": 16.0, "attack_range": 10.0, "attack_cooldown": 1.2, "attack_windup": 0.3,
		"speed": 85.0, "aggro": 220.0, "radius": 16.0, "bar_height": 118.0, "gold_reward": 60,
		"flying": true, "flying_melee_taken": 0.6, "land_time": 0.8,
		# Drawn airborne: the sprite is raised this much (shadow and ring stay on the ground);
		# its bite shows a short fire-breath cone (assets/units/projectiles/<breath_fx>.png).
		"fly_height": 45.0, "breath_fx": "fire_breath",
		"ai": {"buildings": 2.0},
		"shadow_scale": 1.5, "ring_scale": 1.4,
	},
	"drowner": {
		"name": "Drowner", "plural": "Drowners",
		"description": "Crawls out of the water and drags heroes in, slowing them.",
		"max_hp": 125.0, "damage": 12.0, "attack_range": 7.0, "attack_cooldown": 1.2, "attack_windup": 0.3,
		"speed": 45.0, "aggro": 150.0, "radius": 12.0, "bar_height": 52.0, "gold_reward": 24,
		"pull": 40.0, "slow": {"mult": 0.6, "time": 2.0},
	},
	"bog_hag": {
		"name": "Bog Hag", "plural": "Bog Hags",
		"description": "Curses heroes (they take 20% more damage) and mends the swamp's creatures.",
		"max_hp": 95.0, "damage": 10.0, "attack_range": 100.0, "attack_cooldown": 1.6, "attack_windup": 0.35,
		"speed": 45.0, "aggro": 170.0, "radius": 11.0, "bar_height": 54.0, "gold_reward": 30,
		"ranged": true, "projectile": "curse_bolt", "projectile_speed": 220.0,
		"curse": {"vuln": 0.2, "time": 6.0}, "heals_allies": {"amount": 10.0, "every": 3.0, "radius": 120.0},
	},
	"giant_leech": {
		"name": "Giant Leech", "plural": "Giant Leeches",
		"description": "Latches on and drains blood for a while after every bite.",
		"max_hp": 75.0, "damage": 6.0, "attack_range": 6.0, "attack_cooldown": 0.8, "attack_windup": 0.2,
		"speed": 50.0, "aggro": 140.0, "radius": 10.0, "bar_height": 36.0, "gold_reward": 14,
		"dot": {"dps": 3.0, "time": 5.0},
		"shadow_scale": 1.3,
	},
	"toad": {
		"name": "Giant Toad", "plural": "Giant Toads",
		"description": "Its tongue pulls heroes out of their group, and its slime poisons.",
		"max_hp": 135.0, "damage": 9.0, "attack_range": 80.0, "attack_cooldown": 1.4, "attack_windup": 0.3,
		"speed": 45.0, "aggro": 150.0, "radius": 13.0, "bar_height": 44.0, "gold_reward": 24,
		"ranged": true, "projectile": "spit", "projectile_speed": 260.0,
		"pull": 50.0, "dot": {"dps": 2.0, "time": 4.0},
		"shadow_scale": 1.2,
	},
	# --- Bosses
	"bone_abbot": {
		"name": "Bone Abbot", "plural": "Bone Abbots",
		"description": "A dead abbot who raises the dead. Weapons barely hurt him: bring magic.",
		"max_hp": 2800.0, "damage": 30.0, "attack_range": 90.0, "attack_cooldown": 1.6,
		"abilities": [
			{"id": "bone_spikes", "name": "Bone Spikes", "every": 12.0, "tell": 1.0, "damage": 40.0, "radius": 50.0,
				"slow": {"mult": 0.6, "time": 2.0}, "color": Color(0.9, 0.9, 0.8), "pick": {"kind": "melee", "reach": 40.0}},
			{"id": "life_drain", "name": "Life Drain", "every": 25.0, "pick": {"kind": "nearest", "range": 120.0},
				"drain": {"dps": 12.0, "time": 3.0, "heal_mult": 2.0, "break_damage": 80.0}},
			{"id": "raise_fallen", "name": "Raise the Fallen", "raise": {"radius": 200.0, "delay": 2.0, "kind": "skeleton", "life": 30.0}},
		], "attack_windup": 0.4,
		"speed": 40.0, "aggro": 200.0, "radius": 16.0, "bar_height": 120.0, "gold_reward": 400,
		"boss": true, "xp": 400, "summon_level": 4, "campaign_party": [4, 5], "sizes": ["S", "M", "L"],
		"undead": true, "ranged": true, "projectile": "curse_bolt", "projectile_speed": 240.0,
		"ignores_armor": true, "resist": {"physical": 0.4},
		"summon_cap": 6, "phase_cooldown": 15.0,
		"phases": [{"at": 0.75, "summon": ["skeleton", "skeleton", "skeleton"], "anim": "cast", "line": "raises the dead"},
			{"at": 0.5, "summon": ["skeleton", "skeleton", "ghoul", "ghoul"], "anim": "cast", "line": "raises the dead"},
			{"at": 0.25, "summon": ["skeleton", "skeleton", "wraith"], "anim": "cast", "line": "raises the dead"}],
		"shadow_scale": 1.4, "ring_scale": 1.3,
	},
	"bog_mother": {
		"name": "Bog Mother", "plural": "Bog Mothers",
		"description": "The swamp's ancient mother. Wounded, she births leeches, toads and drowners that guard her pool.",
		"max_hp": 5600.0, "damage": 36.0, "attack_range": 10.0, "attack_cooldown": 1.8,
		"abilities": [
			{"id": "poison_cloud", "name": "Poison Cloud", "every": 15.0, "tell": 0.6, "radius": 90.0, "color": Color(0.5, 0.9, 0.3),
				"area": {"radius": 90.0, "time": 6.0, "dps": 4.0, "slow": 0.7}, "pick": {"kind": "group", "radius": 90.0, "min": 2, "range": 350.0}},
			{"id": "drag", "name": "Drag", "every": 20.0, "pull": 150.0, "stun": 1.5,
				"pick": {"kind": "classes", "classes": ["ranger", "mage", "priestess"], "max": 250.0, "farthest": true}},
			{"id": "pool_heal", "name": "Pool Heal", "pool": {"radius": 120.0, "pct": 0.015}},
		], "attack_windup": 0.4,
		"speed": 35.0, "aggro": 170.0, "radius": 22.0, "bar_height": 116.0, "gold_reward": 500, "armor": 3.0,
		"boss": true, "dot": {"dps": 3.0, "time": 4.0},
		"xp": 450, "summon_level": 4, "campaign_party": [5, 6], "sizes": ["S", "M", "L"],
		# Brood: at most 4 alive at once, 20 s at least between phases (data, see Monster._check_phases).
		"summon_cap": 4, "phase_cooldown": 20.0,
		"phases": [{"at": 0.8, "summon": ["giant_leech", "giant_leech"], "anim": "cast", "line": "calls her brood"},
			{"at": 0.6, "summon": ["toad", "bog_hag"], "anim": "cast", "line": "calls her brood"},
			{"at": 0.4, "summon": ["drowner", "giant_leech"], "anim": "cast", "line": "calls her brood"},
			{"at": 0.2, "summon": ["giant_leech", "drowner", "bog_hag"], "anim": "cast", "line": "calls her brood"}],
		"shadow_scale": 2.0, "ring_scale": 1.7,
	},
	"three_headed_dragon": {
		"name": "Three-Headed Dragon", "plural": "Three-Headed Dragons",
		"description": "Three heads, three fires. Each head that falls weakens its breath.",
		"max_hp": 8000.0, "damage": 40.0, "attack_range": 40.0, "attack_cooldown": 1.8,
		"abilities": [
			# Its breath takes turns between the heads; a head lost (phases at 66% / 33%) takes its breath along.
			{"id": "heads", "name": "Three Heads", "heads": [
				{"id": "fire", "name": "Fire", "area": {"radius": 60.0, "time": 5.0, "dps": 6.0}, "color": Color(1.0, 0.45, 0.15)},
				{"id": "poison", "name": "Poison", "dot": {"dps": 5.0, "time": 6.0}},
				{"id": "frost", "name": "Frost", "slow": {"mult": 0.5, "time": 3.0}}]},
			{"id": "dive", "name": "Dive", "every": 30.0, "tell": 1.5, "airborne": true, "leap": true, "hit_mult": 1.5,
				"radius": 80.0, "knockback": 60.0, "color": Color(1.0, 0.3, 0.2),
				"pick": {"kind": "far_group", "min_dist": 200.0, "radius": 80.0, "min": 1, "range": 900.0}},
		], "attack_windup": 0.5,
		"speed": 70.0, "aggro": 260.0, "radius": 30.0, "bar_height": 186.0, "gold_reward": 2000, "armor": 4.0,
		"boss": true, "xp": 1000, "campaign_party": [7, 6], "sizes": ["L", "XL"],
		"flying": true, "flying_melee_taken": 0.5, "land_time": 0.6,
		"breath": {"range": 120.0, "cos": 0.5},
		"phases": [{"at": 0.66, "damage_mult": 0.75, "line": "loses a head"},
			{"at": 0.33, "damage_mult": 0.67, "line": "loses another head"}],
		"ai": {"buildings": 1.0},
		# Drawn on the ground (it still crosses rivers and walls); the breath cone comes from its
		# mouth ("mouth_y" px up, "fx_scale").
		"breath_fx": "fire_breath", "mouth_y": 95.0, "fx_scale": 3.0,
		"shadow_scale": 4.0, "ring_scale": 3.2,
	},
}

## Lair types (building kinds). Each spawns a random kind from "enemies" (repeat a kind to
## make it more common). Map den entries choose one with "lair" and its strength with
## "lair_level" (1-3: more HP, stronger and more numerous spawns per level).
const LAIRS := {
	"lair": {"name": "Wolf Den", "enemies": ["wolf"]},
	"cave": {"name": "Mountain Cave", "enemies": ["bandit", "bandit", "bandit_archer", "cave_troll"],
		"placeholder": {"art": "lair", "tint": Color(0.85, 0.78, 0.65)}},
	"graveyard": {"name": "Graveyard", "enemies": ["skeleton", "skeleton", "wraith"],
		"placeholder": {"art": "lair", "tint": Color(0.7, 0.8, 0.9)}},
	"sacred_grove": {"name": "Sacred Grove", "enemies": ["wild_boar", "wolf", "wolf", "forest_spirit"]},
	"wyvern_roost": {"name": "Wyvern Roost", "enemies": ["wyvern"]},
	# Trolls with their bandit hangers-on, and the big wolves' den (drawn as a cave / wolf den).
	"troll_cave": {"name": "Troll Cave", "enemies": ["bandit", "bandit", "cave_troll"],
		"placeholder": {"art": "cave", "tint": Color(0.75, 0.82, 0.7)}},
	"dire_den": {"name": "Dire Den", "enemies": ["wolf", "wolf", "dire_wolf"],
		"placeholder": {"art": "lair", "tint": Color(0.85, 0.8, 0.8)}},
	"swamp_lair": {"name": "Swamp", "enemies": ["drowner", "bog_hag", "giant_leech", "giant_leech", "toad"]},
	# Boss lairs: normal spawns plus one boss ("boss") that guards it.
	"wolf_king_den": {"name": "Wolf King's Den", "enemies": ["wolf", "wolf", "dire_wolf"], "boss": "wolf_king"},
	"bandit_lord_hold": {"name": "Bandit Lord's Hold", "enemies": ["bandit", "bandit", "bandit_archer", "cave_troll"], "boss": "bandit_lord"},
	"bone_abbot_abbey": {"name": "Bone Abbot's Abbey", "enemies": ["skeleton", "skeleton", "ghoul", "wraith"], "boss": "bone_abbot"},
	"bog_mother_lair": {"name": "Bog Mother's Lair", "enemies": ["drowner", "giant_leech", "toad", "bog_hag"], "boss": "bog_mother"},
	"dragon_lair": {"name": "Dragon's Lair", "enemies": ["wyvern"], "boss": "three_headed_dragon"},
}
## Which boss lair replaces a den of a family (map info "boss": "auto" picks by the farthest den;
## random maps on Extra Hard XL also get the dragon).
const BOSS_LAIR_FOR := {"lair": "wolf_king_den", "sacred_grove": "wolf_king_den", "cave": "bandit_lord_hold",
	"graveyard": "bone_abbot_abbey", "swamp_lair": "bog_mother_lair", "wyvern_roost": "dragon_lair"}
## Per lair level above 1: extra den HP fraction and monster levels (lair XP, MapFacts).
const LAIR_LEVEL := {"hp": 0.5, "monster_levels": 1}

# --- Fog of war ------------------------------------------------------------------
const FOG_CELL := 32
## Scouting (heroes with "scout": the Ranger). XP per fog cell (FOG_CELL px) it uncovers itself:
## a medium zone (~1.600 x 1.600 px = 2.500 cells) is worth about one lair (XP_DEN 150).
const SCOUT_XP_PER_CELL := 0.06
## When idle, healthy (>= "min_hp") and no raid is on, it walks to a fog-frontier spot within
## "base_dist" + "dist_per_level" x level of the castle, in zones up to tier 1 + level /
## "levels_per_tier", at least "lair_margin" px beyond a known lair's leash (MONSTER_LEASH); it
## picks a new spot when there, after "retarget" s, and gives up below "return_hp" HP.
const SCOUT := {"min_hp": 0.8, "return_hp": 0.6, "base_dist": 1200.0, "dist_per_level": 300.0,
	"levels_per_tier": 3, "lair_margin": 150.0, "retarget": 25.0, "step": 128.0, "tries": 8}
const FOG_UPDATE := 0.25
## Sight radii (prototype studs x MapGen.STUD).
const CASTLE_SIGHT := 420.0
const BUILDING_SIGHT := 240.0


## Fog/vision radius of a building: the castle's, a per-level "sight" stat (guard towers see
## farther than they shoot), or BUILDING_SIGHT.
static func building_sight(b: Building) -> float:
	if b.kind == "castle":
		return CASTLE_SIGHT
	return float(b.stats.get("sight", BUILDING_SIGHT))


const HERO_SIGHT := 220.0
## A monster that attacks our units or buildings (incl. ranged shots and casts) stays revealed,
## with this radius of fog lifted around it, for this long after its last attack.
const ATTACKER_REVEAL_TIME := 4.0
const ATTACKER_REVEAL_RADIUS := 90.0
## A merchant caravan reveals the fog around it like a hero (Kingdom.update_fog).
const CARAVAN_SIGHT := 220.0

# --- Buildings ----------------------------------------------------------------------
## Stats that change with level live in "levels" (index 0 = level 1). A level may grant
## its guild's heroes an ability. Optional "exclusive_with": [kinds] makes buildings mutually
## exclusive per match (building one locks the others).
const BUILDINGS := {
	"castle": {
		"name": "Castle",
		"description": "Your seat of power. Earns gold every second; if it falls, the battle is lost.",
		"cost": 0,
		"radius": 64.0,
		"actions": ["upgrade"],
		# Income 3 / 4 / 5 (user 2026-12-01): the castle is mostly tech; gold grows through the
		# Marketplace and the taxes on what heroes buy (like Majesty). Maybe 3 / 3 / 3 after a test.
		"levels": [
			{"max_hp": 1500.0, "income": 3},
			{"upgrade_cost": 300, "upgrade_time": 45.0, "max_hp": 2000.0, "income": 4, "requires_buildings": [2, 0]},
			{"upgrade_cost": 600, "upgrade_time": 90.0, "max_hp": 2600.0, "income": 5, "requires_buildings": [4, 1]},
		],
	},
	"guild_warrior": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Warriors' Guild",
		"description": "Trains warriors: sturdy fighters who hunt monsters and defend your buildings.",
		"cost": 200,
		"build_time": 35.0,
		"radius": 56.0,
		"recruits": "warrior",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 400.0},
			{"max_hp": 600.0, "ability": "shield_wall"},
			{"max_hp": 850.0, "ability": "cleave"},
			# Level 4: one more hero slot (slots grow slowly); needs a level-3 castle.
			{"max_hp": 1100.0, "ability": "warlord"},
		],
	},
	"tavern": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Tavern",
		"description": "Rogues are hired here. Wounded heroes with gold rest here and pay for it; you keep the tax.",
		"cost": 180,
		"build_time": 35.0,
		"radius": 56.0,
		"recruits": "rogue",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 350.0, "heal_rate": 6, "tax": 60},
			{"max_hp": 500.0, "heal_rate": 9, "tax": 75, "ability": "backstab"},
			{"max_hp": 700.0, "heal_rate": 12, "tax": 90, "ability": "vanish"},
			{"max_hp": 900.0, "heal_rate": 14, "tax": 90, "ability": "shadow_guild"},
		],
	},
	"blacksmith": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Blacksmith",
		"description": "Forges weapons and armor. Each level unlocks a better tier that heroes buy with their gold.",
		"cost": 200,
		"build_time": 30.0,
		"radius": 50.0,
		"shop": "gear",
		# Only one per town (user 2026-11-30). Hero._find_shopping still handles several.
		"limit": 1,
		"actions": ["upgrade"],
		"levels": [
			{"max_hp": 400.0, "gear_tier": 1},
			{"upgrade_cost": 250, "upgrade_time": 30.0, "max_hp": 550.0, "gear_tier": 2},
			{"upgrade_cost": 450, "upgrade_time": 60.0, "max_hp": 750.0, "gear_tier": 3},
		],
	},
	"guild_ranger": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 2,
		"name": "Rangers' Guild",
		"description": "Trains rangers: cautious archers who keep their distance and love exploring.",
		"cost": 250,
		"build_time": 35.0,
		"radius": 54.0,
		"recruits": "ranger",
		"actions": ["recruit", "upgrade"],
		"placeholder": {"art": "guild_warrior", "tint": Color(0.7, 0.9, 0.65)},
		"levels": [
			{"max_hp": 350.0},
			{"max_hp": 500.0, "ability": "eagle_eye"},
			{"max_hp": 700.0, "ability": "volley"},
			{"max_hp": 900.0, "ability": "hawkeye"},
		],
	},
	"wizard_tower": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 3,
		"name": "Wizard Tower",
		"description": "Trains mages: fragile casters whose fire bolts burn groups and ignore physical resistance.",
		"cost": 320,
		"build_time": 50.0,
		"radius": 48.0,
		"recruits": "mage",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 350.0},
			{"max_hp": 500.0},
			{"max_hp": 700.0, "ability": "fire_mastery"},
			{"max_hp": 900.0, "ability": "archmagi"},
		],
	},
	"monastery": {
		"castle_level": 2,
		"name": "Monastery",
		"description": "Home of two orders: monks (cheap town defenders who take no gold and soothe wounds) and priestesses (healers who follow your wounded heroes). The first order you recruit stays; the other takes offence and leaves for this map.",
		"cost": 220,
		"build_time": 35.0,
		"radius": 56.0,
		"recruits": "monk",
		## Both orders recruit here until the first recruit decides (Kingdom.monastery_order).
		"orders": ["monk", "priestess"],
		"actions": ["recruit", "upgrade"],
		## Per level: "ability" for monks, "order_ability" for the other order ("" = none).
		"levels": [
			{"max_hp": 400.0},
			{"max_hp": 550.0, "ability": "meditation", "order_ability": {"priestess": "blessed_hands"}},
			{"max_hp": 750.0, "ability": "iron_fist", "order_ability": {"priestess": ""}},
			{"max_hp": 950.0, "ability": "grandmaster", "order_ability": {"priestess": "sainthood"}},
		],
	},
	"guild_knight": {
		"castle_level": 3,
		"name": "Knights' Hall",
		"description": "Trains knights: fast, honourable cavalry that charges the enemy and defends your town.",
		"cost": 380,
		"build_time": 50.0,
		"radius": 58.0,
		"recruits": "knight",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 500.0},
			{"max_hp": 700.0, "ability": "lance"},
			{"max_hp": 950.0, "ability": "plate"},
			{"max_hp": 1200.0, "ability": "order_of_the_banner"},
		],
	},
	"guild_berserker": {
		"castle_level": 3,
		"name": "Berserker Lodge",
		"description": "Trains berserkers: they never retreat and hit harder the more they bleed. Boss killers.",
		"cost": 300,
		"build_time": 50.0,
		"radius": 54.0,
		"recruits": "berserker",
		"actions": ["recruit", "upgrade"],
		"levels": [
			{"max_hp": 450.0},
			{"max_hp": 650.0, "ability": "war_cry"},
			{"max_hp": 900.0, "ability": "blood_rage"},
			{"max_hp": 1150.0, "ability": "blood_oath"},
		],
	},
	"guard_tower": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 1,
		"name": "Guard Tower",
		"description": "Shoots arrows at monsters that come close. Cheap, steady defense.",
		"cost": 150,
		"build_time": 20.0,
		"radius": 30.0,
		"actions": ["upgrade"],
		"tower": true,
		"placeholder": {"art": "blacksmith", "tint": Color(0.75, 0.75, 0.8)},
		"levels": [
			{"max_hp": 300.0, "damage": 8.0, "range": 240.0, "sight": 300.0, "cooldown": 1.5},
			{"upgrade_cost": 150, "upgrade_time": 22.5, "max_hp": 450.0, "damage": 13.0, "range": 270.0, "sight": 330.0, "cooldown": 1.3},
			{"upgrade_cost": 300, "upgrade_time": 45.0, "max_hp": 650.0, "damage": 20.0, "range": 300.0, "sight": 360.0, "cooldown": 1.1},
		],
	},
	"marketplace": {
		## Castle level needed to build it (see CASTLE_NAMES).
		"castle_level": 2,
		"name": "Marketplace",
		"description": "Adds income, and heroes buy healing potions here with their own gold.",
		"cost": 200,
		"build_time": 30.0,
		"radius": 54.0,
		"shop": "potion",
		# Only one per town (its upgrades add income and goods).
		"limit": 1,
		"actions": ["upgrade"],
		"placeholder": {"art": "tavern", "tint": Color(0.95, 0.85, 0.6)},
		"levels": [
			{"max_hp": 350.0, "income": 2, "potion_tier": 1},
			{"upgrade_cost": 200, "upgrade_time": 30.0, "max_hp": 500.0, "income": 3, "potion_tier": 2},
			{"upgrade_cost": 350, "upgrade_time": 60.0, "max_hp": 700.0, "income": 4, "potion_tier": 3},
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
	["sight", "Sight", ""],
]

# --- Heroes -------------------------------------------------------------------------
## greed / explore scale how attractive bounties / explore flags are (1 = normal).
const HEROES := {
	"warrior": {
		"gear": {"weapon": "blade", "armor": "heavy"},
		"tier": "basic",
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
		"gear": {"weapon": "dagger", "armor": "light"},
		"tier": "basic",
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
		"gear": {"weapon": "bow", "armor": "light"},
		"tier": "medium",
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
		# Scouts on its own initiative when idle (Hero._scout, Config.SCOUT) and earns XP for the
		# fog it uncovers itself (SCOUT_XP_PER_CELL).
		"scout": true,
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
	# Support: does not hunt rewards; follows and heals the most wounded hero. Her healing counts
	# toward a bounty party's pay (HEAL_CREDIT, Kingdom._pay_participants); looted gold goes to the
	# treasury ("loot_mode": "return").
	"priestess": {
		"gear": {"weapon": "holy_staff", "armor": "robe"},
		"tier": "medium",
		"name": "Priestess",
		"description": "Healer: follows your wounded heroes and mends them; hunts no rewards of her own.",
		"cost": 150,
		"train_time": 16.0,
		"max_hp": 80.0,
		"damage": 6.0,
		"attack_range": 90.0,
		"attack_cooldown": 1.5,
		"attack_windup": 0.25,
		"speed": 58.0,
		"aggro": 160.0,
		"greed": 0.0,
		"explore": 0.0,
		"retreat": 0.45,
		"hp_per_level": 7.0,
		"damage_type": "holy",
		"ranged": true,
		"projectile": "bolt",
		"support": true,
		# Heals "heal" HP to one hero every "heal_cooldown" s within "heal_range" (+heal_per_level).
		"heal": 15.0, "heal_per_level": 1.5, "heal_cooldown": 2.0, "heal_range": 90.0,
		# Follows heroes up to this far away.
		"follow_range": 700.0,
		"loot_bias": 1.0, "loot_mode": "return",
		"drink_chance": 0.0, "drink_time": [8.0, 12.0],
		"greed_range": [0.0, 0.0],
		"retreat_range": [0.4, 0.5],
		"rest_until_range": [0.9, 1.0],
		"kite_distance": 40.0,
	},
	# Fragile caster: fire bolts that burn a small area and ignore physical resistance.
	"mage": {
		"gear": {"weapon": "fire_staff", "armor": "robe"},
		"tier": "strong",
		"name": "Mage",
		"description": "Fragile caster: fire bolts burn groups and ignore physical resistance (wraiths!).",
		"cost": 230,
		"train_time": 24.0,
		"max_hp": 70.0,
		"damage": 16.0,
		"attack_range": 110.0,
		"attack_cooldown": 1.8,
		"attack_windup": 0.3,
		"speed": 55.0,
		"aggro": 220.0,
		"greed": 1.6,
		"explore": 1.0,
		"retreat": 0.45,
		"hp_per_level": 6.0,
		"damage_type": "magic",
		"ranged": true,
		"projectile": "firebolt", "projectile_speed": 300.0,
		# Splash: the full damage to every enemy within this radius of the target.
		"aoe": 40.0,
		# Loot: ignores small change.
		"loot_bias": 1.0, "loot_min": 30,
		"drink_chance": 0.01, "drink_time": [8.0, 20.0],
		"greed_range": [1.3, 2.0],
		"retreat_range": [0.4, 0.55],
		"rest_until_range": [0.9, 1.0],
		"kite_distance": 50.0,
	},
	# Honour: fast cavalry that charges ("charge": first blow after a run-up), defends the town,
	# never touches loot gold ("loot_gold": false).
	"knight": {
		"gear": {"weapon": "lance", "armor": "heavy"},
		"tier": "strong",
		"name": "Knight",
		"description": "Mounted elite: charges into battle, defends your town, too proud for loot gold.",
		"cost": 250, "train_time": 26.0,
		# (Option A, user 2026-12-01: the tank of the strong classes, about a Berserker's strength.)
		"max_hp": 210.0, "damage": 17.0, "attack_range": 10.0, "attack_cooldown": 1.0, "attack_windup": 0.25,
		"speed": 85.0, "aggro": 260.0, "greed": 1.0, "explore": 1.0, "retreat": 0.3, "hp_per_level": 16.0,
		"charge": {"min_dist": 80.0, "speed": 1.5, "damage": 2.0},
		"defender": true, "loot_bias": 0.0, "loot_gold": false,
		"drink_chance": 0.01, "drink_time": [8.0, 16.0],
		"greed_range": [0.8, 1.1], "retreat_range": [0.25, 0.35], "rest_until_range": [0.85, 0.95],
		"shadow_scale": 1.9, "ring_scale": 1.5,
	},
	# Never retreats; deals more damage the more wounded it is ("rage": +x at 0 HP).
	"berserker": {
		"gear": {"weapon": "axe", "armor": "heavy"},
		"tier": "strong",
		"name": "Berserker",
		"description": "Never retreats and hits harder the more it bleeds. The boss killer.",
		"cost": 220, "train_time": 22.0,
		"max_hp": 150.0, "damage": 20.0, "attack_range": 8.0, "attack_cooldown": 1.0, "attack_windup": 0.22,
		"speed": 62.0, "aggro": 260.0, "greed": 1.2, "explore": 1.0, "retreat": 0.0, "hp_per_level": 13.0,
		"rage": 1.0,
		"loot_bias": 0.8, "loot_max_dist": 150.0,
		"drink_chance": 0.03, "drink_time": [10.0, 25.0],
		"greed_range": [1.0, 1.4], "retreat_range": [0.0, 0.0], "rest_until_range": [0.7, 0.9],
		"shadow_scale": 1.15,
	},
	# Takes no gold (rewards go to the treasury, XP as usual), hunts no rewards itself: it guards
	# the town and, with nothing to do there, goes along with a bounty party as melee support
	# (Config.COOP "monk_*"), healing heroes near it a little ("aura_heal" HP/s within "aura_radius").
	"monk": {
		"gear": {"weapon": "fist", "armor": "robe"},
		"tier": "medium",
		"name": "Monk",
		"description": "Takes no gold; gets its gear free at the Blacksmith. Defends the town and goes along with heroes on a bounty, soothing them with its aura.",
		"cost": 130, "train_time": 14.0,
		"max_hp": 100.0, "damage": 11.0, "attack_range": 6.0, "attack_cooldown": 0.7, "attack_windup": 0.15,
		"speed": 66.0, "aggro": 220.0, "greed": 0.0, "explore": 0.0, "retreat": 0.35, "hp_per_level": 9.0,
		"damage_type": "holy", "town_guard": true, "no_gold": true,
		"aura_heal": 1.0, "aura_radius": 70.0,
		"loot_bias": 1.0, "loot_mode": "return",
		"drink_chance": 0.0, "drink_time": [8.0, 12.0],
		"greed_range": [0.0, 0.0], "retreat_range": [0.3, 0.4], "rest_until_range": [0.85, 0.95],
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
	"lance": {"name": "Lance", "description": "Knights' charges hit 50% harder.", "charge_bonus": 0.5},
	"plate": {"name": "Plate Barding", "description": "Knights gain +3 armor.", "armor": 3.0},
	"war_cry": {"name": "War Cry", "description": "Berserkers deal 15% more damage.", "dmg_bonus": 0.15},
	"blood_rage": {"name": "Blood Rage", "description": "Berserker rage grows 50% more.", "rage_bonus": 0.5},
	"meditation": {"name": "Meditation", "description": "Monks' aura heals 1 HP/s more.", "aura_heal": 1.0},
	"iron_fist": {"name": "Iron Fist", "description": "Monks deal 20% more damage.", "dmg_bonus": 0.2},
	# Monastery Lv2 (priestesses) and Wizard Tower Lv3 (were empty upgrades).
	"blessed_hands": {"name": "Blessed Hands", "description": "Priestesses heal 25% more.", "heal_mult": 1.25},
	"fire_mastery": {"name": "Fire Mastery", "description": "Mage fire bolts burn a 15 px wider area and hit 10% harder.",
		"aoe_bonus": 15.0, "dmg_bonus": 0.1},
	# Guild level 4 (with the extra slot): a strong boost for every hero of that guild.
	"warlord": {"name": "Warlord's Drill", "description": "Warriors deal 20% more damage and gain +2 armor.", "dmg_bonus": 0.2, "armor": 2.0},
	"shadow_guild": {"name": "Shadow Guild", "description": "Rogues deal 25% more damage and dodge 10% more.", "dmg_bonus": 0.25, "dodge": 0.1},
	"hawkeye": {"name": "Hawkeye", "description": "Rangers deal 20% more damage and shoot one more arrow.", "dmg_bonus": 0.2, "extra_arrows": 1},
	"sainthood": {"name": "Sainthood", "description": "Priestesses heal 40% more and gain +2 armor.", "heal_mult": 1.4, "armor": 2.0},
	"grandmaster": {"name": "Grandmaster", "description": "Monks deal 20% more damage; their aura heals 2 HP/s more.", "dmg_bonus": 0.2, "aura_heal": 2.0},
	"archmagi": {"name": "Circle of Archmagi", "description": "Mages deal 25% more damage; every 4th bolt is a meteor.", "dmg_bonus": 0.25, "meteor_every": 4},
	"order_of_the_banner": {"name": "Order of the Banner", "description": "Knights deal 20% more damage and gain +3 armor.", "dmg_bonus": 0.2, "armor": 3.0},
	"blood_oath": {"name": "Blood Oath", "description": "Berserkers deal 15% more damage and heal 10% of max HP per kill.", "dmg_bonus": 0.15, "kill_heal": 0.1},
}

## Gear every hero starts with (shown in the panel as "(base)"); bought tiers replace it.
const BASE_GEAR := {
	"warrior": {"weapon": "Worn Sword", "armor": "Padded Jerkin"},
	"rogue": {"weapon": "Rusty Dagger", "armor": "Leather Hood"},
	"ranger": {"weapon": "Hunting Bow", "armor": "Travel Cloak"},
	"priestess": {"weapon": "Oak Staff", "armor": "Linen Robe"},
	"mage": {"weapon": "Ash Wand", "armor": "Wool Robe"},
	"knight": {"weapon": "Lance", "armor": "Mail Hauberk"},
	"berserker": {"weapon": "Great Axe", "armor": "Bear Pelt"},
	"monk": {"weapon": "Bare Fists", "armor": "Habit"},
}
## Blacksmith gear (user 2026-12-01: every class buys gear that fits it). The NUMBERS of a tier
## are the same for every family (GEAR_TIERS); only the item names differ (GEAR, by family), and
## each class picks a weapon and an armor family (HEROES "gear"). Tier N needs the Blacksmith at
## "smith" level and enough gold (no hero level: user 2026-12-01); a tier's bonus replaces the
## previous one's.
## Tiers follow hero levels 1-20 with nonlinear prices (a late-game gold sink).
## Bonuses are a share of the hero's own base (user 2026-12-01, percent gear): a weapon's
## "damage_pct" multiplies its blows (Hero.base_hit), an armor's "health_pct" its max HP
## (HeroStats.gear_hp_mult); the base (without gear) keeps growing with levels, training and
## features, so the bonus stays right. "heal" (holy staves: the Priestess) multiplies her heals
## by 1 + the tier's "heal" instead of her damage.
const GEAR_TIERS := {
	"weapon": [
		{"cost": 40, "damage_pct": 0.08, "heal": 0.08, "smith": 1},
		{"cost": 100, "damage_pct": 0.16, "heal": 0.16, "smith": 1},
		{"cost": 250, "damage_pct": 0.25, "heal": 0.26, "smith": 2},
		{"cost": 600, "damage_pct": 0.35, "heal": 0.4, "smith": 2},
		{"cost": 1500, "damage_pct": 0.5, "heal": 0.6, "smith": 3},
		{"cost": 3500, "damage_pct": 0.7, "heal": 0.85, "smith": 3},
	],
	"armor": [
		{"cost": 40, "health_pct": 0.08, "smith": 1},
		{"cost": 100, "health_pct": 0.16, "smith": 1},
		{"cost": 250, "health_pct": 0.25, "smith": 2},
		{"cost": 600, "health_pct": 0.35, "smith": 2},
		{"cost": 1500, "health_pct": 0.5, "smith": 3},
		{"cost": 3500, "health_pct": 0.7, "smith": 3},
	],
}
## Item names per family, one per tier.
const GEAR := {
	"weapon": {
		"blade": ["Iron Sword", "Steel Sword", "Runed Blade", "Masterwork Blade", "Dragonsteel Blade", "Kingsbane"],
		"lance": ["Iron Lance", "Steel Lance", "Runed Lance", "Masterwork Lance", "Dragonsteel Lance", "Sunsteel Lance"],
		"axe": ["Iron Axe", "Steel Axe", "Runed Axe", "Masterwork Axe", "Dragonsteel Axe", "Bloodmoon Axe"],
		"dagger": ["Iron Dagger", "Steel Dagger", "Runed Dagger", "Masterwork Dagger", "Dragonsteel Dagger", "Nightfang"],
		"bow": ["Short Bow", "Yew Longbow", "Runed Bow", "Masterwork Longbow", "Dragonbone Bow", "Stormstring"],
		"fire_staff": ["Ember Wand", "Cinder Staff", "Runed Staff", "Flame Staff", "Dragonfire Staff", "Ashfall Staff"],
		"holy_staff": ["Blessed Rod", "Silver Mace", "Runed Holy Staff", "Masterwork Mace", "Sunsilver Staff", "Lightkeeper Staff"],
		"fist": ["Cloth Wraps", "Iron Wraps", "Oak Quarterstaff", "Ironwood Staff", "Runed Quarterstaff", "Stillwater Staff"],
	},
	"armor": {
		"heavy": ["Leather Armor", "Chain Mail", "Plate Armor", "Masterwork Plate", "Dragonscale Mail", "Aegis of Kings"],
		"light": ["Leather Jerkin", "Studded Leather", "Brigandine", "Masterwork Leather", "Dragonhide Armor", "Shadowweave Coat"],
		"robe": ["Quilted Robe", "Warded Robe", "Runed Robe", "Masterwork Robe", "Dragonsilk Robe", "Starweave Robe"],
	},
}
## What a weapon family's tier gives (default "damage").
const GEAR_EFFECT := {"holy_staff": "heal"}


## A class's gear family for `slot` (HEROES "gear").
static func gear_family(cls: String, slot: String) -> String:
	return str((HEROES[cls].get("gear", {}) as Dictionary).get(slot, "blade" if slot == "weapon" else "heavy"))


## Tier `tier` (1..) of `slot` for class `cls`: the tier's numbers plus "name", "family" and
## "effect" ("damage" / "heal" / "health"); {} past the last tier.
static func gear_item(cls: String, slot: String, tier: int) -> Dictionary:
	var tiers: Array = GEAR_TIERS[slot]
	if tier < 1 or tier > tiers.size():
		return {}
	var fam := gear_family(cls, slot)
	var it: Dictionary = (tiers[tier - 1] as Dictionary).duplicate()
	it["name"] = str(GEAR[slot][fam][tier - 1])
	it["family"] = fam
	it["effect"] = "health" if slot == "armor" else str(GEAR_EFFECT.get(fam, "damage"))
	return it


## A gear item's bonus as text: "+6 dmg", "heals +16%", "+35 HP".
static func gear_fx(it: Dictionary) -> String:
	var e := str(it.get("effect", ""))
	return gear_bonus_text("armor" if e == "health" else "weapon", it, "heal" if e == "heal" else "")


## Consumables and services heroes buy again and again (a gold sink; the kingdom taxes them at
## the building's "tax", else SHOP_TAX). "where": building kind (and its level "min_level");
## cost = cost + cost_per_level x hero level; a hero buys when its gold is at least
## "reserve" x the cost and the effect is not active. Effects: "buff" {dmg, armor, taken, time}
## (damage bonus, armor, damage taken multiplier, seconds), "xp" (amount per hero level),
## "heal" (fraction of max HP). "who": "greedy" = only heroes with greed >= LOOT_GREEDY.
const SERVICES := {
	"strength_elixir": {"name": "Elixir of Strength", "where": "marketplace", "min_level": 2, "cost": 30, "cost_per_level": 6,
		"reserve": 3.0, "buff": {"dmg": 0.25, "time": 120.0}},
	"warding_draught": {"name": "Warding Draught", "where": "marketplace", "min_level": 3, "cost": 30, "cost_per_level": 6,
		"reserve": 3.0, "buff": {"armor": 3.0, "time": 120.0}},
	"luxuries": {"name": "Fine Luxuries", "where": "marketplace", "min_level": 1, "cost": 60, "cost_per_level": 15,
		"reserve": 4.0, "who": "greedy", "buff": {"dmg": 0.05, "time": 300.0}},
	"blessing": {"name": "Monastery Blessing", "where": "monastery", "min_level": 1, "cost": 25, "cost_per_level": 8,
		"reserve": 3.0, "buff": {"taken": 0.85, "time": 180.0}},
	"training": {"name": "Guild Training", "where": "home", "min_level": 1, "cost": 40, "cost_per_level": 20,
		"reserve": 2.5, "xp": 25.0, "cooldown": 240.0},
	"feast": {"name": "Tavern Feast", "where": "tavern", "min_level": 1, "cost": 20, "cost_per_level": 5,
		"reserve": 3.0, "heal": 1.0, "buff": {"dmg": 0.1, "time": 120.0}},
}

# --- Selection-panel actions ----------------------------------------------------------
const ACTIONS := {
	"recruit": {"name": "Recruit", "description": "Hire a hero: trained in the guild, walks out when ready."},
	"recruit_alt": {"name": "Recruit", "description": "Hire a hero of the other order."},
	"upgrade": {"name": "Upgrade", "description": "Improve this building."},
	"cancel_train": {"name": "Cancel Training", "description": "Stop the last hero in the queue (full refund)."},
	"cancel_upgrade": {"name": "Cancel Upgrade", "description": "Stop the upgrade (75% refund); the building keeps its level."},
	"cancel_build": {"name": "Cancel Construction", "description": "Tear down the building site (75% refund)."},
	"bounty": {"name": "Add Reward", "description": "Bigger rewards attract heroes from farther away."},
}


## Hero slots per guild by the class's tier ("tier" in HEROES) and guild level 1-4: stronger
## classes get fewer slots, and guild upgrades open more.
const HERO_TIER_CAPACITY := {
	"basic": [4, 4, 4, 5],
	"medium": [3, 3, 4, 5],
	"strong": [1, 2, 2, 3],
}


## Guild upgrades (every building that recruits): cost to reach level 2/3/4 as a multiple of the
## guild's build cost, times the class tier's factor (rounded to 25g), and the upgrade time.
## Level 4 is a late-game investment (the extra slot and the level-4 look).
const GUILD_UPGRADE := {
	"cost_mult": [1.0, 2.0, 4.0],
	"time": [30.0, 60.0, 120.0],
	"tier_mult": {"basic": 1.0, "medium": 1.2, "strong": 1.5},
}


static func guild_capacity(cls: String, level: int) -> int:
	var caps: Array = HERO_TIER_CAPACITY[HEROES[cls].get("tier", "basic")]
	return int(caps[clampi(level, 1, caps.size()) - 1])


## "Mages", "Priestesses" for a hero class.
static func hero_plural(cls: String) -> String:
	var n: String = HEROES[cls]["name"]
	return n + ("es" if n.ends_with("s") else "s")


## The building definition with the given level's values merged over it.
static func building_stats(kind: String, level: int) -> Dictionary:
	var def: Dictionary = BUILDINGS[kind]
	var stats := def.duplicate()
	stats.erase("levels")
	var levels: Array = def["levels"]
	if level >= 1 and level <= levels.size():
		stats.merge(levels[level - 1], true)
	if def.has("recruits"):
		stats["hero_capacity"] = guild_capacity(def["recruits"], level)
		if level >= 2:
			var gu: Dictionary = GUILD_UPGRADE
			var i := mini(level - 2, (gu["cost_mult"] as Array).size() - 1)
			var tier: String = HEROES[def["recruits"]].get("tier", "basic")
			var c := float(def["cost"]) * float(gu["cost_mult"][i]) * float(gu["tier_mult"].get(tier, 1.0))
			stats["upgrade_cost"] = int(roundf(c / 25.0) * 25.0)
			stats["upgrade_time"] = float(gu["time"][i])
	return stats


static func max_level(kind: String) -> int:
	return (BUILDINGS[kind]["levels"] as Array).size()


## Cost to go from `level` to level + 1, or -1 if there is no next level.
static func upgrade_cost(kind: String, level: int) -> int:
	var levels: Array = BUILDINGS[kind]["levels"]
	if level >= levels.size():
		return -1
	return int(building_stats(kind, level + 1).get("upgrade_cost", -1))


## Abilities a guild at `level` grants its heroes (all levels up to and including it).
## `cls`: the hero class asking (a Monastery level grants another ability to the other order).
static func abilities_for(kind: String, level: int, cls: String = "") -> Array[String]:
	var out: Array[String] = []
	var levels: Array = BUILDINGS[kind]["levels"]
	for i in mini(level, levels.size()):
		var lv: Dictionary = levels[i]
		var alt: Dictionary = lv.get("order_ability", {})
		if cls != "" and alt.has(cls):
			if str(alt[cls]) != "":
				out.append(str(alt[cls]))
		elif lv.has("ability"):
			out.append(lv["ability"])
	return out


## Short description of what the next level improves, e.g. "Health 400→600".
## Buildings a castle of `level` unlocks (castle_level == level), by name.
## Building names a castle `level` opens, only those this map has (Game.unlocked_buildings: a
## castle message must not name a building the map never offers).
static func castle_unlocks(level: int) -> Array[String]:
	var out: Array[String] = []
	var here := Game.unlocked_buildings()
	for k: String in BUILD_ORDER:
		if int(BUILDINGS[k].get("castle_level", 1)) == level and here.has(k):
			out.append(BUILDINGS[k]["name"])
	return out


static func describe_upgrade(kind: String, level: int) -> String:
	var now := building_stats(kind, level)
	var nxt := building_stats(kind, level + 1)
	var parts: Array[String] = []
	for s: Array in LEVEL_STATS:
		var key: String = s[0]
		if key == "hero_capacity" and now.has(key) and nxt.has(key) and int(nxt[key]) > int(now[key]):
			var more := int(nxt[key]) - int(now[key])
			parts.append("+%d hero slot%s" % [more, "s" if more > 1 else ""])
		elif now.has(key) and nxt.has(key) and now[key] != nxt[key]:
			parts.append("%s %d→%d%s" % [s[1], int(now[key]), int(nxt[key]), s[2]])
	var text := ", ".join(parts)
	var levels: Array = BUILDINGS[kind]["levels"]
	if level < levels.size() and levels[level].has("ability"):
		var a: Dictionary = ABILITIES[levels[level]["ability"]]
		text += "\nUnlocks %s: %s" % [a["name"], a["description"]]
		for cls: String in (levels[level].get("order_ability", {}) as Dictionary):
			var k: String = levels[level]["order_ability"][cls]
			if k != "":
				text += "\n%s: %s: %s" % [hero_plural(cls), ABILITIES[k]["name"], ABILITIES[k]["description"]]
	if kind == "castle":
		var unl := castle_unlocks(level + 1)
		text += "\nUnlocks: %s  ·  buildings up to Lv%d" % [", ".join(unl) if not unl.is_empty() else "second guilds", level + 1]
		var req: Array = levels[level].get("requires_buildings", [0, 0])
		if int(req[0]) > 0:
			text += "\nNeeds %d buildings, towers not counted%s" % [int(req[0]), (" (%d guild at Lv2+)" % int(req[1])) if int(req[1]) > 0 else ""]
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
## With the target `e`: also who is going for it, or why nobody does (Kingdom.bounty_takers_text).
static func bounty_line(bounty: int, e: Entity = null) -> String:
	if bounty <= 0:
		return "Bounty: none (add a reward below)"
	var line := "[color=#ffd250]Bounty: %dg[/color]" % bounty
	if e != null and is_instance_valid(Game.kingdom):
		var who := Game.kingdom.bounty_takers_text(e)
		if who != "":
			line += "\n" + who
	return line


## What a shop sells, for the panel (BBCode). One rule for every shop (user 2026-12-01): every
## item the shop's `level` has, plus only the ONE next locked item, greyed, with what unlocks it.
## Marketplace: potions as a small table. Then the services sold there (service_lines). (The
## Blacksmith's items are the panel's shop block: gear_shop_lines.)
static func shop_list(kind: String, level: int) -> String:
	var out := ""
	if kind == "marketplace":
		out = _potion_table(level)
	var sv := service_lines(kind, level)
	if sv != "":
		out += ("\n" if out != "" else "") + sv
	return out


const SHOP_GREY := "#77736b"
const SHOP_HEAD := "#9a9488"


# --- Blacksmith shop (variant C, user 2026-12-01): item names only, coloured by tier ------------

## Gear tier colours, a quality ladder (T1 grey-white, T2 green, T3 blue, T4 purple, T5 orange,
## T6 gold), muted for the dark UI: [name colour, darker shade for the bonus]. The one source for
## every gear name shown (shop, hero card, purchase floaters).
const GEAR_TIER_COLORS := [
	["#d6d0c4", "#8e897f"], ["#86c47c", "#55804f"], ["#74a9dc", "#4c6e90"],
	["#b391dc", "#735d92"], ["#e39a55", "#94653a"], ["#e3c35c", "#94803e"],
]


## A gear item's name in its tier colour (BBCode); `tier` 1.. (0 = base gear: plain).
static func gear_name_bb(name: String, tier: int) -> String:
	if tier < 1:
		return name
	return "[color=%s]%s[/color]" % [GEAR_TIER_COLORS[tier - 1][0], name]


## A gear item's name colour as a Color (floaters), white for base gear.
static func gear_tier_color(tier: int) -> Color:
	return Color.WHITE if tier < 1 else Color(GEAR_TIER_COLORS[tier - 1][0])


## The Blacksmith's items (BBCode), one per line: "Iron Sword (+8% dmg)", coloured by tier, the
## bonus in the darker shade. By tier, weapons then armor; every tier it sells, then a short
## "Blacksmith LvN:" line and only the ONE next locked tier, greyed.
static func gear_shop_lines(level: int) -> String:
	var lines: Array[String] = []
	for i in GEAR_TIERS["weapon"].size():
		var need := int((GEAR_TIERS["weapon"][i] as Dictionary).get("smith", i + 1))
		var locked := need > level
		if locked:
			lines.append("[color=%s]Blacksmith Lv%d:[/color]" % [SHOP_HEAD, need])
		for slot: String in ["weapon", "armor"]:
			var t: Dictionary = GEAR_TIERS[slot][i]
			for fam: String in GEAR[slot]:
				var heal := slot == "weapon" and str(GEAR_EFFECT.get(fam, "damage")) == "heal"
				var bonus := "+%d%% heal" % roundi(float(t.get("heal", 0.0)) * 100.0) if heal else gear_bonus_text(slot, t)
				var name := str(GEAR[slot][fam][i])
				if locked:
					lines.append("[color=%s]%s (%s)[/color]" % [SHOP_GREY, name, bonus])
				else:
					lines.append("%s [color=%s](%s)[/color]" % [gear_name_bb(name, i + 1), GEAR_TIER_COLORS[i][1], bonus])
		if locked:
			break
	return "\n".join(lines)


## A gear tier's bonus as text, from whichever numbers it has: "+6 dmg" / "+25% dmg",
## "+35 HP" / "+20% HP", "heals +16%" (`effect` "heal": a holy staff). The one formatter for the
## Blacksmith panel and the hero card (gear_fx), flat or percent alike.
static func gear_bonus_text(slot: String, tier: Dictionary, effect: String = "") -> String:
	if effect == "heal":
		return "heals +%d%%" % roundi(float(tier.get("heal", 0.0)) * 100.0)
	if slot == "armor":
		if tier.has("health_pct"):
			return "+%d%% HP" % roundi(float(tier["health_pct"]) * 100.0)
		return "+%d HP" % int(tier.get("health", 0.0))
	if tier.has("damage_pct"):
		return "+%d%% dmg" % roundi(float(tier["damage_pct"]) * 100.0)
	return "+%d dmg" % int(tier.get("damage", 0.0))


static func _potion_table(level: int) -> String:
	var t := "[font_size=13][table=3][cell][color=%s]Potion  [/color][/cell][cell][color=%s]Heals  [/color][/cell][cell][color=%s]Price[/color][/cell]" % [
		SHOP_HEAD, SHOP_HEAD, SHOP_HEAD]
	var lock_line := ""
	for i in POTIONS.size():
		var p: Dictionary = POTIONS[i]
		var locked := i + 1 > level
		var cells := [str(p["name"]), "%d HP" % int(p["heal"]), "%dg" % int(p["cost"])]
		for c in cells:
			t += "[cell]%s[/cell]" % (("[color=%s]%s  [/color]" % [SHOP_GREY, c]) if locked else c + "  ")
		if locked:
			lock_line = "\n[color=%s][font_size=12]%s with Marketplace Lv%d[/font_size][/color]" % [SHOP_GREY, p["name"], i + 1]
			break
	return t + "[/table][/font_size]" + lock_line


## Services a building of `kind` (and level) sells (SERVICES "where"; "home" = every guild, each
## for its own heroes): name, effect, price; every one it has plus the ONE next locked, greyed.
static func service_lines(kind: String, level: int, guild: bool = false) -> String:
	var rows: Array[String] = []
	var next_lv := 99
	var next_row := ""
	for id: String in SERVICES:
		var sv: Dictionary = SERVICES[id]
		if not (sv["where"] == kind or (guild and sv["where"] == "home")):
			continue
		var need := int(sv.get("min_level", 1))
		var row := "%s: %s · %dg +%d/hero Lv" % [sv["name"], service_effect(sv), int(sv["cost"]), int(sv.get("cost_per_level", 0))]
		if need <= level:
			rows.append(row)
		elif need < next_lv:
			next_lv = need
			next_row = "[color=%s]%s  (Lv%d)[/color]" % [SHOP_GREY, row, need]
	if next_row != "":
		rows.append(next_row)
	return "[font_size=13]%s[/font_size]" % "\n".join(rows) if not rows.is_empty() else ""


## A service's effect in a few words, from its data.
static func service_effect(sv: Dictionary) -> String:
	var fx: Array[String] = []
	if float(sv.get("heal", 0.0)) > 0.0:
		fx.append("full heal" if float(sv["heal"]) >= 1.0 else "heals %d%%" % roundi(float(sv["heal"]) * 100.0))
	var b: Dictionary = sv.get("buff", {})
	if float(b.get("dmg", 0.0)) > 0.0:
		fx.append("+%d%% dmg" % roundi(float(b["dmg"]) * 100.0))
	if float(b.get("armor", 0.0)) > 0.0:
		fx.append("+%d armor" % int(b["armor"]))
	if b.has("taken"):
		fx.append("-%d%% damage taken" % roundi((1.0 - float(b["taken"])) * 100.0))
	if b.has("time"):
		fx.append("%ds" % int(b["time"]))
	if float(sv.get("xp", 0.0)) > 0.0:
		fx.append("+%d XP per hero Lv" % int(sv["xp"]))
	if sv.get("who", "") == "greedy":
		fx.append("greedy heroes only")
	return ", ".join(fx)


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
