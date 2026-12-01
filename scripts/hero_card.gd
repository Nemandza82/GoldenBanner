class_name HeroCard
extends RefCounted
## The hero card text of the selection panel (Hero.describe / status_text / gear_text): every
## number read from the live hero, no formula of its own.


static func personality(h: Hero) -> String:
	var parts: Array[String] = []
	var g := "Greedy" if h.greed >= Config.LOOT_GREEDY else ("Dutiful" if h.greed < Config.DUTIFUL_BELOW else "Fair")
	parts.append("%s (bounties x%.1f)" % [g, h.greed])
	var brave := "Brave" if h.retreat_at < Config.BRAVE_BELOW else ("Cautious" if h.retreat_at >= Config.CAUTIOUS_FROM else "Steady")
	parts.append("%s: flees below %d%% HP, back to bounties at %d%%" % [brave, int(h.retreat_at * 100.0), int(h.rest_until * 100.0)])
	if h.is_rogue():
		parts.append("bolts when %d+ monsters are near" % Config.ROGUE_CROWD)
	if h.def.get("support", false):
		parts[0] = "Selfless (hunts no rewards)"
	if h.def.get("town_guard", false):
		parts[0] = "Takes no gold, guards the town and joins bounty parties"
	if h.def.get("rage", 0.0) > 0.0:
		parts[1] = "Never retreats; rage grows as it bleeds"
	return "[color=#c9a878]%s[/color]" % ", ".join(parts)


## "Weapon: Steel Sword (+6 dmg)  ·  Armor: Padded Jerkin (base)" for any class.
static func gear_text(h: Hero) -> String:
	var base: Dictionary = Config.BASE_GEAR.get(h.hero_class, {"weapon": "Weapon", "armor": "Clothes"})
	var parts: Array[String] = []
	for slot: String in ["weapon", "armor"]:
		var label := "Weapon" if slot == "weapon" else "Armor"
		var t: int = h.gear[slot]
		if t > 0:
			var it := Config.gear_item(h.hero_class, slot, t)
			parts.append("%s: %s (%s)" % [label, Config.gear_name_bb(str(it["name"]), t), Config.gear_fx(it)])
		else:
			parts.append("%s: %s (base)" % [label, base[slot]])
	return "\n".join(parts)


## Status line for the panel, e.g. "Heading to the Tavern" / "Resting at the Castle".
static func status_text(h: Hero) -> String:
	if h.inside != null and h.state == Hero.State.DRINK:
		return "Drinking at the %s" % h.inside.display_name()
	if h.inside != null:
		return "Resting in the %s  %d%% -> 100%%" % [h.inside.display_name(), int(h.hp / h.max_hp * 100.0)]
	if h.state == Hero.State.SUPPORT and is_instance_valid(h.ward):
		if h.def.get("town_guard", false):
			return "Going along with %s's party" % h.ward.hero_name
		return ("Healing %s" if h.ward.hp < h.ward.max_hp * Config.HEAL_BELOW else "Following %s") % h.ward.hero_name
	if h.state == Hero.State.REST or h.state == Hero.State.RETREAT:
		var rest := h._rest_place()
		var where := rest.display_name() if rest != null else "safety"
		if rest != null and h._near(rest):
			return "Resting at the %s" % where
		return ("Fleeing to the %s" if h.state == Hero.State.RETREAT else "Heading to the %s") % where
	# Holding back on its bounty right now (Hero._coop_hold / _lead_hold).
	if not h.waiting.is_empty() and Game.elapsed - float(h.waiting["at"]) < 0.5 and h.state == Hero.State.BOUNTY:
		match str(h.waiting["what"]):
			"rally":
				return "Gathering for %s" % the(h.goal) if h.valid(h.goal) else "Gathering the party"
			"party":
				return "Waiting for the party (%d/%d)" % [int(h.waiting["here"]), int(h.waiting["of"])]
			"tank":
				return "Waiting for a tank to go first"
	var g: Entity = h.goal if h.valid(h.goal) else null
	var t: Entity = h.target if h.valid(h.target) else null
	match h.state:
		Hero.State.BOUNTY:
			if g is Caravan:
				return "Guarding the caravan"
			if g is Building:
				return "Attacking %s" % the(g)  # a lair is attacked, a monster is hunted
			if g != null:
				return "Hunting %s" % the(g)
		Hero.State.FIGHT:
			if t is Monster and Game.kingdom.town_attackers().has(t as Monster):
				return "Defending the town from %s" % the(t)
			if t is Building:
				return "Attacking %s" % the(t)
			if t != null:
				return "Fighting %s" % the(t)
		Hero.State.EXPLORE:
			if g is ExploreFlag:
				return "Exploring toward the flag"
			if g is LootBag:
				return "Going for %s" % g.display_name()
		Hero.State.SHOPPING:
			if is_instance_valid(h._plan_shop):
				return "Shopping at the %s" % h._plan_shop.display_name()
		Hero.State.DRINK:
			return "Off to the Tavern for a drink"
		Hero.State.SCOUT:
			return "Scouting the wilds"
		Hero.State.IDLE:
			# A bounty it turned down as too strong (Config.DANGER), for a while.
			var dn: Dictionary = h.danger_note
			if not dn.is_empty() and Game.elapsed - float(dn["at"]) < float(Config.DANGER["note_time"]) \
					and is_instance_valid(dn["target"]):
				return "Avoiding %s: too strong for me" % the(dn["target"])
	return Hero.STATE_LABEL[h.state]


