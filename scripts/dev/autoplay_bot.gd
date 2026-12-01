class_name DevBot
extends RefCounted
## Autoplay bot of the balance runs (--autoplay) and the result / log lines it prints.
## Dev only: split out of main.gd (docs/CODE-AUDIT.md D1); `m` is the running Main.

var m: Main

## Scripted player for headless tests, playing like a decent (not perfect) player: builds
## what the map unlocks, keeps recruiting, upgrades when the army is solid, explores the
## unknown with flags (it does not know where the dens are) and posts bounties on dens and
## on wolves near the town. Runs every AUTOPLAY_TICK seconds of game time.
const AUTOPLAY_TICK := 2.0
## The bot stops building more hero buildings at this many heroes.
const AUTOPLAY_ARMY := 12
const SOAK_GOLD := 12
## --bot-style=<name>: how the bot plays (STYLES; tools/tests/bot_batch.py --styles). Each style
## only overrides knobs of the default bot:
## - default: the old balance bot (guild, tavern, then shops by army size; castle when allowed);
## - thrifty: spends little: castle and upgrades only with a bigger army, small lair bounties,
##   no bounties on stray monsters;
## - aggressive: big early lair bounties, a bigger army, few shops / towers;
## - human: plays like the user: castle up as early as the rules allow (its requirements are built
##   first), every building the map introduces as soon as it may (saving for it), lair bounties.
var style: String = "default"
const BUILD_ORDER := ["guild_warrior", "tavern", "blacksmith", "guard_tower", "guild_ranger", "monastery", "marketplace",
	"wizard_tower", "guild_berserker", "guild_knight"]
const DEFAULT_WANTED := {"guild_warrior": 0, "tavern": 3, "guard_tower": 4, "blacksmith": 4, "guild_ranger": 5, "marketplace": 4,
	"monastery": 5, "wizard_tower": 8, "guild_berserker": 9, "guild_knight": 10}
const STYLES := {
	"default": {},
	"thrifty": {"castle_heroes": 6, "upgrade_heroes": 6, "lair_bounty_heroes": 5, "lair_bounty_step": 50,
		"lair_bounty_cap": 200, "lair_bounty_budget": 250, "pest_bounties": false,
		"wanted": {"guild_warrior": 0, "tavern": 4, "guard_tower": 99, "blacksmith": 6, "guild_ranger": 6, "marketplace": 6,
			"monastery": 7, "wizard_tower": 9, "guild_berserker": 10, "guild_knight": 11}},
	"aggressive": {"lair_bounty_heroes": 2, "lair_bounty_step": 100, "lair_bounty_cap": 800, "lair_bounty_budget": 100, "army": 16,
		"wanted": {"guild_warrior": 0, "tavern": 2, "guard_tower": 99, "blacksmith": 6, "guild_ranger": 4, "marketplace": 99,
			"monastery": 5, "wizard_tower": 6, "guild_berserker": 6, "guild_knight": 8}},
	"human": {"castle_rush": true, "new_first": true, "save_for_any": true, "castle_calm": 10.0, "lair_bounty_cap": 500,
		"recruit_over_castle": 3, "castle_rush_heroes": {3: 10},
		"wanted": {"guild_warrior": 0, "tavern": 2, "guard_tower": 6, "blacksmith": 4, "guild_ranger": 3, "marketplace": 4,
			"monastery": 3, "wizard_tower": 4, "guild_berserker": 4, "guild_knight": 4}},
}
var _new_cache: Array = []
var _new_done := false


func _k(key: String, fallback: Variant) -> Variant:
	return (STYLES.get(style, {}) as Dictionary).get(key, fallback)


## Building kinds the map introduces (MapFacts.new_things; random maps: none).
func _new_here() -> Array:
	if not _new_done:
		_new_done = true
		if Game.layout != null and not Game.skirmish:
			for x: String in MapFacts.new_things(Game.layout.map_id):
				if Config.BUILDINGS.has(x):
					_new_cache.append(x)
	return _new_cache


func _init(main: Main) -> void:
	m = main



