class_name HeroStats
extends Unit
## A hero's data and numbers: identity, personality values, level and XP, features and guild
## abilities, gear, potions, buffs and services, combat (hits, dodge, armor, taking damage).
## The AI that uses them is Hero (hero.gd); the panel text is HeroCard (hero_card.gd).

enum State { IDLE, FIGHT, BOUNTY, EXPLORE, RETREAT, SHOPPING, REST, DRINK, SUPPORT, SCOUT }

const STATE_LABEL := ["Idle", "Fighting", "Hunting a bounty", "Exploring", "Fleeing", "Shopping", "Resting", "Drinking", "Supporting", "Scouting"]

var hero_class: String = "warrior"
var def: Dictionary = {}
## The guild that recruited this hero (counts toward its capacity); may be freed.
var home: Building = null
var state: State = State.IDLE
var hero_name: String = ""
## Carried gold (float: taverns charge per second).
var gold: float = 0.0
var level: int = 1
var xp: float = 0.0
## Personal features gained by level: id -> Config.HERO_FEATURES entry.
var features: Dictionary = {}
var _second_wind_used: bool = false
var kills: int = 0
## Bought gear tier per slot ("weapon"/"armor"), 0 = none.
var gear := {"weapon": 0, "armor": 0}
## Abilities granted by the guild's level: id -> Config.ABILITIES entry.
var abilities: Dictionary = {}
## Personality, rolled per hero from the class ranges in Config.HEROES.
var greed: float = 1.0
## Flees below this HP fraction.
var retreat_at: float = Config.HERO_RETREAT_FRACTION
## Goes back out after resting at this HP fraction.
var rest_until: float = 1.0
## The reward this hero is going for (other heroes count pursuers); may be freed.
var goal: Entity = null
## Healing potions carried and how much the one carried heals.
var potions: int = 0
var potion_heal: float = 0.0
## The building this hero is resting inside (hidden, untargetable), or null; may be freed.
var inside: Building = null
## Lost its guild (destroyed) and is waiting at the castle for a new guild of its class; it
## still counts against that class's guild capacity.
var orphan: bool = false
## Drinking rogues stay inside until this time (Game.elapsed).
var _drink_until: float = 0.0
var _last_hurt: float = -100.0
## Door discipline (see Config.ENTER_CALM / MIN_STAY / REENTER_COOLDOWN).
var _melee_threat_at: float = -100.0
var _entered_at: float = -100.0
var _left_at: float = -100.0
## Since when the hero has been waiting at the door unable to go in (-1: not waiting), and the
## other healing building it switched to after waiting too long (until _rest_alt_until).
var _door_wait_since: float = -1.0
var _rest_alt: Building = null
var _rest_alt_until: float = -100.0
var _leveled_at: float = -100.0
## Enter + leave count (regression probe for door flicker).
var door_transitions: int = 0
var _vanished_until: float = -1.0
var _vanish_ready_at: float = 0.0
var _quip_cooldown: float = 0.0
var _last_target: Entity = null
## Support heroes (priestess): next heal time, the hero being looked after, and when each hero
## was last healed (instance id -> Game.elapsed; healed heroes share their kill rewards).
var _heal_ready_at: float = 0.0
var ward: Hero = null
## Role cooperation (Config.COOP): heroes on the same bounty, cached; the gathering state for the
## current target (rally point, since when it waits there, released).
var _mates: Array[Hero] = []
## Monk: the bounty whose party it goes along with (null = none).
var escort_goal: Entity = null
## Scouting (Config.SCOUT): the fog-frontier spot it walks to (INF = none) and when it was picked;
## fog cells and XP it earned scouting (balance logs).
var _scout_spot: Vector2 = Vector2.INF
var _scout_at: float = -100.0
var scout_cells: int = 0
var _mates_at: float = -100.0
var _gather_t: Entity = null
var _gather_rally: Vector2 = Vector2.INF
var _gather_since: float = -1.0
var _gather_free: bool = false
## Since when it lets a tank go first at this target (COOP "lead_wait_max").
var _lead_t: Entity = null
var _lead_since: float = -1.0
## Recent heals given: [time, amount, hero instance id] (shared payouts).
var heal_log: Array = []
## Priestess: when her Martyr / Resurrection can save a hero again. Mage: casts so far (meteor).
var revive_ready_at: float = 0.0
var _casts: int = 0
## Knight charge (first blow after a run-up), Berserker's Undying (once per fight), Monk aura.
var _charge_ready: bool = false
var _charge_target: Entity = null
var _undying_used: bool = false
var _aura_tick: float = 0.0
## Decision cadence: the planned target / shop, since when, the plan timer and "hurt since".
var _plan_t: Entity = null
var _plan_shop: Building = null
var _plan_since: float = -100.0
var _plan_left: float = -1.0
var _hit_since_plan: bool = false
var _plan_had_target: bool = false


