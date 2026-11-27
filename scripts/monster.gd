class_name Monster
extends Unit
## Monster spawned by a den. Attacks heroes it notices, otherwise marches on the nearest
## building of the kingdom (so every monster is pressure on the town).

var enemy_kind: String = "wolf"
var def: Dictionary = {}
var level: int = 1
## The den that spawned this monster (counts toward its max alive); may be freed.
var den: Building = null
## Raid pack member: marches on the town's buildings and only fights heroes in its way (melee).
var raider: bool = false


## Call before add_child. Each level above 1 adds Config.MONSTER_LEVEL fractions of base stats.
func setup(kind: String, lvl: int, from_den: Building) -> Monster:
	enemy_kind = kind
	unit_kind = kind
	def = Config.ENEMIES[kind]
	level = maxi(1, lvl)
	den = from_den
	var bonus := level - 1
	max_hp = floorf(float(def["max_hp"]) * (1.0 + Config.MONSTER_LEVEL["health"] * bonus))
	damage = float(def["damage"]) * (1.0 + Config.MONSTER_LEVEL["damage"] * bonus)
	gold_reward = int(floorf(int(def["gold_reward"]) * (1.0 + Config.MONSTER_LEVEL["reward"] * bonus)))
	speed = def["speed"]
	attack_range = def["attack_range"]
	attack_cooldown = def["attack_cooldown"]
	attack_windup = def["attack_windup"]
	radius = def["radius"]
	bar_height = def["bar_height"]
	ring_radii = Vector2(24, 10)
	return self


func _ready() -> void:
	add_to_group("monsters")
	super()


func display_name() -> String:
	return "Lv %d %s" % [level, def["name"]]


func subtitle() -> String:
	return "Enemy  ·  Level %d" % level


func describe() -> String:
	return "%s\nDamage %d\nKill reward (to the hero): %dg\n%s" % [
		def["description"], int(damage), gold_reward, Config.bounty_line(bounty)]


func actions() -> Array[String]:
	return ["bounty"]


func think(delta: float) -> void:
	var aggro: float = Config.RAIDER_AGGRO if raider else def["aggro"]
	var t := nearest_in_group("heroes", aggro, true)
	if t == null:
		t = nearest_in_group("buildings", INF)
	target = t
	if valid(target):
		engage(target, delta)
