class_name DevPowerSim
extends RefCounted
## Power tables and roster probes (--probe-power, --probe-roster, --probe-roster2): simulated fights.
## Dev only: split out of main.gd (docs/CODE-AUDIT.md D1); `m` is the running Main.

var m: Main



func _init(main: Main) -> void:
	m = main



## --probe-roster2: the Knight/Berserker/Monk, the swamp/forest/air creeps and the three new
## bosses (mechanics only, no balance).
func _run_roster2_probe() -> void:
	Game.gold = 9000
	var out: Array[String] = []
	var spot := m.castle.global_position + Vector2(0, 280)
	var g := m.probes._instant_guild()
	var dummy := Monster.new().setup("cave_troll", 5, null)
	dummy.position = spot + Vector2(300, 0)
	dummy.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(dummy)
	# Knight charge, berserker rage + undying, monk no-gold + aura.
	var kn := m.kingdom.spawn_hero("knight", g)
	kn.process_mode = Node.PROCESS_MODE_DISABLED
	var base := kn.attack_damage(dummy)
	kn._charge_ready = true
	out.append("knight charge %.0f->%.0f" % [base, kn.attack_damage(dummy)])
	var bz := m.kingdom.spawn_hero("berserker", g)
	bz.process_mode = Node.PROCESS_MODE_DISABLED
	var full := bz.attack_damage(dummy)
	bz.hp = bz.max_hp * 0.2
	out.append("berserker rage %.0f->%.0f retreat_at=%.2f" % [full, bz.attack_damage(dummy), bz.retreat_at])
	bz.features["undying"] = Config.HERO_FEATURES["berserker"][9]
	bz.take_damage(9999.0, dummy)
	out.append("undying hp=%.0f" % bz.hp)
	var monk := m.kingdom.spawn_hero("monk", g)
	monk.global_position = spot
	var gold0 := Game.gold
	monk.reward(20, true)
	out.append("monk reward to treasury +%d (monk gold %d)" % [Game.gold - gold0, int(monk.gold)])
	var hurt := m.kingdom.spawn_hero("warrior", g)
	hurt.global_position = spot + Vector2(20, 0)
	hurt.process_mode = Node.PROCESS_MODE_DISABLED
	hurt.hp = 50.0
	var t0 := Game.elapsed
	while not Game.over and Game.elapsed - t0 < 3.2:
		await m.get_tree().process_frame
	out.append("monk aura warrior 50->%.0f" % hurt.hp)
	# Creep effects on a hero.
	var v := m.kingdom.spawn_hero("warrior", g)
	v.global_position = spot + Vector2(-200, 0)
	v.process_mode = Node.PROCESS_MODE_DISABLED
	v.armor = 5.0
	for kind: String in ["giant_leech", "drowner", "bog_hag", "toad"]:
		var mon := Monster.new().setup(kind, 1, null)
		mon.position = v.global_position + Vector2(60, 0)
		mon.process_mode = Node.PROCESS_MODE_DISABLED
		m.add_child(mon)
		var p0 := v.global_position
		mon.on_hit(v)
		out.append("%s: moved %d px, slowed=%s, dot=%.0f/s, armor %.0f" % [kind, int(p0.distance_to(v.global_position)),
			Game.elapsed < v._slow_until, v._dot_dps if Game.elapsed < v._dot_until else 0.0, v.current_armor()])
		mon.free()
	var hp0 := v.hp
	t0 = Game.elapsed
	while not Game.over and Game.elapsed - t0 < 2.0:
		await m.get_tree().process_frame
	out.append("dot drained %.0f HP in 2 s" % (hp0 - v.hp))
	# Hag mends allies; wyvern shrugs off melee unless it just bit; spirit hides.
	var hag := Monster.new().setup("bog_hag", 1, null)
	hag.position = spot + Vector2(-400, 100)
	m.add_child(hag)
	var wy := Monster.new().setup("wyvern", 1, null)
	wy.position = hag.position + Vector2(40, 0)
	wy.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(wy)
	wy.hp = 100.0
	t0 = Game.elapsed
	while not Game.over and Game.elapsed - t0 < 0.3:
		await m.get_tree().process_frame
	out.append("hag mended wyvern 100->%.0f" % wy.hp)
	var before := wy.hp
	wy.take_damage(20.0, v)
	out.append("wyvern took %.0f of a 20 melee blow (flying)" % (before - wy.hp))
	hag.take_damage(9999.0, null)
	wy.take_damage(9999.0, null)
	var sp := Monster.new().setup("forest_spirit", 1, null)
	sp.position = spot + Vector2(-700, -150)
	sp.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(sp)
	m.kingdom.update_fog()
	var hidden := sp.stealthed
	v.global_position = sp.position + Vector2(40, 0)
	m.kingdom.update_fog()
	out.append("spirit stealthed far=%s near=%s" % [hidden, sp.stealthed])
	sp.take_damage(9999.0, null)
	# Bosses.
	var n0 := m.get_tree().get_nodes_in_group("monsters").size()
	var ab := Monster.new().setup("bone_abbot", 1, null)
	ab.position = spot + Vector2(0, 250)
	ab.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(ab)
	var a0 := ab.hp
	ab.take_damage(100.0, v)
	var phys := a0 - ab.hp
	ab.take_damage(ab.max_hp * 0.6, null)
	out.append("bone abbot: 100 physical -> %.0f, raised %d" % [phys, m.get_tree().get_nodes_in_group("monsters").size() - n0 - 1])
	var bm := Monster.new().setup("bog_mother", 1, null)
	bm.position = spot + Vector2(300, 250)
	bm.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(bm)
	n0 = m.get_tree().get_nodes_in_group("monsters").size()
	bm.take_damage(bm.max_hp * 0.85, null)
	out.append("bog mother spawned %d" % (m.get_tree().get_nodes_in_group("monsters").size() - n0))
	var dr := Monster.new().setup("three_headed_dragon", 28, null)
	dr.position = spot + Vector2(-300, 400)
	dr.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(dr)
	var group: Array[Hero] = []
	for i in 3:
		var h := m.kingdom.spawn_hero("warrior", g)
		h.process_mode = Node.PROCESS_MODE_DISABLED
		h.global_position = dr.global_position + Vector2(60, (i - 1) * 25.0)
		h.max_hp = 99999.0
		h.hp = 99999.0
		group.append(h)
	dr.hit(group[1])
	var burned := 0
	for h in group:
		if h.hp < 99999.0:
			burned += 1
	var dmg0 := dr.damage
	dr.take_damage(dr.max_hp * 0.4, null)
	out.append("dragon L28 hp=%d dmg=%.0f armor=%.0f breath hit %d/3, after a head %.0f" % [int(dr.max_hp), dmg0, dr.armor, burned, dr.damage])
	print("PROBE roster2: " + "; ".join(out))
	print("PROBE capacity: " + ", ".join(["wizard_tower", "guild_knight", "guild_berserker", "monastery", "tavern"].map(
		func(k: String) -> String: return "%s %s" % [k, str(range(1, 5).map(func(l: int) -> int: return int(Config.building_stats(k, l)["hero_capacity"])))])))
	for k: String in ["guild_warrior", "tavern", "guild_ranger", "monastery", "guild_berserker", "guild_knight", "wizard_tower"]:
		print("PROBE guild %s: build %dg, upgrades %s" % [k, int(Config.BUILDINGS[k]["cost"]), str(range(1, 4).map(
			func(l: int) -> String: return "Lv%d %dg/%ds" % [l + 1, Config.upgrade_cost(k, l), int(Config.building_stats(k, l + 1)["upgrade_time"])]))])
	print("PROBE upgrade text: " + Config.describe_upgrade("wizard_tower", 1).replace("\n", " | "))
	m.get_tree().quit()


