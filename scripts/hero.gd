class_name Hero
extends HeroStats
## Autonomous hero: the AI. The player never commands heroes directly; they react to bounties,
## explore flags and their own needs. Priorities (each frame):
## retreat when hurt -> fight back -> best bounty / flag -> shopping -> nearby enemies -> wander.
## Warrior: brave melee tank. Rogue: lives for gold, bolts the moment it gets crowded.
## Data, stats, gear, combat and levels are in HeroStats (hero_stats.gd); the panel text in
## HeroCard (hero_card.gd).


func setup(cls: String, guild: Building) -> Hero:
	hero_class = cls
	unit_kind = cls
	home = guild
	def = Config.HEROES[cls]
	placeholder = def.get("placeholder", {})
	ranged = def.get("ranged", false)
	projectile = def.get("projectile", "arrow")
	# Big units (mounted knight): wider contact shadow and selection ring.
	shadow_scale = float(def.get("shadow_scale", 1.0))
	ring_radii = Vector2(16, 8) * float(def.get("ring_scale", 1.0))
	projectile_speed = def.get("projectile_speed", Config.ARROW_SPEED)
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
	hero_name = _unused_name()
	greed = randf_range(def["greed_range"][0], def["greed_range"][1])
	retreat_at = randf_range(def["retreat_range"][0], def["retreat_range"][1])
	rest_until = randf_range(def["rest_until_range"][0], def["rest_until_range"][1])
	add_to_group("heroes")
	# Spread the re-planning over frames.
	_plan_left = randf() * Config.HERO_PLAN_INTERVAL
	super()
	refresh_abilities()


# --- AI ---------------------------------------------------------------------------------


func think(delta: float) -> void:
	# Scared off by a boss (Fear Howl): run away from it for a moment.
	if Game.elapsed < _scared_until and inside == null:
		state = State.RETREAT
		target = null
		move_to(global_position + (global_position - _scared_from).normalized() * 120.0, delta)
		return
	_quip_cooldown = maxf(0.0, _quip_cooldown - delta)
	if inside != null:
		_rest_inside(delta)
		return
	# Small scratches heal in the field after a few calm seconds.
	if Game.elapsed - _last_hurt > Config.REGEN_DELAY and hp < max_hp:
		hp = minf(max_hp, hp + Config.REGEN_PER_SECOND * delta)
	if Game.elapsed - _last_hurt > Config.SECOND_WIND_RESET:
		_second_wind_used = false
		_undying_used = false
	# Monk aura: heroes close by heal a little every second.
	if float(def.get("aura_heal", 0.0)) > 0.0:
		_aura_tick += delta
		if _aura_tick >= 1.0:
			_aura_tick -= 1.0
			var aura := aura_heal()
			var healed := false
			for n in get_tree().get_nodes_in_group("heroes"):
				var o := n as Hero
				if o.is_targetable() and o.hp < o.max_hp and o.global_position.distance_to(global_position) < float(def["aura_radius"]):
					o.hp = minf(o.max_hp, o.hp + aura)
					healed = healed or o != self
			# The monk's prayer ("cast") while it mends someone and is not fighting.
			if healed and attack_anim_left <= 0.0 and not valid(target):
				casting = true
				attack_anim_left = ATTACK_ANIM_TIME
	# Drink a potion in the field when badly hurt.
	if potions > 0 and hp < max_hp * Config.POTION_USE_AT:
		potions -= 1
		hp = minf(max_hp, hp + potion_heal)
		Game.float_text(global_position + Vector2(0, -70), "Potion", Color(0.6, 1.0, 0.7))
	# Rangers keep their distance: step back from a foe that gets too close (unless cornered).
	if ranged and state != State.RETREAT and _kite(delta):
		return

	# Flee to rest when badly hurt; rogues also bolt when monsters crowd them (unless already
	# at their rest place, where they stand their ground).
	var rest := _rest_place()
	if state != State.RETREAT and rest != null:
		if hp < max_hp * retreat_at:
			_start_rest(true)
		elif is_rogue() and _crowd() >= Config.ROGUE_CROWD and not _near(rest) and not _tank_close():
			_start_rest(true)
		elif hp < max_hp * float(Config.COOP["group_retreat_self"]) and _group_hp() < float(Config.COOP["group_retreat_at"]):
			_start_rest(true)  # the bounty mates fall back together
	if state == State.RETREAT:
		_go_rest(delta)
		return
	if def.get("support", false):
		_support(delta)
		return
	if def.get("town_guard", false):
		_guard_town(delta)
		return

	# What to go for (target / bounty / flag / loot / shop): re-planned every HERO_PLAN_INTERVAL s
	# (own random offset) with a sticky commitment, or at once on an interrupt (see _plan_now).
	var healthy := hp >= max_hp * Config.IDLE_REST_BELOW
	_plan_left -= delta
	var urgent := _plan_now()
	if urgent or _plan_left <= 0.0 or Unit.cadence_off:
		_plan_left = Config.HERO_PLAN_INTERVAL
		_hit_since_plan = false
		var fresh := _choose(healthy)
		_commit(fresh[0], fresh[1], urgent)
	var t: Entity = _plan_t if valid(_plan_t) else null
	if t == null and is_instance_valid(_plan_shop) and _plan_shop.is_ready():
		goal = null
		state = State.SHOPPING
		if move_to(_plan_shop.entrance(), delta) or _near(_plan_shop):
			Game.kingdom.buy_from(self, _plan_shop)
			_plan_shop = null
			_plan_left = 0.0
		return

	# A rogue drinking (or on its way to the tavern) ignores raids; only rewards pull it out.
	if state == State.DRINK and (t == null or t.bounty <= 0):
		var tavern := _tavern()
		if tavern != null and gold >= Config.ROGUE_DRINK_MIN_GOLD and Game.elapsed < _drink_until:
			if move_to(tavern.entrance(), delta) or _near(tavern):
				_enter(tavern)
				bark("drink")
			return
		state = State.IDLE
	# Idle heroes sometimes go for a drink or a meal (rogues most often), more likely right
	# after a fight or a level-up, never while the town is being raided.
	var chance: float = def.get("drink_chance", 0.0)
	if Game.elapsed - _last_hurt < Config.DRINK_AFTER_FIGHT or Game.elapsed - _leveled_at < Config.DRINK_AFTER_FIGHT:
		chance *= Config.DRINK_AFTER_FIGHT_MULT
	var may_drink := t == null and chance > 0.0 and healthy and gold >= Config.ROGUE_DRINK_MIN_GOLD
	may_drink = may_drink and Game.elapsed - _left_at >= Config.REENTER_COOLDOWN and not Game.kingdom.raid_active()
	if may_drink and randf() < chance * delta and _tavern() != null:
		state = State.DRINK
		var span: Array = def.get("drink_time", Config.ROGUE_DRINK_TIME)
		var mood := clampf(greed / 2.0, 0.6, 1.4) * clampf(1.0 + gold / 200.0, 1.0, 1.6) if is_rogue() else 1.0
		_drink_until = Game.elapsed + randf_range(span[0], span[1]) * mood
		return

	# Nothing worth doing and hurt: walk calmly to rest (and stay until healthy enough).
	if t == null and rest != null and (not healthy or (state == State.REST and hp < max_hp * rest_until)):
		if state != State.REST:
			_start_rest(false)
		_go_rest(delta)
		return

	if t != goal:
		_took(t)
		if t is Monster and Game.kingdom.town_attackers().has(t as Monster):
			bark("defend")
	goal = t
	if t is LootBag:
		state = State.EXPLORE
		move_to(t.global_position, delta)
		if global_position.distance_to(t.global_position) <= Config.LOOT_REACH:
			Game.kingdom.loot(t as LootBag, self)
		return
	if t is Caravan:
		_escort(t as Caravan, delta)
		return
	if t is ExploreFlag:
		state = State.EXPLORE
		move_to(t.global_position, delta)
		if global_position.distance_to(t.global_position) <= Config.EXPLORE_REACH:
			Game.kingdom.claim_flag(t as ExploreFlag, self)
		return
	if t != null:
		state = State.BOUNTY if t.bounty > 0 else State.FIGHT
		_last_target = t
		if t.bounty > 0 and _coop_hold(t, delta):
			return
		target = t
		engage(t, delta)
		return

	if def.get("scout", false) and _scout(delta):
		return
	state = State.IDLE
	target = null
	var castle := _castle()
	var c := castle.global_position + Vector2(0, 60) if castle else global_position
	wander(c, Config.HERO_WANDER_RADIUS, delta)


