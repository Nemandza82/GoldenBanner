class_name ExploreFlag
extends Entity
## A bounty on a spot: the first hero who reaches it claims the reward. Reveals the fog around it.
## Drawn by EntityOverlay's bounty banner.

func _ready() -> void:
	max_hp = 1.0
	radius = 14.0
	# The overlay's bounty banner is the flag itself: planted at the feet, tinted blue.
	bar_height = -10.0
	show_hp_bar = false
	add_to_group("flags")
	super()


func display_name() -> String:
	return "Explore Flag"


func subtitle() -> String:
	return "Flag"


func describe() -> String:
	var who := Game.kingdom.bounty_takers_text(self) if is_instance_valid(Game.kingdom) else ""
	return "Heroes who reach this spot earn the reward.\n[color=#ffd250]Reward: %dg[/color]" % bounty + ("\n" + who if who != "" else "")


func actions() -> Array[String]:
	return ["bounty"]


## Removes the flag once a hero claimed it.
func claim() -> void:
	hp = 0.0
	for g in get_groups():
		remove_from_group(g)
	queue_free()