## --probe-power: power table. Heroes built by the real level-up code; fights are a quick
## simultaneous-damage simulation on their expected numbers (focus fire, extra targets spill
## over, armor and dodge applied), so it shows the Lanchester balance, not AI behaviour.
func _run_power_probe() -> void:
	var classes: Array[String] = ["warrior", "rogue", "ranger", "priestess", "mage", "monk", "knight", "berserker"]
	var dummy := Monster.new().setup("wolf", 1, null)
	dummy.position = Vector2(-90000, -90000)
	dummy.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(dummy)
	print("PROBE power: hero level L vs how many level-1 heroes of its class it beats (and HPxDPS ratio)")
	for cls in classes:
		var one := _power_hero(cls, 1).power_profile(dummy)
		var row: Array[String] = []
		for lvl in [1, 5, 9, 10, 11, 13, 15, 17, 20]:
			var p := _power_hero(cls, lvl).power_profile(dummy)
			row.append("L%d: %d (x%d)" % [lvl, _max_beaten(p, one), int(_pw(p, one) / _pw(one, one))])
		print("  %-9s %s" % [cls, "  ".join(row)])
	print("PROBE power: level-M monster vs level-M warrior (min(M,20)): 1v1 winner + HP left, monsters of level M one hero beats")
	for kind: String in ["wolf", "bandit", "cave_troll", "skeleton", "dire_wolf"]:
		var row: Array[String] = []
		for lvl in [1, 3, 5, 10, 15, 20, 25, 30]:
			var mon := Monster.new().setup(kind, lvl, null)
			var mp := mon.power_profile()
			mon.free()
			var hp := _power_hero("warrior", mini(lvl, 20)).power_profile(dummy)
			var r := _sim(hp, 1, mp, 1)
			row.append("M%d: %s%d%% beats %d" % [lvl, "H" if r[0] > 0 else "M", int(100.0 * (r[0] if r[0] > 0 else r[1])), _max_beaten(hp, mp)])
		print("  %-10s %s" % [kind, "  ".join(row)])
	for lv in [10, 12, 16, 20]:
		var sample := _power_hero("warrior", lv)
		print("PROBE power: warrior L%d HP %d dmg %.0f cd %.2f armor %.1f  next: %s  xp bar %.2f" % [lv, int(sample.max_hp),
			sample.damage, sample.attack_cooldown, sample.armor, sample.next_milestone(), sample.xp_fraction()])
	# A level-20 warrior and mage against swarms of level-1 wolves.
	var wolf := Monster.new().setup("wolf", 1, null).power_profile()
	for cls: String in ["warrior", "mage", "ranger"]:
		var p := _power_hero(cls, 20).power_profile(dummy)
		print("PROBE power: level-20 %s vs level-1 wolves: beats %d (a level-1 wolf lands %.1f per bite)" % [
			cls, _max_beaten(p, wolf, 400), Unit.after_armor(wolf["hit"], p["armor"]) * p["taken"]])
	m.get_tree().quit()