## Scouting on its own initiative (heroes with "scout"): with nothing else to do, healthy and no
## raid on, walk to a fog-frontier spot that suits its level (Kingdom.scout_spot). False when it
## doesn't scout now (the caller idles).
func _scout(delta: float) -> bool:
	var sc: Dictionary = Config.SCOUT
	var hurt := hp < max_hp * float(sc["return_hp"]) or (state != State.SCOUT and hp < max_hp * float(sc["min_hp"]))
	if hurt or Game.kingdom.raid_active():
		_scout_spot = Vector2.INF
		return false
	var reached := _scout_spot != Vector2.INF and (global_position.distance_to(_scout_spot) < 60.0 or Game.fog.is_explored(_scout_spot))
	if _scout_spot == Vector2.INF or reached or Game.elapsed - _scout_at > float(sc["retarget"]):
		_scout_at = Game.elapsed
		var tier := 1 + level / int(sc["levels_per_tier"])
		_scout_spot = Game.kingdom.scout_spot(self, float(sc["base_dist"]) + float(sc["dist_per_level"]) * level, tier)
	if _scout_spot == Vector2.INF:
		return false
	state = State.SCOUT
	target = null
	goal = null
	move_to(_scout_spot, delta)
	return true


## Fog cells it just uncovered itself (Kingdom.update_fog): scouts earn XP for them.
func on_explored(cells: int) -> void:
	if not def.get("scout", false):
		return
	scout_cells += cells
	gain_xp(cells * Config.SCOUT_XP_PER_CELL)
	Game.stats["scout_cells"] = int(Game.stats.get("scout_cells", 0)) + cells


# --- Role cooperation on a shared bounty (Config.COOP) ---------------------------------------


## Heroes going for the same bounty as this one (refreshed every COOP "mates_refresh" s).
func bounty_mates() -> Array[Hero]:
	if Game.elapsed - _mates_at < float(Config.COOP["mates_refresh"]):
		var live: Array[Hero] = []
		for m in _mates:
			if is_instance_valid(m) and m.is_targetable():
				live.append(m)
		return live
	_mates_at = Game.elapsed
	_mates.clear()
	if not valid(goal) or goal.bounty <= 0:
		return _mates
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		if o == self or not o.is_targetable():
			continue
		# A healer counts as a mate while she follows one of them; a monk while it escorts them.
		if o.goal == goal or (o.def.get("support", false) and is_instance_valid(o.ward) and o.ward.goal == goal) \
				or (is_instance_valid(o.escort_goal) and o.escort_goal == goal):
			_mates.append(o)
	return _mates.duplicate()


## A tank mate within COOP "rogue_safe_radius" (a rogue stands its ground then).
func _tank_close() -> bool:
	for m in bounty_mates():
		if m.role() == "tank" and m.global_position.distance_to(global_position) < float(Config.COOP["rogue_safe_radius"]):
			return true
	return false


## Total HP fraction of this hero and its bounty mates (1.0 without mates).
func _group_hp() -> float:
	var mates := bounty_mates()
	if mates.is_empty():
		return 1.0
	var have := hp
	var full := max_hp
	for m in mates:
		have += m.hp
		full += m.max_hp
	return have / maxf(1.0, full)


## A far or dangerous bounty: a boss (or its lair), or a lair far from the castle.
func _dangerous(t: Entity) -> bool:
	if t is Monster and (t as Monster).is_boss():
		return true
	if t is Building and (t as Building).is_den():
		var b := t as Building
		var castle := _castle()
		if b.living_boss() != null:
			return true
		return castle != null and b.global_position.distance_to(castle.global_position) > float(Config.COOP["gather_distance"])
	return false


