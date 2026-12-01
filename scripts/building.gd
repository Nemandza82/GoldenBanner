class_name Building
extends Entity
## Kingdom buildings (castle, guilds, tavern, blacksmith) and monster dens ("lair").
## Stats come from Config.BUILDINGS / Config.DEN. Call setup() before add_child().

var kind: String = "castle"
var level: int = 1
## Current level's merged stats (Config.building_stats); for dens, Config.DEN.
var stats: Dictionary = {}
var constructing: bool = false
## Gold paid for this building (construction cancel refunds a share of it).
var build_paid: int = 0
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
		# The layout's name (Dire Den, Howling Den, ...: the one MapFacts, the guide and the
		# scenario texts use), else the lair type's.
		stats["name"] = str(spec.get("name", lair["name"]))
		var enemies := MapFacts.den_enemies(kind, spec)
		stats["enemies"] = enemies
		# Boss lairs: one boss guards it (spawned when the peaceful time ends).
		stats["boss"] = lair.get("boss", "")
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
	# (Only files: asking art_key here recursed forever for a kind without art: art_key ->
	# Config.art_kind -> has_art.)
	if ResourceLoader.exists(ART_DIR + k + ".png"):
		return true
	for l in range(1, 5):
		if ResourceLoader.exists(ART_DIR + "%s_l%d.png" % [k, l]):
			return true
	return false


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


# --- Placement spacing: the drawn base ----------------------------------------------------
# Spacing compares each building's BASE: the ground outline of what is really drawn, not the
# smaller nav footprint (a Tavern's base is its walls plus the wagon and terrace beside it; with
# the nav footprint alone a Tavern could stand inside the Warriors' Guild's drawn walls). The base
# is a box around the anchor: as wide as the drawn walls and props at ground level, from the
# hidden back corner (the walls' foot, meta "foot") to the lowest drawn pixel. It is the union over EVERY look the kind can reach, so an
# upgrade never grows into a neighbour. Kingdom.spacing_conflict keeps bases Config.BUILD_GAP
# apart; tools/check_spacing.gd checks that this keeps side-by-side sprites apart.

## Rows of the sprite counted as the base: from this far above the anchor down to the bottom
## (walls at ground level, stairs, fences, a wagon; roofs and towers are higher up).
const BASE_BAND := 12.0
## The iso ground line climbs toward the side and back corners: a column whose lowest drawn pixel
## (where it stands on the ground) is within BASE_BAND + BASE_SLOPE x its distance from the anchor
## also widens the base (the outer wall feet a flat band missed: Tavern + Berserker Lodge).
const BASE_SLOPE := 0.25
## Alpha above which a pixel counts as drawn (soft edges and glow below it).
const BASE_ALPHA := 0.16
static var _base_cache: Dictionary = {}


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


## The base of kind `k` (or of one art key): Vector4(left, back, right, front) distances of the
## box's edges from the anchor, in px (see the section comment).
static func base_of(k: String) -> Vector4:
	if _base_cache.has(k):
		return _base_cache[k]
	var is_kind := Config.BUILDINGS.has(k) or Config.LAIRS.has(k)
	var keys: Array[String] = art_keys_of(k) if is_kind else [k]
	var lft := 0.0
	var rgt := 0.0
	var front := 0.0
	var back := 0.0
	for key in keys:
		var f := footprint(key)
		lft = maxf(lft, f.x)
		rgt = maxf(rgt, f.x)
		front = maxf(front, f.y)
		back = maxf(back, f.y)
		for b: Dictionary in meta(key).get("blockers", []):
			var bp := _vec(b.get("pos"), Vector2.ZERO)
			var bh := _vec(b.get("half"), Vector2.ZERO)
			lft = maxf(lft, bh.x - bp.x)
			rgt = maxf(rgt, bp.x + bh.x)
			front = maxf(front, bp.y + bh.y)
			back = maxf(back, bh.y - bp.y)
		var tex := texture_for(key)
		var img := tex.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var anchor := tex.get_size() / 2.0 - sprite_offset(tex)
		for y in range(maxi(0, floori(anchor.y - BASE_BAND)), img.get_height()):
			for x in img.get_width():
				if img.get_pixel(x, y).a > BASE_ALPHA:
					lft = maxf(lft, anchor.x - x)
					rgt = maxf(rgt, x + 1 - anchor.x)
					front = maxf(front, y + 1 - anchor.y)
		for x in img.get_width():
			var foot := -1
			for y in range(img.get_height() - 1, -1, -1):
				if img.get_pixel(x, y).a > BASE_ALPHA:
					foot = y
					break
			if foot >= 0 and foot + 1 - anchor.y >= -(BASE_BAND + BASE_SLOPE * absf(x + 0.5 - anchor.x)):
				lft = maxf(lft, anchor.x - x)
				rgt = maxf(rgt, x + 1 - anchor.x)
	# The back corner is hidden behind the walls: it comes from the walls' foot (meta "foot") and
	# the blockers above, not from the drawn width (props like a wagon widened the guess and
	# pushed the next building far forward, user 2026-12-01).
	var out := Vector4(lft, back, rgt, front)
	_base_cache[k] = out
	return out