func _power_hero(cls: String, lvl: int) -> Hero:
	var h := Hero.new().setup(cls, m.castle)
	h.position = Vector2(-90000, -90000)
	h.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(h)
	var r: Array = h.def["greed_range"]
	h.greed = (float(r[0]) + float(r[1])) / 2.0
	while h.level < lvl:
		h._level_up()
	h.hp = h.max_hp
	h.queue_free()
	return h


## HP x DPS against `foe` (Lanchester fighting strength).
func _pw(p: Dictionary, foe: Dictionary) -> float:
	var hit_in: float = Unit.after_armor(foe["hit"], p["armor"]) * float(p["taken"])
	var hit_out: float = Unit.after_armor(p["hit"], foe["armor"]) * float(foe["taken"])
	return float(p["hp"]) / maxf(hit_in, 0.01) * hit_out * float(p["rate"])


## The biggest group of `b` the single `a` defeats (up to cap), by doubling + bisection.
func _max_beaten(a: Dictionary, b: Dictionary, cap: int = 120) -> int:
	if _sim(a, 1, b, 1)[0] <= 0.0:
		return 0
	var lo := 1
	var hi := 2
	while hi <= cap and _sim(a, 1, b, hi)[0] > 0.0:
		lo = hi
		hi *= 2
	hi = mini(hi, cap + 1)
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if _sim(a, 1, b, mid)[0] > 0.0:
			lo = mid
		else:
			hi = mid
	return lo


## Simultaneous fight: na units with profile a vs nb with profile b. Each side focuses the first
## living enemy; extra targets (cleave, splash, multishot) hit the next ones. Returns
## [a's HP fraction left (0 = lost), b's HP fraction left].
func _sim(a: Dictionary, na: int, b: Dictionary, nb: int) -> Array:
	var ha: Array[float] = []
	var hb: Array[float] = []
	ha.resize(na)
	ha.fill(float(a["hp"]))
	hb.resize(nb)
	hb.fill(float(b["hp"]))
	var ab: float = Unit.after_armor(a["hit"], b["armor"]) * float(b["taken"]) * float(a["rate"])
	var ba: float = Unit.after_armor(b["hit"], a["armor"]) * float(a["taken"]) * float(b["rate"])
	# Time step: ~300 steps for the slower side to wear the other down.
	var dt := minf(float(a["hp"]) / maxf(ba * nb, 0.001), float(b["hp"]) * nb / maxf(ab * na, 0.001)) / 300.0
	dt = clampf(dt, 0.001, 1.0)
	var alive_a := na
	var alive_b := nb
	for step in 6000:
		if alive_a == 0 or alive_b == 0:
			break
		var da := ab * alive_a * dt
		var db := ba * alive_b * dt
		alive_b = _deal(hb, da, float(a["extra"]) * da)
		alive_a = _deal(ha, db, float(b["extra"]) * db)
	var la := 0.0
	var lb := 0.0
	for x in ha:
		la += maxf(x, 0.0)
	for x in hb:
		lb += maxf(x, 0.0)
	return [la / (float(a["hp"]) * na), lb / (float(b["hp"]) * nb)]


## Main damage to the first living unit, the extra spread over the next three; returns how
## many are still alive.
func _deal(hps: Array[float], main: float, extra: float) -> int:
	var first := -1
	var alive := 0
	var others: Array[int] = []
	for i in hps.size():
		if hps[i] > 0.0:
			if first < 0:
				first = i
			elif others.size() < 3:
				others.append(i)
	if first < 0:
		return 0
	hps[first] -= main
	for i in others:
		hps[i] -= extra / others.size()
	for x in hps:
		if x > 0.0:
			alive += 1
	return alive