## A name no living hero has, if possible.
func _unused_name() -> String:
	# Names (and their portraits) come from data/hero_portraits.json (HeroNames); names not used
	# yet in this match come first, then the least-used.
	var used: Dictionary = Game.stats.get("names_used", {})
	var n := HeroNames.pick(hero_class, used)
	used[n] = int(used.get(n, 0)) + 1
	Game.stats["names_used"] = used
	return n


## This hero's face: the portrait bound to its name, else the class portrait.
func portrait_path() -> String:
	if has_meta("portrait"):
		return str(get_meta("portrait"))  # quest heroes (William) have a fixed face
	return HeroNames.portrait_path(hero_class, hero_name)


func portrait_texture() -> Texture2D:
	var p := portrait_path()
	return load(p) if p != "" else SelectionPanel.portrait(hero_class, placeholder)


func is_rogue() -> bool:
	return hero_class == "rogue"


func display_name() -> String:
	return hero_name


func class_label() -> String:
	return def["name"]


func is_vanished() -> bool:
	return Game.elapsed < _vanished_until


func is_targetable() -> bool:
	return is_alive() and not is_vanished() and inside == null


func is_ghost() -> bool:
	return is_vanished()


## Heroes get the abilities of their guild's current level.
func refresh_abilities() -> void:
	abilities.clear()
	if not is_instance_valid(home):
		return
	for a in Config.abilities_for(home.kind, home.level, hero_class):
		abilities[a] = Config.ABILITIES[a]
	if is_inside_tree():
		refresh_combat_stats()


func role() -> String:
	return Config.hero_role(hero_class)


## Shopping for heroes outside the bounty AI (Priestess, Monk) when idle and healthy: the hero's
## own gold (_find_shopping), or for a Monk (`treasury`) the next item for monks at a Blacksmith,
## free (Kingdom.treasury_equip; user 2026-12-01). True while on the way.
var _idle_shop_at: float = 0.0


## One heal of a healer (Priestess): base + per level, features, guild, holy weapon.
func heal_amount() -> float:
	return (float(def.get("heal", 0.0)) + float(def.get("heal_per_level", 0.0)) * (level - 1)) * bonus_prod("heal_mult") * gear_heal_mult()


## HP per second the Monk's aura gives heroes close by.
func aura_heal() -> float:
	return float(def.get("aura_heal", 0.0)) + bonus_sum("aura_heal")


## Sight radius for the fog of war (Eagle Eye adds to it).
func sight() -> float:
	var s := Config.HERO_SIGHT
	var eye: Dictionary = abilities.get("eagle_eye", {})
	if not eye.is_empty():
		s += float(eye["sight_bonus"])
	return s


## Applies range bonuses (Eagle Eye ability, Steady Aim feature) and attack speed features.
func refresh_combat_stats() -> void:
	attack_range = float(def["attack_range"])
	var eye: Dictionary = abilities.get("eagle_eye", {})
	if not eye.is_empty():
		attack_range += float(eye["range_bonus"])
	if features.has("steady_aim"):
		attack_range += Config.STEADY_AIM_RANGE
	attack_range += feat_sum("range_bonus")
	armor = bonus_sum("armor") + Config.ARMOR_PER_EPIC_LEVEL * maxi(0, level - Config.EPIC_FROM_LEVEL + 1)