## Balance logs: a monster near the town that is not part of a wave (or a quest hunter) is a
## trickle; print each once ("TRICKLE ..."; the wave timeline expects none).
func _trickle_check() -> void:
	if Game.elapsed < m._trickle_next or not is_instance_valid(m.castle):
		return
	m._trickle_next = Game.elapsed + 1.0
	for n in m.get_tree().get_nodes_in_group("monsters"):
		var mon := n as Monster
		if mon.raider and mon.has_meta("burst") and not mon.has_meta("burst_arrived") and mon.global_position.distance_to(m.castle.global_position) < 600.0:
			mon.set_meta("burst_arrived", true)
			print("BURST arrived t=%d %s (%d s after the burst)" % [int(Game.elapsed), mon.enemy_kind, int(Game.elapsed - float(mon.get_meta("wave_sent", Game.elapsed)))])
		if mon.raider or mon.has_meta("trickle") or not mon.is_alive() or mon.global_position.distance_to(m.castle.global_position) > 600.0:
			continue
		mon.set_meta("trickle", true)
		print("TRICKLE t=%d %s den=%s guardian=%s boss=%s home=%d px" % [int(Game.elapsed), mon.enemy_kind,
			is_instance_valid(mon.den), mon.guardian, mon.is_boss(), int(mon.home.distance_to(m.castle.global_position)) if mon.home.x != INF else -1])


## Marketplace payback (balance runs): placed / ready times, and when its income (level income
## x s since ready) plus the tax on potions sold since then first covers its price.
var _market := {}


func _market_track() -> void:
	if _market.has("payback"):
		return
	var ms := m._buildings_of("marketplace")
	if ms.is_empty():
		return
	var mk: Building = ms[0]
	if not _market.has("placed"):
		_market["placed"] = Game.elapsed
		_market["cost"] = m.kingdom.building_cost("marketplace")
		_market["heroes"] = m.get_tree().get_nodes_in_group("heroes").size()
		_market["order"] = _built_order()
	if not mk.is_ready():
		return
	if not _market.has("ready"):
		_market["ready"] = Game.elapsed
		_market["potions0"] = int(Game.stats.get("potion_spent", 0))
	var gain := float(mk.stats.get("income", 0)) * (Game.elapsed - float(_market["ready"])) \
		+ (int(Game.stats.get("potion_spent", 0)) - int(_market["potions0"])) * Config.SHOP_TAX / 100.0
	if gain >= float(_market["cost"]):
		_market["payback"] = Game.elapsed - float(_market["placed"])
		_market["tax_part"] = (int(Game.stats.get("potion_spent", 0)) - int(_market["potions0"])) * Config.SHOP_TAX / 100.0


## Building kinds in the town (castle aside), for the report.
func _built_order() -> String:
	var ks: Array[String] = []
	for n in m.get_tree().get_nodes_in_group("buildings"):
		var bk := (n as Building).kind
		if bk != "castle" and not (n as Building).is_den() and not ks.has(bk):
			ks.append(bk)
	return "+".join(PackedStringArray(ks))


func _market_line() -> String:
	if not _market.has("placed"):
		return " market=none"
	return " market[placed=%ds heroes=%d town=%s ready=%ds payback=%s tax_part=%d]" % [int(_market["placed"]), int(_market["heroes"]),
		_market["order"], int(_market.get("ready", -1)),
		("%ds" % int(_market["payback"])) if _market.has("payback") else "not yet", int(_market.get("tax_part", 0))]