## --probe-roster: quick sanity of the new heroes, creeps and boss phases (no balance check).
func _run_roster_probe() -> void:
	Game.gold = 9000
	var out: Array[String] = []
	var spot := m.castle.global_position + Vector2(0, 260)
	var g := m.probes._instant_guild()
	# Priestess heals a hurt warrior.
	var w := m.kingdom.spawn_hero("warrior", g)
	w.global_position = spot
	w.hp = w.max_hp * 0.5
	var p := m.kingdom.spawn_hero("priestess", g)
	p.global_position = spot + Vector2(60, 0)
	var t0 := Game.elapsed
	while not Game.over and Game.elapsed - t0 < 6.0:
		await m.get_tree().process_frame
	out.append("priestess heals=%d warrior %d%%" % [int(Game.stats.get("heals", 0)), int(w.hp / w.max_hp * 100.0)])
	# Mage fire bolt splashes a pack (and magic ignores a physical resistance).
	var mon := m.kingdom.spawn_hero("mage", g)
	mon.global_position = spot + Vector2(-200, 0)
	var pack: Array[Monster] = []
	for i in 3:
		var s := Monster.new().setup("skeleton", 3, null)
		s.position = Game.nearest_open_point(spot + Vector2(-80, 0) + Vector2(i * 10.0, i * 6.0))
		s.process_mode = Node.PROCESS_MODE_DISABLED
		m.add_child(s)
		pack.append(s)
	t0 = Game.elapsed
	while not Game.over and Game.elapsed - t0 < 4.0:
		await m.get_tree().process_frame
	var hurt := 0
	for s in pack:
		if not is_instance_valid(s) or s.hp < s.max_hp:
			hurt += 1
		if is_instance_valid(s):
			s.take_damage(9999.0, null)
	out.append("mage splash hit %d/3" % hurt)
	# Dire wolf buffs wolves; boar charge doubles its first blow; ghoul lifesteal.
	var dummy := Building.new().setup("guild_warrior")
	var wolf := Monster.new().setup("wolf", 1, null)
	wolf.position = spot + Vector2(300, 0)
	m.add_child(wolf)
	var base := wolf.attack_damage(dummy)
	var dire := Monster.new().setup("dire_wolf", 1, null)
	dire.position = spot + Vector2(320, 0)
	m.add_child(dire)
	out.append("pack leader %.1f->%.1f" % [base, wolf.attack_damage(dummy)])
	var boar := Monster.new().setup("wild_boar", 1, null)
	boar.position = spot + Vector2(500, 0)
	boar.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(boar)
	boar._charge_ready = true
	var b1 := boar.attack_damage(dummy)
	out.append("boar charge %.0f then %.0f" % [b1, boar.attack_damage(dummy)])
	boar.free()
	dummy.free()
	var ghoul := Monster.new().setup("ghoul", 1, null)
	ghoul.position = spot + Vector2(400, 40)
	m.add_child(ghoul)
	ghoul.hp = 10.0
	var victim: Hero = m.kingdom.spawn_hero("warrior", g)
	victim.global_position = ghoul.position + Vector2(12, 0)
	ghoul.hit(victim)
	out.append("ghoul lifesteal hp 10->%.1f" % ghoul.hp)
	for e: Entity in [wolf, dire, ghoul]:
		e.take_damage(9999.0, null)
	# Bosses: wolf king summons at 66% / 33%; bandit lord flees at 50% and comes back raiding.
	var before := m.get_tree().get_nodes_in_group("monsters").size()
	var king := Monster.new().setup("wolf_king", 1, null)
	king.position = spot + Vector2(0, 200)
	m.add_child(king)
	king.take_damage(king.max_hp * 0.4, null)
	king.take_damage(king.max_hp * 0.3, null)
	out.append("wolf king summoned %d" % (m.get_tree().get_nodes_in_group("monsters").size() - before - 1))
	var lord := Monster.new().setup("bandit_lord", 1, null)
	lord.position = spot + Vector2(200, 200)
	lord.home = spot + Vector2(260, 200)
	m.add_child(lord)
	lord.take_damage(lord.max_hp * 0.55, null)
	var fled := not lord.is_targetable()
	lord._hidden_until = Game.elapsed + 1.0
	t0 = Game.elapsed
	while not Game.over and Game.elapsed - t0 < 4.0:
		await m.get_tree().process_frame
	out.append("bandit lord fled=%s back raiding=%s" % [fled, lord.raider and lord.is_targetable()])
	print("PROBE roster: " + "; ".join(out) + "  " + Monster.stats_text())
	m.get_tree().quit()
