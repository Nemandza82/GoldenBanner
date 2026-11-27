class_name Building
extends Entity
## Castle, guild or monster lair. Call setup() before add_child().

const MAX_HEROES_PER_GUILD := 5
const MAX_MONSTERS_PER_LAIR := 4
const LABELS := {"castle": "Zamak", "guild": "Gilda ratnika", "lair": "Jazbina"}
const COLORS := {
	"castle": Color(0.78, 0.72, 0.6),
	"guild": Color(0.35, 0.5, 0.85),
	"lair": Color(0.35, 0.2, 0.2),
}

var kind: String = "guild"
var size: Vector2 = Vector2(52, 40)
var _timer: float = 0.0


func setup(k: String) -> Building:
	kind = k
	match kind:
		"castle":
			max_hp = 1500.0
			size = Vector2(80, 64)
			add_to_group("buildings")
		"guild":
			max_hp = 400.0
			size = Vector2(52, 40)
			add_to_group("buildings")
			add_to_group("guilds")
		"lair":
			max_hp = 300.0
			size = Vector2(56, 44)
			add_to_group("lairs")
	radius = size.x * 0.5
	return self


func _process(delta: float) -> void:
	_timer += delta
	match kind:
		"castle":
			if _timer >= 4.0:
				_timer = 0.0
				Game.add_gold(10)
		"lair":
			if _timer >= 7.0:
				_timer = 0.0
				if _monster_count() < MAX_MONSTERS_PER_LAIR:
					_spawn_monster()


func hero_count() -> int:
	var c := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		if h.home == self:
			c += 1
	return c


func _monster_count() -> int:
	var c := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		if m.lair == self:
			c += 1
	return c


func _spawn_monster() -> void:
	var m := Monster.new()
	m.lair = self
	m.position = position + Vector2(randf_range(-30.0, 30.0), size.y * 0.5 + 12.0)
	get_parent().add_child(m)


func _draw() -> void:
	var rect := Rect2(-size / 2.0, size)
	draw_rect(rect, COLORS[kind])
	draw_rect(rect, Color.BLACK, false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-size.x / 2.0, size.y / 2.0 + 14.0), LABELS[kind],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	draw_hp_bar()
