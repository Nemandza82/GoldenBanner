class_name Monster
extends Unit
## Monster spawned by a den (or a raid, or a boss). It goes for heroes it notices, else a
## building close by, else a worker, else marches on the nearest building of the kingdom (every
## monster is pressure on the town). Bosses and their summoned brood guard their lair instead
## (leash, walk home healing). Targets are re-planned every Config.MONSTER_PLAN_INTERVAL s with
## a sticky commitment (Config.MONSTER_STICKY / MONSTER_SWITCH_FACTOR); being hit or losing
## the target re-plans at once.
## Kind traits are data in Config.ENEMIES: steal_gold, regen, ignores_armor, ranged,
## prefers_heroes, pack_leader, charge, lifesteal, resist, boss phases.

## Counters for test runs (max level, boss phases, target switches).
static var ai_stats: Dictionary = {}

var enemy_kind: String = "wolf"
var def: Dictionary = {}
var level: int = 1
## The den that spawned this monster (counts toward its max alive); may be freed.
var den: Building = null
## Raid pack member: marches on the town's buildings and only fights heroes in its way (melee).
var raider: bool = false
## Gold a bandit stole from heroes; returned to the kingdom (or the killer) when it dies.
var carried_gold: int = 0

## Where it lives (den door / spawn point; guards walk back there), since when it has its
## target, the one that last hurt it, and the plan timer (cadence).
var home: Vector2 = Vector2(INF, INF)
## Guard leash radius override (px; <= 0 = Config.MONSTER_LEASH), e.g. a lair burst's.
var leash: float = -1.0
## Game time until which it stays revealed after attacking our side (Config.ATTACKER_REVEAL_*).
var revealed_until: float = -1.0
var returning: bool = false
var _target_since: float = -100.0
var _target_score: float = 0.0
var _avenge: Entity = null
var _avenge_at: float = -100.0
var _plan_left: float = -1.0
var _hit_now: bool = false
## Wild boar charge: ready for a doubled first hit after a run-up.
var _charge_ready: bool = false
## Bosses: phases already used (index into def "phases"), hiding in the lair until this time.
var _phases_done: Array[int] = []
var _hidden_until: float = -1.0
## A fled boss sitting inside its lair (hidden from the fog view too).
var in_lair: bool = false
## Summoned by a boss: guards the lair with a leash like the boss.
var guardian: bool = false
## Zone maps: a gate guard of camp `camp` (layout.sites index; -1 = none). Holds the pass like a
## guardian (leash), never raids; the gate opens when the camp's last guard falls.
var camp: int = -1
## Stealthy kinds (forest spirit): hidden and untargetable until a hero comes close (set by
## the kingdom's fog update).
var stealthed: bool = false
## Flying kinds: when it last bit (melee hits land in full only right after a bite).
var _bit_at: float = -100.0
## Boss special abilities (Config.ENEMIES "abilities"), or null.
var abil: BossAbilities = null
## A boss's pack buff on this monster (BossAbilities "pack_buff", e.g. Moon Howl): until, damage
## and speed bonus; `_base_speed` is its speed without it.
var buff_until: float = -1.0
var buff_dmg: float = 0.0
var buff_speed: float = 0.0
var _base_speed: float = -1.0
var _support_left: float = 0.0


static func note(key: String) -> void:
	ai_stats[key] = int(ai_stats.get(key, 0)) + 1


static func stats_text() -> String:
	var keys := ai_stats.keys()
	keys.sort()
	var parts: Array[String] = []
	for k: String in keys:
		parts.append("%s=%d" % [k, int(ai_stats[k])])
	return "monsters [%s]" % ", ".join(parts)