## Cooperation before engaging bounty `t`: gather at a rally point before a far / dangerous one,
## then (ranged, rogue) let a tank mate go first. True while holding back (this frame handled).
func _coop_hold(t: Entity, delta: float) -> bool:
	if t != _gather_t:
		_gather_t = t
		_gather_since = -1.0
		_gather_free = false
		_gather_rally = Vector2.INF
	var mates := bounty_mates()
	var back := float(Config.COOP["rally_back"])
	if not _gather_free and _threatens_town(t):
		_gather_free = true  # it attacks the town: no time to gather, go now
	if not _gather_free and _dangerous(t):
		if _gather_rally == Vector2.INF:
			var castle := _castle()
			var from := castle.global_position if castle != null else global_position
			_gather_rally = Game.nearest_open_point(t.global_position - (t.global_position - from).normalized() * back)
		var to_t := global_position.distance_to(t.global_position)
		# Already past the rally point (at the target): no waiting there, fight now.
		if to_t <= back * 0.5:
			_gather_free = true
			return _lead_hold(t, mates)
		if to_t > back + 60.0 and global_position.distance_to(_gather_rally) > 40.0:
			move_to(_gather_rally, delta)
			waiting = {"what": "rally", "at": Game.elapsed}
			return true
		if _gather_since < 0.0:
			_gather_since = Game.elapsed
			bark("wait")
		var waited := Game.elapsed - _gather_since
		var ready := true
		for m in mates:
			if m.global_position.distance_to(_gather_rally) > float(Config.COOP["gather_radius"]) and m.global_position.distance_to(t.global_position) > back:
				ready = false
		var most := float(Config.COOP["gather_wait"]) * float((Config.COOP["gather_mult"] as Dictionary).get(hero_class, 1.0))
		if (ready and waited >= float(Config.COOP["gather_min_wait"])) or waited >= most or Game.elapsed - _last_hurt < 1.0:
			_gather_free = true
			for m in mates:
				if m._gather_t == t:
					m._gather_free = true  # set off together
		else:
			facing = (t.global_position - global_position).normalized()
			var here := 1
			for m in mates:
				if m.global_position.distance_to(_gather_rally) <= float(Config.COOP["gather_radius"]):
					here += 1
			waiting = {"what": "party", "here": here, "of": mates.size() + 1, "at": Game.elapsed}
			return true
	return _lead_hold(t, mates)


## A foe attacking the town: marching on it (raider) or close to one of our buildings.
func _threatens_town(t: Entity) -> bool:
	if t is Monster and (t as Monster).raider:
		return true
	var r := float(Config.COOP["town_threat_radius"])
	for n in get_tree().get_nodes_in_group("buildings"):
		if (n as Node2D).global_position.distance_to(t.global_position) < r:
			return true
	return false


## Ranged heroes and rogues let a tank mate close in first: at most COOP "lead_wait_max" s per
## target (a tank that does not come never keeps them standing at the target).
func _lead_hold(t: Entity, mates: Array[Hero]) -> bool:
	if role() != "ranged" and role() != "rogue":
		return false
	var my_d := global_position.distance_to(t.global_position)
	if my_d >= float(Config.COOP["lead_zone"]) or Game.elapsed - _last_hurt <= 2.0:
		return false
	if _lead_t != t:
		_lead_t = t
		_lead_since = Game.elapsed
	if Game.elapsed - _lead_since > float(Config.COOP["lead_wait_max"]):
		return false
	for m in mates:
		if m.role() == "tank" and m.global_position.distance_to(global_position) < float(Config.COOP["lead_wait_radius"]) \
				and m.global_position.distance_to(t.global_position) > my_d - float(Config.COOP["lead_margin"]):
			facing = (t.global_position - global_position).normalized()
			waiting = {"what": "tank", "at": Game.elapsed}
			return true
	return false


## A boss's Fear Howl: run from `from` for `time` s.
func scare(from: Vector2, time: float) -> void:
	_scared_until = Game.elapsed + time
	_scared_from = from
	bark("flee")


## A boss's Bribe: the gold, then off to the Tavern for `time` s, out of the fight.
func take_bribe(amount: int, time: float) -> void:
	gold += amount
	Game.float_text(global_position + Vector2(0, -64), "+%dg" % amount, Color(1.0, 0.85, 0.35))
	quip("Easy money.")
	target = null
	goal = null
	_plan_t = null
	_plan_left = time
	state = State.DRINK
	_drink_until = Game.elapsed + time
	Game.say("%s took a bribe and left the fight!" % hero_name)


## A new goal: the bounty's first taker is announced (once per bounty, Kingdom.try_action resets
## it with a new bounty) and the hero barks its decision.
func _took(t: Entity) -> void:
	if t == null or t is LootBag:
		return
	var reward := maxi(t.bounty, int(t.get_meta("lair_bounty", 0)))
	if reward <= 0:
		return
	bark("accept")
	if not t.has_meta("bounty_taken"):
		t.set_meta("bounty_taken", true)
		Game.say("%s takes the bounty on %s." % [hero_name, HeroCard.the(t)])


## Support AI (priestess): heal the most wounded hero in reach, otherwise follow the heroes who
## are fighting; fight back only when something is on her. Never hunts rewards.
func _support(delta: float) -> void:
	casting = false
	if state == State.REST and hp < max_hp * rest_until:
		_go_rest(delta)
		return
	goal = null
	var foe := nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true)
	var patient := _most_wounded(float(def["follow_range"]), true)
	if patient != null:
		ward = patient
		state = State.SUPPORT
		var reach := float(def["heal_range"])
		if global_position.distance_to(patient.global_position) > reach * 0.8:
			move_to(patient.global_position, delta)
			return
		facing = (patient.global_position - global_position).normalized()
		if Game.elapsed >= _heal_ready_at:
			_heal(patient)
			return
		if foe != null:
			target = foe
			engage(foe, delta)
		return
	if foe != null:
		state = State.FIGHT
		target = foe
		engage(foe, delta)
		return
	# Nobody hurt: stay with a hero who is out fighting (the nearest), a little behind. She keeps
	# following the party she is with on a bounty even when it gets ahead of her.
	var lead: Hero = null
	if is_instance_valid(ward) and ward.is_targetable() and ward.state == State.BOUNTY 			and global_position.distance_to(ward.global_position) < float(def["follow_range"]) * float(Config.COOP["healer_leash"]):
		lead = ward
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == self or h.def.get("support", false) or not h.is_targetable() or (lead != null and lead == ward):
			continue
		if h.state in [State.FIGHT, State.BOUNTY, State.EXPLORE] and global_position.distance_to(h.global_position) < float(def["follow_range"]):
			# Heroes on a bounty first (a tank among them best), then the nearest.
			if lead == null or _lead_rank(h) > _lead_rank(lead) or (_lead_rank(h) == _lead_rank(lead) and _closer(h, lead)):
				lead = h
	if lead != null:
		ward = lead
		state = State.SUPPORT
		# A little behind the one she follows (away from what it goes for).
		var spot := lead.global_position
		if valid(lead.goal):
			spot -= (lead.goal.global_position - lead.global_position).normalized() * float(Config.COOP["healer_behind"])
		if global_position.distance_to(spot) > 40.0:
			move_to(spot, delta)
		return
	ward = null
	if hp < max_hp * Config.IDLE_REST_BELOW and _rest_place() != null:
		_start_rest(false)
		_go_rest(delta)
		return
	# Nobody needs her: potions, gear and services with her own gold, like any hero.
	if _idle_shop(delta, false):
		return
	state = State.IDLE
	target = null
	var castle := _castle()
	wander(castle.global_position + Vector2(0, 60) if castle else global_position, Config.HERO_WANDER_RADIUS, delta)


