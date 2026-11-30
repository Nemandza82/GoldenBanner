class_name Building
extends Entity
## Kingdom buildings (castle, guilds, tavern, blacksmith) and monster dens ("lair").
## Stats come from Config.BUILDINGS / Config.DEN. Call setup() before add_child().

var kind: String = "castle"
var level: int = 1
## Current level's merged stats (Config.building_stats); for dens, Config.DEN.
var stats: Dictionary = {}
var constructing: bool = false
var build_progress: float = 1.0
var foot: Vector2 = Vector2(70, 35)
var sprite: Sprite2D
## Dens: seconds to the next spawn (counts only after the peaceful time).
## Dens stay hidden in the fog until a hero or building sees them.
var discovered: bool = false
## Heroes being trained here (hero classes, first = in training) and the time left on it.
var train_queue: Array[String] = []
var train_left: float = 0.0
## Timed upgrade to level + 1 (stats apply when finished); upgrade_paid is refunded partly
## on cancel.
var upgrading: bool = false
var upgrade_left: float = 0.0
var upgrade_total: float = 0.0
var upgrade_paid: int = 0
var _dying: float = -1.0
## Boss lairs: the boss has been sent out (once per match).
var boss_spawned: bool = false


## spec (dens only): a MapLayout den entry overriding Config.DEN (kind, name, max_hp, ...).
func setup(k: String, spec: Dictionary = {}) -> Building:
	kind = k
	foot = footprint(kind)
	if Config.LAIRS.has(kind):
		stats = Config.DEN.duplicate()
		stats.merge(spec, true)
		var lair: Dictionary = Config.LAIRS[kind]
		stats["name"] = spec.get("name", lair["name"]) if kind != "lair" else lair["name"]
		var enemies := MapFacts.den_enemies(kind, spec)
		stats["enemies"] = enemies
		# Boss lairs: one boss guards it (spawned when the peaceful time ends).
		stats["boss"] = lair.get("boss", "")
		stats["boss_level"] = int(spec.get("boss_level", lair.get("boss_level", 1)))
		stats["enemy"] = enemies[0]
		# Lair level I-III: more HP, stronger and more numerous spawns.
		var ll := clampi(int(spec.get("lair_level", 1)), 1, 3) - 1
		stats["lair_level"] = ll + 1
		stats["max_hp"] = float(stats["max_hp"]) * (1.0 + Config.LAIR_LEVEL["hp"] * ll)
		stats["min_level"] = int(stats["min_level"]) + Config.LAIR_LEVEL["monster_levels"] * ll
		stats["max_level"] = int(stats["max_level"]) + Config.LAIR_LEVEL["monster_levels"] * ll
		max_hp = stats["max_hp"]
		radius = stats["radius"]
		gold_reward = stats["gold_reward"]
		# Tutorial maps can show their dens from the start (map info "reveal_dens").
		discovered = bool(Game.map_value("reveal_dens", false))
		add_to_group("lairs")
	else:
		stats = Config.building_stats(kind, 1)
		max_hp = stats["max_hp"]
		radius = stats["radius"]
		add_to_group("buildings")
		if kind == "castle":
			add_to_group("castle")
		if stats.has("recruits"):
			add_to_group("guilds")
	return self


func _ready() -> void:
	sprite = Sprite2D.new()
	add_child(sprite)
	# Texture, placement data, lights and shadow of the current level's look (_apply_look).
	_apply_look(art_key(kind, art_level()))
	# Selection ring on the ground around the footprint (meta "ring").
	var ring := GroundRing.new()
	ring.entity = self
	add_child(ring)
	_block_nav(true)
	super()


# --- Art per kind and level ----------------------------------------------------------------
# Files in assets/buildings/ (tools/art/export_buildings.py): a kind with ONE look has
# <kind>.png + <kind>_meta.json; a kind with a look per level has <kind>_l1.png, <kind>_l2.png,
# ... (each with its own _meta.json and lights). The file stem is the "art key". A level without
# its own file uses the closest lower level's look; a kind without art uses its placeholder.

const ART_DIR := "res://assets/buildings/"
static var _art_cache: Dictionary = {}

## Art key of the look currently shown (set by _apply_look).
var look: String = ""