## Call before add_child. Each level above 1 adds Config.MONSTER_LEVEL fractions of base stats.
func setup(kind: String, lvl: int, from_den: Building) -> Monster:
	enemy_kind = kind
	unit_kind = kind
	if not Config.ENEMIES.has(kind):
		kind = Config.FALLBACK_ENEMY
		enemy_kind = kind
		unit_kind = kind
	def = Config.ENEMIES[kind]
	placeholder = def.get("placeholder", {})
	ranged = def.get("ranged", false)
	projectile = def.get("projectile", "bolt")
	projectile_speed = def.get("projectile_speed", 260.0)
	level = clampi(lvl, 1, Config.MONSTER_MAX_LEVEL)
	ai_stats["max_level"] = maxi(int(ai_stats.get("max_level", 0)), level)
	den = from_den
	var bonus := mini(level, 10) - 1
	var epic := maxi(0, level - 10)
	var ml: Dictionary = Config.MONSTER_LEVEL
	max_hp = floorf(float(def["max_hp"]) * (1.0 + ml["health"] * bonus) * pow(float(ml["epic_health"]), epic))
	damage = float(def["damage"]) * (1.0 + ml["damage"] * bonus) * pow(float(ml["epic_damage"]), epic)
	armor = float(ml["armor"]) * epic + float(def.get("armor", 0.0))
	gold_reward = int(floorf(int(def["gold_reward"]) * (1.0 + ml["reward"] * (level - 1))))
	# A boss's gold is its own (not multiplied by its level).
	if def.get("boss", false):
		gold_reward = int(def["gold_reward"])
	speed = def["speed"]
	attack_range = def["attack_range"]
	attack_cooldown = def["attack_cooldown"]
	attack_windup = def["attack_windup"]
	radius = def["radius"]
	bar_height = def["bar_height"]
	ring_radii = Vector2(24, 10) * float(def.get("ring_scale", 1.0))
	shadow_scale = float(def.get("shadow_scale", 1.0))
	fly_height = float(def.get("fly_height", 0.0))
	return self


func _ready() -> void:
	add_to_group("monsters")
	if def.has("abilities") and abil == null:
		abil = BossAbilities.new(self)
	if home.x == INF:
		home = position
	# Spread the re-planning over frames.
	_plan_left = randf() * Config.MONSTER_PLAN_INTERVAL
	super()


func is_boss() -> bool:
	return def.get("boss", false)


func is_targetable() -> bool:
	return is_alive() and Game.elapsed >= _hidden_until and not stealthed and not (abil != null and abil.is_vanished())


func is_flying() -> bool:
	return def.get("flying", false)


## Flyers go straight over buildings, rivers and rocks (no pathfinding).
func move_to(point: Vector2, delta: float) -> bool:
	if not is_flying():
		return super(point, delta)
	if global_position.distance_to(point) <= 4.0:
		return true
	_step_toward(point, delta)
	return false


func attack_damage(t: Entity) -> float:
	var d := damage
	# Pack leader nearby (dire wolf): its pack hits harder.
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		var lead: Dictionary = m.def.get("pack_leader", {})
		if m != self and not lead.is_empty() and m.is_alive() and (lead["kinds"] as Array).has(enemy_kind) \
				and m.global_position.distance_to(global_position) < float(lead["radius"]):
			d *= 1.0 + float(lead["bonus"])
			break
	# Charge: the first blow after a run-up.
	var charge: Dictionary = def.get("charge", {})
	if not charge.is_empty() and _charge_ready:
		_charge_ready = false
		d *= float(charge["damage"])
		Game.float_text(global_position + Vector2(0, -50), "Charge!", Color(1.0, 0.6, 0.4))
	if abil != null:
		d *= abil.take_hit_mult()  # (the first blow out of a Smoke Bomb)
	if Game.elapsed < buff_until:
		d *= 1.0 + buff_dmg
	return d


## A boss's pack buff (Moon Howl): +dmg damage and +spd speed for `time` s (not stacking).
func pack_buff(dmg: float, spd: float, time: float) -> void:
	if _base_speed < 0.0:
		_base_speed = speed
	buff_until = Game.elapsed + time
	buff_dmg = dmg
	buff_speed = spd
	speed = _base_speed * (1.0 + spd)


