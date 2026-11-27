class_name Hero
extends Unit
## Autonomous hero. The player never commands heroes directly; they react to bounties,
## explore flags and their own needs. Priorities (each frame):
## retreat when hurt -> fight back -> best bounty / flag -> shopping -> nearby enemies -> wander.
## Warrior: brave melee tank. Rogue: lives for gold, bolts the moment it gets crowded.

enum State { IDLE, FIGHT, BOUNTY, EXPLORE, RETREAT, SHOPPING }

const NAMES := {
	"warrior": ["Aldric", "Edmund", "Godric", "Oswin", "Wulfric", "Cedric", "Harold", "Leofric", "Bertram", "Osric"],
	"rogue": ["Rowan", "Wystan", "Garrick", "Ashby", "Tobias", "Jory", "Fenwick", "Silas", "Corwin", "Dunstan"],
}
const STATE_LABEL := ["Idle", "Fighting", "Hunting a bounty", "Exploring", "Resting", "Shopping"]
const ROGUE_FLEE_LINES := ["Not worth it!", "I'm out!", "Too many!", "Run!", "Nope!", "My gold!"]
const ROGUE_GREED_LINES := ["Gold!", "Mine!", "Easy money.", "Shiny!"]

var hero_class: String = "warrior"
var def: Dictionary = {}
## The guild that recruited this hero (counts toward its capacity); may be freed.
var home: Building = null
var state: State = State.IDLE
var hero_name: String = ""
## Carried gold (float: taverns charge per second).
var gold: float = 0.0
var level: int = 1
var xp: int = 0
var kills: int = 0
## Bought gear tier per slot ("weapon"/"armor"), 0 = none.
var gear := {"weapon": 0, "armor": 0}
## Abilities granted by the guild's level: id -> Config.ABILITIES entry.
var abilities: Dictionary = {}
var _vanished_until: float = -1.0
var _vanish_ready_at: float = 0.0
var _quip_cooldown: float = 0.0
var _last_target: Entity = null


func setup(cls: String, guild: Building) -> Hero:
	hero_class = cls
	unit_kind = cls
	home = guild
	def = Config.HEROES[cls]
	return self


func _ready() -> void:
	max_hp = def["max_hp"]
	damage = def["damage"]
	attack_range = def["attack_range"]
	attack_cooldown = def["attack_cooldown"]
	attack_windup = def["attack_windup"]
	speed = def["speed"]
	radius = 9.0
	bar_height = 56.0
	hero_name = NAMES[hero_class].pick_random()
	add_to_group("heroes")
	super()
	refresh_abilities()


func is_rogue() -> bool:
	return hero_class == "rogue"


func display_name() -> String:
	return hero_name


func class_label() -> String:
	return def["name"]


func is_vanished() -> bool:
	return Game.elapsed < _vanished_until


func is_targetable() -> bool:
	return is_alive() and not is_vanished()


func is_ghost() -> bool:
	return is_vanished()


## Heroes get the abilities of their guild's current level.
func refresh_abilities() -> void:
	abilities.clear()
	if not is_instance_valid(home):
		return
	for a in Config.abilities_for(home.kind, home.level):
		abilities[a] = Config.ABILITIES[a]


# --- AI ---------------------------------------------------------------------------------

func think(delta: float) -> void:
	_quip_cooldown = maxf(0.0, _quip_cooldown - delta)

	# Retreat to rest when badly hurt; rogues also bolt when monsters crowd them.
	if state != State.RETREAT and _rest_place() != null:
		if hp < max_hp * float(def["retreat"]):
			if is_rogue():
				quip(ROGUE_FLEE_LINES.pick_random())
			_start_retreat()
		elif is_rogue() and _crowd() >= Config.ROGUE_CROWD:
			quip(ROGUE_FLEE_LINES.pick_random())
			_start_retreat()
	if state == State.RETREAT:
		_retreat(delta)
		return

	# Fight back against monsters right next to us, else chase the best bounty or flag.
	var t: Entity = nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true)
	# Warriors defend the kingdom's buildings before chasing rewards.
	if t == null and not is_rogue():
		t = _raider_near(Config.DEFEND_RANGE)
	if t == null:
		t = _find_bounty()
	if t == null:
		var shop := _find_shopping()
		if shop != null:
			state = State.SHOPPING
			if move_to(shop.entrance(), delta) or global_position.distance_to(shop.entrance()) < 20.0:
				Game.kingdom.buy_from(self, shop)
			return
		# Warriors hunt anything nearby for free; a rogue only fights when cornered (above).
		if not is_rogue():
			t = nearest_in_group("monsters", def["aggro"], true)
			if t == null:
				t = _nearest_known_den(def["aggro"])

	if t is ExploreFlag:
		state = State.EXPLORE
		move_to(t.global_position, delta)
		if global_position.distance_to(t.global_position) <= Config.EXPLORE_REACH:
			Game.kingdom.claim_flag(t as ExploreFlag, self)
		return
	if t != null:
		state = State.BOUNTY if t.bounty > 0 else State.FIGHT
		if t != _last_target and t.bounty > 0 and is_rogue():
			quip(ROGUE_GREED_LINES.pick_random())
		_last_target = t
		target = t
		engage(t, delta)
		return

	state = State.IDLE
	target = null
	var castle := _castle()
	var c := castle.global_position + Vector2(0, 60) if castle else global_position
	wander(c, Config.HERO_WANDER_RADIUS, delta)