func _autoplay_tick() -> void:
	_market_track()
	if Game.elapsed > m._time_limit:
		_report("RESULT: timeout at t=%ds %s" % [int(Game.elapsed), _result_stats()])
		var rec := m.get_node_or_null("GameRecord") as GameRecord
		if rec != null:
			rec.timeout()
		m.get_tree().quit()
		return
	# Unit-seconds for the target-switch rate in the result line.
	Monster.ai_stats["monster_secs"] = int(Monster.ai_stats.get("monster_secs", 0)) + int(m.get_tree().get_nodes_in_group("monsters").size() * AUTOPLAY_TICK)
	Monster.ai_stats["hero_secs"] = int(Monster.ai_stats.get("hero_secs", 0)) + int(m.get_tree().get_nodes_in_group("heroes").size() * AUTOPLAY_TICK)
	if m._soak:
		Game.add_gold(SOAK_GOLD)
		if Game.elapsed >= m._soak_next:
			m._soak_next += 300.0
			print("SOAK " + _soak_line())
	var heroes := m.get_tree().get_nodes_in_group("heroes").size()
	var unlocked := Game.unlocked_buildings()
	# 1. Buildings: guild first, then tavern (rogues + rest) and blacksmith as the army grows,
	#    and another hero building whenever all are full. The bot saves gold for the next one.
	var hero_buildings: Array[Building] = m._buildings_of("guild_warrior")
	hero_buildings.append_array(m._buildings_of("tavern"))
	hero_buildings.append_array(m._buildings_of("guild_ranger"))
	hero_buildings.append_array(m._buildings_of("wizard_tower"))
	hero_buildings.append_array(m._buildings_of("monastery"))
	hero_buildings.append_array(m._buildings_of("guild_knight"))
	hero_buildings.append_array(m._buildings_of("guild_berserker"))
	var all_full := true
	for g in hero_buildings:
		if not g.is_ready() or g.hero_count() + g.train_queue.size() < g.hero_capacity():
			all_full = false
	var want := ""
	# (Blacksmith from 4 heroes: with one guild of 4 the old 7 was never reached, so bot heroes
	# never bought gear; Marketplace and Monastery as soon as the castle allows them.)
	var wanted: Dictionary = _k("wanted", DEFAULT_WANTED)
	var build_order: Array = BUILD_ORDER.duplicate()
	# "human": what the map introduces comes first, as soon as the castle allows it.
	if bool(_k("new_first", false)):
		var fresh: Array = []
		for x: String in _new_here():
			if build_order.has(x) and x != "guild_warrior":
				fresh.append(x)
				build_order.erase(x)
		build_order.erase("guild_warrior")
		build_order = ["guild_warrior"] + fresh + build_order
	for kind: String in build_order:
		# (A building the castle level does not allow yet is skipped, not waited for: it used to
		# block every later one, e.g. no Blacksmith while the Rangers' Guild waited for castle Lv2.)
		var need := int(wanted.get(kind, 99))
		if bool(_k("new_first", false)) and _new_here().has(kind) and kind != "guard_tower":
			need = 0
		if unlocked.has(kind) and m._buildings_of(kind).is_empty() and heroes >= need \
				and m.kingdom.build_blocked(kind) == "":
			want = kind
			break
	if want == "" and all_full and not hero_buildings.is_empty() and heroes < int(_k("army", AUTOPLAY_ARMY)):
		want = "tavern" if unlocked.has("tavern") and m._buildings_of("tavern").size() < m._buildings_of("guild_warrior").size() \
			else "guild_warrior"
	# "human": the castle goes up as soon as it may (before more buildings, the first guild aside);
	# a missing requirement (buildings, a guild at Lv2) is what gets built / upgraded next.
	var castle_next := is_instance_valid(m.castle) and not m.castle.upgrading and m.castle.level < m.kingdom.max_castle_level()
	var castle_why := m.kingdom.action_blocked(m.castle, "upgrade") if castle_next else "-"
	# (Lv3 is rushed only with an army: rushing it with 4-8 heroes lost every later map, 2026-12-01.)
	var rush_ok := heroes >= int((_k("castle_rush_heroes", {}) as Dictionary).get(m.castle.level + 1, 0)) if castle_next else false
	if bool(_k("castle_rush", false)) and castle_next and rush_ok and not hero_buildings.is_empty():
		# Until the castle upgrade starts, only its requirements get built (what the map introduces
		# comes after it): count the sites under construction too, or it builds one too many.
		var req: Array = Config.building_stats("castle", m.castle.level + 1).get("requires_buildings", [0, 0])
		var have := 0
		for n in m.get_tree().get_nodes_in_group("buildings"):
			var bb := n as Building
			if bb != m.castle and not bb.is_den() and not bb.stats.get("tower", false):
				have += 1
		if castle_why == "" or castle_why.begins_with("Needs a guild") or have >= int(req[0]):
			if want != "" and not (m.kingdom.is_guild(want) and heroes < 2):
				want = ""
		elif castle_why.begins_with("Needs"):
			# The cheapest allowed building that counts (not a tower).
			var best := ""
			for kind: String in build_order:
				if unlocked.has(kind) and kind != "guard_tower" and m.kingdom.build_blocked(kind) == "" \
						and (best == "" or m.kingdom.building_cost(kind) < m.kingdom.building_cost(best)):
					best = kind
			want = best
		if castle_why.begins_with("Needs a guild"):
			for g: Building in hero_buildings:
				if m.kingdom.is_guild(g.kind) and g.level < 2 and m.kingdom.action_blocked(g, "upgrade") == "":
					if Game.gold >= m.kingdom.action_cost(g, "upgrade", 0):
						m.kingdom.try_action(g, "upgrade", 0)
					else:
						want = ""
					break
	var saving := 0
	if want != "":
		var cost := m.kingdom.building_cost(want)
		if m.kingdom.build_blocked(want) != "":
			cost = 0
		elif Game.gold >= cost:
			var built := m.kingdom.try_place_building(want, m._free_spot(want))
			if OS.get_cmdline_user_args().has("--bot-debug"):
				print("BOT build %s at %d s: %s" % [want, int(Game.elapsed), built])
		else:
			# Only hero buildings are worth saving for; towers and shops come from spare gold.
			# (Saving for shops too was tried: HH lost with 18 fallen, the bounties starved.)
			# "human" saves for whatever it wants next (what the map introduces included).
			saving = cost if m.kingdom.is_guild(want) or bool(_k("save_for_any", false)) else 0
	# 1b. The castle: as soon as the game allows its next level (Lv2: 2 buildings; Lv3 where the
	#     map allows it, by its own requirement), the bot saves for it before bounties and builds
	#     it when the gold is there (it opens the Marketplace, Monastery, second guilds, Lv3 gear).
	#     ("thrifty" waits for a bigger army first.)
	var castle_saving := 0
	if castle_next and castle_why == "" and heroes >= int(_k("castle_heroes", 0)):
		var ccost := m.kingdom.action_cost(m.castle, "upgrade", 0)
		if ccost > 0:
			if Game.gold >= ccost + saving and m.kingdom.seconds_to_raid() > float(_k("castle_calm", 20.0)):
				m.kingdom.try_action(m.castle, "upgrade", 0)
				if OS.get_cmdline_user_args().has("--bot-debug"):
					print("BOT castle upgrade to Lv%d at %d s" % [m.castle.level + 1, int(Game.elapsed)])
			else:
				castle_saving = ccost
				saving += ccost
	# 2. Recruit into the emptiest hero building while there is room (always first priority).
	var guilds := hero_buildings.duplicate()
	guilds.sort_custom(func(x: Building, y: Building) -> bool: return x.hero_count() < y.hero_count())
	for g: Building in guilds:
		# The Monastery: the bot picks an order by the seed (both paths get tested).
		var act := "recruit_alt" if g.order_open() and m._bot_alt_order else "recruit"
		if g.is_ready() and m.kingdom.action_blocked(g, act) == "":
			var cost := m.kingdom.action_cost(g, act, 0)
			# "human": with a few heroes out, the castle saving comes before more recruits.
			var keep := castle_saving if heroes >= int(_k("recruit_over_castle", 99)) else 0
			if Game.gold - keep >= cost:
				if g.stats.has("orders"):
					print("BOT recruit %s at %s t=%d" % [g.recruit_class(act), g.kind, int(Game.elapsed)])
				m.kingdom.try_action(g, act, 0)
				break
	# Gold above what we are saving for may go to upgrades, bounties and flags.
	var spare := func() -> int: return Game.gold - saving
	# 3. Upgrades once the army is decent: castle (income) first, then guilds, then the smithy.
	# Upgrades take long: start them in calm moments (no raid due soon, nothing in training).
	if OS.get_cmdline_user_args().has("--bot-debug") and int(Game.elapsed) % 30 == 0:
		print("BOT castle t=%d heroes=%d raid_in=%.0f gold=%d spare=%d blocked=%s cost=%d town=%s" % [int(Game.elapsed), heroes,
			m.kingdom.seconds_to_raid(), Game.gold, int(spare.call()), m.kingdom.action_blocked(m.castle, "upgrade"),
			m.kingdom.action_cost(m.castle, "upgrade", 0), _built_order()])
	if heroes >= int(_k("upgrade_heroes", 4)) and m.kingdom.seconds_to_raid() > 40.0:
		var order: Array[Building] = [m.castle]
		for g: Building in guilds:
			order.append(g)
		order.append_array(m._buildings_of("blacksmith"))
		for bld in order:
			var cost := m.kingdom.action_cost(bld, "upgrade", 0)
			if is_instance_valid(bld) and cost > 0 and m.kingdom.action_blocked(bld, "upgrade") == "" and bld.train_queue.is_empty() 					and int(spare.call()) >= cost + 60:
				m.kingdom.try_action(bld, "upgrade", 0)
				break
	# 4. Bounties: known dens get a growing reward (the way to win); a wolf hitting a building
	#    gets a small one only when gold is plentiful.
	for n in m.get_tree().get_nodes_in_group("lairs"):
		var d := n as Building
		# With a decent army, den bounties come before saving for more buildings (not before the castle).
		var budget := Game.gold - castle_saving if heroes >= 5 else int(spare.call())
		if d.discovered and d.bounty < int(_k("lair_bounty_cap", 400)) and heroes >= int(_k("lair_bounty_heroes", 3)) \
				and budget >= int(_k("lair_bounty_budget", 120)):
			var step := int(_k("lair_bounty_step", 100))
			m.kingdom.try_action(d, "bounty", step if budget >= 250 else mini(step, 50))
			break
	# Quest caravans: a guard bounty right away (the bot has to understand the objective).
	for n in m.get_tree().get_nodes_in_group("caravans"):
		var cv := n as Entity
		if cv.bounty < 200 and Game.gold >= 100:
			m.kingdom.try_action(cv, "bounty", 100)
	if int(spare.call()) >= 75 and bool(_k("pest_bounties", true)):
		for n in m.get_tree().get_nodes_in_group("monsters"):
			var mon := n as Monster
			if mon.visible and mon.bounty == 0 and is_instance_valid(mon.target) and mon.target is Building:
				m.kingdom.try_action(mon, "bounty", 25)
				break
	# 4b. Zone maps: open the guarded passes once the band is big enough (a bounty on a guard).
	if m.kingdom.zones != null and heroes >= 5 and int(spare.call()) >= 60:
		for n in m.get_tree().get_nodes_in_group("monsters"):
			var mon := n as Monster
			if mon.visible and mon.camp >= 0 and mon.bounty == 0:
				m.kingdom.try_action(mon, "bounty", 50)
				break
	# 5. Explore while dens are missing: corners first (dens tend to hide there), about one flag
	#    per three idle heroes (at most 3 out at once).
	var idle := 0
	for h in m.get_tree().get_nodes_in_group("heroes"):
		if (h as Hero).state == Hero.State.IDLE:
			idle += 1
	# Big maps need more scouts out at once.
	var flag_cap := 3 if Game.world_rect.size.x < 5000.0 else 6
	var max_flags := clampi(1 + idle / 3, 1, flag_cap)
	if m.kingdom.dens_found() < m.kingdom.dens_left() and heroes >= 2 			and m.get_tree().get_nodes_in_group("flags").size() < max_flags and (int(spare.call()) >= 60 or (m.get_tree().get_nodes_in_group("flags").is_empty() and Game.gold - (saving if bool(_k("save_for_any", false)) else 0) >= Config.EXPLORE_FLAG_REWARD)):
		var spot := _unexplored_spot()
		if spot.x == INF:
			spot = _follow_wolf_spot()
		if spot.x == INF:
			spot = _any_unexplored_spot()
		if spot.x != INF:
			var placed := m.kingdom.try_place_flag(spot)
			if OS.get_cmdline_user_args().has("--bot-debug"):
				print("BOT flag at %s: %s (flags %d)" % [spot, placed, m.get_tree().get_nodes_in_group("flags").size()])
			var flags := m.get_tree().get_nodes_in_group("flags")
			if not flags.is_empty() and int(spare.call()) >= 100:
				m.kingdom.try_action(flags[flags.size() - 1] as Entity, "bounty", 50)
	# Veterans ignore small rewards: lift existing flags above the pride of the best heroes.
	var pride := 0
	for h in m.get_tree().get_nodes_in_group("heroes"):
		pride = maxi(pride, (h as Hero).min_bounty())
	for f in m.get_tree().get_nodes_in_group("flags"):
		var fl := f as Entity
		if fl.bounty < pride + 25 and int(spare.call()) >= 120:
			m.kingdom.try_action(fl, "bounty", 50)
			break
	if int(Game.elapsed) % 20 < AUTOPLAY_TICK:
		print("t=%ds fps=%d gold=%d heroes=%d wolves=%d dens=%d (found %d) castle=%d wave=%d" % [
			int(Game.elapsed), Engine.get_frames_per_second(), Game.gold, heroes, m.get_tree().get_nodes_in_group("monsters").size(),
			m.kingdom.dens_left(), m.kingdom.dens_found(),
			int(m.castle.hp) if is_instance_valid(m.castle) else 0, m.kingdom._raids_sent])
		var states := {}
		for h in m.get_tree().get_nodes_in_group("heroes"):
			var st: String = Hero.STATE_LABEL[(h as Hero).state] + (" (in)" if (h as Hero).inside != null else "")
			states[st] = int(states.get(st, 0)) + 1
		var bounties: Array[String] = []
		for d in m.get_tree().get_nodes_in_group("lairs"):
			bounties.append("%d%s" % [(d as Building).bounty, "" if (d as Building).discovered else "?"])
		print("    heroes: %s  den bounties: %s" % [states, ", ".join(bounties)])
		var fl: Array[String] = []
		for f in m.get_tree().get_nodes_in_group("flags"):
			var fp := (f as Node2D).global_position
			var near := INF
			for h in m.get_tree().get_nodes_in_group("heroes"):
				near = minf(near, (h as Node2D).global_position.distance_to(fp))
			fl.append("%d px (hero %d px, explored=%s)" % [int(fp.distance_to(m.castle.global_position)), int(near), Game.fog.is_explored(fp)])
		if not fl.is_empty():
			print("    flags: " + ", ".join(fl))
		var ld: Array[String] = []
		for d in m.get_tree().get_nodes_in_group("lairs"):
			var b := d as Building
			ld.append("%d px %s%s" % [int(b.global_position.distance_to(m.castle.global_position)), "E" if Game.fog.is_explored(b.global_position) else "-", "D" if b.discovered else ""])
		print("    lairs: " + ", ".join(ld))
		for b in _bosses():
			print("    boss %s hp=%d/%d lv%d raider=%s hidden=%s den=%s bounty=%d visible=%s" % [b.enemy_kind, int(b.hp), int(b.max_hp), b.level,
				b.raider, b.in_lair, is_instance_valid(b.den), b.bounty, b.visible])
		if m.kingdom.zones != null:
			print("    zones: " + m.kingdom.zones.summary())