## Product of a multiplier over features and guild abilities (heal_mult).
func bonus_prod(key: String) -> float:
	var p := feat_prod(key)
	for a: Dictionary in abilities.values():
		p *= float(a.get(key, 1.0))
	return p


## Smallest positive value over features and guild abilities (meteor_every), 0 if none.
func bonus_min(key: String) -> float:
	var m := feat_min(key)
	for a: Dictionary in abilities.values():
		if a.has(key) and (m == 0.0 or float(a[key]) < m):
			m = float(a[key])
	return m


## A dynamic effect summed over the hero's features AND its guild's abilities (new-style keys
## only: armor, dmg_bonus, charge_bonus, rage_bonus, aura_heal, kill_heal).
func bonus_sum(key: String) -> float:
	var s := feat_sum(key)
	for a: Dictionary in abilities.values():
		s += float(a.get(key, 0.0))
	return s


## Sum / product of a generic feature effect over this hero's features.
func feat_sum(key: String) -> float:
	var s := 0.0
	for f: Dictionary in features.values():
		s += float(f.get(key, 0.0))
	return s


func feat_prod(key: String) -> float:
	var p := 1.0
	for f: Dictionary in features.values():
		p *= float(f.get(key, 1.0))
	return p


func feat_min(key: String) -> float:
	var m := 0.0
	for f: Dictionary in features.values():
		if f.has(key) and (m == 0.0 or float(f[key]) < m):
			m = float(f[key])
	return m


## The last target this hero turned down as too strong: {"target", "odds", "need", "at"} (card, barks).
var danger_note: Dictionary = {}
## Holding back on a bounty right now (status line): {"what": "rally" | "party" | "tank",
## "here", "of", "at"}; fresh only while "at" is this moment.
var waiting: Dictionary = {}
## Running from a boss's Fear Howl until this time, away from `_scared_from`.
var _scared_until: float = -1.0
var _scared_from: Vector2 = Vector2.ZERO


var _danger_barked: Dictionary = {}


## Fighting strength of a unit: HP x damage per second (Lanchester's square law).
static func strength_of(u: Unit) -> Vector2:
	var hit := (u as HeroStats).base_hit() if u is HeroStats else u.damage
	if u is HeroStats and u.ranged:
		hit *= float(Config.DANGER["ranged_mult"])  # (kiting and range)
	return Vector2(maxf(u.hp, 1.0), hit / maxf(u.attack_cooldown, 0.05))


## Veteran pride: the smallest reward this hero still cares about (0 below veteran levels).
func min_bounty() -> int:
	return maxi(0, level - Config.VETERAN_FROM_LEVEL + 1) * Config.VETERAN_BOUNTY_PER_LEVEL


## What this hero's bought gear cost in total (every tier up to the current one).
func gear_value() -> int:
	var v := 0
	for slot: String in ["weapon", "armor"]:
		for t in int(gear[slot]):
			v += int(Config.GEAR_TIERS[slot][t]["cost"])
	return v


## The best potion a marketplace of `tier` sells that this hero can afford, or {}.
func next_potion(tier: int) -> Dictionary:
	for t in range(mini(tier, Config.POTIONS.size()), 0, -1):
		var p: Dictionary = Config.POTIONS[t - 1]
		if gold >= int(p["cost"]):
			return p
	return {}


## The next gear item of this hero's class (Config.gear_item) in `slot` that a smithy of `tier`
## sells and `purse` covers (no hero level needed) (the hero's gold; INF for a Monk, whose gear is free), or {}.
func next_gear(slot: String, tier: int, purse: float = -1.0) -> Dictionary:
	var next_tier: int = gear[slot] + 1
	var item := Config.gear_item(hero_class, slot, next_tier)
	if item.is_empty():
		return {}
	var money := gold if purse < 0.0 else purse
	if int(item.get("smith", next_tier)) <= tier and money >= int(item["cost"]):
		return item
	return {}