func hit(t: Entity) -> void:
	var hp_before := t.hp
	_bit_at = Game.elapsed
	# Breath (dragon): everything in a cone in front takes the blow.
	var breath: Dictionary = def.get("breath", {})
	if not breath.is_empty():
		var dir := (t.global_position - global_position).normalized()
		var d := attack_damage(t)
		# Breath heads (BossAbilities "heads"): each breath is one head's (fire / poison / frost).
		var head: Dictionary = abil.breath_head() if abil != null else {}
		for group in ["heroes", "workers", "buildings"]:
			for n in get_tree().get_nodes_in_group(group):
				var e := n as Entity
				var to := e.global_position - global_position
				if e.is_targetable() and to.length() - e.radius <= float(breath["range"]) + radius \
						and (to.length() < 1.0 or to.normalized().dot(dir) >= float(breath["cos"])):
					e.take_damage(d, self)
					if e is Hero and e.is_alive():
						if head.has("dot"):
							(e as Hero).apply_dot(float(head["dot"]["dps"]), float(head["dot"]["time"]), self)
						if head.has("slow"):
							(e as Hero).apply_slow(float(head["slow"]["mult"]), float(head["slow"]["time"]))
		if head.has("area"):
			HazardArea.spawn(Game.world if is_instance_valid(Game.world) else get_parent(), t.global_position, head["area"],
				head.get("color", Color(1.0, 0.45, 0.15)))
		if not head.is_empty():
			Game.float_text(global_position + Vector2(0, -bar_height - 14.0), "%s breath!" % str(head["name"]), Color(1.0, 0.82, 0.45))
		Game.float_text(global_position + dir * 40.0 + Vector2(0, -40), "Fire!", Color(1.0, 0.5, 0.2))
		if def.has("breath_fx"):
			_breath_fx(t.global_position)
		return
	super(t)
	if not ranged and is_instance_valid(t):
		on_hit(t)
	if def.has("breath_fx") and is_instance_valid(t):
		_breath_fx(t.global_position)
	var steal := int(def.get("steal_gold", 0))
	var h := t as Hero
	if steal > 0 and h != null and h.is_alive() and h.gold >= 1.0:
		var taken := mini(int(h.gold), steal)
		h.gold -= taken
		carried_gold += taken
		Game.float_text(h.global_position + Vector2(0, -60), "-%dg" % taken, Color(1.0, 0.5, 0.4))
	# Lifesteal (ghouls): heals part of the damage dealt.
	var steal_life: float = def.get("lifesteal", 0.0)
	if steal_life > 0.0 and not ranged and is_instance_valid(t):
		hp = minf(max_hp, hp + maxf(0.0, hp_before - t.hp) * steal_life)


## A short fire cone from the mouth toward `at` (presentation only).
func _breath_fx(at: Vector2) -> void:
	var path := "res://assets/units/projectiles/%s.png" % def["breath_fx"]
	if not ResourceLoader.exists(path):
		return
	var fx := Sprite2D.new()
	fx.texture = load(path)
	var mouth := global_position + Vector2(0, -fly_height - float(def.get("mouth_y", 20.0)))
	var dir := (at + Vector2(0, -20.0) - mouth).normalized()
	fx.global_position = mouth
	fx.rotation = dir.angle()
	fx.offset = Vector2(fx.texture.get_width() / 2.0, 0)
	fx.scale = Vector2.ONE * float(def.get("fx_scale", 1.5))
	fx.z_index = 46
	(Game.world if is_instance_valid(Game.world) else get_parent()).add_child(fx)
	var tw := fx.create_tween()
	tw.tween_property(fx, "modulate:a", 0.0, 0.4)
	tw.tween_callback(fx.queue_free)