## An unexplored, walkable spot to send explorers to: the nearest unexplored map corner area
## (dens tend to hide in corners), else the nearest unexplored spot on rings around the castle.
func _unexplored_spot() -> Vector2:
	var best := Vector2(INF, INF)
	var best_d := INF
	# Zone maps: the edge of what the kingdom has seen (fog frontier), nearest first, in the
	# lands that are awake (the bot uses only what a player sees).
	if m.kingdom.zones != null:
		best = _frontier_spot()
		if best.x != INF:
			return best
	var half := Game.world_rect.size / 2.0
	var candidates: Array[Vector2] = []
	for cx in [-1.0, 1.0]:
		for cy in [-1.0, 1.0]:
			for f in [0.62, 0.82, 0.72, 0.52]:
				candidates.append(Vector2(cx * half.x * f, cy * half.y * f))
	var corner_count := candidates.size()
	# Rings grow with the map. 2752 px is the bot's reference width (the old small map), kept
	# on purpose so its scouting rings did not change when S grew to 3392 px.
	var k := clampf(Game.world_rect.size.x / 2752.0, 1.0, 3.5)
	for r in [500.0, 700.0, 900.0, 1100.0]:
		for i in 24:
			var a := TAU * i / 24.0
			candidates.append(m.castle.global_position + Vector2(cos(a), sin(a) * 0.6) * r * k)
	for idx in candidates.size():
		if idx == corner_count and best.x != INF:
			break
		var p: Vector2 = candidates[idx]
		if not Game.world_rect.grow(-60.0).has_point(p) or Game.fog.is_explored(p):
			continue
		if not Game.is_open(Game.cell_of(p)):
			continue
		# Zone maps: the bot explores the awake lands first (dormant ones are for later).
		if m.kingdom.zones != null and m.kingdom.zones.zone_at(p) >= 0 and m.kingdom.zones.state[m.kingdom.zones.zone_at(p)] == ZoneState.DORMANT:
			continue
		var taken := false
		for f in m.get_tree().get_nodes_in_group("flags"):
			if (f as Node2D).global_position.distance_to(p) < 450.0:
				taken = true
		if taken:
			continue
		var d := p.distance_to(m.castle.global_position)
		# Big maps: skip the near belt (explored by the town's growth anyway), push outward.
		if k > 1.5 and d < Game.world_rect.size.x * 0.3:
			d += 100000.0
		if d < best_d:
			best_d = d
			best = p
	return best


