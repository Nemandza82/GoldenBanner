extends Node
## TEMPORARY (Thornwood "defending the town" far away, deleted after).


func _ready() -> void:
	if name != "TownRunner":
		var r: Node = (get_script() as Script).new()
		r.name = "TownRunner"
		get_tree().root.add_child.call_deferred(r)
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	_run.call_deferred()


func _run() -> void:
	while Game.kingdom == null or not Game.kingdom.started:
		await get_tree().process_frame
	var k := Game.kingdom
	var t0 := Game.elapsed
	var nxt := t0
	var seen := {}
	while Game.elapsed - t0 < 900.0 and not Game.over:
		if Game.elapsed >= nxt:
			nxt += 5.0
			var c := k.castle.global_position
			for m in k.town_attackers():
				var key := "%s|%s" % [m.enemy_kind, m.get_instance_id()]
				if seen.has(key):
					continue
				seen[key] = true
				var tgt := "-"
				if is_instance_valid(m.target):
					tgt = "%s(%s, %d px from castle)" % [m.target.get_class(), m.target.display_name(), int(m.target.global_position.distance_to(c))]
				print("TOWNATK t=%d %s raider=%s camp=%d guardian=%s den=%s at %d px from castle, in_build=%s, target %s" % [
					int(Game.elapsed - t0), m.enemy_kind, m.raider, m.camp, m.guardian, m.den != null, int(m.global_position.distance_to(c)),
					k.in_build_radius(m.global_position), tgt])
			for n in get_tree().get_nodes_in_group("heroes"):
				var h := n as Hero
				var d := int(h.global_position.distance_to(c))
				if d > 900 and h.state in [Hero.State.FIGHT, Hero.State.EXPLORE, Hero.State.SCOUT, Hero.State.IDLE]:
					var g := "-"
					if h.valid(h.goal):
						g = "%s(%s)" % [h.goal.get_class(), h.goal.display_name()]
					var tg := "-"
					if h.valid(h.target):
						tg = h.target.display_name()
					print("FARHERO t=%d %s %s %d px out: %s | goal %s target %s | flags out %d" % [int(Game.elapsed - t0), h.hero_class,
						h.hero_name, d, h.status_text(), g, tg, get_tree().get_nodes_in_group("flags").size()])
		await get_tree().process_frame
	get_tree().quit()