## A target in a sentence: "the Wolf Queen" (bosses, elites, lairs), "a Dire Wolf", "the caravan".
static func the(e: Entity) -> String:
	if e is Monster:
		var m := e as Monster
		var n := m.title()
		if m.is_boss() or m.has_meta("elite_name"):
			return "the " + n
		return ("an " if "aeiou".contains(n.left(1).to_lower()) else "a ") + n
	if e is ExploreFlag:
		return "the explore flag"
	if e is Caravan:
		return "the caravan"
	if e is Hero:
		return (e as Hero).hero_name
	if e is LootBag:
		return e.display_name()
	return "the " + e.display_name()


## The hero card (selection panel): every number read from the live hero (after level, features,
## guild abilities, gear and buffs), grouped: stats in two columns, then gear, buffs, abilities,
## personality. Long descriptions are tooltips ([hint]).
static func describe(h: Hero) -> String:
	var lines: Array[String] = ["Status: %s" % status_text(h)]
	if h.level < Config.HERO_MAX_LEVEL:
		var need := h.xp_needed(h.level + 1)
		lines.append("Level %d  ·  XP %d / %d (%d to go)" % [h.level, int(h.xp), int(need), maxi(0, int(need - h.xp))])
	else:
		lines.append("Level %d (max)" % h.level)
	# The stat grid: icon + value per cell, framed; the gear's share in its tier colour.
	var wt := int(h.gear["weapon"])
	var at := int(h.gear["armor"])
	var cells: Array = []
	cells.append(["hp", "%d%s" % [ceili(h.max_hp), _gear_pct(h.gear_hp_mult() - 1.0, at)]])
	cells.append(["damage", "%d%s" % [roundi(h.base_hit()), _gear_pct(h.gear_dmg_mult() - 1.0, wt)]])
	cells.append(["attack_speed", "%.2f/s" % (1.0 / maxf(h.attack_cooldown, 0.01))])
	cells.append(["range", "%d" % int(h.attack_range)])
	cells.append(["armor", num(h.armor_now())])
	cells.append(["dodge", "%d%%" % roundi(h.dodge_chance() * 100.0)])
	cells.append(["speed", "%d" % int(h.speed)])
	cells.append(["notice", "%d px" % int(float(h.def.get("aggro", 0.0)))])
	if float(h.def.get("heal", 0.0)) > 0.0:
		cells.append(["heal", "%d / %.1fs%s" % [roundi(h.heal_amount()), float(h.def["heal_cooldown"]), _gear_pct(h.gear_heal_mult() - 1.0, wt)]])
	if h.aura_heal() > 0.0:
		cells.append(["regen", "%s/s aura" % num(h.aura_heal())])
	cells.append(["gold", "%d" % int(h.gold) if not h.def.get("no_gold", false) else "none"])
	cells.append(["kills", "%d" % h.kills])
	var resist: Dictionary = h.def.get("resist", {})
	for kind: String in resist:
		cells.append(["armor", "%s -%d%%" % [kind, roundi(float(resist[kind]) * 100.0)]])
	lines.append(stat_grid(cells))
	lines.append("[font_size=12][color=#9a9488]%s damage[/color][/font_size]" % str(h.def.get("damage_type", "physical")).capitalize())
	lines.append(divider())
	lines.append(gear_text(h))
	if h.potions > 0:
		lines.append("Potions: %d (heals %d)" % [h.potions, int(h.potion_heal)])
	var active: Array[String] = []
	for id: String in h.buffs:
		var b: Dictionary = h.buffs[id]
		var left := float(b["until"]) - Game.elapsed
		if left <= 0.0:
			continue
		var fx: Array[String] = []
		if float(b.get("dmg", 0.0)) != 0.0:
			fx.append("%+d%% dmg" % roundi(float(b["dmg"]) * 100.0))
		if float(b.get("armor", 0.0)) != 0.0:
			fx.append("+%s armor" % num(float(b["armor"])))
		if b.has("taken") and float(b["taken"]) != 1.0:
			fx.append("-%d%% damage taken" % roundi((1.0 - float(b["taken"])) * 100.0))
		var bname := str(b.get("name", (Config.SERVICES.get(id, {}) as Dictionary).get("name", id)))
		active.append("%s %s (%ds)" % [bname, " ".join(fx), int(ceilf(left))])
	if not active.is_empty():
		lines.append("[color=#ffd27a]Buffs: %s[/color]" % ", ".join(active))
	var names: Array[String] = []
	for a: String in h.abilities:
		names.append("[hint=%s]%s[/hint]" % [hint_text(str(h.abilities[a].get("description", ""))), h.abilities[a]["name"]])
	if not names.is_empty():
		lines.append("[color=#9fd8ff]Guild: %s[/color]" % ", ".join(names))
	var fnames: Array[String] = []
	for f: String in h.features:
		fnames.append("[hint=%s]%s[/hint]" % [hint_text(str(h.features[f].get("description", ""))), h.features[f]["name"]])
	if not fnames.is_empty():
		lines.append("[color=#b6e39c]%s[/color]" % ", ".join(fnames))
	lines.append(personality(h))
	var nxt := h.next_milestone()
	if nxt != "":
		lines.append("[color=#aaaab9]Next: %s[/color]" % nxt)
	# (Priestess and Monk never take bounties: no veteran line for them.)
	if h.min_bounty() > 0 and not h.def.get("support", false) and not h.def.get("town_guard", false):
		lines.append("[color=#e0b070]Veteran: ignores bounties under %dg[/color]" % h.min_bounty())
	lines.append("[color=#aaaab9][hint=%s]About the %s[/hint][/color]" % [hint_text(str(h.def["description"])), h.class_label()])
	return "\n".join(lines)


