class_name Treasure
extends LootBag
## A place worth a visit on zone maps (layout.sites, docs/MAPGEN-PLAN.md 3.4): a chest, a great
## chest, a shrine or old ruins. Heroes fetch it like a loot bag (by personality: greedy first),
## once it has been seen; the first hero there takes the gold (and the XP of a shrine or ruins;
## a shrine also heals). It never rots away.
##
## Look: assets/sites/<kind>.png when that art exists (not made yet: the art needs approval),
## else a drawn placeholder. Swapping the art never touches this logic.

const KINDS := {
	"chest": {"name": "Chest", "subtitle": "Treasure"},
	"chest_big": {"name": "Great Chest", "subtitle": "Treasure"},
	"shrine": {"name": "Shrine", "subtitle": "Shrine", "heal": 1.0},
	"ruins": {"name": "Old Ruins", "subtitle": "Ruins"},
}

var kind: String = "chest"
## Index in layout.sites.
var site: int = -1
var xp: float = 0.0
var discovered: bool = false
var tier: int = 1


func setup_site(index: int, s: Dictionary) -> Treasure:
	site = index
	kind = str(s.get("kind", "chest"))
	gold = int(s.get("value", 0))
	xp = float(s.get("xp", 0.0))
	tier = int(s.get("tier", 1))
	position = s["pos"]
	return self


func _ready() -> void:
	super()
	# Hidden (and not wanted by heroes) until seen: Kingdom.update_fog adds it to "loot".
	remove_from_group("loot")
	add_to_group("treasures")
	visible = discovered
	if discovered:
		add_to_group("loot")
	radius = 16.0
	var path := "res://assets/sites/%s.png" % kind
	if ResourceLoader.exists(path):
		var spr := Sprite2D.new()
		spr.texture = load(path)
		spr.offset = Vector2(0, -spr.texture.get_height() / 2.0)
		add_child(spr)


func discover() -> void:
	if discovered:
		return
	discovered = true
	visible = true
	add_to_group("loot")
	Game.say("%s found! Heroes will go for it; add a reward to hurry them." % display_name())


## What a hero weighs: gold, the XP (as gold) and the reward on it.
func value() -> int:
	return gold + int(xp * 0.5) + bounty


func display_name() -> String:
	return str(KINDS.get(kind, {}).get("name", "Treasure"))


func subtitle() -> String:
	return str(KINDS.get(kind, {}).get("subtitle", "Treasure"))


func describe() -> String:
	var parts: Array[String] = []
	if gold > 0:
		parts.append("Gold: about %dg" % gold)
	if xp > 0.0:
		parts.append("Wisdom: %d XP for the hero who comes" % int(xp))
	if KINDS.get(kind, {}).has("heal"):
		parts.append("Heals the hero who prays here.")
	var t := "\n".join(parts)
	if bounty > 0:
		t += "\n[color=#ffd250]Reward: %dg[/color]" % bounty
	return t


func _process(_delta: float) -> void:
	pass  # never rots away


func _draw() -> void:
	if get_child_count() > 0:
		return  # real art
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	match kind:
		"shrine":
			draw_rect(Rect2(-9, -34, 18, 32), Color(0.45, 0.45, 0.48))
			draw_rect(Rect2(-12, -6, 24, 6), Color(0.35, 0.35, 0.38))
			draw_circle(Vector2(0, -38), 6.0, Color(0.6, 0.85, 1.0, 0.8))
		"ruins":
			draw_rect(Rect2(-22, -26, 10, 26), Color(0.5, 0.47, 0.42))
			draw_rect(Rect2(10, -18, 10, 18), Color(0.46, 0.43, 0.38))
			draw_rect(Rect2(-8, -10, 16, 10), Color(0.4, 0.28, 0.16))
			draw_rect(Rect2(-8, -8, 16, 2), Color(0.95, 0.8, 0.3))
		_:
			var big := kind == "chest_big"
			var w := 26.0 if big else 18.0
			var hgt := 16.0 if big else 12.0
			draw_rect(Rect2(-w / 2.0, -hgt, w, hgt), Color(0.42, 0.27, 0.14))
			draw_rect(Rect2(-w / 2.0, -hgt - 5.0, w, 5.0), Color(0.5, 0.33, 0.18))
			draw_rect(Rect2(-w / 2.0, -hgt + 1.0, w, 2.0), Color(0.95, 0.8, 0.3))
			draw_rect(Rect2(-2, -hgt - 1.0, 4, 5), Color(0.95, 0.8, 0.3))