func _idle_shop(delta: float, treasury: bool) -> bool:
	if hp < max_hp * Config.IDLE_REST_BELOW:
		return false
	if not (is_instance_valid(_plan_shop) and _plan_shop.is_ready()):
		_plan_shop = null
		if Game.elapsed < _idle_shop_at:
			return false
		_idle_shop_at = Game.elapsed + 2.0
		_plan_shop = _treasury_smith() if treasury else _find_shopping()
		if _plan_shop == null:
			return false
	state = State.SHOPPING
	target = null
	if move_to(_plan_shop.entrance(), delta) or _near(_plan_shop):
		if treasury:
			Game.kingdom.treasury_equip(self, _plan_shop)
		else:
			Game.kingdom.buy_from(self, _plan_shop)
		_plan_shop = null
	return true


## The nearest ready Blacksmith with a better item for this hero (a Monk's gear is free).
func _treasury_smith() -> Building:
	var best: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind != "blacksmith" or not b.is_ready() or (best != null and not _closer(b, best)):
			continue
		for slot: String in ["weapon", "armor"]:
			if not next_gear(slot, int(b.stats["gear_tier"]), INF).is_empty():
				best = b
				break
	return best


func _lead_rank(h: Hero) -> int:
	return (2 if h.state == State.BOUNTY else 0) + (1 if h.role() == "tank" else 0)


## The biggest Prayer of Healing radius she has.
func _mass_radius() -> float:
	var r := 0.0
	for f: Dictionary in features.values():
		r = maxf(r, float(f.get("mass_heal", 0.0)))
	return r


## Town guard AI (monk): fights monsters inside the town (build zone) or attacking a building,
## otherwise patrols around the castle. Never hunts rewards.
func _guard_town(delta: float) -> void:
	goal = null
	if attack_anim_left <= 0.0:
		casting = false
	if state == State.REST and hp < max_hp * rest_until:
		_go_rest(delta)
		return
	var foe: Entity = nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true)
	if foe == null:
		var best_d := INF
		for n in get_tree().get_nodes_in_group("monsters"):
			var m := n as Monster
			if not m.is_targetable() or not m.visible:
				continue
			var near_town := Game.kingdom.in_build_radius(m.global_position) or (is_instance_valid(m.target) and m.target is Building)
			var d := global_position.distance_to(m.global_position)
			if near_town and d < best_d and d < float(def["aggro"]) * 2.0:
				best_d = d
				foe = m
	if foe != null:
		escort_goal = null
		state = State.FIGHT
		target = foe
		engage(foe, delta)
		return
	if hp < max_hp * Config.IDLE_REST_BELOW and _rest_place() != null:
		escort_goal = null
		_start_rest(false)
		_go_rest(delta)
		return
	if _escort_party(delta):
		return
	# Idle in town: a better item for monks at the Blacksmith, free.
	if not Game.kingdom.raid_active() and _idle_shop(delta, true):
		return
	state = State.IDLE
	target = null
	var castle := _castle()
	wander(castle.global_position + Vector2(0, 60) if castle else global_position, Config.HERO_WANDER_RADIUS, delta)


## Monk: go along with a bounty party as melee support (Config.COOP "monk_*"). False when there
## is no party to join or a raid keeps it in town.
func _escort_party(delta: float) -> bool:
	var castle := _castle()
	var co: Dictionary = Config.COOP
	if Game.kingdom.raid_active() and castle != null \
			and global_position.distance_to(castle.global_position) < float(co["monk_town_radius"]):
		escort_goal = null
		return false
	# The party: heroes who hunt the same bounty (enough of them, or one going somewhere dangerous).
	var parties := {}
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		if o == self or not o.is_targetable() or not valid(o.goal) or o.goal.bounty <= 0 or o.state != State.BOUNTY:
			continue
		if not parties.has(o.goal):
			parties[o.goal] = []
		(parties[o.goal] as Array).append(o)
	var pick: Entity = escort_goal if valid(escort_goal) and parties.has(escort_goal) else null
	if pick == null:
		var best_d := INF
		for g: Entity in parties:
			var members: Array = parties[g]
			if members.size() < int(co["monk_party_min"]) and not (members[0] as Hero)._dangerous(g):
				continue
			var d := global_position.distance_to((members[0] as Hero).global_position)
			if d < best_d:
				best_d = d
				pick = g
	escort_goal = pick
	if pick == null:
		return false
	var lead: Hero = null
	for o: Hero in parties[pick]:
		if lead == null or _lead_rank(o) > _lead_rank(lead):
			lead = o
	ward = lead
	# Fight what the party fights (near the party), else keep a little behind the lead.
	var foe: Entity = null
	var best := INF
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if not m.is_targetable() or not m.visible:
			continue
		var d := m.global_position.distance_to(lead.global_position)
		if d < float(co["monk_assist"]) and d < best:
			best = d
			foe = m
	if foe != null:
		state = State.FIGHT
		target = foe
		engage(foe, delta)
		return true
	state = State.SUPPORT
	target = null
	var spot := lead.global_position
	if valid(lead.goal):
		spot -= (lead.goal.global_position - lead.global_position).normalized() * float(co["monk_behind"])
	if global_position.distance_to(spot) > 30.0:
		move_to(spot, delta)
	return true


## The hero (not herself) with the lowest HP fraction below Config.HEAL_BELOW within max_dist, or null.
## `coop`: heroes out on a bounty count as COOP "healer_mate_bonus" more wounded (healed first).
func _most_wounded(max_dist: float, coop: bool = false) -> Hero:
	var best: Hero = null
	var best_frac := Config.HEAL_BELOW
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == self or not h.is_targetable():
			continue
		var f := h.hp / h.max_hp
		if f >= Config.HEAL_BELOW:
			continue
		if coop and h.state == State.BOUNTY:
			f -= float(Config.COOP["healer_mate_bonus"])
		if f < best_frac and global_position.distance_to(h.global_position) < max_dist:
			best_frac = f
			best = h
	return best


