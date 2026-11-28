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
var spawn_timer: float = 0.0
## Dens stay hidden in the fog until a hero or building sees them.
var discovered: bool = false
var _dying: float = -1.0


## spec (dens only): a MapLayout den entry overriding Config.DEN (kind, name, max_hp, ...).
func setup(k: String, spec: Dictionary = {}) -> Building:
	kind = k
	foot = footprint(kind)
	if kind == "lair":
		stats = Config.DEN.duplicate()
		stats.merge(spec, true)
		# Monster kinds without art yet spawn the fallback monster (and the den is named for it).
		var enemy: String = stats.get("kind", stats["enemy"])
		if not Config.ENEMIES.has(enemy):
			enemy = Config.FALLBACK_ENEMY
			stats["name"] = Config.DEN["name"]
		stats["enemy"] = enemy
		max_hp = stats["max_hp"]
		radius = stats["radius"]
		gold_reward = stats["gold_reward"]
		spawn_timer = stats["first_spawn_delay"]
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
	sprite.texture = texture_for(kind)
	sprite.offset = sprite_offset(sprite.texture)
	add_child(sprite)
	# Painted fire/lamp glow as real lights (unlit base art + animated emission + PointLight2D).
	# They live under the sprite, so a den hidden in the fog (invisible) emits nothing;
	# construction and destruction switch them off (_set_lights).
	BuildingLights.attach(sprite, kind)
	# The sprite origin is the ground center of the lot (meta "anchor", see sprite_offset), so the
	# shadow's base line is y = 0. Not static: fog (dens), construction alpha and death change it.
	# The art has no ground plinth, so (docs/ART-STANDARD.md, "Senke zgrada"):
	# - "foot" clips the cast shadow to sprite parts above the footprint's front edges, so no
	#   shadow appears in front of the walls;
	# - the contact blob is the ellipse inscribed in the footprint diamond (radii = foot * 0.7),
	#   so it never sticks out past the wall base.
	CastShadow.attach(sprite, {"static": false, "base_y": 0.0, "length": 0.32,
			"foot": foot, "contact": true, "contact_size": foot * 0.7})
	# Selection ring on the ground around the footprint (meta "ring").
	var ring := GroundRing.new()
	ring.entity = self
	add_child(ring)
	bar_height = -sprite.offset.y + sprite.texture.get_height() / 2.0 - 10.0
	_block_nav(true)
	super()


static func texture_for(k: String) -> Texture2D:
	return load("res://assets/buildings/%s.png" % k)


## Placement data written by tools/art/export_buildings.py (assets/buildings/<kind>_meta.json):
## anchor (sprite px on the ground center), foot, blockers, door, ring, lot_half, wear (world px).
static var _meta_cache: Dictionary = {}


static func meta(k: String) -> Dictionary:
	if _meta_cache.has(k):
		return _meta_cache[k]
	var m: Dictionary = {}
	var path := "res://assets/buildings/%s_meta.json" % k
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


## Building kind of a building texture (res://assets/buildings/<kind>.png).
static func kind_of(tex: Texture2D) -> String:
	return tex.resource_path.get_file().get_basename()


## Sprite offset that puts the meta anchor (ground center of the lot) on the node origin.
static func sprite_offset(tex: Texture2D) -> Vector2:
	var size := tex.get_size()
	var anchor := _vec(meta(kind_of(tex)).get("anchor"), Vector2(size.x / 2.0, size.y - size.x * 0.25))
	return size / 2.0 - anchor


## World rect the sprite of a `k` building standing at `pos` covers.
static func sprite_rect(k: String, pos: Vector2) -> Rect2:
	var tex := texture_for(k)
	var size := tex.get_size()
	return Rect2(pos + sprite_offset(tex) - size / 2.0, size)


## Nav footprint: iso diamond half extents around the building position.
static func footprint(k: String) -> Vector2:
	var w := float(texture_for(k).get_width())
	return _vec(meta(k).get("foot"), Vector2(w * 0.38, w * 0.19))


## Half width of the building's lot, for the spacing between buildings.
static func lot_half(k: String) -> float:
	return float(meta(k).get("lot_half", texture_for(k).get_width() * 0.5))


## Radius of the trampled ground around a newly placed building.
static func wear_radius(k: String) -> float:
	return float(meta(k).get("wear", texture_for(k).get_width() * 0.7))


## Selection ring [center relative to the position, radii].
static func ring_of(k: String) -> Array:
	var r: Dictionary = meta(k).get("ring", {})
	var f := footprint(k)
	return [_vec(r.get("center"), Vector2.ZERO), _vec(r.get("radii"), Vector2(f.x + 16.0, (f.x + 16.0) * 0.5))]


