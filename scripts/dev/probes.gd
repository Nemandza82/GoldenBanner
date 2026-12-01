class_name DevProbes
extends RefCounted
## Command-line test probes (--probe-*, --shot, --select, ...): set up a situation, log what happened, quit.
## Dev only: split out of main.gd (docs/CODE-AUDIT.md D1); `m` is the running Main.

var m: Main



func _init(main: Main) -> void:
	m = main



func _test_hooks(delta: float) -> void:
	# --probe-water: report every unit standing in water off a bridge deck (twice a second).
	if m._probe_water and m._terrain != null:
		m._water_t -= delta
		if m._water_t <= 0.0:
			m._water_t = 0.5
			for g: String in ["heroes", "workers", "monsters", "caravans"]:
				for n in m.get_tree().get_nodes_in_group(g):
					var u := n as Node2D
					var flier := u is Monster and (u as Monster).is_flying()
					if not flier and m._terrain.on_open_water(u.global_position):
						m._water_hits += 1
						if m._water_hits <= 12:
							print("WATER %s %s at %s t=%d" % [g, u.name, u.global_position, int(Game.elapsed)])
			if Game.elapsed >= m._time_limit - 1.0 and m._water_end == INF:
				print("PROBE WATER hits=%d bridges=%d" % [m._water_hits, Game.layout.bridges.size()])
				m._water_end = Game.elapsed
	if m._suspend_at >= 0.0 and Game.elapsed >= m._suspend_at:
		m._suspend_at = -1.0
		m.suspend()
		m.get_tree().quit()
		return
	if m._open_roster and m._shot_path != "" and m._clock >= m._shot_time - 1.0:
		m._open_roster = false
		m.hud.roster.toggle()
	if m._probe_door:
		_run_door_probe(delta)
	if m._probe_orphans:
		m._probe_orphans = false
		_run_orphan_probe()
	if m._probe_flee and m.kingdom.started:
		m._probe_flee = false
		_run_flee_probe()
	if m._enter_dir != "" and m.kingdom.started:
		var d := m._enter_dir
		m._enter_dir = ""
		_run_enter_probe(d)
	if m._probe_elder != "" and m.kingdom.started:
		var ph := m._probe_elder
		m._probe_elder = ""
		_run_elder_probe(ph)
	if m._probe_boss != "" and m.kingdom.started:
		var phase := m._probe_boss
		m._probe_boss = ""
		_run_boss_save_probe(phase)
	if not m._showcase.is_empty() and m.kingdom.started:
		var spot := m.castle.global_position + Vector2(-(m._showcase.size() - 1) * 45.0, 230)
		for i in m._showcase.size():
			var k := m._showcase[i]
			var u: Unit
			if Config.HEROES.has(k):
				u = m.kingdom.spawn_hero(k, m.castle)
			else:
				u = Monster.new().setup(k, 1, null)
				m.add_child(u)
			u.global_position = spot + Vector2(i * 90.0, (i % 2) * 30.0)
			u.facing = Vector2(1, 1).normalized()
			u.process_mode = Node.PROCESS_MODE_DISABLED
		m.kingdom.update_fog()
		for n in m.get_tree().get_nodes_in_group("monsters"):
			(n as Node2D).visible = true
		m.camera.look_at_point(spot + Vector2((m._showcase.size() - 1) * 45.0, -20))
		m._showcase = PackedStringArray()
	if m._probe_names and m.kingdom.started:
		m._probe_names = false
		_run_names_probe()
	if m._probe_caravan != "" and m.kingdom.started:
		var mode := m._probe_caravan
		m._probe_caravan = ""
		_run_caravan_probe(mode)
	if m._probe_scout and m.kingdom.started:
		m._probe_scout = false
		_run_scout_probe()
	if m._probe_lair_state != "" and m.kingdom.started:
		var sel := m._probe_lair_state
		m._probe_lair_state = ""
		_run_lair_state_probe(sel)
	if m._probe_boss_fight != "" and m.kingdom.started:
		var bk := m._probe_boss_fight
		m._probe_boss_fight = ""
		_run_boss_fight_probe(bk)
	if m._probe_coop and m.kingdom.started:
		m._probe_coop = false
		_run_coop_probe()
	if m._probe_monastery and m.kingdom.started:
		m._probe_monastery = false
		Game.gold = 9000
		var mo := Building.new().setup("monastery")
		mo.position = m._free_spot("monastery")
		m.add_child(mo)
		var before := mo.actions()
		var r := m.kingdom.try_action(mo, "recruit_alt", 0)
		var after := mo.actions()
		print("PROBE monastery: before=%s -> %s | order=%s after=%s queue=%s | desc: %s -> %s" % [before, r, m.kingdom.monastery_order,
			after, mo.train_queue, mo.describe().replace("\n", " / ").left(220),
			"PASS" if before.has("recruit_alt") and m.kingdom.monastery_order != "" and not after.has("recruit_alt")
				and mo.train_queue.size() == 1 else "FAIL"])
		m.get_tree().quit()
	if m._wave_timeline and m.kingdom.started:
		m._wave_timeline = false
		for n in m.get_tree().get_nodes_in_group("buildings"):
			(n as Building).max_hp = 1e9
			(n as Building).hp = 1e9
	if m._probe_react and m.kingdom.started:
		m._probe_react = false
		_run_react_probe()
	if m._probe_roster2 and m.kingdom.started:
		m._probe_roster2 = false
		m.power._run_roster2_probe()
	if m._probe_power and m.kingdom.started:
		m._probe_power = false
		m.power._run_power_probe()
	if m._probe_roster and m.kingdom.started:
		m._probe_roster = false
		m.power._run_roster_probe()
	if m._probe_area and m.kingdom.started:
		m._probe_area = false
		_run_area_probe()
	if m._probe_features and m.kingdom.started:
		m._probe_features = false
		_run_feature_probe()
	if m._autoplay and not Game.over:
		m._auto_next -= delta
		if m._auto_next <= 0.0:
			m._auto_next = DevBot.AUTOPLAY_TICK
			m.bot._autoplay_tick()
	# --select=<what>[+inside]: "+inside" waits (past --shot-time) until a hero is inside it.
	var wait_inside := m._select.ends_with("+inside")
	if m._select != "" and m._shot_path != "" and m._clock >= m._shot_time - 0.5:
		var e := _find_for_select(m._select.trim_suffix("+inside"))
		if e != null and (not wait_inside or m.kingdom.heroes_inside(e as Building).size() > 0):
			Game.selected = e
			m.camera.position = e.global_position + Vector2(120, 40)
			m.camera.clamp_to_world()
			m._select = ""
			m._shot_time = m._clock + 0.4
	if m._shot_path != "" and m._clock >= m._shot_time and not (wait_inside and m._select != ""):
		var img := m.get_viewport().get_texture().get_image()
		img.save_png(m._shot_path)
		print("screenshot saved: ", m._shot_path)
		m._shot_path = ""
		m.get_tree().quit()


## Builds a guild, gives it 4 warriors + 2 more (6 heroes of the class), destroys it, rebuilds it:
## the new guild must take 4, the other 2 wait without a guild and recruiting must be blocked.
func _run_orphan_probe() -> void:
	var g1 := _instant_guild()
	var heroes: Array[Hero] = []
	for i in 6:
		var h := m.kingdom.spawn_hero("warrior", g1)
		heroes.append(h)
	g1.take_damage(99999.0, null)
	var orphans_after_loss := m.kingdom.orphans_of("warrior").size()
	var g2 := _instant_guild()
	m.kingdom.on_building_completed(g2)
	var in_new := g2.hero_count()
	var left := m.kingdom.orphans_of("warrior").size()
	var blocked := m.kingdom.action_blocked(g2, "recruit")
	var ok := orphans_after_loss == 6 and in_new == 4 and left == 2 and blocked == "Guild full"
	print("PROBE orphans: orphaned=%d adopted=%d still_homeless=%d recruit=\"%s\" -> %s" % [
		orphans_after_loss, in_new, left, blocked, "PASS" if ok else "FAIL"])
	# Panel: the Cancel Upgrade button must disappear as soon as the upgrade finishes.
	# (Upgrades advance only with workers on site: the probe finishes it the way _process does.)
	Game.selected = g2
	g2.start_upgrade(0)
	await m.get_tree().create_timer(0.15).timeout
	var during := m.hud.panel._buttons.has("cancel_upgrade")
	g2._finish_upgrade()
	await m.get_tree().create_timer(0.3).timeout
	var after := m.hud.panel._buttons.has("cancel_upgrade")
	print("PROBE cancel button: during=%s after=%s level=%d -> %s" % [during, after, g2.level,
		"PASS" if during and not after and g2.level == 2 else "FAIL"])
	m.get_tree().quit()