func _heal(h: Hero) -> void:
	var amount := heal_amount()
	h.hp = minf(h.max_hp, h.hp + amount)
	# Prayer of Healing: everyone near the patient; Mend: herself too.
	var mass := _mass_radius()
	if mass > 0.0:
		for n in get_tree().get_nodes_in_group("heroes"):
			var o := n as Hero
			if o != h and o.is_targetable() and o.global_position.distance_to(h.global_position) < mass:
				o.hp = minf(o.max_hp, o.hp + amount * Config.PRAYER_SHARE)
	if features.has("mend"):
		hp = minf(max_hp, hp + amount * Config.MEND_SELF)
	heal_log.append([Game.elapsed, amount, h.get_instance_id()])
	if heal_log.size() > 40:
		heal_log.pop_front()
	_heal_ready_at = Game.elapsed + float(def["heal_cooldown"])
	casting = true
	attack_anim_left = ATTACK_ANIM_TIME
	Game.float_text(h.global_position + Vector2(0, -62), "+%d" % int(amount), Color(0.6, 1.0, 0.7))
	Game.stats["heals"] = int(Game.stats.get("heals", 0)) + 1


## Guard duty: stay by the caravan, fight whatever comes for it or near it.
func _escort(c: Caravan, delta: float) -> void:
	state = State.BOUNTY
	var r := float(Config.CARAVAN["guard_radius"])
	var foe: Monster = null
	var best := INF
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if not m.is_targetable():
			continue
		var d := m.global_position.distance_to(c.global_position)
		if (m.target == c or d < r) and d < best:
			best = d
			foe = m
	if foe != null:
		target = foe
		engage(foe, delta)
		return
	target = null
	var spot := c.global_position + (global_position - c.global_position).normalized() * 40.0
	if global_position.distance_to(c.global_position) > 70.0:
		move_to(spot, delta)


## Healing this hero gave to any of `heroes` in the last `window` s.
func healed_recently(heroes: Array, window: float) -> float:
	var s := 0.0
	for e: Array in heal_log:
		if Game.elapsed - float(e[0]) <= window and heroes.has(instance_from_id(int(e[2]))):
			s += float(e[1])
	return s


## Interrupts that re-plan at once instead of waiting for the timer: hurt since the last plan,
## the planned target gone / untargetable, a monster right next to us while we go elsewhere,
## or (defenders) a raider hitting a building nearby while we are not fighting one.
func _plan_now() -> bool:
	if _hit_since_plan:
		return true
	# The planned target died / vanished (a freed one compares equal to null, so track it).
	if _plan_had_target and (not valid(_plan_t) or not _plan_t.is_targetable()):
		_plan_had_target = false
		return true
	if not (valid(_plan_t) and _plan_t is Monster):
		if nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true) != null:
			return true
		if not is_rogue() and _raider_near(Config.DEFEND_RANGE) != null:
			return true
	return false


## The best thing to do right now: [target or null, shop or null].
func _choose(healthy: bool) -> Array:
	# Fight back against monsters right next to us; warriors defend buildings; then rewards.
	var t: Entity = nearest_in_group("monsters", Config.SELF_DEFENSE_RANGE, true)
	if t == null and not is_rogue():
		t = _raider_near(Config.DEFEND_RANGE)
	if t == null:
		t = _find_bounty()
	# Loot bags compete with rewards by personality (a rogue grabs them even mid-hunt).
	if t == null or not (t is Monster and gap_to(t) < 60.0):
		var lt := _find_loot()
		if lt[0] != null and (t == null or t.bounty <= 0 or float(lt[1]) > _bounty_score(t)):
			t = lt[0]
	if t == null and healthy:
		var shop := _find_shopping()
		if shop != null:
			return [null, shop]
		# Warriors hunt anything nearby for free; a rogue only fights when cornered (above).
		if ranged:
			t = _weakest_monster(def["aggro"])
		elif not is_rogue():
			t = nearest_in_group("monsters", def["aggro"], true)
			if t == null:
				t = _nearest_known_den(def["aggro"])
		# A free hunt only against what this hero can take (no reward to tempt it).
		if t is Monster and too_dangerous(t, 0):
			t = null
	return [t, null]


## Sticky commitment: within HERO_STICKY s of picking it, the current target is only dropped for
## one that scores HERO_SWITCH_FACTOR x better (urgent re-plans switch at once).
func _commit(t: Entity, shop: Building, urgent: bool) -> void:
	var cur_ok := valid(_plan_t) and _plan_t.is_targetable()
	if t == _plan_t and cur_ok:
		return
	# Still nothing to do (no target before or now): only the shop may change.
	if t == null and not cur_ok and not _plan_had_target:
		_plan_t = null
		_plan_shop = shop
		return
	if cur_ok and not urgent and not Unit.cadence_off and Game.elapsed - _plan_since < Config.HERO_STICKY \
			and _plan_score(t) < _plan_score(_plan_t) * Config.HERO_SWITCH_FACTOR:
		return
	# Counters: voluntary switches (the cadence should make these rare) vs forced re-targets.
	Monster.note("hero_retargets" if urgent or not cur_ok else "hero_switches")
	_plan_t = t
	_plan_had_target = t != null
	_plan_shop = shop
	_plan_since = Game.elapsed


## How attractive a planned target is (rewards like _find_bounty; a free fight like a 10g one).
func _plan_score(e: Entity) -> float:
	if not valid(e):
		return 0.0
	var dist := global_position.distance_to(e.global_position)
	if e is LootBag:
		return float((e as LootBag).value()) / (dist + Config.BOUNTY_DISTANCE_BIAS)
	if e.bounty > 0:
		return _bounty_score(e)
	return 10.0 / (dist + Config.BOUNTY_DISTANCE_BIAS)


## fleeing: a hurried retreat (RETREAT, faster while monsters are near); else a calm walk (REST).
func _start_rest(fleeing: bool) -> void:
	if fleeing and state != State.RETREAT:
		bark("flee")
	state = State.RETREAT if fleeing else State.REST
	target = null
	goal = null
	_path = PackedVector2Array()


func _castle() -> Building:
	for n in get_tree().get_nodes_in_group("castle"):
		var b := n as Building
		if b.is_alive():
			return b
	return null


## Where a hurt hero rests: the nearest finished tavern if it can pay, otherwise the castle.
func _rest_place() -> Building:
	if is_instance_valid(_rest_alt) and _rest_alt.is_ready() and Game.elapsed < _rest_alt_until 			and (_rest_alt.kind != "tavern" or can_pay_tavern(_rest_alt)):
		return _rest_alt
	# The nearest tavern if the hero can pay for the whole heal there (it heals faster), else the
	# castle, where healing is free (user 2026-12-01). A hero that still runs dry inside a tavern
	# rests on at the castle's free rate (_rest_inside).
	var t := _tavern()
	if t != null and can_pay_tavern(t):
		return t
	var c := _castle()
	return c if c != null else t