func _start_retreat() -> void:
	state = State.RETREAT
	target = null
	_path = PackedVector2Array()


func _castle() -> Building:
	for n in get_tree().get_nodes_in_group("castle"):
		var b := n as Building
		if b.is_alive():
			return b
	return null


## Where a wounded hero goes: the nearest finished tavern if it can pay, otherwise the castle.
func _rest_place() -> Building:
	if gold >= Config.TAVERN_MIN_GOLD:
		var best: Building = null
		for n in get_tree().get_nodes_in_group("buildings"):
			var b := n as Building
			if b.kind == "tavern" and b.is_ready():
				if best == null or _closer(b, best):
					best = b
		if best != null:
			return best
	return _castle()


func _closer(a: Node2D, b: Node2D) -> bool:
	return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)


func _retreat(delta: float) -> void:
	var rest := _rest_place()
	if rest == null:
		state = State.IDLE
		return
	var fleeing := is_rogue() and _crowd() > 0
	var s := speed
	if fleeing:
		speed = s * 1.35
	var spot := rest.entrance()
	var arrived := move_to(spot, delta) or global_position.distance_to(spot) < 24.0
	speed = s
	if arrived:
		if rest.kind == "tavern":
			Game.kingdom.rest_at_tavern(self, rest, delta)
		else:
			hp = minf(max_hp, hp + Config.HERO_HEAL_PER_SECOND * delta)
	if arrived and hp >= max_hp and not fleeing:
		state = State.IDLE


func _crowd() -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		var e := m as Entity
		if e.is_alive() and global_position.distance_to(e.global_position) < Config.CROWD_RADIUS:
			n += 1
	return n


## Best bounty (monster, den or explore flag) by reward * bias / (distance + bias distance),
## so a bigger reward pulls heroes from farther away.
func _find_bounty() -> Entity:
	var best: Entity = null
	var best_score := 0.0
	for group in ["monsters", "lairs", "flags"]:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e == null or not e.is_alive() or e.bounty <= 0:
				continue
			var bias: float = def["explore"] if group == "flags" else def["greed"]
			var dist := global_position.distance_to(e.global_position)
			var score := e.bounty * bias / (dist + Config.BOUNTY_DISTANCE_BIAS)
			if score > best_score:
				best_score = score
				best = e
	return best


## The nearest monster attacking one of the kingdom's buildings within max_dist of this hero.
func _raider_near(max_dist: float) -> Entity:
	var best: Entity = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.target is Building and is_instance_valid(m.target):
			var d := global_position.distance_to(m.global_position)
			if d < best_d:
				best_d = d
				best = m
	return best


func _nearest_known_den(max_dist: float) -> Entity:
	var best: Entity = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.is_alive() and b.discovered:
			var d := global_position.distance_to(b.global_position) - b.radius
			if d < best_d:
				best_d = d
				best = b
	return best


## A blacksmith with gear this hero wants and can afford right now, or null.
func _find_shopping() -> Building:
	var smith: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind == "blacksmith" and b.is_ready() and (smith == null or _closer(b, smith)):
			smith = b
	if smith == null:
		return null
	for slot: String in ["weapon", "armor"]:
		if not next_gear(slot, int(smith.stats["gear_tier"])).is_empty():
			return smith
	return null


## The next gear item in `slot` a smithy of `tier` sells that this hero can afford, or {}.
func next_gear(slot: String, tier: int) -> Dictionary:
	var next_tier: int = gear[slot] + 1
	var items: Array = Config.GEAR[slot]
	if next_tier <= tier and next_tier <= items.size():
		var item: Dictionary = items[next_tier - 1]
		if gold >= int(item["cost"]):
			return item
	return {}