## Effects of a landed blow or missile on `t` (Config.ENEMIES: pull, slow, dot, curse).
func on_hit(t: Entity) -> void:
	var u := t as Unit
	if u == null or not u.is_alive():
		return
	var pull := float(def.get("pull", 0.0))
	if pull > 0.0 and u is Hero:
		u.pull_toward(global_position, pull)
	var slow: Dictionary = def.get("slow", {})
	if not slow.is_empty():
		u.apply_slow(float(slow["mult"]), float(slow["time"]))
	var dot: Dictionary = def.get("dot", {})
	if not dot.is_empty():
		u.apply_dot(float(dot["dps"]), float(dot["time"]), self)
	var curse: Dictionary = def.get("curse", {})
	if not curse.is_empty():
		if curse.has("vuln"):
			u.apply_vuln(float(curse["vuln"]), float(curse["time"]))
		if curse.has("armor"):
			u.apply_curse(float(curse["armor"]), float(curse["time"]))


func take_damage(amount: float, attacker: Entity) -> void:
	if not is_targetable():
		return
	# Rising for a dive (BossAbilities "airborne"): blows from up close can't reach it.
	if abil != null and abil.is_airborne() and attacker is Unit and not (attacker as Unit).ranged:
		return
	# Flyers: melee blows mostly miss unless it has just come down to bite.
	if is_flying() and attacker is Unit and not (attacker as Unit).ranged and Game.elapsed - _bit_at > float(def.get("land_time", 0.4)):
		amount *= float(def.get("flying_melee_taken", 0.35))
	# Resistances by damage type ("physical" unless the attacker deals magic or holy damage).
	var resist: Dictionary = def.get("resist", {})
	if not resist.is_empty():
		var kind := "physical"
		if attacker is Hero:
			kind = (attacker as Hero).def.get("damage_type", "physical")
		amount *= 1.0 - float(resist.get(kind, 0.0))
	# Holy damage burns the undead.
	if def.get("undead", false) and attacker is Hero and (attacker as Hero).def.get("damage_type", "") == "holy":
		amount *= Config.HOLY_VS_UNDEAD
	if armor > 0.0:
		amount = Unit.after_armor(amount, armor)
	if is_instance_valid(attacker) and attacker is Unit and not (attacker is Monster):
		_avenge = attacker
		_avenge_at = Game.elapsed
		_hit_now = true  # interrupt: re-plan at once
	super(amount, attacker)
	if abil != null:
		abil.on_damaged(amount, attacker)
	if is_alive():
		_check_phases()


## Expected combat numbers for the power table (see Hero.power_profile).
func power_profile() -> Dictionary:
	return {"hp": max_hp, "hit": damage, "rate": 1.0 / attack_cooldown, "extra": 0.0, "taken": 1.0, "armor": armor}


func ignores_armor() -> bool:
	return def.get("ignores_armor", false)


func display_name() -> String:
	# An elite (Scenario "elite": {"name"}) shows its own name, without a level.
	var elite := str(get_meta("elite_name", ""))
	if elite != "":
		return elite
	return def["name"] if is_boss() else "Lv %d %s" % [level, def["name"]]


## The name messages use: an elite's own name, else the kind's.
func title() -> String:
	var elite := str(get_meta("elite_name", ""))
	return elite if elite != "" else str(def["name"])


func subtitle() -> String:
	return "Boss" if is_boss() else "Enemy  ·  Level %d" % level


## The monster card (selection panel): live numbers (level, armor after curses, speed) in two
## columns, its abilities from the data, then the reward and the bounty.
func describe() -> String:
	var cells: Array = [["damage", "%d" % roundi(damage)], ["attack_speed", "%.2f/s" % (1.0 / maxf(attack_cooldown, 0.01))],
		["range", "%d" % int(attack_range)], ["armor", HeroCard.num(current_armor())], ["speed", "%d" % int(speed)],
		["notice", "%d px" % int(float(def.get("aggro", 0.0)))]]
	var resist: Dictionary = def.get("resist", {})
	for kind: String in resist:
		cells.append(["armor", "%s -%d%%" % [kind, roundi(float(resist[kind]) * 100.0)]])
	var table := HeroCard.stat_grid(cells)
	var lines: Array[String] = [str(def["description"]), table]
	var ab := ability_lines()
	if not ab.is_empty():
		lines.append("[color=#e0a070]%s[/color]" % "\n".join(ab))
	lines.append("Kill reward (to the hero): %dg" % gold_reward)
	lines.append(Config.bounty_line(bounty, self))
	return "\n".join(lines)