## Art key (file stem in assets/buildings) of kind `k` at level `lvl`. An art key passed as `k`
## resolves to itself.
static func art_key(k: String, lvl: int = 1) -> String:
	var ck := "%s@%d" % [k, lvl]
	if _art_cache.has(ck):
		return _art_cache[ck]
	var key := ""
	# assets/buildings/art_levels.json: {kind: [art level for level 1, 2, ...]} picks which
	# <kind>_l<N> look a level shows (shared art = shared meta); kinds not listed use their own level.
	var levels: Array = _art_levels().get(k, [])
	if not levels.is_empty():
		var n := int(levels[clampi(lvl, 1, levels.size()) - 1])
		if ResourceLoader.exists(ART_DIR + "%s_l%d.png" % [k, n]):
			lvl = n
	for l in range(lvl, 0, -1):
		if ResourceLoader.exists(ART_DIR + "%s_l%d.png" % [k, l]):
			key = "%s_l%d" % [k, l]
			break
	if key == "":
		key = Config.art_kind(k)
	_art_cache[ck] = key
	return key


static var _art_levels_data: Dictionary = {}
static var _art_levels_loaded := false


## Level-to-art table (assets/buildings/art_levels.json, see art_key).
static func _art_levels() -> Dictionary:
	if not _art_levels_loaded:
		_art_levels_loaded = true
		var f := FileAccess.open(ART_DIR + "art_levels.json", FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_art_levels_data = d
	return _art_levels_data


## True when kind `k` has its own art (one look or per level), i.e. no placeholder.
static func has_art(k: String) -> bool:
	return ResourceLoader.exists(ART_DIR + k + ".png") or ResourceLoader.exists(ART_DIR + k + "_l1.png") \
			or art_key(k, 1) != Config.art_kind(k)


## Sprite texture of kind `k` at level `lvl` (or of an art key).
static func texture_for(k: String, lvl: int = 1) -> Texture2D:
	return load(ART_DIR + art_key(k, lvl) + ".png")


## Level whose look is shown: the building level, for dens their lair level (I-III).
func art_level() -> int:
	return int(stats.get("lair_level", level))


## Switches to the current level's look if it changed (apply_level calls it). Nav blocking,
## lights and shadow follow the new footprint.
func refresh_look() -> void:
	if sprite == null:
		return
	var key := art_key(kind, art_level())
	if key == look:
		return
	var blocked := is_alive()
	if blocked:
		_block_nav(false)
	_apply_look(key)
	if blocked:
		_block_nav(true)


func _apply_look(key: String) -> void:
	look = key
	sprite.texture = texture_for(key)
	sprite.offset = sprite_offset(sprite.texture)
	foot = footprint(key)
	var old_lights := BuildingLights.of(sprite)
	if old_lights != null:
		old_lights.remove()
	var old_shadow := sprite.get_node_or_null("CastShadow")
	if old_shadow != null:
		sprite.remove_child(old_shadow)
		old_shadow.queue_free()
	# Painted fire/lamp glow as real lights (unlit base art + animated emission + PointLight2D).
	# They live under the sprite, so a den hidden in the fog (invisible) emits nothing;
	# construction and destruction switch them off (_set_lights).
	var bl := BuildingLights.attach(sprite, key)
	if bl != null and (constructing or not is_alive()):
		bl.set_enabled(false)
	# Animated chimney smoke (meta "smoke"), switched with the lights.
	var old_smoke := BuildingSmoke.of(sprite)
	if old_smoke != null:
		old_smoke.remove()
	var sm := BuildingSmoke.attach(sprite, meta(key))
	if sm != null and (constructing or not is_alive()):
		sm.set_enabled(false)
	# Waving pole flags (meta "flags"), still while the building is off.
	var old_flags := BuildingFlags.of(sprite)
	if old_flags != null:
		old_flags.remove()
	var fl := BuildingFlags.attach(sprite, meta(key))
	if fl != null and (constructing or not is_alive()):
		fl.set_enabled(false)
	# The sprite origin is the ground center of the lot (meta "anchor", see sprite_offset), so the
	# shadow's base line is y = 0. Not static: fog (dens), construction alpha and death change it.
	# The art has no ground plinth, so (docs/ART-STANDARD.md, "Senke zgrada"):
	# - "foot" clips the cast shadow to sprite parts above the footprint's centre line, so no
	#   shadow appears in front of the walls;
	# - the contact blob is an ellipse inside the footprint diamond, shifted up behind the front
	#   walls, so it never sticks out past the wall base.
	CastShadow.attach(sprite, {"static": false, "base_y": 0.0, "length": 0.32,
			"foot": foot, "contact": true, "contact_size": foot * 0.55,
			"contact_offset": Vector2(0.0, -foot.y * 0.3)})
	bar_height = -sprite.offset.y + sprite.texture.get_height() / 2.0 - 10.0


## Placement data written by tools/art/export_buildings.py (assets/buildings/<kind>_meta.json):
## anchor (sprite px on the ground center), foot, blockers, door, ring, lot_half, wear (world px).
static var _meta_cache: Dictionary = {}


static func meta(kind_or_key: String, lvl: int = 1) -> Dictionary:
	var k := art_key(kind_or_key, lvl)
	if _meta_cache.has(k):
		return _meta_cache[k]
	var m: Dictionary = {}
	var path := ART_DIR + "%s_meta.json" % k
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			m = parsed
	if m.is_empty():
		push_warning("Building meta missing: " + path)
	_meta_cache[k] = m
	return m


static func _vec(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback


## Art key of a building texture (res://assets/buildings/<key>.png).
static func kind_of(tex: Texture2D) -> String:
	return tex.resource_path.get_file().get_basename()


## Sprite offset that puts the meta anchor (ground center of the lot) on the node origin.
static func sprite_offset(tex: Texture2D) -> Vector2:
	var size := tex.get_size()
	var anchor := _vec(meta(kind_of(tex)).get("anchor"), Vector2(size.x / 2.0, size.y - size.x * 0.25))
	return size / 2.0 - anchor


## World rect the sprite of a `k` building standing at `pos` covers.
static func sprite_rect(k: String, pos: Vector2, lvl: int = 1) -> Rect2:
	var tex := texture_for(k, lvl)
	var size := tex.get_size()
	return Rect2(pos + sprite_offset(tex) - size / 2.0, size)


# --- Placement spacing: the drawn silhouette ------------------------------------------------
# Ground diamonds alone let two tall sprites stand so close that one hides most of the other
# (a Tavern beside a Warriors' Guild fused into one block). Placement therefore also compares the
# sprites as drawn: each look's opaque pixels, per SIL_COL-px column, as [top, bottom] relative to
# the ground anchor. A kind's silhouette is the union over EVERY look it can reach (all levels),
# so an upgrade can never grow into a neighbour. Used by Kingdom.placement_error and
# tools/check_spacing.gd.

const SIL_COL := 8
## Alpha above which a pixel counts as part of the building (soft edges and glow below it).
const SIL_ALPHA := 0.16
static var _sil_cache: Dictionary = {}


## Every art key kind `k` can show: all levels of a town building, lair levels I-III, or the one look.
static func art_keys_of(k: String) -> Array[String]:
	var n := 3
	if Config.BUILDINGS.has(k):
		n = Config.max_level(k)
	var out: Array[String] = []
	for l in range(1, n + 1):
		var key := art_key(k, l)
		if not out.has(key):
			out.append(key)
	return out


## Silhouette of an art key or of a kind (union of its looks): {column: Vector2(top, bottom)},
## column c covers x in [c * SIL_COL, (c + 1) * SIL_COL) relative to the anchor; y relative to it.
static func silhouette(k: String) -> Dictionary:
	if _sil_cache.has(k):
		return _sil_cache[k]
	var out: Dictionary = {}
	# A kind (town building or lair) unions all its looks; anything else is one art key.
	var is_kind := Config.BUILDINGS.has(k) or Config.LAIRS.has(k)
	var keys: Array[String] = art_keys_of(k) if is_kind else [k]
	for key in keys:
		var tex := texture_for(key)
		var img := tex.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var anchor := tex.get_size() / 2.0 - sprite_offset(tex)
		for x in img.get_width():
			var top := -1
			var bottom := -1
			for y in img.get_height():
				if img.get_pixel(x, y).a > SIL_ALPHA:
					if top < 0:
						top = y
					bottom = y + 1
			if top < 0:
				continue
			var c := floori((x - anchor.x) / SIL_COL)
			var span := Vector2(top - anchor.y, bottom - anchor.y)
			if out.has(c):
				var o: Vector2 = out[c]
				span = Vector2(minf(o.x, span.x), maxf(o.y, span.y))
			out[c] = span
	_sil_cache[k] = out
	return out


static func silhouette_area(sil: Dictionary) -> float:
	var a := 0.0
	for c: int in sil:
		var s: Vector2 = sil[c]
		a += (s.y - s.x) * SIL_COL
	return a


## How much of the BACK building (the one standing higher on screen, drawn first) the other
## covers: overlap area of the two silhouettes / the back one's area (0..1). `sa`, `sb` are
## silhouettes, `pa`, `pb` the ground positions.
static func silhouette_cover(sa: Dictionary, pa: Vector2, sb: Dictionary, pb: Vector2) -> float:
	var shift := (pb - pa) / float(SIL_COL)
	var overlap := 0.0
	for c: int in sa:
		var cb := roundi(c - shift.x)
		if not sb.has(cb):
			continue
		var a: Vector2 = sa[c]
		var b: Vector2 = sb[cb]
		var top := maxf(a.x, b.x + pb.y - pa.y)
		var bottom := minf(a.y, b.y + pb.y - pa.y)
		if bottom > top:
			overlap += (bottom - top) * SIL_COL
	if overlap <= 0.0:
		return 0.0
	var back := sb if pb.y < pa.y else sa
	return overlap / maxf(1.0, silhouette_area(back))


## Ground parts used for spacing, over every look the kind can reach: [[offset, half extents]];
## index 0 is the core footprint (the biggest look's), then every look's ground props
## (meta "blockers": a wagon, a fence) that stand outside the core.
static func ground_parts(k: String) -> Array:
	var ck := "parts:" + k
	if _sil_cache.has(ck):
		return _sil_cache[ck]
	var core := Vector2.ZERO
	var props: Array = []
	for key in art_keys_of(k):
		core = core.max(footprint(key))
		for b: Dictionary in meta(key).get("blockers", []):
			props.append([_vec(b.get("pos"), Vector2.ZERO), _vec(b.get("half"), Vector2.ZERO)])
	var out: Array = [[Vector2.ZERO, core]]
	out.append_array(props)
	_sil_cache[ck] = out
	return out


## Door points (relative to the anchor) of every look kind `k` can reach.
static func door_offsets(k: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for key in art_keys_of(k):
		var d := door_offset(key)
		if not out.has(d):
			out.append(d)
	return out


## Nav footprint: iso diamond half extents around the building position.
static func footprint(k: String, lvl: int = 1) -> Vector2:
	var w := float(texture_for(k, lvl).get_width())
	return _vec(meta(k, lvl).get("foot"), Vector2(w * 0.38, w * 0.19))


## Door point relative to the ground anchor (meta "door"), before the building exists.
static func door_offset(k: String, lvl: int = 1) -> Vector2:
	var f := footprint(k, lvl)
	return _vec(meta(k, lvl).get("door"), Vector2(0, f.y + 14.0))


## Half width of the building's lot (build zone radius), not used for spacing.
static func lot_half(k: String, lvl: int = 1) -> float:
	return float(meta(k, lvl).get("lot_half", texture_for(k, lvl).get_width() * 0.5))


## Radius of the trampled ground around a newly placed building.
static func wear_radius(k: String, lvl: int = 1) -> float:
	return float(meta(k, lvl).get("wear", texture_for(k, lvl).get_width() * 0.7))


## Selection ring [center relative to the position, radii].
static func ring_of(k: String, lvl: int = 1) -> Array:
	var r: Dictionary = meta(k, lvl).get("ring", {})
	var f := footprint(k, lvl)
	return [_vec(r.get("center"), Vector2.ZERO), _vec(r.get("radii"), Vector2(f.x + 16.0, (f.x + 16.0) * 0.5))]


## Blocks (or frees) the nav cells of the footprint and of props outside the walls.
func _block_nav(solid: bool) -> void:
	var parts: Array = [[Vector2.ZERO, foot]]
	for b: Dictionary in meta(look if look != "" else kind).get("blockers", []):
		parts.append([_vec(b.get("pos"), Vector2.ZERO), _vec(b.get("half"), Vector2.ZERO)])
	for part: Array in parts:
		var at: Vector2 = global_position + (part[0] as Vector2)
		if solid:
			Game.block_diamond(at, part[1])
		else:
			Game.unblock_diamond(at, part[1])


static func label_for(k: String) -> String:
	return Config.DEN["name"] if k == "lair" else Config.BUILDINGS[k]["name"]


## "bandits and cave trolls" for a lair's spawn list.
func spawns_text() -> String:
	var names: Array[String] = []
	for e: String in stats.get("enemies", [stats.get("enemy", "wolf")]):
		var n := Config.plural(e).to_lower()
		if not names.has(n):
			names.append(n)
	return " and ".join(names)


func is_den() -> bool:
	return Config.LAIRS.has(kind)


func display_name() -> String:
	return stats["name"]


## Hero class this guild trains, or "". The Monastery (Config "orders") trains the order chosen
## by the first recruit on this map (Kingdom.monastery_order), its first order until then.
func recruits() -> String:
	if stats.has("orders") and is_instance_valid(Game.kingdom) and Game.kingdom.monastery_order != "":
		return Game.kingdom.monastery_order
	return stats.get("recruits", "")


## The class a recruit action hires: "recruit_alt" = the Monastery's other order.
func recruit_class(action: String) -> String:
	if action == "recruit_alt" and stats.has("orders"):
		return str((stats["orders"] as Array)[1])
	return recruits()


## True while the Monastery's orders are both still open (nobody recruited there on this map).
func order_open() -> bool:
	return stats.has("orders") and is_instance_valid(Game.kingdom) and Game.kingdom.monastery_order == ""


func is_ready() -> bool:
	return is_alive() and not constructing


# --- Construction & levels ------------------------------------------------------------

## A newly placed building starts with low HP, can't act and finishes after its build time.
func start_construction() -> void:
	var t: float = stats.get("build_time", 0.0)
	if t <= 0.0:
		return
	_set_lights(false)
	constructing = true
	build_progress = 0.0
	hp = max_hp * Config.CONSTRUCTION_START_HEALTH


## Applies the current level's stats; the max HP increase is added to current HP.
func apply_level() -> void:
	var s := Config.building_stats(kind, level)
	hp += float(s["max_hp"]) - max_hp
	max_hp = s["max_hp"]
	stats = s
	refresh_look()


func _process(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta)
	var a := 0.55 if constructing else 1.0
	# A building under upgrade is slightly dimmed (work in progress).
	var dim := 0.8 if upgrading else 1.0
	sprite.modulate = Color(dim + hit_flash * 3.0, dim + hit_flash * 2.0, dim + hit_flash * 2.0, a) * Config.art_tint(kind)
	if _dying >= 0.0:
		_dying += delta
		modulate.a = maxf(0.0, 1.0 - _dying / 1.5)
		if _dying > 1.5:
			queue_free()
		return
	if Game.over or not is_instance_valid(Game.kingdom) or not Game.kingdom.started:
		return
	if constructing:
		var step := delta * work_multiplier() / float(stats["build_time"])
		build_progress = minf(1.0, build_progress + step)
		# HP grows with progress; damage taken while building is kept.
		hp = minf(max_hp, hp + max_hp * (1.0 - Config.CONSTRUCTION_START_HEALTH) * step)
		if build_progress >= 1.0:
			constructing = false
			_set_lights(true)
			if not Game.kingdom.on_building_completed(self):
				Game.say("%s completed!" % display_name())
	elif upgrading:
		upgrade_left -= delta * work_multiplier()
		if upgrade_left <= 0.0:
			_finish_upgrade()
	elif not train_queue.is_empty() and not is_den():
		train_left -= delta
		if train_left <= 0.0:
			var cls: String = train_queue.pop_front()
			var h := Game.kingdom.spawn_hero(cls, self)
			Game.say("%s the %s is ready!" % [h.hero_name, h.class_label()])
			if not train_queue.is_empty():
				train_left = train_time(train_queue[0])
	if is_den() and not constructing and Game.grace_remaining() <= 0.0 and lair_state != "sealed":
		if str(stats.get("boss", "")) != "" and not boss_spawned:
			spawn_boss_now()
		# (Lairs keep no guards: their monsters only come out with the waves, WaveTable.)


## Seconds to train a hero of `cls`.
static func train_time(cls: String) -> float:
	return float(Config.HEROES[cls].get("train_time", 15.0))


func queue_hero(cls: String) -> void:
	if train_queue.is_empty():
		train_left = train_time(cls)
	train_queue.append(cls)


## Removes the last queued hero; returns its class ("" if none).
func unqueue_hero() -> String:
	if train_queue.is_empty():
		return ""
	var cls: String = train_queue.pop_back()
	if train_queue.is_empty():
		train_left = 0.0
	return cls


func start_upgrade(paid: int) -> void:
	upgrading = true
	upgrade_paid = paid
	upgrade_total = float(Config.building_stats(kind, level + 1).get("upgrade_time", 60.0))
	upgrade_left = upgrade_total


func cancel_upgrade() -> int:
	upgrading = false
	var refund := int(upgrade_paid * Config.UPGRADE_CANCEL_REFUND)
	upgrade_paid = 0
	return refund


func _finish_upgrade() -> void:
	upgrading = false
	upgrade_paid = 0
	level += 1
	apply_level()
	Game.kingdom.on_upgraded(self)


## 0..1 progress of what the building is busy with (upgrade, else training), -1 if idle.
func activity_fraction() -> float:
	if upgrading and upgrade_total > 0.0:
		return 1.0 - upgrade_left / upgrade_total
	if not train_queue.is_empty():
		var total := train_time(train_queue[0])
		return 1.0 - train_left / total
	return -1.0


## Panel line for the current activity, or "".
func activity_text() -> String:
	if upgrading:
		return "Upgrading to Lv%d  %d%%%s" % [level + 1, int(100.0 * (1.0 - upgrade_left / maxf(1.0, upgrade_total))), _work_note()]
	if not train_queue.is_empty():
		var total := train_time(train_queue[0])
		var t := "Training %s  %d/%d s" % [Config.HEROES[train_queue[0]]["name"], int(total - train_left), int(total)]
		if train_queue.size() > 1:
			t += "  (+%d queued)" % (train_queue.size() - 1)
		return t
	return ""


## Quest lair state (Scenario, docs/CAMPAIGN-DESIGN.md 0.2): "awake" (normal), "dormant" (keeps
## its monsters at home, sends no waves, heroes leave it alone unless it has a bounty; the first
## blow wakes it) or "sealed" (no spawns, can't be harmed or bountied, does not count; only an
## event wakes it).
var lair_state: String = "awake"
var _state_label: Label = null


func set_lair_state(s: String) -> void:
	lair_state = s
	if s == "sealed":
		bounty = 0
	if s != "awake" and _state_label == null:
		_state_label = Label.new()
		_state_label.add_theme_font_size_override("font_size", 15)
		_state_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_state_label.add_theme_constant_override("outline_size", 4)
		_state_label.position = Vector2(-40, -foot.y - 70)
		_state_label.z_index = 40
		add_child(_state_label)
	if _state_label != null:
		_state_label.visible = s != "awake"
		_state_label.text = "Sealed" if s == "sealed" else "Sleeping"
		_state_label.add_theme_color_override("font_color", Color(0.75, 0.7, 0.95) if s == "sealed" else Color(0.7, 0.85, 1.0))


## Sends out this lair's boss now (also from a quest event: Scenario spawn_boss).
func spawn_boss_now() -> void:
	if str(stats.get("boss", "")) == "" or boss_spawned:
		return
	boss_spawned = true
	var boss := spawn_monster(int(stats.get("boss_level", 1)), stats["boss"])
	# Campaign maps may give the boss its own numbers ("boss_stats": {max_hp, damage}).
	var bs: Dictionary = stats.get("boss_stats", {})
	if bs.has("max_hp"):
		boss.max_hp = float(bs["max_hp"])
		boss.hp = boss.max_hp
	if bs.has("damage"):
		boss.damage = float(bs["damage"])
	boss.visible = true


## Boss lairs can't be harmed while their boss lives (or has not come out yet): the boss must
## fall for the map to be won.
func guarded() -> bool:
	if str(stats.get("boss", "")) == "":
		return false
	return not boss_spawned or living_boss() != null


## The living boss of this lair (also while it hides inside), or null.
func living_boss() -> Monster:
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.is_boss() and m.den == self and m.is_alive():
			return m
	return null


func is_targetable() -> bool:
	if lair_state == "sealed" or (lair_state == "dormant" and bounty <= 0):
		return false
	return is_alive() and not guarded()


func take_damage(amount: float, attacker: Entity) -> void:
	if is_den() and lair_state == "sealed":
		return
	if is_den() and lair_state == "dormant":
		set_lair_state("awake")  # the first blow wakes it
	if is_den() and guarded():
		return
	if is_den() and bool(Game.map_value("soak", false)):
		return  # endurance test (main.gd --soak): lairs stand forever
	super(amount, attacker)


func _die() -> void:
	_set_lights(false)
	_dying = 0.0
	overlay.visible = false
	_block_nav(false)


## Turns the building's lights (PointLight2D + animated emission layer) on or off.
func _set_lights(on: bool) -> void:
	var bl := BuildingLights.of(sprite)
	if bl != null:
		bl.set_enabled(on)
	var sm := BuildingSmoke.of(sprite)
	if sm != null:
		sm.set_enabled(on)
	var fl := BuildingFlags.of(sprite)
	if fl != null:
		fl.set_enabled(on)


# --- Heroes, monsters ------------------------------------------------------------------

## Construction / upgrade speed: 0 without workers on site, else the sum of Config.WORK_RATE
## for each working worker (diminishing returns).
func work_multiplier() -> float:
	var m := 0.0
	for i in mini(workers_on_site(), Config.WORK_RATE.size()):
		m += float(Config.WORK_RATE[i])
	return m


func workers_on_site() -> int:
	var n := 0
	for w in get_tree().get_nodes_in_group("workers"):
		var wk := w as Worker
		if wk.working and wk.site == self:
			n += 1
	return n


## Panel suffix for a site: who works on it, or that it waits for them.
func _work_note() -> String:
	var n := workers_on_site()
	if n == 0:
		return "  ·  [color=#ff9a6a]Waiting for workers[/color]"
	return "  ·  %d worker%s" % [n, "" if n == 1 else "s"]


func hero_count() -> int:
	var c := 0
	for n in get_tree().get_nodes_in_group("heroes"):
		if (n as Hero).home == self:
			c += 1
	return c


func hero_capacity() -> int:
	return int(stats.get("hero_capacity", 0))


func monsters() -> Array[Monster]:
	var out: Array[Monster] = []
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.den == self:
			out.append(m)
	return out


## Fixed point in front of the door where heroes rest, shop or gather (meta "door", walkable).
func entrance() -> Vector2:
	return global_position + _vec(meta(look if look != "" else kind).get("door"), Vector2(0, foot.y + 14.0))


## Random spot in front of the door (spawns).
## A spot around the building's base for helper `index` (workers): points spread on an ellipse
## just outside the footprint, front half first, moved to the nearest walkable cell.
func work_point(index: int) -> Vector2:
	var angles := [0.5, 0.25, 0.75, 0.0, 1.0, 0.12, 0.88, 0.38, 0.62]
	var a: float = PI * float(angles[index % angles.size()])
	var p := global_position + Vector2(cos(a) * (foot.x + 22.0), sin(a) * (foot.y + 16.0))
	return Game.nearest_open_point(p)


## A waiting spot in front of the door for visitor `index` (resting heroes), so they don't all
## pile up on one point.
func door_spot(index: int) -> Vector2:
	var col := (index % 5) - 2
	var row := (index / 5) % 2
	return Game.nearest_open_point(entrance() + Vector2(col * 14.0, row * 12.0))


func door() -> Vector2:
	return entrance() + Vector2(randf_range(-12.0, 12.0), randf_range(0.0, 4.0))


## kind: a specific monster kind (raid packs), else a random one from the lair's list.
func spawn_monster(lvl: int, kind: String = "") -> Monster:
	var enemies: Array = stats.get("enemies", [stats["enemy"]])
	var m := Monster.new().setup(kind if kind != "" else enemies.pick_random(), lvl, self)
	m.position = door()
	m.visible = false
	get_parent().add_child(m)
	return m


# --- Selection panel ---------------------------------------------------------------------

func subtitle() -> String:
	if is_den():
		return "Enemy lair"
	if constructing:
		return "Building  ·  Under construction"
	return "Building  ·  Level %d" % level


func describe() -> String:
	if is_den() and lair_state == "sealed":
		return "[color=#bfb3f2]Sealed.[/color] Something keeps this place shut; it can't be harmed or bountied for now."
	if is_den() and lair_state == "dormant":
		return ("[color=#b3d9ff]Sleeping.[/color] Its monsters stay at home and heroes leave it alone. A bounty sends "
			+ "heroes in, and the first blow wakes it.\n") + Config.bounty_line(bounty)
	if is_den():
		var next := WaveTable.describe(Game.kingdom.burst_group(self)) if is_instance_valid(Game.kingdom) else "nothing"
		return "Lair level %s.\nNext wave from here: %s\nWhen destroyed: these burst out now.\nKill reward (to the hero): %dg\n%s" % [
			["I", "II", "III"][int(stats.get("lair_level", 1)) - 1], next, gold_reward, Config.bounty_line(bounty)]
	if constructing:
		return "Construction: %d%%%s
Workers build it; more workers build faster." % [int(build_progress * 100.0), _work_note()]
	var busy := activity_text()
	if busy != "":
		return "[color=#ffd250]%s[/color]
%s" % [busy, _describe_plain()]
	return _describe_plain()


func _describe_plain() -> String:
	match kind:
		"castle":
			var t := "Your seat of power. Earns %d gold per second.\nIf it falls, the battle is lost." % int(stats["income"])
			if is_instance_valid(Game.kingdom):
				t += "\n" + Game.kingdom.workers_text()
			return t
		"blacksmith":
			return "Heroes buy weapons and armor here with their own gold.\n" + Config.shop_list(kind, int(stats["gear_tier"]))
		"marketplace":
			return "Earns %d gold per second. Heroes buy healing potions here.\n" % int(stats["income"]) \
					+ Config.shop_list(kind, int(stats["potion_tier"]))
		"guard_tower":
			return "Shoots nearby monsters.\nDamage %d  ·  Range %d  ·  Sight %d  ·  every %.1f s" % [
				int(stats["damage"]), int(stats["range"]), int(Config.building_sight(self)), float(stats["cooldown"])]
	var lines: Array[String] = []
	var cls := recruits()
	if stats.has("orders"):
		if order_open():
			lines.append("Monks or Priestesses: the first order you recruit stays, the other leaves for this map.")
		else:
			var gone := ""
			for o: String in stats["orders"]:
				if o != cls:
					gone = o
			lines.append("The %s left: you favoured the %s." % [Config.hero_plural(gone), Config.hero_plural(cls)])
	if cls != "":
		var training := "" if train_queue.is_empty() else "  (+%d in training)" % train_queue.size()
		if is_instance_valid(Game.kingdom):
			var homeless := Game.kingdom.orphans_of(cls).size()
			if homeless > 0:
				training += "  (+%d without a guild)" % homeless
		# "Mages: 1/1 (Lv2: 2)": the next level that opens another slot.
		var more := ""
		for l in range(level + 1, Config.max_level(kind) + 1):
			var cap := int(Config.building_stats(kind, l).get("hero_capacity", 0))
			if cap > hero_capacity():
				more = "  (Lv%d: %d)" % [l, cap]
				break
		lines.append("%s: %d/%d%s%s" % [Config.hero_plural(cls), hero_count(), hero_capacity(), more, training])
	if kind == "tavern":
		lines.append("Wounded heroes with gold rest here.\nHealing %d/s  ·  Tax %d%%" % [
			int(stats["heal_rate"]), int(stats["tax"])])
	for a in Config.abilities_for(kind, level, recruits()):
		var d: Dictionary = Config.ABILITIES[a]
		lines.append("[color=#9fd8ff]%s[/color]: %s" % [d["name"], d["description"]])
	return "\n".join(lines)


func actions() -> Array[String]:
	if is_den():
		return [] if lair_state == "sealed" else ["bounty"]
	var out: Array[String] = []
	for a: String in stats["actions"]:
		out.append(a)
		if a == "recruit" and order_open():
			out.append("recruit_alt")
	if not train_queue.is_empty():
		out.append("cancel_train")
	if upgrading:
		out.append("cancel_upgrade")
	return out