## Gold for a full heal in tavern `t` (its heal_rate, Config.TAVERN_GOLD_PER_SECOND).
func tavern_heal_cost(t: Building) -> float:
	var secs := maxf(0.0, max_hp - hp) / maxf(1.0, float(t.stats.get("heal_rate", 1.0)))
	return secs * Config.TAVERN_GOLD_PER_SECOND


func can_pay_tavern(t: Building) -> bool:
	return gold > 0.0 and gold >= tavern_heal_cost(t)


func _tavern() -> Building:
	var best: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind == "tavern" and b.is_ready() and (best == null or _closer(b, best)):
			best = b
	return best


func _closer(a: Node2D, b: Node2D) -> bool:
	return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)


func _near(b: Building) -> bool:
	return global_position.distance_to(b.entrance()) < 40.0


## Walks to the rest place and heals there (tavern: pays; castle: free). A monster that catches
## the hero on the way (in melee, attacking it, and at least as fast) gets fought off first; at the
## door a hurt hero goes in at once. Inside it heals to full (see _rest_inside).
func _go_rest(delta: float) -> void:
	var rest := _rest_place()
	if rest == null:
		state = State.IDLE
		return
	var arrived := _near(rest)
	var biter := _biter()
	if biter != null or _melee_threat():
		_melee_threat_at = Game.elapsed
	var flee_mult: float = Config.QUICK_ESCAPE_SPEED if features.has("quick_escape") else Config.FLEE_SPEED_MULT
	var flee_speed := speed * (flee_mult if state == State.RETREAT else 1.0)
	# A hurt hero at the door ducks inside at once, monsters or not (the building is the refuge;
	# it used to stand at the door fighting and die, user 2026-12-01). It stays until healed
	# a third of the way up (_leave_early_at), so it does not flicker in and out.
	if arrived and _needs_refuge():
		_enter(rest)
		return
	if biter != null and (arrived or biter.speed >= flee_speed):
		target = biter
		engage(biter, delta)
		return
	# Kept out at the door too long by monsters: fight the nearest one off (see below).
	var waited := _door_wait_since >= 0.0 and Game.elapsed - _door_wait_since >= Config.ENTER_MAX_WAIT
	var threat := nearest_in_group("monsters", 60.0, true)
	if waited and threat != null and _rest_alt != rest:
		var other := _other_rest(rest)
		if other != null and (is_rogue() or hp < max_hp * retreat_at):
			_rest_alt = other
			_rest_alt_until = Game.elapsed + Config.REST_SWITCH_TIME
			_door_wait_since = -1.0
			_path = PackedVector2Array()
			return
		target = threat
		engage(threat, delta)
		return
	if not arrived:
		var s := speed
		if state == State.RETREAT and _crowd() > 0:
			speed = flee_speed
		var spot := rest.door_spot(get_tree().get_nodes_in_group("heroes").find(self))
		arrived = move_to(spot, delta) or global_position.distance_to(spot) < 24.0
		speed = s
	if not arrived:
		if global_position.distance_to(rest.entrance()) > 120.0:
			_door_wait_since = -1.0
		return
	if _needs_refuge():
		_enter(rest)
		return
	# Only go in once nothing has been at our throat for a moment and not right after leaving;
	# meanwhile wait at the door (fighting back is handled above).
	if Game.elapsed - _melee_threat_at >= Config.ENTER_CALM \
			and Game.elapsed - _left_at >= Config.REENTER_COOLDOWN:
		_enter(rest)
		return
	if _door_wait_since < 0.0:
		_door_wait_since = Game.elapsed
	# (After ENTER_MAX_WAIT the block above makes a rogue or a badly hurt hero go to the other
	# healing building, and anyone else fight the monsters off, instead of idling here.)


## The other place to heal (castle <-> tavern), or null.
func _other_rest(current: Building) -> Building:
	if current.kind == "tavern":
		var c := _castle()
		return c if c != current else null
	var t := _tavern()
	return t if t != null and can_pay_tavern(t) else null


## Is any monster in melee range of this hero (attacking us or not)?
func _melee_threat() -> bool:
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and not m.ranged and gap_to(m) <= m.attack_range + 16.0:
			return true
	return false


## Goes inside the building to rest: hidden, untargetable, no collision.
func _enter(b: Building) -> void:
	inside = b
	target = null
	goal = null
	is_moving = false
	global_position = b.entrance()
	visible = false
	_door_wait_since = -1.0
	_rest_alt = null
	_entered_at = Game.elapsed
	door_transitions += 1


## Comes out of the door.
func leave_building() -> void:
	var b := inside
	inside = null
	visible = true
	if is_instance_valid(b):
		global_position = Game.nearest_open_point(b.door())
	_path = PackedVector2Array()
	state = State.IDLE
	_left_at = Game.elapsed
	door_transitions += 1


## Heals inside (tavern: pays per second; castle: free). Leaves when healthy enough, or earlier
## when something worth doing appears and HP is above the flee threshold, or when the hero can
## no longer pay the tavern.
func _rest_inside(delta: float) -> void:
	var b := inside
	if not is_instance_valid(b) or not b.is_alive():
		leave_building()
		return
	if state == State.DRINK:
		var spend := minf(gold, Config.ROGUE_DRINK_GOLD_PER_SECOND * delta)
		gold -= spend
		Game.collect_tax(spend, b.tax_rate())
		hp = minf(max_hp, hp + Config.REGEN_PER_SECOND * delta)
		var stayed := Game.elapsed - _entered_at >= Config.MIN_STAY
		var tempting := stayed and fmod(Game.elapsed, 1.0) < delta and _find_bounty() != null
		# Only rogues ignore raids on the town ("not my problem").
		var raid_call := stayed and not is_rogue() and Game.kingdom.town_under_attack()
		if Game.elapsed >= _drink_until or gold <= 0.0 or tempting or raid_call:
			if raid_call:
				bark("defend")
			elif tempting or gold <= 0.0:
				bark("leave" if tempting else "broke")
			leave_building()
		return
	# Broke in the tavern: rest on at the castle's free rate instead of walking out hurt (it used
	# to throw the hero out into the monsters at the door, user 2026-12-01).
	if b.kind == "tavern" and gold > 0.0:
		Game.kingdom.rest_at_tavern(self, b, delta)
	else:
		hp = minf(max_hp, hp + Config.HERO_HEAL_PER_SECOND * delta)
	# Full HP when nothing calls; at the personal rest_until only for a raid or a bounty (user
	# 2026-12-01: heroes walked out at 90% with nothing to do).
	if hp >= max_hp:
		leave_building()
		return
	# Something worth doing outside? A raid on the town calls the hero out once healed a third of
	# the way from the flee line to rest_until (just above the flee line it went straight back into the
	# raid at the door and died, user 2026-12-01); a bounty waits for the personal rest_until.
	if Game.elapsed - _entered_at >= Config.MIN_STAY and fmod(Game.elapsed, 1.0) < delta:
		var raid := not is_rogue() and hp >= max_hp * _leave_early_at() and Game.kingdom.town_under_attack()
		if raid or (hp >= max_hp * rest_until and _find_bounty() != null):
			if raid:
				bark("defend")
			leave_building()