## What this kind can do, in short lines with the numbers from its Config entry.
func ability_lines() -> Array[String]:
	var out: Array[String] = []
	if def.get("ranged", false):
		out.append("Shoots from afar")
	if def.get("flying", false):
		out.append("Flies: melee blows mostly miss (x%s damage)" % HeroCard.num(float(def.get("flying_melee_taken", 1.0))))
	if float(def.get("stealth", 0.0)) > 0.0:
		out.append("Hidden until a hero comes within %d px" % int(float(def["stealth"])))
	if def.get("undead", false):
		out.append("Undead: holy damage burns it")
	if def.get("ignores_armor", false):
		out.append("Ignores armor")
	if def.get("prefers_heroes", false):
		out.append("Hunts heroes first")
	if float(def.get("regen", 0.0)) > 0.0:
		out.append("Regenerates %s HP/s" % HeroCard.num(float(def["regen"])))
	if float(def.get("lifesteal", 0.0)) > 0.0:
		out.append("Drains %d%% of its damage as life" % roundi(float(def["lifesteal"]) * 100.0))
	if int(def.get("steal_gold", 0)) > 0:
		out.append("Steals %dg per hit" % int(def["steal_gold"]))
	var dot: Dictionary = def.get("dot", {})
	if not dot.is_empty():
		out.append("Poisons: %s dmg/s for %ds" % [HeroCard.num(float(dot["dps"])), int(float(dot["time"]))])
	var slow: Dictionary = def.get("slow", {})
	if not slow.is_empty():
		out.append("Slows to %d%% for %ds" % [roundi(float(slow["mult"]) * 100.0), int(float(slow["time"]))])
	if float(def.get("pull", 0.0)) > 0.0:
		out.append("Pulls its prey %d px" % int(float(def["pull"])))
	var curse: Dictionary = def.get("curse", {})
	if not curse.is_empty():
		out.append("Curses: +%d%% damage taken for %ds" % [roundi(float(curse.get("vuln", 0.0)) * 100.0), int(float(curse["time"]))])
	var mend: Dictionary = def.get("heals_allies", {})
	if not mend.is_empty():
		out.append("Heals monsters within %d px: %d HP every %ds" % [int(float(mend["radius"])), int(float(mend["amount"])), int(float(mend["every"]))])
	var lead: Dictionary = def.get("pack_leader", {})
	if not lead.is_empty():
		out.append("Pack leader: its pack hits %d%% harder" % roundi(float(lead["bonus"]) * 100.0))
	var charge: Dictionary = def.get("charge", {})
	if not charge.is_empty():
		out.append("Charges: first blow x%s" % HeroCard.num(float(charge["damage"])))
	if not (def.get("breath", {}) as Dictionary).is_empty():
		out.append("Breathes fire over %d px" % int(float(def["breath"]["range"])))
	var summons := 0
	for p: Dictionary in def.get("phases", []):
		if p.has("summon"):
			summons += 1
		if p.get("flee", false):
			out.append("Flees to its lair at %d%% HP, returns later" % roundi(float(p["at"]) * 100.0))
	if summons > 0:
		out.append("Calls allies %d time%s as it is wounded" % [summons, "" if summons == 1 else "s"])
	return out


func actions() -> Array[String]:
	return ["bounty"]


