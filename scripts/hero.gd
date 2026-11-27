class_name Hero
extends Unit
## Autonomous hero. The player never commands heroes directly;
## they react to bounties based on their own personality.

enum State { IDLE, BOUNTY, FIGHT, RETREAT }

const NAMES := ["Borko", "Vida", "Mrgud", "Zlata", "Ratko", "Ljuba", "Drago", "Mila", "Toša", "Jelka"]
const MIN_BOUNTY_SCORE := 8.0
const SPEND_AT_HOME := 100

var home: Building
var state: State = State.IDLE
var hero_name: String = ""
var gold: int = 0
var level: int = 1
var xp: int = 0
## >1 = chases smaller bounties further away.
var greed: float = 1.0
## HP fraction at which the hero runs home.
var courage: float = 0.3


func _ready() -> void:
	max_hp = 100.0
	radius = 10.0
	speed = 70.0
	damage = 12.0
	attack_cooldown = 0.9
	greed = randf_range(0.6, 1.6)
	courage = randf_range(0.2, 0.45)
	hero_name = NAMES.pick_random()
	add_to_group("heroes")
	super()


func think(delta: float) -> void:
	if not is_instance_valid(home):
		home = null

	if state == State.RETREAT:
		_retreat(delta)
		return

	if home and (hp < max_hp * courage or (state == State.IDLE and gold >= SPEND_AT_HOME)):
		state = State.RETREAT
		target = null
		return

	var threat := nearest_in_group("monsters", 90.0)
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
		wander(home.global_position if home else global_position, 90.0, delta)
	elif valid(target):
		engage(target, delta)


func _retreat(delta: float) -> void:
	if home == null:
		state = State.IDLE
		return
	if move_to(home.global_position, delta):
		if gold > 0:
			# Heroes spend half their gold in town -> it flows back to the treasury.
			var spent := int(gold * 0.5)
			Game.add_gold(spent)
			gold -= spent
		hp = minf(max_hp, hp + 20.0 * delta)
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
			var danger := 1.0 if group == "monsters" else 3.0 / level
			var score := e.bounty * greed / (1.0 + dist / 150.0) / danger
			if score > best_score:
				best_score = score
				best = e
	return best


func on_kill(victim: Entity, reward: int) -> void:
	gold += reward
	xp += 25 if victim is Building else 10
	if xp >= level * 30:
		xp -= level * 30
		level += 1
		max_hp += 20.0
		damage += 3.0
		hp = max_hp
		Game.say("%s je dostigao nivo %d!" % [hero_name, level])


func describe() -> String:
	var states := ["dokoliči", "lovi nagradu", "bori se", "vraća se kući"]
	return "%s — nivo %d, HP %d/%d, zlato %d, pohlepa %.1f, hrabrost %.2f — %s" % [
		hero_name, level, hp, max_hp, gold, greed, courage, states[state]]


func _draw() -> void:
	var col := Color(0.3, 0.55, 1.0)
	if state == State.RETREAT:
		col = Color(0.65, 0.8, 1.0)
	elif state == State.BOUNTY:
		col = Color(1.0, 0.85, 0.3)
	draw_circle(Vector2.ZERO, radius, col)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color.BLACK, 1.5)
	draw_string(ThemeDB.fallback_font, Vector2(-4, 4), str(level), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.BLACK)
	draw_hp_bar()