## Puts on a bought gear item (the next tier of its slot): its bonus replaces the previous tier's.
## Damage: base_hit reads the weapon tier (damage_mult_gear). HP: max_hp = base x gear_hp_mult.
func equip(slot: String, item: Dictionary) -> void:
	var before := max_hp
	var base := max_hp / gear_hp_mult()
	gear[slot] = int(gear[slot]) + 1
	if slot == "armor":
		max_hp = base * gear_hp_mult()
		hp += max_hp - before
	clamp_hp()
	assert(hp <= max_hp + 0.001, "equip: hp above max_hp")
	# ("heal": her weapon's tier is read by _heal through gear_heal_mult)
	var by: Dictionary = Game.stats.get("gear_bought", {})
	by[hero_class] = int(by.get(hero_class, 0)) + 1
	Game.stats["gear_bought"] = by
	Game.float_text(global_position + Vector2(0, -64), str(item["name"]), Config.gear_tier_color(int(gear[slot])))


## Max HP multiplier of the worn armor (1 + its "health_pct").
func gear_hp_mult() -> float:
	var it := Config.gear_item(hero_class, "armor", int(gear["armor"]))
	return 1.0 + float(it.get("health_pct", 0.0))


## Damage multiplier of the worn weapon (1 + its "damage_pct"; a holy staff heals instead).
func gear_dmg_mult() -> float:
	var it := Config.gear_item(hero_class, "weapon", int(gear["weapon"]))
	return 1.0 + float(it.get("damage_pct", 0.0)) if str(it.get("effect", "")) == "damage" else 1.0


## Heal multiplier of a holy weapon (Config.GEAR_EFFECT "heal"), 1.0 for every other weapon.
func gear_heal_mult() -> float:
	var it := Config.gear_item(hero_class, "weapon", int(gear["weapon"]))
	return 1.0 + float(it.get("heal", 0.0)) if str(it.get("effect", "")) == "heal" else 1.0


## Active buffs: id -> {"until": t, "dmg", "armor", "taken"}; also when a service was last used.
var buffs: Dictionary = {}


var service_used: Dictionary = {}


func buff_sum(key: String) -> float:
	var s := 0.0
	for b: Dictionary in buffs.values():
		if Game.elapsed < float(b["until"]):
			s += float(b.get(key, 0.0))
	return s


func buff_prod(key: String) -> float:
	var p := 1.0
	for b: Dictionary in buffs.values():
		if Game.elapsed < float(b["until"]):
			p *= float(b.get(key, 1.0))
	return p


## Price of a service (Config.SERVICES) for this hero.
func service_cost(id: String) -> int:
	var s: Dictionary = Config.SERVICES[id]
	return int(s["cost"]) + int(s.get("cost_per_level", 0)) * level


## Would this hero buy service `id` now (affordable with reserve, not active, its kind of hero)?
func wants_service(id: String) -> bool:
	var s: Dictionary = Config.SERVICES[id]
	if s.get("who", "") == "greedy" and greed < Config.LOOT_GREEDY:
		return false
	if def.get("no_gold", false):
		return false
	if gold < service_cost(id) * float(s.get("reserve", 2.0)):
		return false
	if buffs.has(id) and Game.elapsed < float(buffs[id]["until"]):
		return false
	if Game.elapsed - float(service_used.get(id, -1000.0)) < float(s.get("cooldown", 0.0)):
		return false
	if float(s.get("heal", 0.0)) > 0.0 and not s.has("buff") and hp >= max_hp * 0.9:
		return false
	return true


## Applies a bought service's effect.
func use_service(id: String) -> void:
	var s: Dictionary = Config.SERVICES[id]
	service_used[id] = Game.elapsed
	if s.has("buff"):
		var b: Dictionary = (s["buff"] as Dictionary).duplicate()
		b["until"] = Game.elapsed + float(b.get("time", 60.0))
		buffs[id] = b
	if s.has("xp"):
		gain_xp(float(s["xp"]) * level)
	if s.has("heal"):
		hp = minf(max_hp, hp + max_hp * float(s["heal"]))
	Game.float_text(global_position + Vector2(0, -64), s["name"], Color(0.85, 0.8, 1.0))