func think(delta: float) -> void:
	# Trolls regenerate.
	var regen: float = def.get("regen", 0.0)
	if regen > 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + regen * delta)
	if _hidden_until >= 0.0:
		_think_hidden()
		return
	# A raised servant (BossAbilities "raise") crumbles when its time is up.
	if has_meta("expire_at") and Game.elapsed >= float(get_meta("expire_at")):
		for g in get_groups():
			remove_from_group(g)
		queue_free()
		return
	if abil != null:
		abil.tick(delta)
	if buff_until >= 0.0 and Game.elapsed >= buff_until:
		buff_until = -1.0
		speed = _base_speed
		_base_speed = -1.0
	# Supporters (bog hag): mend wounded monsters around every few seconds.
	var mend: Dictionary = def.get("heals_allies", {})
	if not mend.is_empty():
		_support_left -= delta
		if _support_left <= 0.0:
			_support_left = float(mend["every"])
			for n in get_tree().get_nodes_in_group("monsters"):
				var m := n as Monster
				if m.is_alive() and m.hp < m.max_hp and m.global_position.distance_to(global_position) < float(mend["radius"]):
					m.hp = minf(m.max_hp, m.hp + float(mend["amount"]))
	# Bosses and their brood guard the lair: too far from home -> walk back healing.
	# Bosses, their brood and den monsters between waves guard the lair (leash, walk home
	# healing); only raids (Kingdom waves) march on the town.
	var guard := (is_boss() or guardian or den != null or camp >= 0) and not raider and home.x != INF
	if guard and _leash(delta):
		return
	# Plan on a timer (with a random offset), or at once on an interrupt.
	_plan_left -= delta
	var lost := not valid(target) or not target.is_targetable()
	if lost or _hit_now or _plan_left <= 0.0 or Unit.cadence_off:
		_plan_left = Config.MONSTER_PLAN_INTERVAL
		_replan(guard, lost or _hit_now)
	_hit_now = false
	if valid(target):
		_engage_with_charge(delta)
	elif not raider:
		wander(home, 90.0, delta)


## Picks the best target now and switches to it if the commitment allows (see Config cadence).
func _replan(guard: bool, urgent: bool) -> void:
	var t: Entity = _pick_guard() if guard else _pick_classic()
	# Hit back at a hero (or worker) that just hurt us, even from outside our aggro (archers).
	if _hit_now and valid(_avenge) and _avenge.is_targetable() and not (valid(target) and target is Hero):
		if not guard or _avenge.global_position.distance_to(home) < leash_radius() * Config.MONSTER_CHASE:
			t = _avenge
			urgent = true
	if t == target:
		return
	# Heroes come first: a hero in reach pulls us off a building or a worker at once.
	if t is Hero and not (valid(target) and target is Hero):
		urgent = true
	var keep := valid(target) and target.is_targetable() and not urgent and not Unit.cadence_off \
			and Game.elapsed - _target_since < Config.MONSTER_STICKY \
			and _pref(t) < _pref(target) * Config.MONSTER_SWITCH_FACTOR
	if keep:
		return
	# Counters: voluntary switches (the cadence should make these rare) vs forced re-targets.
	note("retargets" if urgent or not (valid(target) and target.is_targetable()) else "switches")
	target = t
	_target_since = Game.elapsed
	_charge_ready = false


## How much this monster wants `e` right now (Config.MONSTER_TARGET_WEIGHT x tastes / distance).
func _pref(e: Entity) -> float:
	if not valid(e):
		return 0.0
	var group := "heroes" if e is Hero else ("workers" if e is Worker else "buildings")
	return _score(group, e) / (1.0 + global_position.distance_to(e.global_position) / 150.0)


## Engage; a charger (wild boar) farther than its "min_dist" runs up faster and its next blow
## hits harder (attack_damage).
func _engage_with_charge(delta: float) -> void:
	var charge: Dictionary = def.get("charge", {})
	if charge.is_empty():
		engage(target, delta)
		return
	if gap_to(target) > float(charge["min_dist"]):
		_charge_ready = true
	var s := speed
	if _charge_ready:
		speed = s * float(charge["speed"])
	engage(target, delta)
	speed = s


# --- Targeting -------------------------------------------------------------------------------