## A stat's icon (BBCode): assets/ui/stats/20/<id>.png (the card size), else the 16 px one; ids:
## hp, damage, attack_speed, armor, dodge, speed, range, heal, gold, xp, level, kills, bounty,
## regen, greed, bravery, notice.
static func stat_icon(id: String) -> String:
	for p: String in ["res://assets/ui/stats/20/%s.png" % id, "res://assets/ui/stats/%s.png" % id]:
		if ResourceLoader.exists(p):
			return "[img=20x20]%s[/img]" % p
	return ""


## The card's section divider (art), centred.
static func divider() -> String:
	return "[center][img=180x7]res://assets/ui/card_divider.png[/img][/center]" if ResourceLoader.exists("res://assets/ui/card_divider.png") else ""


## A framed grid of stats, two per row: [[stat id, value text], ...] (hero and monster cards).
static func stat_grid(cells: Array) -> String:
	var t := "[font_size=13][table=4]"
	for i in cells.size():
		var c: Array = cells[i]
		var bg := "#211d18" if (i / 2) % 2 == 0 else "#1a1713"
		# (Value columns share the panel's width: expand=1; the icon columns stay narrow.)
		t += "[cell bg=%s border=#3b342a]%s [/cell][cell bg=%s border=#3b342a expand=1]%s  [/cell]" % [bg, stat_icon(str(c[0])), bg, str(c[1])]
	if cells.size() % 2 == 1:
		t += "[cell] [/cell][cell expand=1] [/cell]"
	return t + "[/table][/font_size]"


## " +70%" in the gear tier's colour (empty without gear).
static func _gear_pct(share: float, tier: int) -> String:
	if share <= 0.0 or tier < 1:
		return ""
	return " [color=%s]+%d%%[/color]" % [Config.GEAR_TIER_COLORS[tier - 1][0], roundi(share * 100.0)]


## A number without a needless ".0".
static func num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


## Text safe inside a [hint=...] tag.
static func hint_text(t: String) -> String:
	return t.replace("[", "(").replace("]", ")").replace("\n", " ")