func _run_flee_probe() -> void:
	# A building under construction east of the castle keeps the workers busy there.
	Game.gold = 5000
	var site_pos := m._free_spot("guild_warrior")
	m.kingdom.try_place_building("guild_warrior", site_pos)
	var saved := 0
	var trials := 6
	for i in trials:
		while m.get_tree().get_nodes_in_group("workers").is_empty():
			await m.get_tree().process_frame
		var w := m.get_tree().get_nodes_in_group("workers")[0] as Worker
		# Wait until it is working on the site.
		var t0 := Game.elapsed
		while not Game.over and is_instance_valid(w) and not w.working and Game.elapsed - t0 < 20.0:
			await m.get_tree().process_frame
		if not is_instance_valid(w):
			continue
		var dir := (w.global_position - m.castle.global_position).normalized()
		var wolf := Monster.new().setup("wolf", 2, null)
		wolf.position = Game.nearest_open_point(w.global_position + dir * 100.0)
		m.add_child(wolf)
		# Workers flee only when hit (user decision; Config.WORKER_FLEE_ON_DAMAGE): the wolf bites first.
		w.take_damage(2.0, wolf)
		t0 = Game.elapsed
		var d0 := int(w.global_position.distance_to(m.castle.entrance()))
		var dmin := d0
		while not Game.over and is_instance_valid(w) and w.is_alive() and not w.sheltered and Game.elapsed - t0 < 15.0:
			dmin = mini(dmin, int(w.global_position.distance_to(m.castle.entrance())))
			await m.get_tree().process_frame
		print("  (bitten %d px from the door, came as close as %d px)" % [d0, dmin])
		var ok := is_instance_valid(w) and w.is_alive() and w.sheltered
		if ok:
			saved += 1
		print("  trial %d: worker %s (alive=%s hp %d, wolf target %s, job=%s, %d px from the castle door)" % [i + 1, "safe in the castle" if ok else "LOST",
			is_instance_valid(w) and w.is_alive(), int(w.hp) if is_instance_valid(w) else 0,
			(wolf.target.name if is_instance_valid(wolf) and is_instance_valid(wolf.target) else "-"), w.status_text() if is_instance_valid(w) else "-",
			int(w.global_position.distance_to(m.castle.entrance())) if is_instance_valid(w) else -1])
		if is_instance_valid(wolf):
			wolf.take_damage(9999.0, null)
		# Let it come back out before the next trial.
		t0 = Game.elapsed
		while not Game.over and is_instance_valid(w) and w.sheltered and Game.elapsed - t0 < 20.0:
			await m.get_tree().process_frame
	print("PROBE worker flee: %d/%d safe -> %s" % [saved, trials, "PASS" if saved >= trials - 1 else "FAIL"])
	m.get_tree().quit()


## Windowed: (1) a worker bitten while heroes crowd the castle door and a wolf stands on it must
## get inside; (2) a hurt warrior must enter the tavern, heal and come out; (3) a hurt warrior
## kept at the tavern door by a wolf (busy with the building) must not idle there past
## ENTER_MAX_WAIT. Saves a screenshot every 0.5 s into dir.
func _run_enter_probe(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Game.gold = 5000
	var results: Array[String] = []
	# --- 1: worker flees into the castle through a crowded, guarded door.
	var site := _instant_guild()
	site.hp = site.max_hp * 0.5  # needs repair: the workers walk over
	var crowd: Array[Hero] = []
	for i in 4:
		var h := m.kingdom.spawn_hero("warrior", site)
		h.global_position = Game.nearest_open_point(m.castle.entrance() + Vector2((i - 1.5) * 14.0, 4.0))
		h.process_mode = Node.PROCESS_MODE_DISABLED  # statues blocking the door
		crowd.append(h)
	while m.get_tree().get_nodes_in_group("workers").is_empty():
		await m.get_tree().process_frame
	var w := m.get_tree().get_nodes_in_group("workers")[0] as Worker
	var t0 := Game.elapsed
	while not Game.over and is_instance_valid(w) and not w.working and Game.elapsed - t0 < 20.0:
		await m.get_tree().process_frame
	var guard := Monster.new().setup("wolf", 1, null)
	guard.position = Game.nearest_open_point(m.castle.entrance() + Vector2(0, 18))
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(guard)
	var wolf := Monster.new().setup("wolf", 2, null)
	var away := (w.global_position - m.castle.global_position).normalized()
	wolf.position = Game.nearest_open_point(w.global_position + away * 40.0)
	m.add_child(wolf)
	w.take_damage(4.0, wolf)
	var ok1: bool = await _record(dir, "1_worker", func() -> bool: return not is_instance_valid(w) or not w.is_alive() or w.sheltered,
		func() -> Vector2: return w.global_position if is_instance_valid(w) else m.castle.global_position, 15.0)
	ok1 = is_instance_valid(w) and w.is_alive() and w.sheltered
	results.append("worker in the castle (crowded, guarded door): %s, hp %d" % [ok1, int(w.hp) if is_instance_valid(w) else 0])
	for e: Node2D in [wolf, guard]:
		if is_instance_valid(e):
			(e as Entity).take_damage(9999.0, null)
	for h in crowd:
		h.queue_free()
	# --- 2: hurt warrior rests in the tavern and comes out.
	var tav := Building.new().setup("tavern")
	tav.position = m._free_spot("tavern")
	m.add_child(tav)
	var hero := m.kingdom.spawn_hero("warrior", site)
	hero.gold = 200
	hero.hp = hero.max_hp * 0.2
	var went_in := [false]
	var ok2: bool = await _record(dir, "2_tavern", func() -> bool:
			if hero.inside != null:
				went_in[0] = true
			return went_in[0] and hero.inside == null,
		func() -> Vector2: return hero.global_position if hero.visible else tav.global_position, 45.0)
	results.append("hero entered the tavern: %s, came out healed: %s (%d%% hp)" % [went_in[0], ok2, int(hero.hp / hero.max_hp * 100.0)])
	# --- 3: a wolf keeps the tavern door busy (attacking the building): no idling at the door.
	var pest := Monster.new().setup("wolf", 3, null)
	pest.position = Game.nearest_open_point(tav.entrance() + Vector2(10, 6))
	pest.process_mode = Node.PROCESS_MODE_DISABLED  # just stands in the doorway
	m.add_child(pest)
	hero.hp = hero.max_hp * 0.5
	hero.rest_until = 1.0
	var idle := [0.0, 0.0]
	var ok3: bool = await _record(dir, "3_blocked", func() -> bool:
			if hero.inside == null and not hero.is_moving and hero.attack_anim_left <= 0.0 and hero.global_position.distance_to(tav.entrance()) < 60.0:
				idle[0] += m.get_process_delta_time()
				idle[1] = maxf(idle[1], idle[0])
			else:
				idle[0] = 0.0
			return hero.inside != null or not is_instance_valid(pest) or not pest.is_alive(),
		func() -> Vector2: return tav.global_position, 20.0)
	ok3 = ok3 and idle[1] < Config.ENTER_MAX_WAIT + 1.5
	results.append("blocked door: hero dealt with it: %s (longest idle %.1f s)" % [ok3, idle[1]])
	var all := ok1 and ok2 and ok3
	print("PROBE enter: " + "; ".join(results) + " -> " + ("PASS" if all else "FAIL"))
	m.get_tree().quit()


## Screenshots every 0.5 s (camera on follow()) until done() or timeout; returns done().
func _record(dir: String, name: String, done: Callable, follow: Callable, timeout: float) -> bool:
	var t0 := Game.elapsed
	var next := 0.0
	var i := 0
	while not Game.over and Game.elapsed - t0 < timeout:
		if done.call():
			m.camera.look_at_point(follow.call())
			await m.get_tree().create_timer(0.3).timeout
			m.get_viewport().get_texture().get_image().save_png("%s/%s_%02d_done.png" % [dir, name, i])
			return true
		if Game.elapsed - t0 >= next:
			next += 0.5
			m.camera.look_at_point(follow.call())
			await RenderingServer.frame_post_draw
			m.get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [dir, name, i])
			i += 1
		await m.get_tree().process_frame
	return false