## Heroes it notices > a building close by > a worker > the nearest building anywhere.
func _pick_classic() -> Entity:
	# Quest hunters (Scenario spawn behavior "hunt:<id>") go for their quarry while it lives.
	if has_meta("hunt") and is_instance_valid(Game.kingdom) and Game.kingdom.scenario != null:
		var q := Game.kingdom.scenario.unit_by_id(str(get_meta("hunt")))
		if q == null and str(get_meta("hunt")) == "caravan":
			var cs := get_tree().get_nodes_in_group("caravans")
			q = cs[0] as Unit if not cs.is_empty() else null
		if q == null:
			for n in get_tree().get_nodes_in_group("heroes"):
				if (n as Hero).hero_name == str(get_meta("hunt")) and (n as Hero).is_targetable():
					q = n as Hero
		if q != null and q.is_targetable():
			return q
	# Raiders too: heroes first, at the kind's own aggro (with a short raider reach they walked
	# past heroes and hit buildings, and the heroes cut them down from behind; user 2026-12-01).
	var aggro: float = def["aggro"]
	# Hero hunters (bandits, wraiths) notice heroes from much farther away (not on a raid).
	if def.get("prefers_heroes", false) and not raider:
		aggro *= 2.0
	var t := nearest_in_group("heroes", aggro, true)
	if t == null:
		t = nearest_in_group("caravans", aggro * 1.2, true)  # quest caravans are fair game
	if t == null:
		t = _best_building(aggro)
	if t == null:
		t = nearest_in_group("workers", Config.WORKER_AGGRO, true)
	if t == null:
		t = _best_building(INF)
	return t


## The building to attack within `reach`: by taste / distance (_score), towers first
## (Config.MONSTER_TOWER_PRIORITY x, user 2026-12-01: an attack on the town goes for its towers).
func _best_building(reach: float) -> Entity:
	var best: Entity = null
	var best_score := 0.0
	for n in get_tree().get_nodes_in_group("buildings"):
		var e := n as Entity
		if e == null or not e.is_alive() or not e.is_targetable():
			continue
		var d := global_position.distance_to(e.global_position) - e.radius
		if d > reach:
			continue
		var sc := _score("buildings", e) / (1.0 + maxf(d, 0.0) / 150.0)
		if sc > best_score:
			best_score = sc
			best = e
	return best


func leash_radius() -> float:
	return leash if leash > 0.0 else Config.MONSTER_LEASH


## Guards (bosses, their brood): too far from home -> walk back healing, ignoring everything until
## home. Returns true while walking back.
func _leash(delta: float) -> bool:
	var from_home := global_position.distance_to(home)
	if returning:
		hp = minf(max_hp, hp + max_hp * Config.MONSTER_LEASH_REGEN * delta)
		if from_home < 40.0 or move_to(home, delta):
			returning = false
		return true
	if from_home > leash_radius() * Config.MONSTER_CHASE:
		returning = true
		target = null
		_avenge = null
		return true
	return false


## Guards: the best hero / building / worker in reach inside the territory (by _score).
func _pick_guard() -> Entity:
	var best: Entity = null
	var best_score := 0.0
	var aggro: float = def["aggro"] * (2.0 if def.get("prefers_heroes", false) else 1.0)
	for group: String in ["heroes", "buildings", "workers"]:
		var reach := aggro if group != "workers" else maxf(Config.WORKER_AGGRO, aggro * 0.5)
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if not e.is_targetable():
				continue
			var d := global_position.distance_to(e.global_position) - e.radius
			if d > reach or e.global_position.distance_to(home) > leash_radius():
				continue
			var sc := _score(group, e) / (1.0 + d / 150.0)
			if sc > best_score:
				best_score = sc
				best = e
	return best


## How much this kind wants `e` (Config.MONSTER_TARGET_WEIGHT x the kind's "ai" tastes).
func _score(group: String, e: Entity) -> float:
	var s: float = Config.MONSTER_TARGET_WEIGHT[group]
	var taste: Dictionary = def.get("ai", {})
	if e is Hero:
		var h := e as Hero
		s *= 1.0 + float(taste.get("wounded", 0.0)) * (1.0 - h.hp / h.max_hp)
		s *= 1.0 + float(taste.get("gold", 0.0)) * minf(h.gold / 100.0, 1.0)
		if h.def.get("damage_type", "physical") == "physical":
			s *= 1.0 + float(taste.get("no_magic", 0.0))
		# Tanks draw the guards' attention (role cooperation).
		if Config.hero_role(h.hero_class) == "tank":
			s *= float(Config.COOP["tank_aggro"])
	elif e is Worker:
		s *= 1.0 + float(taste.get("workers", 0.0))
	elif e is Building:
		s *= 1.0 + float(taste.get("buildings", 0.0))
		if (e as Building).stats.get("tower", false):
			s *= Config.MONSTER_TOWER_PRIORITY * (1.0 + float(taste.get("towers", 0.0)))
	return s