func quip(text: String) -> void:
	if _quip_cooldown > 0.0:
		return
	# The whole map: at most BARK_GLOBAL[0] lines in BARK_GLOBAL[1] s.
	var window := float(Config.BARK_GLOBAL[1])
	_bark_times = _bark_times.filter(func(t: float) -> bool: return Game.elapsed - t < window)
	if _bark_times.size() >= int(Config.BARK_GLOBAL[0]):
		return
	_bark_times.append(Game.elapsed)
	_quip_cooldown = Config.BARK_COOLDOWN
	Game.float_text(global_position + Vector2(0, -66), text, Color(0.95, 0.92, 0.85))


## Recent barks on the map (quip's global limit).
static var _bark_times: Array = []


## A bark for a decision (Config.BARKS): the class's own lines, a greedy hero's, else the default;
## nothing if the event has none for it.
func bark(event: String) -> void:
	var lines: Dictionary = Config.BARKS.get(event, {})
	var pick: Array = lines.get(hero_class, lines.get("greedy", []) if greed >= Config.LOOT_GREEDY and lines.has("greedy") else lines.get("default", []))
	if not pick.is_empty():
		quip(str(pick.pick_random()))


## A blow before situational bonuses (rage, Rally, charge, sneak attack, backstab): damage with
## expertise, guild / feature bonuses and service buffs. The panel shows this number.
func base_hit() -> float:
	return damage * gear_dmg_mult() * (1.0 + float(_expertise()[1]) + bonus_sum("dmg_bonus") + buff_sum("dmg"))


func attack_damage(t: Entity) -> float:
	var d := base_hit()
	# Berserker rage: more damage the more wounded (+rage x missing HP fraction).
	var rage: float = def.get("rage", 0.0)
	if rage > 0.0:
		d *= 1.0 + (rage + bonus_sum("rage_bonus")) * (1.0 - hp / max_hp)
	# A knight's Rally: heroes near one hit harder.
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		var rally: Dictionary = o.features.get("rally", {}).get("rally", {})
		if o != self and not rally.is_empty() and o.is_alive() and o.global_position.distance_to(global_position) < float(rally["radius"]):
			d *= 1.0 + float(rally["bonus"])
			break
	# Knight charge: the first blow after a run-up.
	var charge: Dictionary = def.get("charge", {})
	if not charge.is_empty() and _charge_ready:
		_charge_ready = false
		d *= float(charge["damage"]) + bonus_sum("charge_bonus")
		Game.float_text(global_position + Vector2(0, -60), "Charge!", Color(1.0, 0.8, 0.4))
	# Sneak Attack: extra damage against a foe already fighting another hero.
	if features.has("sneak_attack") and t != null and _engaged_by_other(t):
		d += Config.SNEAK_PER_2_LEVELS * ceilf(level / 2.0) * feat_prod("sneak_mult")
	var backstab: Dictionary = abilities.get("backstab", {})
	if not backstab.is_empty() and randf() < float(backstab["chance"]):
		d *= float(backstab["multiplier"])
		Game.float_text(global_position + Vector2(0, -60), "Backstab!", Color(1.0, 0.5, 0.4))
	return d


## Knights charge: farther than "min_dist" from the target they ride in faster, and the next
## blow hits harder (attack_damage).
func engage(t: Entity, delta: float) -> void:
	var charge: Dictionary = def.get("charge", {})
	if charge.is_empty() or t == null:
		super(t, delta)
		return
	if t != _charge_target:
		_charge_target = t
		_charge_ready = false
	if gap_to(t) > float(charge["min_dist"]):
		_charge_ready = true
	var s := speed
	if _charge_ready:
		speed = s * float(charge["speed"])
	super(t, delta)
	speed = s