## Hurt enough to go in at once, monsters at the door or not: below the leave-early line, and not
## right after leaving (unless below the flee line), so it does not flicker at the door.
func _needs_refuge() -> bool:
	if hp >= max_hp * _leave_early_at():
		return false
	return hp < max_hp * retreat_at or Game.elapsed - _left_at >= Config.REENTER_COOLDOWN


## HP fraction from which a raid on the town calls a resting hero out: a third of the way from
## retreat_at to rest_until (flee 30%, bounties at 90% -> 50%; user 2026-12-01); while the town is
## under attack the fierce classes (Config.RAID_FIERCE) come out at retreat_at + RAID_LEAVE_MARGIN,
## and nobody below that (no ping-pong at the door).
func _leave_early_at() -> float:
	var floor_at := retreat_at + Config.RAID_LEAVE_MARGIN
	if Config.RAID_FIERCE.has(hero_class) and is_instance_valid(Game.kingdom) and Game.kingdom.town_under_attack():
		var door := inside.entrance() if is_instance_valid(inside) else global_position
		if Game.kingdom.nearest_town_attacker(door, Config.RAID_DOOR_CLEAR) == null:
			return floor_at
	return maxf(floor_at, retreat_at + (rest_until - retreat_at) / 3.0)


## Ranger kiting: backs away from the nearest monster inside kite distance. Returns true when it
## moved this frame.
func _kite(delta: float) -> bool:
	var kd: float = def.get("kite_distance", 0.0)
	if kd <= 0.0:
		return false
	var m := nearest_in_group("monsters", kd, true)
	if m == null or (m as Unit).ranged:
		return false
	var away := (global_position - m.global_position).normalized()
	var spot := global_position + away * 60.0
	if not Game.is_open(Game.cell_of(spot)):
		return false  # cornered: stand and shoot
	move_to(spot, delta)
	facing = -away
	return true


## The weakest visible monster within max_dist (rangers prefer easy targets).
func _weakest_monster(max_dist: float) -> Entity:
	var best: Entity = null
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_targetable() and m.visible and global_position.distance_to(m.global_position) < max_dist:
			if best == null or m.hp < best.hp:
				best = m
	return best


## A monster in melee range that is attacking this hero, or null.
func _biter() -> Monster:
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_alive() and m.target == self and gap_to(m) <= m.attack_range + 12.0:
			return m
	return null


func _crowd() -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		var e := m as Entity
		if e.is_alive() and global_position.distance_to(e.global_position) < Config.CROWD_RADIUS:
			n += 1
	return n


## How many other heroes are already going for `e`.
func _pursuers(e: Entity) -> int:
	# Going for it now, or planned to (a hero fighting something on the way keeps its plan: it
	# used to free the target, and a second hero took a one-hero explore flag).
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		var o := h as Hero
		if o != self and (o.goal == e or o._plan_t == e):
			n += 1
	return n


## Best reward (monster, den or explore flag): reward * bias / (distance + bias distance),
## weighed by the hero's health (a hurt hero prefers to heal unless the reward is big or the
## target weak) and shared with other heroes (fewer pursuers = more attractive, capped).
## Score of a reward target the way _find_bounty weighs it (for comparing with loot).
func _bounty_score(e: Entity) -> float:
	var dist := global_position.distance_to(e.global_position)
	var reward := maxi(e.bounty, int(e.get_meta("lair_bounty", 0)))
	return reward * _bounty_bias(e) / (dist + Config.BOUNTY_DISTANCE_BIAS)


## How much this hero wants a reward of `e`'s kind: explore flags by "explore", caravan guard
## duty (knights love it) and everything else by greed. One rule for _find_bounty and
## _bounty_score.
func _bounty_bias(e: Entity) -> float:
	if e is ExploreFlag:
		return float(def["explore"])
	if e is Caravan:
		return greed * (1.6 if def.get("defender", false) else 1.0)
	return greed


# --- Danger assessment (Config.DANGER) ------------------------------------------------------


## Party / foe strength for going after `e` now: this hero, heroes already going for it and free
## heroes close by (they join through the coop gather).
func danger_odds(e: Entity) -> float:
	if not (e is Monster):
		return INF
	var dz: Dictionary = Config.DANGER
	var sum := strength_of(self)
	for n in get_tree().get_nodes_in_group("heroes"):
		var o := n as Hero
		if o == self or not o.is_targetable():
			continue
		var coming: bool = o.goal == e or (bool(o.def.get("support", false)) and o.ward == self)
		var free: bool = o.state in [State.IDLE, State.BOUNTY, State.EXPLORE, State.SUPPORT] and o.hp >= o.max_hp * float(dz["helper_hp"]) \
				and o.global_position.distance_to(global_position) < float(dz["party_radius"])
		if coming or free:
			sum += strength_of(o)
	var f := strength_of(e as Monster)
	var foe := f.x * f.y * (float(dz["boss_mult"]) if (e as Monster).is_boss() else 1.0)
	return (sum.x * sum.y) / maxf(foe, 1.0)


## How much risk this hero takes for `reward` gold (personality: greed with the reward, bravery).
func risk_appetite(reward: int) -> float:
	var dz: Dictionary = Config.DANGER
	var a := 1.0 + float(dz["greed_pull"]) * maxf(0.0, greed - 1.0) * minf(1.0, reward / float(dz["reward_full"]))
	a += float(dz["brave_pull"]) * (float(dz["brave_ref"]) - retreat_at)
	return maxf(float(dz["min_appetite"]), a)


## True if `e` is too strong to go after now for `reward` (notes it for the card, barks once).
func too_dangerous(e: Entity, reward: int) -> bool:
	if not (e is Monster):
		return false
	var need := float(Config.DANGER["odds"]) / risk_appetite(reward)
	var odds := danger_odds(e)
	if odds >= need:
		return false
	danger_note = {"target": e, "odds": odds, "need": need, "at": Game.elapsed, "reward": reward}
	if reward > 0 and not _danger_barked.has(e.get_instance_id()):
		_danger_barked[e.get_instance_id()] = true
		bark("refuse")
	return true