# --- Bosses ----------------------------------------------------------------------------------

## Phases from Config "phases": [{"at": hp fraction, "summon": [kinds]} | {"at", "flee": true,
## "return_after": s, "return_with": [kinds]}], each used once.
## Summoning bosses: at most "summon_cap" of their brood alive at once and at least
## "phase_cooldown" s between phases (a phase reached early waits for the cooldown).
var _last_phase_at: float = -1000.0


func _check_phases() -> void:
	var phases: Array = def.get("phases", [])
	for i in phases.size():
		var p: Dictionary = phases[i]
		if _phases_done.has(i) or hp > max_hp * float(p["at"]):
			continue
		if Game.elapsed - _last_phase_at < float(def.get("phase_cooldown", 0.0)):
			return
		_phases_done.append(i)
		_last_phase_at = Game.elapsed
		if p.has("line"):
			Game.say("The %s %s!" % [title(), p["line"]])
		if p.has("damage_mult"):
			damage *= float(p["damage_mult"])
			if abil != null:
				abil.lose_head()  # (a head-losing phase takes its breath along)
		if p.has("summon"):
			if not p.has("line"):
				Game.say("The %s calls its pack!" % title())
			special_anim = str(p.get("anim", "howl"))
			special_left = 1.0
			var room := int(def.get("summon_cap", 99)) - _brood_alive()
			for k: String in p["summon"]:
				if room <= 0:
					break
				var ally := _spawn_ally(k, global_position)
				ally.guardian = true
				ally.set_meta("summoner", get_instance_id())
				room -= 1
			note("boss_summon")
		if p.get("flee", false):
			Game.say("The %s flees to its lair! It will be back..." % title())
			_hidden_until = Game.elapsed + float(p.get("return_after", 60.0))
			set_meta("return_with", p.get("return_with", []))
			target = null
			note("boss_flee")


func _brood_alive() -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		if (m as Monster).is_alive() and int(m.get_meta("summoner", 0)) == get_instance_id():
			n += 1
	return n


## A boss's summon (or returning war band) at its fixed level (boss "summon_level", a random map's
## block overrides it; "return_level" per kind), else this monster's level.
func _spawn_ally(kind: String, at: Vector2, as_raider: bool = false, lvl: int = -1) -> Monster:
	if lvl < 0:
		lvl = int(get_meta("summon_level", def.get("summon_level", level)))
	var m := Monster.new().setup(kind, lvl, null)
	m.position = Game.nearest_open_point(at + Vector2(randf_range(-30, 30), randf_range(-15, 15)))
	m.home = home
	m.raider = as_raider
	get_parent().add_child(m)
	return m


## Fled boss: run home, hide inside, come back out later leading a raid.
func _think_hidden() -> void:
	if not in_lair:
		if global_position.distance_to(home) < 30.0 or move_to(home, get_process_delta_time()):
			in_lair = true
			visible = false
		return
	var cap := max_hp * float(def.get("hide_heal_cap", 1.0))
	if hp < cap:
		hp = minf(cap, hp + max_hp * Config.BOSS_HIDE_HEAL * get_process_delta_time())
	if Game.elapsed < _hidden_until:
		return
	_hidden_until = -1.0
	in_lair = false
	visible = true
	raider = true
	Game.say("The %s returns with a war band!" % title())
	var lv: Dictionary = {}
	for p: Dictionary in def.get("phases", []):
		lv.merge(p.get("return_level", {}))
	for k: String in get_meta("return_with", []):
		_spawn_ally(k, home, true, int(lv.get(k, -1)))
	note("boss_return")
