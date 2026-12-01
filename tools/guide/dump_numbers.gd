extends Node
## Dumps the numbers the guide recomputes in Python (tools/guide/build_guide.py), straight from
## the game: Config.hero_curve (every class, levels 1-20), Config.boss_block (every boss, every
## size) and Monster.setup (every enemy, every level). tools/guide/check_numbers.py runs it and
## compares. Run: godot --headless --path . res://tools/guide/dump_numbers.tscn -- --out=<file.json>
## (a scene, not -s: Config needs the Game autoload).


func _ready() -> void:
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
	var curve := {}
	for cls: String in Config.HEROES:
		var per := {}
		for lvl in range(1, 21):
			per[str(lvl)] = Config.hero_curve(cls, lvl)
		curve[cls] = per
	var bosses := {}
	var monsters := {}
	for kind: String in Config.ENEMIES:
		if bool(Config.ENEMIES[kind].get("boss", false)):
			var per := {}
			for size: String in Config.BOSS_SIZE_PARTY:
				per[size] = Config.boss_block(kind, size)
			bosses[kind] = per
			continue
		var per_level := {}
		for lvl in range(1, Config.MONSTER_MAX_LEVEL + 1):
			var m := Monster.new().setup(kind, lvl, null)
			per_level[str(lvl)] = {"hp": m.max_hp, "damage": m.damage, "armor": m.armor}
			m.free()
		monsters[kind] = per_level
	var data := {"hero_curve": curve, "boss_block": bosses, "monster_at": monsters}
	var text := JSON.stringify(data)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		print("DUMP written: " + out_path)
	else:
		print(text)
	get_tree().quit(0)