func quip(text: String) -> void:
	if _quip_cooldown > 0.0:
		return
	_quip_cooldown = 4.0
	Game.float_text(global_position + Vector2(0, -66), text, Color(0.95, 0.92, 0.85))


# --- Combat -----------------------------------------------------------------------------

func attack_damage(_t: Entity) -> float:
	var d := damage
	var backstab: Dictionary = abilities.get("backstab", {})
	if not backstab.is_empty() and randf() < float(backstab["chance"]):
		d *= float(backstab["multiplier"])
		Game.float_text(global_position + Vector2(0, -60), "Backstab!", Color(1.0, 0.5, 0.4))
	return d


func hit(t: Entity) -> void:
	var d := attack_damage(t)
	var center := t.global_position
	t.take_damage(d, self)
	var cleave: Dictionary = abilities.get("cleave", {})
	if cleave.is_empty():
		return
	for group in ["monsters", "lairs"]:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e != t and e.is_alive() and e.global_position.distance_to(center) <= float(cleave["radius"]) + e.radius:
				e.take_damage(d * float(cleave["fraction"]), self)


func take_damage(amount: float, attacker: Entity) -> void:
	if not is_alive() or is_vanished():
		return
	var shield: Dictionary = abilities.get("shield_wall", {})
	if not shield.is_empty():
		amount *= float(shield["damage_taken"])
	# Vanish: a rogue about to drop low disappears instead of taking the hit.
	var vanish: Dictionary = abilities.get("vanish", {})
	if not vanish.is_empty() and Game.elapsed >= _vanish_ready_at \
			and hp - amount < max_hp * float(vanish["at_fraction"]):
		_vanished_until = Game.elapsed + float(vanish["duration"])
		_vanish_ready_at = Game.elapsed + float(vanish["cooldown"])
		_start_retreat()
		Game.say("%s vanishes into the shadows!" % hero_name)
		return
	super(amount, attacker)


## Called by the kingdom when this hero killed something worth `reward` gold.
func reward(amount: int, was_kill: bool) -> void:
	gold += amount
	if amount > 0:
		Game.float_text(global_position + Vector2(0, -64), "+%dg" % amount, Color(1.0, 0.85, 0.35))
	if was_kill:
		kills += 1
		gain_experience()


## One point of experience; level N needs N * HERO_LEVEL_KILLS in total.
func gain_experience() -> void:
	xp += 1
	if xp >= level * Config.HERO_LEVEL_KILLS:
		level += 1
		max_hp += Config.HERO_LEVEL_HEALTH
		hp = minf(max_hp, hp + Config.HERO_LEVEL_HEALTH)
		damage += Config.HERO_LEVEL_DAMAGE
		Game.float_text(global_position + Vector2(0, -76), "Level %d!" % level, Color(0.6, 1.0, 0.6))
		Game.say("%s reached level %d!" % [hero_name, level])


# --- Selection panel ---------------------------------------------------------------------

func subtitle() -> String:
	return "Hero  ·  %s" % class_label()


func _personality() -> String:
	var parts: Array[String] = []
	var greed: float = def["greed"]
	parts.append("Greedy (bounties x%.0f)" % greed if greed > 1.0 else "Dutiful")
	parts.append("rests below %d%% HP" % int(float(def["retreat"]) * 100.0))
	if is_rogue():
		parts.append("bolts when %d+ monsters are near" % Config.ROGUE_CROWD)
	return "[color=#c9a878]%s[/color]" % ", ".join(parts)


func describe() -> String:
	var lines: Array[String] = [
		"Status: %s" % STATE_LABEL[state],
		"Level %d  ·  Kills %d  ·  Damage %d" % [level, kills, int(damage)],
		"Carrying %dg" % int(gold),
		_personality(),
	]
	var items: Array[String] = []
	for slot: String in ["weapon", "armor"]:
		if gear[slot] > 0:
			items.append(Config.GEAR[slot][gear[slot] - 1]["name"])
	if not items.is_empty():
		lines.append("Gear: " + ", ".join(items))
	var names: Array[String] = []
	for a: String in abilities:
		names.append(abilities[a]["name"])
	if not names.is_empty():
		lines.append("[color=#9fd8ff]%s[/color]" % ", ".join(names))
	lines.append("[color=#aaaab9]%s[/color]" % def["description"])
	return "\n".join(lines)
