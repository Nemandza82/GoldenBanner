class_name LootBag
extends Entity
## What a fallen hero leaves behind: its carried gold, unused potions and part of its gear's
## value. Heroes pick it up according to their personality (Config.HEROES "loot_*"); the player
## can put a reward on it like on an explore flag. The gold rots away after LOOT_LIFETIME.

var gold: int = 0
var potions: int = 0
var potion_heal: float = 0.0
## Name of the fallen hero ("Aldric's bag").
var owner_name: String = ""
var _age: float = 0.0


func _ready() -> void:
	max_hp = 1.0
	radius = 10.0
	bar_height = -6.0
	show_hp_bar = false
	add_to_group("loot")
	z_index = 0
	super()


## Gold + reward on it: what a hero weighs when deciding to fetch it.
func value() -> int:
	return gold + bounty


func display_name() -> String:
	return "%s's bag" % owner_name


func subtitle() -> String:
	return "Loot"


func describe() -> String:
	var t := "Left by %s.\nGold: %dg" % [owner_name, gold]
	if potions > 0:
		t += "\nPotions: %d" % potions
	t += "\nRots away in %d s." % int(maxf(0.0, Config.LOOT_LIFETIME - _age))
	if bounty > 0:
		t += "\n[color=#ffd250]Reward: %dg[/color]" % bounty
	return t


func actions() -> Array[String]:
	return ["bounty"]


func _process(delta: float) -> void:
	if Game.over or not is_instance_valid(Game.kingdom) or not Game.kingdom.started:
		return
	_age += delta
	if _age >= Config.LOOT_LIFETIME:
		# Unclaimed reward returns to the treasury; the gold is lost.
		if bounty > 0:
			Game.add_gold(bounty)
		take()


## Removes the bag (picked up or rotted away).
func take() -> void:
	hp = 0.0
	for g in get_groups():
		remove_from_group(g)
	queue_free()


func _draw() -> void:
	# A small leather sack with a glint of gold.
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 9.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(Vector2(0, -7), 7.0, Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(-3, -16, 6, 4), Color(0.36, 0.25, 0.15))
	draw_circle(Vector2(2, -8), 1.6, Color(1.0, 0.85, 0.35))