func _run_area_probe() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--castle-level="):
			m.castle.level = int(a.trim_prefix("--castle-level="))
			m.castle.apply_level()
	var c := m.castle.global_position
	# The zone is the castle's vision circle x BUILD_AREA_OF_VISION (round, like the fog).
	var r := Config.CASTLE_SIGHT * Config.BUILD_AREA_OF_VISION
	var ry := r
	var ok := true
	var lines: Array[String] = []
	for d: Array in [["N", Vector2(0, -ry)], ["S", Vector2(0, ry)], ["E", Vector2(r, 0)], ["W", Vector2(-r, 0)]]:
		var v: Vector2 = d[1]
		var a := m.kingdom.in_build_radius(c + v * 0.97)
		var b := m.kingdom.in_build_radius(c + v * 1.05)
		ok = ok and a and not b
		lines.append("%s inside=%s outside=%s" % [d[0], a, not b])
	# The zone grows around a finished building east of the castle.
	var g := Building.new().setup("guild_warrior")
	g.position = c + Vector2(r - 40.0, 0)
	m.add_child(g)
	# How far the zone now reaches east (it should follow the guild's vision circle).
	var reach_before := r
	var east := r
	while m.kingdom.in_build_radius(c + Vector2(east + 2.0, 0)):
		east += 2.0
	var grows := east > reach_before + 100.0
	ok = ok and grows
	print("PROBE area: %s  east reach %d -> %d px after a guild at %d (vision %d x %.2f = %d) -> %s" % [", ".join(lines),
		int(reach_before), int(east), int(r - 40.0), int(Config.BUILDING_SIGHT), Config.BUILD_AREA_OF_VISION,
		int(Config.BUILDING_SIGHT * Config.BUILD_AREA_OF_VISION), "PASS" if ok else "FAIL"])
	g.take_damage(99999.0, null)
	# Spacing: how close a Warriors' Guild may stand N/S/E/W of the castle (base to base gap).
	var gaps: Array[String] = []
	var spots: Array[Vector2] = []
	for d: Array in [["N", Vector2(0, -1)], ["S", Vector2(0, 1)], ["E", Vector2(1, 0)], ["W", Vector2(-1, 0)]]:
		var dir: Vector2 = d[1]
		var dist := 0.0
		while dist < 600.0 and m.kingdom.placement_error("guild_warrior", c + dir * dist) != "":
			dist += 2.0
		var hc := Building.footprint("castle", Config.max_level("castle"))
		var hg := Building.footprint("guild_warrior", Config.max_level("guild_warrior"))
		var reach := hc.x + hg.x if dir.x != 0.0 else hc.y + hg.y
		gaps.append("%s at %d px (diamond gap %d)" % [d[0], int(dist), int(dist - reach)])
		spots.append(c + dir * dist)
	print("PROBE spacing: " + ", ".join(gaps))
	# Guard tower: shoots at its (longer) range and its sight shows in the fog.
	var tw := Building.new().setup("guard_tower")
	tw.position = c + Vector2(0, -900)
	m.add_child(tw)
	var wolf := Monster.new().setup("wolf", 3, null)
	wolf.position = tw.position + Vector2(225, 0)
	wolf.process_mode = Node.PROCESS_MODE_DISABLED
	m.add_child(wolf)
	var hp0 := wolf.hp
	m.kingdom.update_fog()
	wolf.visible = true
	var seen_far := Game.fog.is_visible(tw.position + Vector2(0, 285))
	var t0 := Game.elapsed
	while not Game.over and Game.elapsed - t0 < 3.0 and is_instance_valid(wolf) and wolf.hp >= hp0:
		await m.get_tree().process_frame
	var hit := not is_instance_valid(wolf) or wolf.hp < hp0
	print("PROBE tower: range %d sight %d, wolf at 225 px hit=%s, fog visible at 285 px=%s, zone covers 250 px=%s | %s -> %s" % [
		int(tw.stats["range"]), int(Config.building_sight(tw)), hit, seen_far,
		m.kingdom.in_build_radius(tw.position + Vector2(250, 0)), tw.describe().replace("\n", " / "),
		"PASS" if hit == (float(tw.stats["range"]) >= 225.0) and seen_far == (Config.building_sight(tw) >= 285.0) else "FAIL"])
	tw.take_damage(99999.0, null)
	if m._shot_path == "":
		m.get_tree().quit()  # (no screenshot wanted: the test suite run)
		return
	for sp: Vector2 in spots:
		var gb := Building.new().setup("guild_warrior")
		gb.position = sp
		m.add_child(gb)
	m.ring.visible = false
	m.camera.look_at_point(c)
	m.ring.set_areas(m.kingdom.build_areas())
	m.ring.visible = true
	m.camera.look_at_point(c + Vector2(r * 0.5, 0))


func _run_feature_probe() -> void:
	# Exclusive: make Tavern and Rangers' Guild rivals for this test, build a Tavern.
	m.kingdom.exclusive_override = {"tavern": ["guild_ranger"], "guild_ranger": ["tavern"]}
	var tav := Building.new().setup("tavern")
	tav.position = m._free_spot("tavern")
	m.add_child(tav)
	var why := m.kingdom.build_blocked("guild_ranger")
	print("PROBE exclusive: guild_ranger -> \"%s\" -> %s" % [why, "PASS" if why.begins_with("Your kingdom") and why.contains("Tavern") else "FAIL"])
	# Workers: a Warriors' Guild must finish faster than one worker alone (its build_time) with
	# every worker on it (Config.WORK_RATE), walking there included.
	Game.gold = 2000
	var alone := float(Config.BUILDINGS["guild_warrior"]["build_time"])
	var start := Game.elapsed
	print("  ", m.kingdom.try_place_building("guild_warrior", m._free_spot("guild_warrior")))
	var g := m._buildings_of("guild_warrior")[0]
	while not Game.over and g.constructing and Game.elapsed - start < alone * 2.0:
		await m.get_tree().process_frame
	var took := Game.elapsed - start
	var workers := m.get_tree().get_nodes_in_group("workers").size()
	print("PROBE workers: count=%d/%d guild built in %.1f s (%.0f s with one worker) -> %s" % [workers, m.kingdom.max_workers(), took,
		alone, "PASS" if workers == m.kingdom.max_workers() and took < alone else "FAIL"])
	m.get_tree().quit()


func _instant_guild() -> Building:
	var b := Building.new().setup("guild_warrior")
	b.position = m._free_spot("guild_warrior")
	m.add_child(b)
	return b


## A hurt hero attacked at the castle door must not flicker in and out: a "flicker" is a door
## transition less than DOOR_FLICKER s (game time) after the previous one (the old bug: in and out
## every few frames). Counted on game time, so the frame step (speed, load) does not change it.
## Also logged, not failed: "re-entries" = back inside within DOOR_REENTER s after coming out (it
## heals, steps out to the wolves waiting at the door, is bitten, goes back; ~every 7 s, the same at
## speed 1 and with a fixed frame step: real behavior, a design question, not frame timing).
const DOOR_FLICKER := 0.5
const DOOR_REENTER := 2.0
var _door_times: Array[float] = []
var _door_inside := false
var _door_t0 := -1.0


func _run_door_probe(_delta: float) -> void:
	if m._probe_t < 0.0:
		m._probe_t = 0.0
		_door_t0 = Game.elapsed
		m._probe_hero = m.kingdom.spawn_hero("warrior", m.castle)
		m._probe_hero.global_position = m.castle.entrance() + Vector2(0, 10)
		m._probe_hero.hp = m._probe_hero.max_hp * 0.2
		for i in 2:
			var w := Monster.new().setup("wolf", 1, null)
			w.position = m.castle.entrance() + Vector2(30 + i * 10, 20)
			m.add_child(w)
		return
	var h := m._probe_hero
	if is_instance_valid(h) and (h.inside != null) != _door_inside:
		_door_inside = h.inside != null
		_door_times.append(Game.elapsed)
	if Game.elapsed - _door_t0 >= 20.0 or Game.over:
		var flickers := 0
		var reentries := 0
		for k in range(1, _door_times.size()):
			var gap := _door_times[k] - _door_times[k - 1]
			if gap < DOOR_FLICKER:
				flickers += 1
			elif gap < DOOR_REENTER and k % 2 == 0:
				reentries += 1
		print("PROBE door: transitions=%d at %s, re-entries within %.0f s=%d, flickers (< %.1f s apart)=%d alive=%s inside=%s -> %s" % [
				_door_times.size(), _door_times.map(func(t: float) -> float: return snappedf(t - _door_t0, 0.1)), DOOR_REENTER, reentries,
				DOOR_FLICKER, flickers,
				is_instance_valid(h) and h.is_alive(), is_instance_valid(h) and h.inside != null,
				"PASS" if is_instance_valid(h) and flickers == 0 else "FAIL"])
		m.get_tree().quit()


func _find_for_select(what: String) -> Entity:
	var groups := {"hero": "heroes", "monster": "monsters", "den": "lairs", "worker": "workers", "caravan": "caravans"}
	if groups.has(what):
		for n in m.get_tree().get_nodes_in_group(groups[what]):
			var e := n as Entity
			if e.is_alive() and m.kingdom.is_shown(e):
				return e
		return null
	for n in m.get_tree().get_nodes_in_group("heroes"):
		if (n as Hero).hero_class == what:
			return n as Entity
	var list := m._buildings_of(what)
	return list[0] if not list.is_empty() else null