## Blocks (or frees) the nav cells of the footprint and of props outside the walls.
func _block_nav(solid: bool) -> void:
	var parts: Array = [[Vector2.ZERO, foot]]
	for b: Dictionary in meta(kind).get("blockers", []):
		parts.append([_vec(b.get("pos"), Vector2.ZERO), _vec(b.get("half"), Vector2.ZERO)])
	for part: Array in parts:
		var at: Vector2 = global_position + (part[0] as Vector2)
		if solid:
			Game.block_diamond(at, part[1])
		else:
			Game.unblock_diamond(at, part[1])


static func label_for(k: String) -> String:
	return Config.DEN["name"] if k == "lair" else Config.BUILDINGS[k]["name"]


func is_den() -> bool:
	return kind == "lair"


func display_name() -> String:
	return stats["name"]


## Hero class this guild trains, or "".
func recruits() -> String:
	return stats.get("recruits", "")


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


func _process(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta)
	var a := 0.55 if constructing else 1.0
	sprite.modulate = Color(1.0 + hit_flash * 3.0, 1.0 + hit_flash * 2.0, 1.0 + hit_flash * 2.0, a)
	if _dying >= 0.0:
		_dying += delta
		modulate.a = maxf(0.0, 1.0 - _dying / 1.5)
		if _dying > 1.5:
			queue_free()
		return
	if Game.over or not is_instance_valid(Game.kingdom) or not Game.kingdom.started:
		return
	if constructing:
		var step := delta / float(stats["build_time"])
		build_progress = minf(1.0, build_progress + step)
		# HP grows with progress; damage taken while building is kept.
		hp = minf(max_hp, hp + max_hp * (1.0 - Config.CONSTRUCTION_START_HEALTH) * step)
		if build_progress >= 1.0:
			constructing = false
			_set_lights(true)
			if not Game.kingdom.on_building_completed(self):
				Game.say("%s completed!" % display_name())
	elif is_den() and Game.grace_remaining() <= 0.0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = stats["spawn_interval"]
			if monsters().size() < int(stats["max_alive"]):
				var lvl := randi_range(int(stats["min_level"]), int(stats["max_level"])) + Game.den_growth
				spawn_monster(lvl)


func take_damage(amount: float, attacker: Entity) -> void:
	if is_den() and is_alive():
		# A den under attack sends out defenders quickly.
		spawn_timer = minf(spawn_timer, Config.DEN_DEFENSE_SPAWN_DELAY)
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


# --- Heroes, monsters ------------------------------------------------------------------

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
	return global_position + _vec(meta(kind).get("door"), Vector2(0, foot.y + 14.0))


## Random spot in front of the door (spawns).
func door() -> Vector2:
	return entrance() + Vector2(randf_range(-12.0, 12.0), randf_range(0.0, 4.0))


func spawn_monster(lvl: int) -> Monster:
	var m := Monster.new().setup(stats["enemy"], lvl, self)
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
	if is_den():
		var monster := Config.plural(stats["enemy"])
		return "Spawns %s until destroyed.\n%s out: %d\nKill reward (to the hero): %dg\n%s" % [
			monster.to_lower(), monster, monsters().size(), gold_reward, Config.bounty_line(bounty)]
	if constructing:
		return "Construction: %d%%" % int(build_progress * 100.0)
	match kind:
		"castle":
			return "Your seat of power. Earns %d gold per second.\nIf it falls, the battle is lost." % int(stats["income"])
		"blacksmith":
			var tier := int(stats["gear_tier"])
			return "Heroes buy weapons and armor here with their own gold.\nAvailable: %s, %s" % [
				Config.GEAR["weapon"][tier - 1]["name"], Config.GEAR["armor"][tier - 1]["name"]]
	var lines: Array[String] = []
	var cls := recruits()
	if cls != "":
		lines.append("%ss: %d/%d" % [Config.HEROES[cls]["name"], hero_count(), hero_capacity()])
	if kind == "tavern":
		lines.append("Wounded heroes with gold rest here.\nHealing %d/s  ·  Tax %d%%" % [
			int(stats["heal_rate"]), int(stats["tax"])])
	for a in Config.abilities_for(kind, level):
		var d: Dictionary = Config.ABILITIES[a]
		lines.append("[color=#9fd8ff]%s[/color]: %s" % [d["name"], d["description"]])
	return "\n".join(lines)


func actions() -> Array[String]:
	if is_den():
		return ["bounty"]
	var out: Array[String] = []
	for a: String in stats["actions"]:
		out.append(a)
	return out
