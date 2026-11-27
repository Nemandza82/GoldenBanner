class_name Hero
extends Unit
## Autonomous hero. The player never commands heroes directly;
## they react to bounties based on their own personality.

enum State { IDLE, BOUNTY, FIGHT, RETREAT }

const NAMES := {
	"warrior": ["Aldric", "Edmund", "Godric", "Oswin", "Wulfric", "Cedric", "Harold", "Leofric", "Bertram", "Osric"],
	"ranger": ["Rowan", "Wystan", "Elric", "Garrick", "Hilda", "Edith", "Maud", "Ashby", "Aelwyn", "Tamsin"],
}
const CLASS_LABEL := {"warrior": "Warrior", "ranger": "Ranger"}
const STATE_LABEL := ["idle", "hunting a bounty", "fighting", "heading home"]
const MIN_BOUNTY_SCORE := 8.0
const SPEND_AT_HOME := 80

var hero_class: String = "warrior"
var home: Building = null
var state: State = State.IDLE
var hero_name: String = ""
var gold: int = 0
var level: int = 1
var xp: int = 0
## >1 = chases smaller bounties further away.
var greed: float = 1.0
## HP fraction at which the hero runs home.
var courage: float = 0.3
## Distance at which the hero notices monsters by himself.
var sight: float = 110.0


func setup(cls: String, guild: Building) -> Hero:
	hero_class = cls
	unit_kind = cls
	home = guild
	return self


func _ready() -> void:
	if hero_class == "ranger":
		max_hp = 80.0
		speed = 38.0
		damage = 11.0
		attack_range = 150.0
		attack_cooldown = 1.4
		attack_windup = 0.3
		greed = randf_range(0.9, 1.8)
		courage = randf_range(0.35, 0.55)
		sight = 180.0
	else:
		max_hp = 130.0
		speed = 34.0
		damage = 15.0
		attack_range = 8.0
		attack_cooldown = 1.0
		attack_windup = 0.22
		greed = randf_range(0.6, 1.4)
		courage = randf_range(0.15, 0.35)
		sight = 110.0
	radius = 9.0
	bar_height = 56.0
	hero_name = NAMES[hero_class].pick_random()
	add_to_group("heroes")
	super()


func display_name() -> String:
	return hero_name


func think(delta: float) -> void:
	if not valid(home):
		home = _find_home()

	if state == State.RETREAT:
		_retreat(delta)
		return

	if home and (hp < max_hp * courage or (state == State.IDLE and gold >= SPEND_AT_HOME)):
		state = State.RETREAT
		target = null
		return

	var threat := nearest_in_group("monsters", sight)
	if threat and (state != State.FIGHT or not valid(target)):
		target = threat
		state = State.FIGHT

	if (state == State.FIGHT or state == State.BOUNTY) and not valid(target):
		state = State.IDLE
		target = null

	if state == State.IDLE:
		var b := _pick_bounty()
		if b:
			target = b
			state = State.BOUNTY

	if state == State.IDLE:
		var c := home.global_position + Vector2(0, 70) if home else global_position
		wander(c, 90.0, delta)
	elif valid(target):
		engage(target, delta)


func hit(t: Entity) -> void:
	if hero_class != "ranger":
		super(t)
		return
	var a := Arrow.new()
	a.setup(self, t, damage)
	a.global_position = global_position + Vector2(facing.x * 8.0, -26.0)
	Game.world.add_child(a)


func _find_home() -> Building:
	var best: Building = null
	for g in get_tree().get_nodes_in_group("guilds"):
		var b := g as Building
		if b.hero_class() == hero_class:
			if best == null or b.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
				best = b
	return best


func _retreat(delta: float) -> void:
	if home == null:
		state = State.IDLE
		return
	var door := home.global_position + Vector2(0, home.foot.y + 14.0)
	if move_to(door, delta):
		if gold > 0:
			# Heroes spend part of their gold in town -> it flows back to the treasury.
			var spent := int(gold * 0.5)
			Game.add_gold(spent)
			gold -= spent
			Game.float_text(global_position + Vector2(0, -60), "+%dg" % spent, Color(1.0, 0.85, 0.35))
		hp = minf(max_hp, hp + 25.0 * delta)
		if hp >= max_hp:
			state = State.IDLE


func _pick_bounty() -> Entity:
	var best: Entity = null
	var best_score := MIN_BOUNTY_SCORE
	for group in ["monsters", "lairs"]:
		for n in get_tree().get_nodes_in_group(group):
			var e := n as Entity
			if e == null or not e.is_alive() or e.bounty <= 0:
				continue
			var dist := global_position.distance_to(e.global_position)
			var danger := 1.0 if group == "monsters" else maxf(0.6, 3.0 / level)
			var score := e.bounty * greed / (1.0 + dist / 250.0) / danger
			if score > best_score:
				best_score = score
				best = e
	return best


func on_kill(victim: Entity, reward: int) -> void:
	gold += reward
	if reward > 0:
		Game.float_text(global_position + Vector2(0, -64), "+%dg" % reward, Color(1.0, 0.85, 0.35))
		Game.say("%s claimed a bounty of %dg." % [hero_name, reward])
	xp += 30 if victim is Building else 10
	while xp >= level * 30:
		xp -= level * 30
		level += 1
		max_hp += 15.0
		damage += 2.0
		hp = max_hp
		Game.float_text(global_position + Vector2(0, -76), "Level %d!" % level, Color(0.6, 1.0, 0.6))
		Game.say("%s reached level %d!" % [hero_name, level])


func _die() -> void:
	super()
	Game.say("%s has fallen in battle." % hero_name)


func class_label() -> String:
	return CLASS_LABEL[hero_class]


func describe() -> String:
	return "Level %d   HP %d/%d\nGold: %dg\nGreed: %.1f   Courage: %d%%\n%s" % [
		level, hp, max_hp, gold, greed, int((1.0 - courage) * 100.0), STATE_LABEL[state].capitalize()]