## save: wait for the boss, wound it past its first howl, suspend and quit. check (with
## --resume-file): the same boss with the same HP and phase, and no second boss after a while.
func _run_boss_save_probe(phase: String) -> void:
	if phase == "save":
		var t0 := Game.elapsed
		while not Game.over and m.bot._bosses().is_empty() and Game.elapsed - t0 < 200.0:
			await m.get_tree().process_frame
		if m.bot._bosses().is_empty():
			print("PROBE boss save: no boss spawned -> FAIL")
			m.get_tree().quit()
			return
		var b := m.bot._bosses()[0]
		b.take_damage(b.max_hp * 0.4, null)
		await m.get_tree().create_timer(0.5).timeout
		print("PROBE boss before: " + m.bot._boss_line())
		m.suspend()
		m.get_tree().quit()
		return
	print("PROBE boss resumed: " + m.bot._boss_line())
	var start := m.bot._bosses().size()
	var t1 := Game.elapsed
	while not Game.over and Game.elapsed - t1 < 20.0:
		await m.get_tree().process_frame
	var spawned := false
	for n in m.get_tree().get_nodes_in_group("lairs"):
		if (n as Building).boss_spawned:
			spawned = true
	var after := m.bot._bosses()
	var ok := start == 1 and after.size() <= 1 and spawned and (after.is_empty() or after[0]._phases_done == [0])
	print("PROBE boss after 20 s: %s lair_boss_spawned=%s -> %s" % [m.bot._boss_line(), spawned, "PASS" if ok else "FAIL"])
	m.get_tree().quit()


## Named probes run by `--probe=<name>` (DevCli.expand; the old `--probe-elder=<name>` still works).
## Probes with their own flag are listed in DevCli.PROBE_FLAGS. Each prints "PROBE ... -> PASS/FAIL"
## (tools/tests/run_tests.py counts them).
const NAMED := ["elder_save", "elder_check", "save", "check", "audit", "audit_check", "burst", "burst_check",
	"result", "cancel", "cancel_save", "cancel_check", "gear", "fixes", "xl", "hp_cap"]