## Bot (zone maps): an unexplored walkable spot right next to explored land (the fog frontier),
## nearest to the castle, not in a dormant zone and not near another flag.
func _frontier_spot() -> Vector2:
	var p := _frontier_pass(false)
	# Nothing left to scout in the awake lands: on to the sleeping ones (passes, the boss).
	if p.x == INF:
		p = _frontier_pass(true)
	if p.x == INF:
		return p
	# A player plants the flag well past the fog edge, not on it: push it outward (balance runs on
	# big maps crept 200 px per flag otherwise).
	var out := (p - m.castle.global_position).normalized()
	for push in [700.0, 450.0, 250.0]:
		var q: Vector2 = Game.nearest_open_point(p + out * push)
		if Game.world_rect.grow(-80.0).has_point(q) and not Game.fog.is_explored(q) and q.distance_to(p) > push * 0.6:
			return q
	return p


func _frontier_pass(dormant_too: bool) -> Vector2:
	var cands: Array = []
	for p in Game.frontier_points(Game.world_rect.grow(-80.0), 128.0):
		var zi := m.kingdom.zones.zone_at(p)
		if zi >= 0 and m.kingdom.zones.state[zi] == ZoneState.DORMANT and not dormant_too:
			continue
		var taken := false
		for f in m.get_tree().get_nodes_in_group("flags"):
			if (f as Node2D).global_position.distance_to(p) < 450.0:
				taken = true
		if not taken:
			# Roads lead out of the town to the passes (a player follows them too).
			# Along a road: push out as far as the road is seen; elsewhere: nearest first.
			var score := p.distance_to(m.castle.global_position)
			# Big maps: scout outward first (fog pockets behind the town's woods can wait;
			# nearest-first kept the flags within 3 km of the castle for 15 min on L maps).
			if _near_road(p, 320.0) or Game.world_rect.size.x > 5000.0:
				score = -score
			cands.append([score, p])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# Only spots heroes can walk to (the frontier may lie behind a forest belt).
	var tries := 0
	for c: Array in cands:
		tries += 1
		if tries > 12:
			break
		var p: Vector2 = c[1]
		# A player drops the flag well into the dark, not on its edge: try deeper first.
		var deep: Vector2 = p + (p - m.castle.global_position).normalized() * 600.0
		for q: Vector2 in [deep, p]:
			if not Game.world_rect.grow(-80.0).has_point(q) or not Game.is_open(Game.cell_of(q)) or Game.fog.is_explored(q):
				continue
			var again := false
			for old_q: Vector2 in m._scout_history:
				if old_q.distance_to(q) < 250.0:
					again = true
			if again:
				continue
			var path := Game.find_path(m.castle.entrance(), q)
			if path.size() > 0 and path[path.size() - 1].distance_to(q) < 120.0:
				m._scout_history.append(q)
				return q
	return Vector2(INF, INF)