func _find_bounty() -> Entity:
	var best: Entity = null
	var best_score := 0.0
	var hp_frac := hp / max_hp
	var hurt := Config.HURT_MIN + (1.0 - Config.HURT_MIN) * hp_frac * hp_frac
	for group: String in ["monsters", "lairs", "flags", "caravans"]:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e == null or not e.is_alive() or e.bounty <= 0:
				continue
			# Sealed or sleeping lairs without a bounty are left alone (is_targetable).
			if e is Building and not (e as Building).guarded() and not e.is_targetable():
				continue
			# A lair guarded by its boss: the reward pulls heroes to the boss instead.
			if e is Building and (e as Building).guarded():
				var boss := (e as Building).living_boss()
				if boss == null or not boss.is_targetable():
					continue
				var bounty := e.bounty
				e = boss
				if e.bounty < bounty:
					e.set_meta("lair_bounty", bounty)
			var others := _pursuers(e)
			var cap := int(Config.MAX_PURSUERS["lairs"]) if e is Monster and (e as Monster).is_boss() else int(Config.MAX_PURSUERS[group])
			if others >= cap and goal != e:
				continue
			if maxi(e.bounty, int(e.get_meta("lair_bounty", 0))) < min_bounty():
				continue  # veteran pride: too small to bother
			if goal != e and too_dangerous(e, maxi(e.bounty, int(e.get_meta("lair_bounty", 0)))):
				continue  # too strong for this hero and the help close by (Config.DANGER)
			var bias := _bounty_bias(e)
			var dist := global_position.distance_to(e.global_position)
			var factor := hurt
			if e is Monster and e.hp < hp * 0.5:
				factor = maxf(factor, 0.8)  # a weak target is fine even when hurt
			var reward := maxi(e.bounty, int(e.get_meta("lair_bounty", 0)))
			var score := reward * bias / (dist + Config.BOUNTY_DISTANCE_BIAS) * factor / (1.0 + others)
			if score > best_score:
				best_score = score
				best = e
	# A tiny reward is not worth leaving the tavern for.
	if state == State.REST and best != null and best_score < Config.BOUNTY_LEAVE_REST:
		return null
	# A drinking rogue only gets up for a properly tempting reward.
	if state == State.DRINK and best != null and best_score < Config.BOUNTY_LEAVE_DRINK:
		return null
	return best


## The nearest monster attacking one of the kingdom's buildings within max_dist of this hero.
## A monster attacking the town (Kingdom.town_attackers) to defend against: anywhere in town for a
## hero in town (or resting in a building), within `max_dist` for a hero out in the field.
func _raider_near(max_dist: float) -> Entity:
	var in_town := inside != null or Game.kingdom.in_build_radius(global_position)
	return Game.kingdom.nearest_town_attacker(global_position, INF if in_town else max_dist)


func _nearest_known_den(max_dist: float) -> Entity:
	var best: Entity = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.is_targetable() and b.discovered:
			var d := global_position.distance_to(b.global_position) - b.radius
			if d < best_d:
				best_d = d
				best = b
	return best


## A blacksmith with gear this hero wants and can afford right now, or null.
func _find_shopping() -> Building:
	# A healing potion first (Marketplace), then gear (Blacksmith).
	if potions < Config.POTION_MAX:
		var market := _nearest_ready("marketplace")
		if market != null and not next_potion(int(market.stats["potion_tier"])).is_empty():
			return market
	# The nearest Blacksmith that has something better for this hero (a town may have two, of
	# different levels: a near Lv1 one must not hide a farther Lv3 one).
	var smith: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind != "blacksmith" or not b.is_ready() or (smith != null and not _closer(b, smith)):
			continue
		for slot: String in ["weapon", "armor"]:
			if not next_gear(slot, int(b.stats["gear_tier"])).is_empty():
				smith = b
				break
	if smith != null:
		return smith
	return _service_place()


func _nearest_ready(kind: String) -> Building:
	var best: Building = null
	for n in get_tree().get_nodes_in_group("buildings"):
		var b := n as Building
		if b.kind == kind and b.is_ready() and (best == null or _closer(b, best)):
			best = b
	return best


## The best loot bag for this hero's personality, with its score (see Config "loot_*").
func _find_loot() -> Array:
	var best: LootBag = null
	var best_score := 0.0
	var bias: float = def.get("loot_bias", 0.0)
	var greedy := greed >= Config.LOOT_GREEDY
	if bias <= 0.0 and not greedy:
		return [null, 0.0]
	for n in get_tree().get_nodes_in_group("loot"):
		var bag := n as LootBag
		if bag == null or not bag.is_alive() or bag.value() <= 0 or bag.value() < int(def.get("loot_min", 0)):
			continue
		if _pursuers(bag) >= 1 and goal != bag:
			continue
		var dist := global_position.distance_to(bag.global_position)
		var ok := true
		if def.has("loot_max_dist") and dist > float(def["loot_max_dist"]) and not greedy:
			ok = false  # only on the way
		if def.get("loot_safe", false) and _monsters_near(bag.global_position, Config.LOOT_SAFE_RADIUS) > 0:
			ok = false
		if def.get("loot_no_crowd", false) and _monsters_near(bag.global_position, Config.CROWD_RADIUS) >= Config.ROGUE_CROWD:
			ok = false
		if not ok:
			continue
		var score := bag.value() * maxf(bias, 1.0 if greedy else 0.0) * (greed if greedy else 1.0) / (dist + Config.BOUNTY_DISTANCE_BIAS)
		if score > best_score:
			best_score = score
			best = bag
	return [best, best_score]


func _monsters_near(p: Vector2, r: float) -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		var e := m as Entity
		if e.is_alive() and e.global_position.distance_to(p) < r:
			n += 1
	return n


# --- Buffs and services (gold sinks) ------------------------------------------------------


## A building offering a service this hero wants now, or null.
func _service_place() -> Building:
	for id: String in Config.SERVICES:
		if not wants_service(id):
			continue
		var s: Dictionary = Config.SERVICES[id]
		var b: Building = home if s["where"] == "home" else _nearest_ready(s["where"])
		if is_instance_valid(b) and b.is_ready() and b.level >= int(s.get("min_level", 1)):
			return b
	return null


# --- Combat -----------------------------------------------------------------------------


# --- Selection panel ---------------------------------------------------------------------


func subtitle() -> String:
	return "Hero  ·  %s" % class_label()


# --- Selection panel (text in HeroCard) -----------------------------------------------------

func describe() -> String:
	return HeroCard.describe(self)


func status_text() -> String:
	return HeroCard.status_text(self)


func gear_text() -> String:
	return HeroCard.gear_text(self)
