extends SceneTree
## Zone map generator batch check (docs/MAPGEN-PLAN.md, M0): generates many seeds of one or all
## templates, runs the validators, prints a summary and optionally saves pictures and a CSV.
##   godot --headless --path . -s res://tools/mapgen_batch.gd -- --template=m_crossroads
##     [--size=M] [--seeds=50] [--from=0] [--png=<dir>] [--png-count=6] [--closed] [--csv=<file>]
##     [--difficulty=normal] [--waves]
## The first seed of every template/size prints its generated wave table summary (units and
## power per wave, ZoneGen._wave_table); --waves prints the whole table.
## --template=all runs every template on each of its sizes. --closed adds the leak check
## (slower). Every run also checks determinism (the first seed is generated twice).


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var ids: Array[String] = []
	var want := str(args.get("template", "all"))
	if want == "all":
		ids = ZoneTemplate.ids()
	else:
		ids.append_array(want.split(","))
	# --campaign=<map id,...|all>: campaign layouts (scripts/mapgen/campaign/).
	var campaign := args.has("campaign")
	if campaign:
		ids.clear()
		if str(args["campaign"]) in ["all", "1"]:
			for f in DirAccess.get_files_at(ZoneGen.CAMPAIGN_DIR):
				if f.ends_with(".gd"):
					ids.append(f.get_basename())
		else:
			ids.append_array(str(args["campaign"]).split(","))
	var seeds := int(args.get("seeds", "20"))
	var from := int(args.get("from", "0"))
	var png_dir := str(args.get("png", ""))
	var png_count := int(args.get("png-count", "6"))
	var closed := args.has("closed")
	var diff := Difficulty.parse(str(args.get("difficulty", "normal")))
	var csv := PackedStringArray(["template,size,seed,ok,attempt,ms,zones,links,dens,forests,walls,obstacles,leaks,errors,front_threat,softened"])
	var all_ok := true
	for id in ids:
		var tpl: Dictionary = (load(ZoneGen.CAMPAIGN_DIR + id + ".gd") as GDScript).call("template") if campaign else ZoneTemplate.load_template(id)
		var sizes: Array = [str(args["size"]).to_upper()] if args.has("size") else tpl.get("sizes", ["M"])
		for sz: String in sizes:
			var size: Vector2 = _size(sz)
			var ok_n := 0
			var ms_sum := 0
			var ms_max := 0
			var attempts := 0
			var leak_n := 0
			var fails := {}
			for k in seeds:
				var s := from + k
				var t0 := Time.get_ticks_msec()
				var layout := ZoneGen.campaign_layout(id, s) if campaign else ZoneGen.generate(tpl, s, size, {"difficulty": diff})
				var ms := Time.get_ticks_msec() - t0
				var gen: Dictionary = layout.data["gen"]
				var errs: Array = gen["errors"]
				var leaks: Array[String] = []
				if closed:
					leaks = ZoneCheck.closed(layout)
				if not leaks.is_empty():
					leak_n += 1
				var ok := errs.is_empty() and leaks.is_empty()
				if ok:
					ok_n += 1
				for e: String in errs:
					var key := e.split(" ")[0] + " " + (e.split(" ")[1] if e.split(" ").size() > 1 else "")
					fails[key] = int(fails.get(key, 0)) + 1
				ms_sum += ms
				ms_max = maxi(ms_max, ms)
				attempts += int(gen["attempt"])
				csv.append("%s,%s,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%s,%s" % [id, sz, s, ok, gen["attempt"], ms, layout.zones.size(),
					layout.links.size(), layout.dens.size(), layout.forests.size(), (layout.data.get("walls", []) as Array).size(),
					layout.obstacles.size(), " ".join(leaks), " | ".join(errs).replace(",", ";")] + ",%s,%s" % [
					(gen["stats"] as Dictionary).get("front_threat", ""), (gen["stats"] as Dictionary).get("front_softened", "")])
				if png_dir != "" and k < png_count:
					DirAccess.make_dir_recursive_absolute(png_dir)
					var scale := clampf(1400.0 / size.x, 0.08, 0.4)
					LayoutPreview.render(layout, scale).save_png("%s/%s_%s_%d.png" % [png_dir, id, sz, s])
				if k == 0:
					# The generated wave table (ZoneGen._wave_table): units and power per wave.
					var st: Dictionary = gen["stats"]
					if st.has("wave_units"):
						print("  waves %s %s seed %d  units %s" % [id, sz, s, st["wave_units"]])
						print("  waves %s %s seed %d  power %s" % [id, sz, s, st["wave_power"]])
						print("  waves %s %s seed %d  units if every zone woke early %s" % [id, sz, s, st.get("wave_units_all_awake", [])])
					if args.has("waves") and (layout.data.get("info", {}) as Dictionary).has("waves"):
						var list: Array = layout.data["info"]["waves"]["list"]
						for w in list.size():
							print("    W%d %s" % [w + 1, list[w]])
					var again := ZoneGen.campaign_layout(id, s) if campaign else ZoneGen.generate(tpl, s, size, {"difficulty": diff})
					if digest(again) != digest(layout):
						print("NOT DETERMINISTIC: %s %s seed %d" % [id, sz, s])
						all_ok = false
			if ok_n < seeds:
				all_ok = false
			print("%-14s %-2s ok %3d/%d  retries %.2f  ms avg %d max %d  leaks %d  %s" % [id, sz, ok_n, seeds,
				float(attempts) / seeds, ms_sum / maxi(1, seeds), ms_max, leak_n, fails if not fails.is_empty() else ""])
	if args.has("csv"):
		var f := FileAccess.open(str(args["csv"]), FileAccess.WRITE)
		f.store_string("\n".join(csv) + "\n")
	print("MAPGEN BATCH %s" % ("OK" if all_ok else "FAILED"))
	quit(0 if all_ok else 1)


func _size(name: String) -> Vector2:
	# Session.SIZES (an autoload's constant is not reachable from a main-loop script by name).
	var sizes := {"S": Vector2(3392, 1920), "M": Vector2(4800, 2688), "L": Vector2(9600, 5376), "XL": Vector2(14400, 8096)}
	return sizes.get(name, sizes["M"])


## Hash of what makes the map (dens, roads, forests, walls, obstacles, water, zones).
static func digest(l: MapLayout) -> String:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_MD5)
	for part: Variant in [l.town, l.dens, l.roads, l.forests, l.obstacles, l.water, l.patches, l.data.get("walls", []),
			l.data.get("paths", []), l.links]:
		hc.update(var_to_bytes(part))
	return hc.finish().hex_encode()