func _near_road(p: Vector2, dist: float) -> bool:
	for road: Dictionary in Game.layout.roads:
		var pts: PackedVector2Array = road["points"]
		for k in pts.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[k], pts[k + 1])) < dist:
				return true
	return false


## Last resort for the bot's exploring: the walkable unexplored spot nearest to the castle
## (scanned on a coarse grid), so a den hidden in a forgotten corner is found eventually.
func _any_unexplored_spot() -> Vector2:
	var best := Vector2(INF, INF)
	var best_d := INF
	var r := Game.world_rect.grow(-60.0)
	var step := 96.0
	var y := r.position.y
	while y < r.end.y:
		var x := r.position.x
		while x < r.end.x:
			var p := Vector2(x, y)
			if not Game.fog.is_explored(p) and Game.is_open(Game.cell_of(p)):
				var d := p.distance_to(m.castle.global_position)
				var taken := false
				for f in m.get_tree().get_nodes_in_group("flags"):
					if (f as Node2D).global_position.distance_to(p) < 300.0:
						taken = true
				if not taken and d < best_d:
					best_d = d
					best = p
			x += step
		y += step
	return best


## Where wolves come from: a bit beyond the visible wolf farthest from the castle.
func _follow_wolf_spot() -> Vector2:
	var far: Monster = null
	for n in m.get_tree().get_nodes_in_group("monsters"):
		var mon := n as Monster
		if mon.visible and (far == null or mon.global_position.distance_to(m.castle.global_position) > far.global_position.distance_to(m.castle.global_position)):
			far = mon
	if far == null:
		return Vector2(INF, INF)
	var dir := (far.global_position - m.castle.global_position).normalized()
	for step in [300.0, 200.0, 100.0]:
		var p: Vector2 = far.global_position + dir * step
		if Game.world_rect.grow(-60.0).has_point(p) and Game.is_open(Game.cell_of(p)):
			return p
	return Vector2(INF, INF)