func hit(t: Entity) -> void:
	var d := attack_damage(t)
	if ranged:
		# Deadeye: a double-damage shot now and then. Volley: up to N targets.
		if features.has("deadeye") and randf() < Config.DEADEYE_CHANCE:
			d *= Config.DEADEYE_MULT
		var splash := float(def.get("aoe", 0.0))
		if splash > 0.0:
			splash += bonus_sum("aoe_bonus")
		_casts += 1
		var every := int(bonus_min("meteor_every"))
		if every > 0 and _casts % every == 0:
			d *= Config.METEOR_DAMAGE
			splash *= Config.METEOR_AREA
		var p := shoot(t, d)
		p.splash = splash
		# Multishot / Spark / Chain Fire: more missiles at other foes in range.
		var more := int(feat_sum("targets") + bonus_sum("extra_arrows"))
		for n in get_tree().get_nodes_in_group("monsters"):
			if more <= 0:
				break
			var om := n as Monster
			if om != t and om.is_targetable() and om.visible and gap_to(om) <= attack_range:
				var q := shoot(om, attack_damage(om))
				q.splash = float(def.get("aoe", 0.0))
				more -= 1
		var volley: Dictionary = abilities.get("volley", {})
		if not volley.is_empty():
			var extra := int(volley["targets"]) - 1
			for n in get_tree().get_nodes_in_group("monsters"):
				if extra <= 0:
					break
				var m := n as Monster
				if m != t and m.is_alive() and m.visible and gap_to(m) <= attack_range:
					shoot(m, attack_damage(m))
					extra -= 1
		return
	var center := t.global_position
	t.take_damage(d, self)
	for cleave: Dictionary in [abilities.get("cleave", {}), features.get("great_cleave", {}).get("cleave", {})]:
		if cleave.is_empty():
			continue
		var left := int(cleave.get("targets", 99))
		for group in ["monsters", "lairs"]:
			for n in get_tree().get_nodes_in_group(group):
				var e := n as Entity
				if left > 0 and e != t and e.is_alive() and e.is_targetable() and e.global_position.distance_to(center) <= float(cleave["radius"]) + e.radius:
					e.take_damage(d * float(cleave["fraction"]), self)
					left -= 1


## Chance to dodge a blow from `attacker` (null: the chance against any foe, for the panel):
## expertise, features, guild abilities.
func dodge_chance(attacker: Entity = null) -> float:
	var dodge := float(_expertise()[2])
	if features.has("elusive"):
		dodge += Config.ELUSIVE_DODGE
	if features.has("slippery") and attacker is Monster and (attacker as Monster).raider:
		dodge += Config.SLIPPERY_DODGE
	if features.has("unbreakable"):
		dodge += Config.UNBREAKABLE_CHANCE
	if features.has("camouflage") and attacker is Unit and not (attacker as Unit).ranged:
		dodge += Config.CAMOUFLAGE_DODGE
	return dodge + bonus_sum("dodge")


## Armor right now: base, features, a curse, service buffs.
func armor_now() -> float:
	return current_armor() + buff_sum("armor")


func take_damage(amount: float, attacker: Entity) -> void:
	if not is_alive() or is_vanished():
		return
	var pierce := attacker is Monster and (attacker as Monster).ignores_armor()
	var shield: Dictionary = abilities.get("shield_wall", {})
	if not shield.is_empty() and not pierce:
		amount *= float(shield["damage_taken"])
	if randf() < dodge_chance(attacker):
		Game.float_text(global_position + Vector2(0, -58), "Dodge", Color(0.8, 0.9, 1.0))
		return
	if features.has("tough") and not pierce:
		amount *= Config.TOUGH_DAMAGE_TAKEN
	if Game.elapsed < vuln_until:
		amount *= 1.0 + vuln_mult
	amount *= buff_prod("taken")
	var arm := armor_now()
	if not pierce and arm > 0.0:
		amount = Unit.after_armor(amount, arm)
	# Berserker's Undying: once per fight a killing blow leaves it at 1 HP.
	if hp - amount <= 0.0 and bonus_sum("undying") > 0.0 and not _undying_used:
		_undying_used = true
		hp = 1.0
		Game.float_text(global_position + Vector2(0, -72), "Undying!", Color(1.0, 0.4, 0.3))
		return
	# Martyr / Resurrection: a priestess close by saves a hero from a killing blow.
	if hp - amount <= 0.0 and _saved_by_priestess():
		return
	if features.has("second_wind") and not _second_wind_used and hp - amount < max_hp * Config.SECOND_WIND_BELOW:
		_second_wind_used = true
		hp = minf(max_hp, hp + max_hp * Config.SECOND_WIND_HEAL)
		Game.float_text(global_position + Vector2(0, -72), "Second Wind!", Color(0.6, 1.0, 0.6))
	# Vanish: a rogue about to drop low disappears instead of taking the hit.
	var vanish: Dictionary = abilities.get("vanish", {})
	if not vanish.is_empty() and Game.elapsed >= _vanish_ready_at \
			and hp - amount < max_hp * float(vanish["at_fraction"]):
		_vanished_until = Game.elapsed + float(vanish["duration"])
		_vanish_ready_at = Game.elapsed + float(vanish["cooldown"])
		_start_rest(true)
		Game.say("%s vanishes into the shadows!" % hero_name)
		return
	_last_hurt = Game.elapsed
	_hit_since_plan = true  # interrupt: re-plan at once
	super(amount, attacker)