## The base of kind `k` standing at `pos` as a polygon, grown by `gap` (x) and gap / 2 (y).
## A box, not an iso diamond: diamonds slide past each other on the diagonal, so two buildings
## a little apart in depth could still stand half in front of each other (the Tavern beside the
## Warriors' Guild). With boxes, buildings either stand clearly side by side or clearly one
## behind the other.
static func base_polygon(k: String, pos: Vector2, gap: float = 0.0) -> PackedVector2Array:
	var b := base_of(k)
	var l := -b.x - gap
	var r := b.z + gap
	var t := -b.y - gap * 0.5
	var d := b.w + gap * 0.5
	return PackedVector2Array([pos + Vector2(l, t), pos + Vector2(r, t), pos + Vector2(r, d), pos + Vector2(l, d)])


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


## The kingdom's share (%) of what heroes spend here: the level's "tax", else Config.SHOP_TAX.
## The one source for every purchase (gear, potions, services, tavern rest and drinks).
func tax_rate() -> float:
	return float(stats.get("tax", Config.SHOP_TAX))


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
	var boss := spawn_monster(1, stats["boss"])
	apply_boss_numbers(boss)
	boss.visible = true


## A unique boss has no level: campaign maps use its ENEMIES numbers; random maps the block for
## their size (Config.boss_block) x the difficulty (Config.BOSS_DIFFICULTY_MULT).
static func apply_boss_numbers(boss: Monster) -> void:
	if not Game.skirmish or Game.layout == null:
		return
	var blk := Config.boss_block(boss.enemy_kind, ZoneGen.size_name(Game.layout.size))
	if blk.is_empty():
		return
	var diff := clampi(int(Game.map_value("difficulty", Difficulty.NORMAL)), 0, 4)
	boss.max_hp = float(blk["max_hp"]) * float(Config.BOSS_DIFFICULTY_MULT["hp"][diff])
	boss.hp = boss.max_hp
	boss.damage = float(blk["damage"]) * float(Config.BOSS_DIFFICULTY_MULT["damage"][diff])
	boss.set_meta("boss_xp", int(blk["xp"]))
	boss.set_meta("summon_level", int(blk["summon_level"]))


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
	# Sleeping (dormant) lairs can be attacked: the first blow wakes it and its next wave group
	# pours out at once (Kingdom.wake_lair). Sealed lairs take no damage at all.
	if is_den() and lair_state == "dormant":
		set_lair_state("awake")
		if is_instance_valid(Game.kingdom):
			Game.kingdom.wake_lair(self)
	if is_den() and guarded():
		return
	if is_den() and bool(Game.map_value("soak", false)):
		return  # endurance test (main.gd --soak): lairs stand forever
	super(amount, attacker)


## A cancelled building site goes away like a destroyed building (nav freed, out of every
## group, fades) but without the kingdom's "destroyed" handling: no message, no loss counted.
func dismantle() -> void:
	hp = 0.0
	bounty = 0
	for g in get_groups():
		remove_from_group(g)
	died.emit(self)
	_die()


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
		return ("[color=#b3d9ff]Sleeping.[/color] Heroes leave it alone. A bounty sends them in: the first blow "
			+ "wakes it and its brood pours out.\n") + Config.bounty_line(bounty, self)
	if is_den():
		return "Lair level %s.\nKill reward (to the hero): %dg\n%s" % [
			["I", "II", "III"][int(stats.get("lair_level", 1)) - 1], gold_reward, Config.bounty_line(bounty, self)]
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
			# (The item list itself is the panel's shop block: SelectionPanel._refresh_shop.)
			return "Heroes buy gear for their class here with their own gold (Monks get theirs free)."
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
	# Services sold here (Tavern, Monastery; every guild to its own heroes).
	var sv := Config.service_lines(kind, level, cls != "")
	if sv != "":
		lines.append(sv)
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
	if constructing and kind != "castle":
		out.append("cancel_build")
	return out