## --probe=elder_save|elder_check (Thornwood): "save" destroys the bandit lairs, waits for the Elder
## Spirit, wounds it and suspends (--suspend-file); "check" (--resume-file) kills it and waits for victory.
func _run_elder_probe(phase: String) -> void:
	phase = {"elder_save": "save", "elder_check": "check"}.get(phase, phase)
	if not NAMED.has(phase.get_slice(":", 0)):
		print("PROBE unknown probe '%s' (known: %s, %s) -> FAIL" % [phase, ", ".join(NAMED), ", ".join(DevCli.PROBE_FLAGS.keys())])
		m.get_tree().quit()
		return
	if phase == "audit":
		_audit_probe()
		return
	if phase == "audit_check":
		var hs := m.get_tree().get_nodes_in_group("heroes")
		for n in hs:
			var h := n as Hero
			if h.buffs.has("probe"):
				var now := Game.elapsed
				print("PROBE audit hero resumed: buff_left=%.1f service_left=%.1f revive_left=%.1f vanish_ready_left=%.1f -> %s" % [
					float(h.buffs["probe"]["until"]) - now, float(h.service_used.get("probe", 0.0)) - now,
					h.revive_ready_at - now, h._vanish_ready_at - now,
					"PASS" if absf(float(h.buffs["probe"]["until"]) - now - 50.0) < 1.0 and absf(h.revive_ready_at - now - 40.0) < 1.0 else "FAIL"])
		m.get_tree().quit()
		return
	if phase == "burst" or phase == "burst_check":
		# (#22: a lair burst cut by Save & Quit comes out in full after the resume)
		if phase == "burst":
			# A fixed group of 6 (3 batches 1.5 s apart), not the map's wave table: the probe must not
			# depend on how many a lair's row sends (GV's Wolf Den sent 1 after a table change).
			var den := m.get_tree().get_nodes_in_group("lairs")[0] as Building
			m.kingdom._pour_out(den, [["wolf", 6, 1]], "Probe burst: %d monsters from the %s")
			await m.get_tree().create_timer(0.3).timeout
			var queued := 0
			for e: Dictionary in m.kingdom._burst_queue:
				queued += (e["units"] as Array).size()
			print("PROBE burst before save: out=%d queued=%d" % [_burst_count(), queued])
			m.suspend()
		else:
			var q0 := 0
			for e: Dictionary in m.kingdom._burst_queue:
				q0 += (e["units"] as Array).size()
			var out0 := _burst_count()
			await m.get_tree().create_timer(4.0).timeout
			print("PROBE burst resumed: out=%d queued=%d -> after 4 s out=%d queued=%d -> %s" % [out0, q0, _burst_count(),
				m.kingdom._burst_queue.size(), "PASS" if q0 > 0 and _burst_count() == out0 + q0 and m.kingdom._burst_queue.is_empty() else "FAIL"])
		m.get_tree().quit()
		return
	if phase.begins_with("result"):
		# (--probe-elder=result:<file.png>: the result card with the map's strongest hero, here a
		# fallen Lv7 Warrior, next to a living Lv4 Rogue; saved as a screenshot.)
		var k := m.kingdom
		var w := k.spawn_hero("warrior", m.castle)
		var r := k.spawn_hero("rogue", m.castle)
		for i in 6:
			w._level_up()
		for i in 3:
			r._level_up()
		w.kills = 23
		r.kills = 9
		w.hp = 0.0
		w._on_killed(null)
		await m.get_tree().create_timer(0.5).timeout
		var best := k.strongest_hero()
		print("PROBE result strongest: %s" % best)
		k.finish(true)
		await m.get_tree().create_timer(1.5).timeout
		var file := phase.trim_prefix("result").trim_prefix(":")
		if file != "":
			m.get_viewport().get_texture().get_image().save_png(file)
			print("PROBE result shot: " + file)
		print("PROBE result -> %s" % ("PASS" if str(best.get("name", "")) == w.hero_name and bool(best.get("fallen", false)) else "FAIL"))
		m.get_tree().quit()
		return
	if phase == "cancel" or phase == "cancel_save" or phase == "cancel_check":
		await _cancel_probe(phase)
		m.get_tree().quit()
		return
	if phase == "gear":
		await _gear_probe()
		m.get_tree().quit()
		return
	if phase == "hp_cap":
		_hp_cap_probe()
		m.get_tree().quit()
		return
	if phase == "fixes":
		await _fixes_probe()
		m.get_tree().quit()
		return
	if phase == "xl":
		# (random L/XL: the objectives, the boss lairs, and the bosses' kill counting per instance)
		var sc := m.kingdom.scenario
		print("PROBE xl size=%s difficulty=%s summary: %s" % [ZoneGen.size_name(Game.layout.size) if Game.layout != null else "?",
			Session.difficulty(true), sc.summary().replace("
", " / ")])
		var bosses: Array[String] = []
		for n in m.get_tree().get_nodes_in_group("lairs"):
			var b := n as Building
			if str(b.stats.get("boss", "")) != "":
				bosses.append("%s@%s" % [b.stats["boss"], b.kind])
				b.spawn_boss_now()
		print("PROBE xl boss lairs: %s" % [bosses])
		for o: Dictionary in sc.objectives:
			print("PROBE xl objective %s %s targets=%s progress=%s" % [o["id"], o["kind"], o.get("targets", []), sc.progress(o)])
		await m.get_tree().create_timer(1.0).timeout
		var killed := 0
		var progress := {}
		for n in m.get_tree().get_nodes_in_group("monsters"):
			var mo := n as Monster
			if mo.is_boss() and mo.is_alive():
				mo.hp = 0.0
				mo._on_killed(null)
				killed += 1
				for o: Dictionary in sc.objectives:
					if str(o["kind"]) == "kill":
						progress[sc.progress(o)] = true
						print("PROBE xl killed %s -> %s" % [mo.enemy_kind, sc.progress(o)])
		# Every boss lair spawned its boss, and each kill moved the objective on (a new progress text per kill).
		print("PROBE xl: %d boss lairs, %d bosses killed, %d distinct progress steps -> %s" % [bosses.size(), killed, progress.size(),
			"PASS" if not bosses.is_empty() and killed == bosses.size() and (progress.is_empty() or progress.size() == killed) else "FAIL"])
		m.get_tree().quit()
		return
	if phase == "save":
		for n in m.get_tree().get_nodes_in_group("lairs"):
			var b := n as Building
			if str(b.stats.get("tag", "")) in ["bandit_cave", "bandit_camp"]:
				b.take_damage(1e9, null)
		var t0 := Game.elapsed
		while not Game.over and _elder() == null and Game.elapsed - t0 < 30.0:
			await m.get_tree().process_frame
		var e := _elder()
		if e == null:
			print("PROBE elder: no Elder Spirit -> FAIL")
			m.get_tree().quit()
			return
		e.take_damage(e.max_hp * 0.3, null)
		await m.get_tree().create_timer(0.5).timeout
		print("PROBE elder before: %s hp %d/%d scale %.2f objectives: %s" % [e.title(), int(e.hp), int(e.max_hp), e.scale.x,
			m.kingdom.scenario.summary().replace("
", " / ")])
		m.suspend()
		m.get_tree().quit()
		return
	var e2 := _elder()
	if e2 == null:
		print("PROBE elder resumed: Elder Spirit missing -> FAIL")
		m.get_tree().quit()
		return
	print("PROBE elder resumed: %s hp %d/%d scale %.2f objectives: %s" % [e2.title(), int(e2.hp), int(e2.max_hp), e2.scale.x,
		m.kingdom.scenario.summary().replace("
", " / ")])
	e2.hp = 0.0  # (a hidden spirit ignores hits; the probe only checks what its death counts)
	e2._on_killed(null)
	var t1 := Game.elapsed
	while not Game.over and Game.elapsed - t1 < 20.0:
		await m.get_tree().process_frame
	for o: Dictionary in m.kingdom.scenario.objectives:
		print("PROBE elder objective %s state=%s progress=%s" % [o["id"], o["state"], m.kingdom.scenario.progress(o)])
	print("PROBE elder kills=%s destroyed=%d" % [m.kingdom.scenario.kills, m.kingdom.scenario.destroyed.size()])
	print("PROBE elder after kill: over=%s result=%s -> %s" % [Game.over, Game.stats.get("result", "?"), "PASS" if Game.over else "FAIL"])
	m.get_tree().quit()


## BUG-AUDIT checks (Troll Bridge): #5 caravan bounty, #25 orphans, #24 lair door offsets,
## #23 scale_waves; then a hero with buffs/timers is suspended (--suspend-file) for "audit_check".
func _audit_probe() -> void:
	var sc := m.kingdom.scenario
	# #5
	sc._caravan({"routes": ["route_a", "route_b"], "reward": 100})
	var cvs := m.get_tree().get_nodes_in_group("caravans")
	if cvs.is_empty():
		print("PROBE audit #5: no caravan -> FAIL")
	else:
		var cv := cvs[0] as Caravan
		cv.bounty = 120
		var g0 := Game.gold
		cv.hp = 0.0
		cv._on_killed(null)
		print("PROBE audit #5: gold %d -> %d (+%d, want +120) -> %s" % [g0, Game.gold, Game.gold - g0, "PASS" if Game.gold - g0 == 120 else "FAIL"])
	# #25
	var cap0 := m.kingdom.hero_capacity()
	var g := _instant_guild()
	await m.get_tree().process_frame
	var cap1 := m.kingdom.hero_capacity()
	for i in 2:
		m.kingdom.spawn_hero("warrior", g)
	g.take_damage(1e9, null)
	await m.get_tree().process_frame
	var cap2 := m.kingdom.hero_capacity()
	print("PROBE audit #25: capacity base=%d with guild=%d after guild fell (2 orphans)=%d -> %s" % [cap0, cap1, cap2, "PASS" if cap2 == cap0 else "FAIL"])
	# #24
	var offs: Array[String] = []
	for n in m.get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		offs.append("%s %d" % [b.kind, int(b.entrance().distance_to(b.global_position))])
	print("PROBE audit #24: door offset from lair centre (px): %s (clearance %d, tower range %d)" % [offs, int(Config.BUILD_DEN_CLEARANCE), 300])
	# #23
	var w := ZoneGen.scale_waves({"list": [{"wolf_den": [["wolf", 2, 1]], "say": "Howl"}], "after_wake": {"*": [["wolf", 3, 1]]}}, 1.5, 1)
	print("PROBE audit #23: %s" % [w])
	# hero save fields
	var h := m.kingdom.spawn_hero("warrior", m.castle)
	h.buffs["probe"] = {"until": Game.elapsed + 50.0, "dmg": 1.2}
	h.service_used["probe"] = Game.elapsed - 5.0
	h.revive_ready_at = Game.elapsed + 40.0
	h._vanish_ready_at = Game.elapsed + 12.0
	await m.get_tree().create_timer(0.2).timeout
	m.suspend()
	m.get_tree().quit()


## Checks for the open BUG-AUDIT items (any map; each part runs where it applies).
func _fixes_probe() -> void:
	var k := m.kingdom
	for n in m.get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	# wave_from("all") leaves sleeping and sealed lairs out.
	var serial := k._wave_serial
	k.wave_from("all")
	var quiet: Array[String] = []
	var senders := 0
	for p0: Dictionary in k._pending_packs:
		if int(p0.get("wave", -2)) == serial + 1:
			senders += 1
			if (p0["den"] as Building).lair_state != "awake":
				quiet.append((p0["den"] as Building).display_name())
	for b: Building in k.wave_lairs():
		if b.lair_state != "awake":
			quiet.append(b.display_name())
	var sleeping := 0
	for n in m.get_tree().get_nodes_in_group("lairs"):
		if (n as Building).lair_state != "awake":
			sleeping += 1
	print("PROBE fixes wave_from(all): %d delayed groups, %d lairs asleep/sealed on the map, asleep in the wave: %s -> %s" % [
		senders, sleeping, quiet, "PASS" if quiet.is_empty() else "FAIL"])
	# A group of the timed wave whose lair falls before it sets out is not counted.
	k._pending_packs.clear()
	k.raids_paused_until = -1.0
	k._next_raid = Game.elapsed
	var tw := Game.elapsed
	while not Game.over and k._timed_serial < 0 and Game.elapsed - tw < 30.0:
		await m.get_tree().process_frame
	if k._pending_packs.is_empty():
		print("PROBE fixes dropped group: no delayed group on this map (skip)")
	else:
		var p: Dictionary = k._pending_packs[0]
		var before := k.last_wave_size
		var n_drop := (p["units"] as Array).size()
		var sides0 := k._sides_text()
		(p["den"] as Building).take_damage(1e12, null)
		var t0 := Game.elapsed
		while not Game.over and k._pending_packs.has(p) and Game.elapsed - t0 < 200.0:
			await m.get_tree().process_frame
		print("PROBE fixes dropped group: wave %d -> %d (dropped %d) sides '%s' -> '%s' -> %s" % [before, k.last_wave_size, n_drop,
			sides0, k._sides_text(), "PASS" if k.last_wave_size == before - n_drop else "FAIL"])
	# Rally: gate guards stay at their camp.
	var guards: Array[Monster] = []
	var homes: Array[Vector2] = []
	var kinds := {}
	for n in m.get_tree().get_nodes_in_group("monsters"):
		var mo := n as Monster
		if mo.camp >= 0:
			guards.append(mo)
			homes.append(mo.home)
			kinds[mo.enemy_kind] = true
	if guards.is_empty():
		print("PROBE fixes rally: no gate guards on this map (skip)")
	else:
		k.scenario._act({"rally": {"kinds": kinds.keys(), "to": "castle"}}, "probe")
		var moved := 0
		for i in guards.size():
			if is_instance_valid(guards[i]) and (guards[i].home != homes[i] or guards[i].guardian):
				moved += 1
		print("PROBE fixes rally: %d gate guards, %d left their camp -> %s" % [guards.size(), moved, "PASS" if moved == 0 else "FAIL"])
	# An explore flag nobody can reach is refused.
	var spot := Vector2.INF
	var r := Game.world_rect.grow(-40.0)
	# (Coarse samples: every reachability check is a full path search.)
	for y in range(int(r.position.y), int(r.end.y), 192):
		for x in range(int(r.position.x), int(r.end.x), 192):
			var p2 := Vector2(x, y)
			if Game.is_open(Game.cell_of(p2)) and not Game.is_reachable(m.castle.entrance(), p2):
				spot = p2
				break
		if spot != Vector2.INF:
			break
	Game.gold = 9000
	var walled: Array[Vector2i] = []
	if spot == Vector2.INF:
		# None on this map (the nav is one piece): wall in a spot 600 px from the castle.
		spot = Game.nearest_open_point(m.castle.entrance() + Vector2(600, 0))
		var c := Game.cell_of(spot)
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var cc := c + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == 3 and Game.is_open(cc):
					Game.nav.set_point_solid(cc, true)
					walled.append(cc)
		print("PROBE fixes flag: walled in %s (%d cells)" % [spot, walled.size()])
	if spot == Vector2.INF:
		print("PROBE fixes flag: no unreachable open spot on this map (skip)")
	else:
		var g0 := Game.gold
		var res := k.try_place_flag(spot)
		print("PROBE fixes flag at %s: '%s' gold %d -> %d -> %s" % [spot, res, g0, Game.gold, "PASS" if Game.gold == g0 else "FAIL"])
	for cc in walled:
		Game.nav.set_point_solid(cc, false)
	# A party never gathers against a foe that attacks the town.
	var h := k.spawn_hero("warrior", m.castle)
	var far := Monster.new().setup("wolf", 1, null)
	far.position = m.castle.global_position + Vector2(3000, 0)
	m.add_child(far)
	var a1 := h._threatens_town(far)
	far.raider = true
	var a2 := h._threatens_town(far)
	far.raider = false
	far.global_position = m.castle.global_position + Vector2(200, 0)
	var a3 := h._threatens_town(far)
	print("PROBE fixes town threat: far guard=%s far raider=%s near the castle=%s -> %s" % [a1, a2, a3,
		"PASS" if not a1 and a2 and a3 else "FAIL"])
	var ok_spot := m.castle.entrance() + Vector2(0, 200)
	print("PROBE fixes flag near the castle: '%s'" % k.try_place_flag(Game.nearest_open_point(ok_spot)))


## Class gear: a Lv3 Blacksmith; the Priestess heals a wounded Warrior first, then shops with her
## own gold (holy staff: heals more); the Monk gets its gear free.
func _gear_probe() -> void:
	var k := m.kingdom
	for n in m.get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	k.raids_paused_until = INF
	var smith := Building.new().setup("blacksmith")
	smith.position = m._free_spot("blacksmith")
	m.add_child(smith)
	smith.constructing = false
	while smith.level < 3:
		smith.level += 1
	smith.stats = Config.building_stats("blacksmith", 3)
	smith.stats["gear_tier"] = 3
	var warrior := k.spawn_hero("warrior", m.castle)
	var pri := k.spawn_hero("priestess", m.castle)
	var monk := k.spawn_hero("monk", m.castle)
	for h: Hero in [warrior, pri, monk]:
		while h.level < 6:
			h._level_up()
	warrior.hp = warrior.max_hp * 0.9  # (a patient for her: below 95%, above the 85% rest line)
	warrior.gold = 0
	pri.gold = 400
	Game.gold = 500
	var heal0 := pri.gear_heal_mult()
	var healed_at := -1.0
	var shop_at := -1.0
	var t0 := Game.elapsed
	while not Game.over and Game.elapsed - t0 < 90.0:
		if healed_at < 0.0 and warrior.hp >= warrior.max_hp * 0.99:
			healed_at = Game.elapsed - t0
		if shop_at < 0.0 and int(pri.gear["weapon"]) > 0:
			shop_at = Game.elapsed - t0
		await m.get_tree().process_frame
	print("PROBE gear priestess: warrior healed at %.0f s, first item at %.0f s, gear %s, gold 400 -> %d, heal x%.2f -> x%.2f | %s" % [
		healed_at, shop_at, pri.gear, int(pri.gold), heal0, pri.gear_heal_mult(), pri.gear_text().replace("\n", " / ")])
	print("PROBE gear monk: gear %s, treasury 500 -> %d (free gear: income only) | %s" % [monk.gear, Game.gold, monk.gear_text().replace("\n", " / ")])
	print("PROBE gear warrior: %s" % warrior.gear_text().replace("\n", " / "))
	print("PROBE gear bought=%s -> %s" % [Game.stats.get("gear_bought", {}),
		"PASS" if int(pri.gear["weapon"]) > 0 and int(monk.gear["weapon"]) + int(monk.gear["armor"]) > 0 and healed_at >= 0.0 and (shop_at < 0.0 or shop_at >= healed_at) else "FAIL"])


## HP never above max (the "268 / 267" bug): every hero class, at full and at hurt HP, puts on
## every armor tier its class has, interleaved with level-ups (6); after each step hp <= max_hp and
## Entity.hp_text() never shows current > max.
func _hp_cap_probe() -> void:
	var bad: Array[String] = []
	var steps := [0]  # (a lambda changes it: arrays are shared, ints are copied)
	for cls: String in Config.HEROES:
		for start: float in [1.0, 0.37]:
			var h := m.kingdom.spawn_hero(cls, m.castle)
			h.process_mode = Node.PROCESS_MODE_DISABLED
			h.hp = h.max_hp * start
			var check := func(what: String) -> void:
				steps[0] += 1
				var parts := h.hp_text().split(" / ")
				if h.hp > h.max_hp + 0.001 or int(parts[0]) > int(parts[1]):
					bad.append("%s %s (from %d%%): hp %.2f / max %.2f, text '%s'" % [cls, what, int(start * 100), h.hp, h.max_hp, h.hp_text()])
			var tier := 0
			for i in 6:
				var item := Config.gear_item(cls, "armor", tier + 1)
				if not item.is_empty():
					h.equip("armor", item)
					tier += 1
					check.call("armor T%d" % tier)
				h._level_up()
				check.call("level %d" % h.level)
			# Armor tiers left over (if a class has more than 6).
			while not Config.gear_item(cls, "armor", tier + 1).is_empty():
				h.equip("armor", Config.gear_item(cls, "armor", tier + 1))
				tier += 1
				check.call("armor T%d" % tier)
			h.queue_free()
	for b in bad.slice(0, 8):
		print("  " + b)
	print("PROBE hp_cap: %d classes, %d checks, %d over max -> %s" % [Config.HEROES.size(), steps[0], bad.size(), "PASS" if bad.is_empty() and steps[0] > 0 else "FAIL"])


## Construction / upgrade cancel: refund, the spot buildable again, nav cells free, nothing
## left in any group. "cancel_save" places a site and suspends; "cancel_check" resumes and cancels.
func _cancel_probe(phase: String) -> void:
	var k := m.kingdom
	Game.gold = 2000
	if phase == "cancel_check":
		var site: Building = null
		for n in m.get_tree().get_nodes_in_group("buildings"):
			if (n as Building).constructing:
				site = n as Building
		if site == null:
			print("PROBE cancel resumed: no site under construction -> FAIL")
			return
		var g1 := Game.gold
		var paid := site.build_paid
		var r1 := k.try_action(site, "cancel_build", 0)
		await m.get_tree().process_frame
		print("PROBE cancel resumed: %s paid=%d '%s' gold +%d -> %s" % [site.kind, paid, r1, Game.gold - g1,
			"PASS" if paid > 0 and Game.gold - g1 == int(paid * Config.BUILD_CANCEL_REFUND) else "FAIL"])
		return
	var kind := "tavern"
	var spot := m._free_spot(kind)
	var g0 := Game.gold
	var res := k.try_place_building(kind, spot)
	var site2: Building = null
	for n in m.get_tree().get_nodes_in_group("buildings"):
		if (n as Building).kind == kind and (n as Building).constructing:
			site2 = n as Building
	var cost := g0 - Game.gold
	print("PROBE cancel place: '%s' cost %d, buildable there now: '%s'" % [res, cost, k.placement_error(kind, spot)])
	if phase == "cancel_save":
		await m.get_tree().create_timer(2.0).timeout
		m.suspend()
		return
	await m.get_tree().create_timer(3.0).timeout  # workers on it
	var actions := site2.actions()
	var g1 := Game.gold
	var r := k.try_action(site2, "cancel_build", 0)
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	var refund := Game.gold - g1
	var again := k.placement_error(kind, spot)
	var nav_open := Game.is_open(Game.cell_of(spot))
	var left := k.count_of(kind)
	var workers_on := 0
	for n in m.get_tree().get_nodes_in_group("workers"):
		if (n as Worker).site == site2:
			workers_on += 1
	print("PROBE cancel build: actions=%s '%s' refund %d of %d, buildable again '%s', nav open=%s, count=%d, workers on it=%d -> %s" % [
		actions, r, refund, cost, again, nav_open, left, workers_on,
		"PASS" if refund == int(cost * Config.BUILD_CANCEL_REFUND) and again == "" and nav_open and left == 0 and actions.has("cancel_build") else "FAIL"])
	# Upgrade cancel keeps the level; the castle offers no construction cancel.
	var g := _instant_guild()
	k.on_building_completed(g)
	var lvl := g.level
	g.start_upgrade(200)  # (a paid upgrade; on GV a guild upgrade needs castle Lv2)
	var up := "upgrade started (200g)"
	var g2 := Game.gold
	var expect := k.cancel_refund(g)
	var r2 := k.try_action(g, "cancel_upgrade", 0)
	print("PROBE cancel upgrade: '%s' then '%s' +%d (expected %d), level %d -> %d, castle actions=%s -> %s" % [up, r2, Game.gold - g2,
		expect, lvl, g.level, m.castle.actions(), "PASS" if Game.gold - g2 == expect and expect > 0 and g.level == lvl
		and not g.upgrading and not m.castle.actions().has("cancel_build") else "FAIL"])


func _burst_count() -> int:
	var c := 0
	for n in m.get_tree().get_nodes_in_group("monsters"):
		if (n as Monster).has_meta("burst"):
			c += 1
	return c


func _elder() -> Monster:
	for n in m.get_tree().get_nodes_in_group("monsters"):
		if str((n as Monster).get_meta("unit_id", "")) == "elder_spirit" and (n as Monster).is_alive():
			return n as Monster
	return null


## --probe-caravan[=save|check]: Troll Bridge caravans on both routes with a guard bounty and
## escorting heroes (no waves). "save" suspends mid-route (--suspend-file), "check" (with
## --resume-file) verifies the caravan continues and arrives.
func _run_scout_probe() -> void:
	for n in m.get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var g := _instant_guild()
	var team: Array[Hero] = []
	for i in 2:
		team.append(m.kingdom.spawn_hero("ranger", g))
	var deaths := 0
	var t0 := Game.elapsed
	var next_log := t0 + 60.0
	while not Game.over and Game.elapsed - t0 < 600.0:
		if Game.elapsed >= next_log:
			next_log += 60.0
			var parts: Array[String] = []
			for h in team:
				parts.append("%s Lv%d %s %d cells %.0f xp hp %d%%" % [h.hero_name, h.level, Hero.STATE_LABEL[h.state], h.scout_cells,
					h.scout_cells * Config.SCOUT_XP_PER_CELL, int(100.0 * h.hp / h.max_hp)] if is_instance_valid(h) and h.is_alive() else "dead")
			print("PROBE scout t=%d: %s" % [int(Game.elapsed - t0), "; ".join(parts)])
		await m.get_tree().process_frame
	deaths = int(Game.stats["hero_deaths"])
	print("PROBE scout result: deaths=%d killers=%s map explored %.0f%%" % [deaths, Game.stats.get("hero_killers", {}), 100.0 * _explored_frac()])
	m.get_tree().quit()


func _explored_frac() -> float:
	var n := 0
	for b in Game.fog.explored:
		n += b
	return float(n) / maxf(1.0, Game.fog.explored.size())


## --probe-worktime: real seconds to build / upgrade every building with 1 and 2 workers on site
## (time / Config.WORK_RATE sum, as Building._process advances it).
func _probe_worktime() -> void:
	var r1 := float(Config.WORK_RATE[0])
	var r2 := r1 + float(Config.WORK_RATE[1])
	for kind: String in Config.BUILDINGS:
		var b: Dictionary = Config.BUILDINGS[kind]
		var parts: Array[String] = []
		if float(b.get("build_time", 0.0)) > 0.0:
			parts.append("build %.1f/%.1f" % [float(b["build_time"]) / r1, float(b["build_time"]) / r2])
		for l in range(2, Config.max_level(kind) + 1):
			var ut := float(Config.building_stats(kind, l).get("upgrade_time", 0.0))
			if ut > 0.0:
				parts.append("Lv%d %.1f/%.1f" % [l, ut / r1, ut / r2])
		print("WORKTIME %s: %s" % [kind, ", ".join(parts)])


## --probe-boss=<kind>: the party the boss is balanced for (ENEMIES "campaign_party" [heroes,
## level]: Warrior, Ranger, Priestess, Warrior, Mage, Knight, Rogue in that order) fights it next
## to the town (the town can't fall, no waves); logs the fight length, the boss HP left, deaths
## and how many it summoned. Report only (fixed numbers, no tuning).
func _run_boss_fight_probe(kind: String) -> void:
	m.kingdom.raids_paused_until = INF
	for n in m.get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var d: Dictionary = Config.ENEMIES[kind]
	var party: Array = d.get("campaign_party", [4, 5])
	var at := Game.nearest_open_point(m.castle.global_position + Vector2(520, 0))
	var boss := Monster.new().setup(kind, 1, null)
	boss.position = at
	m.add_child(boss)
	var g := _instant_guild()
	var classes := ["warrior", "ranger", "priestess", "warrior", "mage", "knight", "rogue"]
	var team: Array[Hero] = []
	for i in int(party[0]):
		var h := m.kingdom.spawn_hero(classes[i % classes.size()], g)
		while h.level < int(party[1]):
			h._level_up()
		h.global_position = Game.nearest_open_point(at + Vector2(-140 - (i % 3) * 30, (i / 3) * 40 - 40))
		team.append(h)
	boss.bounty = 300
	var t0 := Game.elapsed
	var summons := 0
	while not Game.over and Game.elapsed - t0 < 300.0 and is_instance_valid(boss) and boss.is_alive():
		var alive := 0
		for h in team:
			if is_instance_valid(h) and h.is_alive():
				alive += 1
		if alive == 0:
			break
		await m.get_tree().process_frame
	for n in m.get_tree().get_nodes_in_group("monsters"):
		if (n as Monster).has_meta("summoner"):
			summons += 1
	var dead := 0
	for h in team:
		if not is_instance_valid(h) or not h.is_alive():
			dead += 1
	var left := boss.hp if is_instance_valid(boss) and boss.is_alive() else 0.0
	print("PROBE boss %s: party %dx Lv%d, %s after %.0f s, boss HP left %d/%d, heroes dead %d, summons alive %d" % [kind,
		int(party[0]), int(party[1]), "killed" if left <= 0.0 else "NOT killed", Game.elapsed - t0, int(left), int(d["max_hp"]), dead, summons])
	m.get_tree().quit()


## --probe-lair-state=<sel>: three Lv4 heroes next to the lair `sel` names and a bounty on it; logs
## every 2 s the lair's state / HP and each hero's state, target, distance and attack animation
## (a hero must never stand at a target it does not hit). Then a direct hit (take_damage).
func _run_lair_state_probe(sel: String) -> void:
	m.kingdom.raids_paused_until = INF
	for n in m.get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var lairs := LairSelector.lairs(sel, m.get_tree())
	if lairs.is_empty():
		print("PROBE lair-state: no lair %s" % sel)
		m.get_tree().quit()
		return
	var lair := lairs[0]
	lair.discovered = true
	print("PROBE lair-state %s: start state=%s hp=%d targetable=%s" % [sel, lair.lair_state, int(lair.hp), lair.is_targetable()])
	var g := _instant_guild()
	var team: Array[Hero] = []
	for cls: String in ["warrior", "ranger", "warrior"]:
		var h := m.kingdom.spawn_hero(cls, g)
		while h.level < 4:
			h._level_up()
		h.global_position = Game.nearest_open_point(lair.door() + Vector2(-90 - team.size() * 30, 30))
		team.append(h)
	var r := m.kingdom.try_action(lair, "bounty", 200)
	print("PROBE lair-state: bounty -> %s (bounty now %d)" % [r, lair.bounty])
	var t0 := Game.elapsed
	var next := t0
	var idle_at_target := 0
	# Per hero: since when its target is the lair AND it is within its attack range (game time);
	# idle = 3+ s like that with no hit of its own on the lair since then (game time, not frames).
	var since := {}
	var idle_heroes := {}
	while not Game.over and Game.elapsed - t0 < 40.0 and lair.is_alive():
		for h in team:
			if not (is_instance_valid(h) and h.is_alive()):
				continue
			var id := h.get_instance_id()
			if h.target != lair or h.gap_to(lair) > h.attack_range + 8.0:
				since.erase(id)
				continue
			if not since.has(id):
				since[id] = Game.elapsed
			var rec: Array = lair.hits.get(id, [0.0, -100.0])
			var last := maxf(float(rec[1]), float(since[id]))
			if Game.elapsed - last > 3.0 and not idle_heroes.has(id):
				idle_heroes[id] = true
				idle_at_target += 1
				print("PROBE lair-state: %s at the lair in range %.0f s without a hit (gap %d, range %d)" % [h.hero_class,
					Game.elapsed - last, int(h.gap_to(lair)), int(h.attack_range)])
		if Game.elapsed >= next:
			next += 2.0
			var parts: Array[String] = []
			for h in team:
				parts.append("%s %s tgt=%s gap=%d anim=%.1f" % [h.hero_class, Hero.STATE_LABEL[h.state],
					"lair" if h.target == lair else ("-" if not is_instance_valid(h.target) else h.target.get_class()), int(h.gap_to(lair)), h.attack_anim_left])
			print("PROBE lair-state t=%d: state=%s hp=%d label=%s | %s" % [int(Game.elapsed - t0), lair.lair_state, int(lair.hp),
				lair._state_label.visible if lair._state_label != null else false, "; ".join(parts)])
		await m.get_tree().process_frame
	var hp_left := lair.hp if lair.is_alive() else 0.0
	print("PROBE lair-state: heroes idle at the lair (in range, 3+ s, no hit) = %d, lair hp %d/%d" % [idle_at_target, int(hp_left), int(lair.max_hp)])
	var hit_ok := true
	if lair.is_alive():
		var before := lair.hp
		lair.take_damage(10.0, team[0])
		hit_ok = lair.hp < before or lair.lair_state == "sealed"
		print("PROBE lair-state direct hit: hp %d -> %d, state=%s" % [int(before), int(lair.hp), lair.lair_state])
	print("PROBE lair-state: heroes hit the lair (never idle at it) -> %s" % ["PASS" if idle_at_target == 0 and hit_ok else "FAIL"])
	m.get_tree().quit()


func _run_coop_probe() -> void:
	Game.gold = 9000
	m.kingdom.raids_paused_until = INF
	for n in m.get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var far: Building = null
	for n in m.get_tree().get_nodes_in_group("lairs"):
		var b := n as Building
		if b.lair_state != "sealed" and (far == null or b.global_position.distance_to(m.castle.global_position) > far.global_position.distance_to(m.castle.global_position)):
			far = b
	var g := _instant_guild()
	var team: Array[Hero] = []
	for cls: String in ["ranger", "rogue", "priestess", "warrior"]:
		var h := m.kingdom.spawn_hero(cls, g)
		while h.level < 5:
			h._level_up()
		h.gold = 0
		team.append(h)
	far.discovered = true
	Game.fog.reveal(far.global_position, 300.0)
	m.kingdom.try_action(far, "bounty", 400)
	print("PROBE coop: lair %s at %d px" % [far.display_name(), int(far.global_position.distance_to(m.castle.global_position))])
	var arrived := {}
	var heals := {}
	var t0 := Game.elapsed
	var next_log := t0
	while not Game.over and Game.elapsed - t0 < 400.0 and is_instance_valid(far) and far.is_alive():
		for h in team:
			if is_instance_valid(h) and not arrived.has(h.hero_class) and h.global_position.distance_to(far.global_position) < 300.0:
				arrived[h.hero_class] = Game.elapsed - t0
				if h.hero_class == "warrior":
					h.hp = h.max_hp * 0.5  # a wounded tank: whom does the priestess heal?
		if Game.elapsed >= next_log:
			next_log += 10.0
			var parts: Array[String] = []
			for h in team:
				if is_instance_valid(h):
					parts.append("%s %d px %s%s" % [h.hero_class, int(h.global_position.distance_to(far.global_position)), Hero.STATE_LABEL[h.state],
						" (gather)" if h._gather_t == far and not h._gather_free and h._gather_since >= 0.0 else ""])
			print("PROBE coop t=%d: %s" % [int(Game.elapsed - t0), ", ".join(parts)])
		await m.get_tree().process_frame
	var pr := team[2]
	if is_instance_valid(pr):
		for e: Array in pr.heal_log:
			var who := instance_from_id(int(e[2]))
			if who is Hero:
				var on := (who as Hero).goal == far
				heals["mates" if on else "others"] = float(heals.get("mates" if on else "others", 0.0)) + float(e[1])
	var times: Array = arrived.values()
	var spread: float = (float(times.max()) - float(times.min())) if times.size() > 1 else -1.0
	print("PROBE coop result: arrival order %s, spread %.0f s, lair %s, priestess healed %s" % [arrived, spread,
		"destroyed" if not (is_instance_valid(far) and far.is_alive()) else "standing", heals])
	m.get_tree().quit()


func _run_caravan_probe(mode: String) -> void:
	Game.gold = 9000
	m.kingdom.raids_paused_until = INF
	for n in m.get_tree().get_nodes_in_group("buildings"):
		(n as Building).max_hp = 1e9
		(n as Building).hp = 1e9
	var scen := m.kingdom.scenario
	if mode == "check":
		var cs := m.get_tree().get_nodes_in_group("caravans")
		print("PROBE caravan resumed: caravans=%d stats=%s" % [cs.size(), scen.caravan_stats])
		var t1 := Game.elapsed
		while not Game.over and Game.elapsed - t1 < 400.0 and int(scen.caravan_stats["arrived"]) + int(scen.caravan_stats["lost"]) < 1:
			await m.get_tree().process_frame
		print("PROBE caravan after resume: %s -> %s" % [scen.caravan_stats, "PASS" if int(scen.caravan_stats["arrived"]) >= 1 else "FAIL"])
		m.get_tree().quit()
		return
	if mode == "lose":
		# Two caravans fall one after the other: the map must go on after the first (max_lost 1).
		for i in 2:
			scen._act({"caravan": {"routes": ["route_a"], "reward": 100, "id": "lose_%d" % i}}, "probe")
			var cv := m.get_tree().get_nodes_in_group("caravans").back() as Caravan
			cv.take_damage(1e9, null)
			var t := Game.elapsed
			while Game.elapsed - t < 2.0 and not Game.over:  # (game time stops when the map is lost)
				await m.get_tree().process_frame
			print("PROBE caravan lose %d: stats=%s over=%s" % [i + 1, scen.caravan_stats, Game.over])
			if i == 0:
				print("PROBE caravan lose: the map goes on after the first loss -> %s" % ["FAIL" if Game.over else "PASS"])
		m.get_tree().quit()
		return
	var g := _instant_guild()
	for i in 4:
		var h := m.kingdom.spawn_hero("warrior", g)
		h.global_position = Game.nearest_open_point(scen.marker_pos("caravan_in") + Vector2(-80 - i * 20, 30))
		while h.level < 6:
			h._level_up()
	for route: String in ["route_a", "route_b"]:
		var before: int = int(scen.caravan_stats["arrived"]) + int(scen.caravan_stats["lost"])
		var t0 := Game.elapsed
		scen._act({"caravan": {"routes": [route], "reward": 100, "kingdom_gold": 300, "id": "probe_" + route}}, "probe")
		var cv := m.get_tree().get_nodes_in_group("caravans").back() as Caravan
		m.kingdom.try_action(cv, "bounty", 200)
		# The escort starts near the caravan (as heroes sent ahead would); the ambush comes later.
		var k := 0
		for h in m.get_tree().get_nodes_in_group("heroes"):
			(h as Hero).global_position = Game.nearest_open_point(cv.global_position + Vector2(-60 - k * 20, 30))
			k += 1
		var ambush_at := Game.elapsed + 40.0
		var ambushed := false
		var waited := -1.0
		var max_guards := 0
		while not Game.over and Game.elapsed - t0 < 500.0 and int(scen.caravan_stats["arrived"]) + int(scen.caravan_stats["lost"]) == before:
			if not ambushed and Game.elapsed >= ambush_at:
				ambushed = true
				scen._act({"spawn": {"kind": "bandit", "count": 3, "level": 2, "at": "ambush_a" if route == "route_a" else "ambush_b", "behavior": "hunt:caravan"}}, "probe")
			if is_instance_valid(cv):
				if waited < 0.0 and cv._waited < 0.0:
					waited = Game.elapsed - t0
				max_guards = maxi(max_guards, cv.guards_now().size())
				if mode == "save" and cv._next >= 3:
					print("PROBE caravan saving mid-route (point %d/%d)" % [cv._next, cv.route.size()])
					m.suspend()
					m.get_tree().quit()
					return
			await m.get_tree().process_frame
		print("PROBE caravan %s: %s after %.0f s (waited %.0f s for a guard, up to %d guards, %d route points)" % [route,
			"ARRIVED" if int(scen.caravan_stats["arrived"]) > 0 and int(scen.caravan_stats["lost"]) == 0 else str(scen.caravan_stats),
			Game.elapsed - t0, waited, max_guards, cv.route.size() if is_instance_valid(cv) else -1])
	print("PROBE caravan: %s -> %s" % [scen.caravan_stats, "PASS" if int(scen.caravan_stats["arrived"]) == 2 else "FAIL"])
	m.get_tree().quit()


## --probe-react: heroes still react at once when hit (cadence interrupts): a warrior walking to
## a far explore flag is bitten from behind; how long until it turns on the biter?
func _run_react_probe() -> void:
	Game.gold = 5000
	var g := _instant_guild()
	var times: Array[float] = []
	for i in 5:
		var h := m.kingdom.spawn_hero("warrior", g)
		h.global_position = Game.nearest_open_point(m.castle.global_position + Vector2(-200 + i * 100, 260))
		var flag := ExploreFlag.new()
		flag.position = Game.nearest_open_point(m.castle.global_position + Vector2(-200 + i * 100, 700))
		flag.bounty = 100
		m.add_child(flag)
		var t0 := Game.elapsed
		while not Game.over and Game.elapsed - t0 < 2.0:
			await m.get_tree().process_frame
		var wolf := Monster.new().setup("wolf", 1, null)
		wolf.position = Game.nearest_open_point(h.global_position + Vector2(0, -12))
		m.add_child(wolf)
		while not Game.over and is_instance_valid(h) and h.hp >= h.max_hp and Game.elapsed - t0 < 8.0:
			await m.get_tree().process_frame
		var hit_at := Game.elapsed
		while not Game.over and is_instance_valid(h) and is_instance_valid(wolf) and h.target != wolf and Game.elapsed - hit_at < 5.0:
			await m.get_tree().process_frame
		times.append(Game.elapsed - hit_at)
		if is_instance_valid(wolf):
			wolf.take_damage(9999.0, null)
		if is_instance_valid(flag):
			flag.queue_free()
		h.queue_free()
	var worst := 0.0
	for x in times:
		worst = maxf(worst, x)
	print("PROBE react: warrior turns on the biter after %s s (re-plan interval %.1f s) -> %s" % [str(times),
		Config.HERO_PLAN_INTERVAL, "PASS" if worst < 0.3 else "FAIL"])
	m.get_tree().quit()


## --probe-names: names come from data/hero_portraits.json, unused first, each with its face.
func _run_names_probe() -> void:
	var g := _instant_guild()
	var names: Array[String] = []
	var faces := 0
	for i in 12:
		var h := m.kingdom.spawn_hero("warrior", g)
		h.process_mode = Node.PROCESS_MODE_DISABLED
		names.append(h.hero_name)
		if h.portrait_path() != "":
			faces += 1
	var first := names.slice(0, 10)
	var unique := {}
	for n in first:
		unique[n] = true
	var godric := HeroNames.portrait_path("warrior", "Godric")
	var mon := m.kingdom.spawn_hero("mage", g)
	print("PROBE names: %s | first 10 unique=%d/10, faces %d/12, Godric -> %s, mage %s -> %s -> %s" % [
		", ".join(names), unique.size(), faces, godric.get_file(), mon.hero_name, mon.portrait_path().get_file(),
		"PASS" if unique.size() == 10 and faces == 12 and godric.ends_with("warrior_01.png") else "FAIL"])
	m.get_tree().quit()