## Expected combat numbers for the power table (--probe-power): HP, damage per hit and hits per
## second against `foe`, extra targets per attack in a crowd, and the share of a hit `attacker`
## would land on this hero (dodge, armor, Tough).
func power_profile(foe: Monster) -> Dictionary:
	var dmg := 0.0
	for i in 20:
		dmg += attack_damage(foe)
	dmg /= 20.0
	if features.has("deadeye"):
		dmg *= 1.0 + Config.DEADEYE_CHANCE * (Config.DEADEYE_MULT - 1.0)
	var every := int(feat_min("meteor_every"))
	if every > 0:
		dmg *= 1.0 + (Config.METEOR_DAMAGE - 1.0) / every
	var extra := feat_sum("targets")
	if def.get("aoe", 0.0) > 0.0:
		extra += 3.0 * (1.0 + feat_sum("aoe_bonus") / 40.0)  # a fire bolt splashes a clump
	for cl: Dictionary in [abilities.get("cleave", {}), features.get("great_cleave", {}).get("cleave", {})]:
		if not cl.is_empty():
			extra += float(cl.get("targets", 2)) * float(cl["fraction"])
	var taken := 1.0 - minf(dodge_chance(foe), 0.75)
	if features.has("tough"):
		taken *= Config.TOUGH_DAMAGE_TAKEN
	return {"hp": max_hp, "hit": dmg, "rate": 1.0 / attack_cooldown, "extra": extra, "taken": taken, "armor": armor}


func _saved_by_priestess() -> bool:
	for n in get_tree().get_nodes_in_group("heroes"):
		var p := n as Hero
		var cd := p.feat_min("revive_cooldown")
		if p.is_alive() and p != self and cd > 0.0 and Game.elapsed >= p.revive_ready_at \
				and p.inside == null and p.global_position.distance_to(global_position) < Config.MARTYR_RADIUS:
			p.revive_ready_at = Game.elapsed + cd
			hp = max_hp * Config.MARTYR_HP
			Game.float_text(global_position + Vector2(0, -74), "Saved!", Color(1.0, 0.95, 0.6))
			Game.say("%s pulled %s back from death!" % [p.hero_name, hero_name])
			return true
	return false


## Called by the kingdom when this hero killed something worth `reward` gold.
## Gold (and a kill) from the kingdom; XP comes separately through gain_xp.
func reward(amount: int, was_kill: bool) -> void:
	# Monks take no gold: it goes to the treasury.
	if def.get("no_gold", false):
		Game.add_gold(amount)
		if was_kill:
			kills += 1
		return
	gold += amount
	if amount > 0:
		Game.float_text(global_position + Vector2(0, -64), "+%dg" % amount, Color(1.0, 0.85, 0.35))
	if was_kill:
		kills += 1


## XP for killing a monster of `monster_level`: less from foes below the hero's level.
## XP for killing a monster of `monster_level`: full for any weaker one, more for a stronger one.
func xp_for_kill(monster_level: int) -> float:
	var f := minf(1.0 + Config.XP_ABOVE * maxi(0, monster_level - level), Config.XP_ABOVE_MAX)
	return Config.XP_PER_MONSTER_LEVEL * monster_level * f


func gain_xp(amount: float) -> void:
	xp += amount
	while level < Config.HERO_MAX_LEVEL and xp >= xp_needed(level + 1):
		_level_up()


