class_name Building
extends Entity
## Castle, hero guilds and the wolf lair. Call setup() before add_child().

const MAX_HEROES_PER_GUILD := 5
const MAX_WOLVES_PER_LAIR := 3
## label, max hp, interaction radius. The nav footprint and the sprite anchor are derived from
## the texture width: sprites stand on an isometric diamond base whose center is the origin.
const INFO := {
	"castle": {"label": "Castle", "hp": 1500.0, "radius": 64.0},
	"guild_warrior": {"label": "Warriors' Guild", "hp": 450.0, "radius": 56.0},
	"tavern": {"label": "Tavern", "hp": 400.0, "radius": 56.0},
	"blacksmith": {"label": "Blacksmith", "hp": 350.0, "radius": 50.0},
	"lair": {"label": "Wolf Den", "hp": 650.0, "radius": 58.0},
}
const TAX_GOLD := 10
const TAX_TIME := 4.0
const SPAWN_TIME := 10.0

var kind: String = "castle"
var foot: Vector2 = Vector2(70, 35)
var sprite: Sprite2D
var _timer: float = 0.0
var _dying: float = -1.0


func setup(k: String) -> Building:
	kind = k
	var info: Dictionary = INFO[kind]
	max_hp = info["hp"]
	radius = info["radius"]
	foot = footprint(kind)
	match kind:
		"castle":
			add_to_group("buildings")
			add_to_group("castle")
		"guild_warrior", "tavern":
			add_to_group("buildings")
			add_to_group("guilds")
		"blacksmith":
			add_to_group("buildings")
		"lair":
			add_to_group("lairs")
	return self


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/buildings/%s.png" % kind)
	sprite.offset = sprite_offset(sprite.texture)
	add_child(sprite)
	bar_height = -sprite.offset.y + sprite.texture.get_height() / 2.0 - 10.0
	Game.block_diamond(global_position, foot)
	super()


static func texture_for(k: String) -> Texture2D:
	return load("res://assets/buildings/%s.png" % k)


## Diamond base: its bottom vertex is the sprite's bottom edge, its center lies w/4 above it.
static func sprite_offset(tex: Texture2D) -> Vector2:
	return Vector2(0, -tex.get_height() / 2.0 + tex.get_width() * 0.25)


static func footprint(k: String) -> Vector2:
	var w := float(texture_for(k).get_width())
	return Vector2(w * 0.38, w * 0.19)


func display_name() -> String:
	return INFO[kind]["label"]


func hero_class() -> String:
	return "rogue" if kind == "tavern" else "warrior"


func _process(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta)
	sprite.modulate = Color(1.0 + hit_flash * 3.0, 1.0 + hit_flash * 2.0, 1.0 + hit_flash * 2.0)
	if _dying >= 0.0:
		_dying += delta
		modulate.a = maxf(0.0, 1.0 - _dying / 1.5)
		if _dying > 1.5:
			queue_free()
		return
	if Game.over:
		return
	_timer += delta
	match kind:
		"castle":
			if _timer >= TAX_TIME:
				_timer = 0.0
				Game.add_gold(TAX_GOLD)
		"lair":
			if _timer >= SPAWN_TIME:
				_timer = 0.0
				if wolves().size() < MAX_WOLVES_PER_LAIR:
					spawn_wolf()


func _die() -> void:
	_dying = 0.0
	overlay.visible = false
	Game.unblock_diamond(global_position, foot)


func hero_count() -> int:
	var c := 0
	for n in get_tree().get_nodes_in_group("heroes"):
		if (n as Hero).home == self:
			c += 1
	return c


func wolves() -> Array[Monster]:
	var out: Array[Monster] = []
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m.lair == self:
			out.append(m)
	return out


func door() -> Vector2:
	return global_position + Vector2(randf_range(-20.0, 20.0), foot.y + 16.0)


func spawn_wolf() -> Monster:
	var m := Monster.new()
	m.lair = self
	m.position = door()
	get_parent().add_child(m)
	return m


## Sends the lair's pack (plus extra fresh wolves) to attack the target.
func send_raid(t: Entity, extra: int) -> int:
	for i in extra:
		spawn_wolf()
	var pack := wolves()
	for m in pack:
		m.raid_target = t
		m.target = null
	return pack.size()