## Prints a result line and appends it to --result-file=<path> (batch balance runs).
func _report(line: String) -> void:
	# (Campaign maps have a curated layout: "seed" is the layout's; "play_seed" the gameplay RNG's.)
	var full := "map=%s seed=%d play_seed=%d style=%s %s" % [Game.layout.map_id, Game.layout.seed, GameRecord._play_seed(), style, line]
	print(full)
	if m._result_file != "":
		var f := FileAccess.open(m._result_file, FileAccess.READ_WRITE if FileAccess.file_exists(m._result_file) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(full)


## "t=900 monsters<=L12 heroes 14: lvl 9,8,8,... classes w3 r2 ... deaths 4".
func _soak_line() -> String:
	var lv: Array[int] = []
	var cls := {}
	for h in m.get_tree().get_nodes_in_group("heroes"):
		lv.append((h as Hero).level)
		var c: String = (h as Hero).hero_class
		cls[c] = int(cls.get(c, 0)) + 1
	lv.sort()
	lv.reverse()
	var mlv := 0
	for mon in m.get_tree().get_nodes_in_group("monsters"):
		mlv = maxi(mlv, (mon as Monster).level)
	return "t=%d wave=%d monsters_max_lvl_now=%d heroes=%d levels=%s classes=%s deaths=%d castle=%d" % [
		int(Game.elapsed), m.kingdom._raids_sent, mlv, lv.size(), lv, cls, Game.stats["hero_deaths"],
		int(m.castle.hp) if is_instance_valid(m.castle) else 0]


func _hero_levels() -> String:
	var mx := 0
	var total := 0
	var n := 0
	for h in m.get_tree().get_nodes_in_group("heroes"):
		var lv := (h as Hero).level
		mx = maxi(mx, lv)
		total += lv
		n += 1
	return "lvl_max=%d lvl_avg=%.1f" % [mx, float(total) / maxi(n, 1)]


func _result_stats() -> String:
	var hp := m.castle.hp / m.castle.max_hp if is_instance_valid(m.castle) and m.castle.is_alive() else 0.0
	var st := Monster.ai_stats
	var mm := maxf(1.0, float(st.get("monster_secs", 0)) / 60.0)
	var hm := maxf(1.0, float(st.get("hero_secs", 0)) / 60.0)
	var rate := "per unit/min: voluntary switches monsters=%.2f heroes=%.2f, forced retargets monsters=%.2f heroes=%.2f%s " % [
		float(st.get("switches", 0)) / mm, float(st.get("hero_switches", 0)) / hm,
		float(st.get("retargets", 0)) / mm, float(st.get("hero_retargets", 0)) / hm,
		" (no cadence)" if Unit.cadence_off else ""]
	var quest := ""
	if m.kingdom.scenario != null and m.kingdom.scenario.has_objectives():
		var parts: Array[String] = []
		for o: Dictionary in m.kingdom.scenario.objectives:
			parts.append("%s=%s" % [o["id"], o["state"]])
		quest = "quest[%s caravans=%s] " % [",".join(parts), str(m.kingdom.scenario.caravan_stats)]
	return quest + rate + Monster.stats_text() + " killers=%s hero_spent=%d " % [str(Game.stats.get("hero_killers", {})), int(Game.stats.get("hero_spent", 0.0))] + _hero_levels() + " castle_lv=%d looted=%d bags=%d" % [m.kingdom.castle_level(), int(Game.stats.get("looted", 0)),
			m.get_tree().get_nodes_in_group("loot").size()] + " castle=%d%% dens_left=%d heroes=%d recruited=%d hero_deaths=%d kills=%d income=%d taxes=%d gold=%d" % [
		int(hp * 100.0), m.kingdom.dens_left(), m.get_tree().get_nodes_in_group("heroes").size(),
		Game.stats["recruited"], Game.stats["hero_deaths"], Game.stats["monsters_killed"],
		Game.stats["income"], Game.stats["taxes"], Game.gold] + (" zones_woken=%d zones_cleared=%d" % [
		int(Game.stats.get("zones_woken", 0)), int(Game.stats.get("zones_cleared", 0))] if m.kingdom.zones != null else "") + _scout_stats() + _market_line() + " gear_bought=%s" % str(Game.stats.get("gear_bought", {}))


## Scouting (rangers): fog cells they uncovered and the XP it gave, per living scout.
func _scout_stats() -> String:
	var parts: Array[String] = []
	for n in m.get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h.def.get("scout", false):
			parts.append("%s Lv%d %d cells %.0f xp" % [h.hero_name, h.level, h.scout_cells, h.scout_cells * Config.SCOUT_XP_PER_CELL])
	return " scout_cells=%d scouts=[%s]" % [int(Game.stats.get("scout_cells", 0)), ", ".join(parts)]


func _bosses() -> Array[Monster]:
	var out: Array[Monster] = []
	for n in m.get_tree().get_nodes_in_group("monsters"):
		if (n as Monster).is_boss():
			out.append(n as Monster)
	return out


func _boss_line() -> String:
	var parts: Array[String] = []
	for b in _bosses():
		parts.append("%s hp=%d phases=%s target=%s home=%s" % [b.enemy_kind, int(b.hp), b._phases_done,
			b.target.display_name() if is_instance_valid(b.target) else "-", b.home.round()])
	return "bosses=%d [%s] wolves=%d" % [parts.size(), "; ".join(parts), m.get_tree().get_nodes_in_group("monsters").size()]