## Total XP needed to reach `lvl` (lvl >= 2).
static func xp_needed(lvl: int) -> float:
	return float(Config.XP_TO_LEVEL[clampi(lvl - 2, 0, Config.XP_TO_LEVEL.size() - 1)])


## 0..1 progress toward the next level.
func xp_fraction() -> float:
	if level >= Config.HERO_MAX_LEVEL:
		return 1.0
	var lo := 0.0 if level <= 1 else xp_needed(level)
	return clampf((xp - lo) / (xp_needed(level + 1) - lo), 0.0, 1.0)


## [from level, damage bonus, dodge] of the hero's current expertise step.
func _expertise() -> Array:
	var best: Array = Config.EXPERTISE[0]
	for e: Array in Config.EXPERTISE:
		if level >= int(e[0]):
			best = e
	return best


func _engaged_by_other(t: Entity) -> bool:
	for h in get_tree().get_nodes_in_group("heroes"):
		if h != self and (h as Hero).target == t:
			return true
	return false


## Every level: HP (class hit die, x3 from level 11) and damage; stat boosts at 4/8/12/16/19
## (brave heroes train toughness, greedy ones their blade); class features at 3/5/7/9 and
## 11/13/15/17/20. Full heal.
func _level_up() -> void:
	level += 1
	_leveled_at = Game.elapsed
	var hp_gear := gear_hp_mult()
	max_hp /= hp_gear  # (the base: level, training and features grow it, the armor's share goes on top)
	var epic := level >= Config.EPIC_FROM_LEVEL
	max_hp += float(def["hp_per_level"]) * (Config.EPIC_HP_MULT if epic else 1.0)
	damage += float(def["damage"]) * Config.EPIC_DAMAGE_GROWTH if epic else 1.0
	var news := ""
	if Config.STAT_BOOST_LEVELS.has(level):
		if greed >= Config.TRAIN_GREEDY:
			damage *= 1.0 + Config.STAT_BOOST
			news = "sharper blade"
		else:
			max_hp *= 1.0 + Config.STAT_BOOST
			news = "tougher"
	var feats: Dictionary = Config.HERO_FEATURES.get(hero_class, {})
	if feats.has(level):
		var f: Dictionary = feats[level]
		features[f["id"]] = f
		news = f["name"]
		if f["id"] == "extra_attack":
			attack_cooldown /= Config.WARRIOR_EXTRA_ATTACK
		elif f["id"] == "double_shot":
			attack_cooldown /= Config.EXTRA_ATTACK_SPEED
		# Generic one-time effects (see Config.HERO_FEATURES).
		attack_cooldown /= float(f.get("attack_speed", 1.0))
		damage *= float(f.get("damage_mult", 1.0))
		max_hp *= float(f.get("hp_mult", 1.0))
	max_hp *= hp_gear
	refresh_combat_stats()
	hp = max_hp
	assert(hp <= max_hp + 0.001, "level up: hp above max_hp")
	Game.float_text(global_position + Vector2(0, -76), "Level %d!" % level, Color(0.6, 1.0, 0.6))
	Game.say("%s reached level %d%s!" % [hero_name, level, (": " + news) if news != "" else ""])


## The next level that brings a feature or a boost, as text ("Level 5: Extra Attack"), or "".
func next_milestone() -> String:
	var feats: Dictionary = Config.HERO_FEATURES.get(hero_class, {})
	for l in range(level + 1, Config.HERO_MAX_LEVEL + 1):
		if feats.has(l):
			return "Level %d: %s" % [l, feats[l]["name"]]
		if Config.STAT_BOOST_LEVELS.has(l):
			return "Level %d: training (+%d%% %s)" % [l, int(Config.STAT_BOOST * 100.0), "damage" if greed >= Config.TRAIN_GREEDY else "HP"]
		for e: Array in Config.EXPERTISE:
			if int(e[0]) == l:
				return "Level %d: expertise (+%d%% damage)" % [l, int(float(e[1]) * 100.0)]
	return ""


## Go rest (fleeing when `fleeing`): the AI in Hero decides where and how (stub for the base).
func _start_rest(_fleeing: bool) -> void:
	pass
