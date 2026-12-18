extends SceneTree
## Rapporto sulla galassia: fa girare molti cicli senza giocatore e riassume cosa succede.
## Avvio: godot --headless --path . --script res://tests/galaxy_report.gd -- [semi] [cicli]

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seeds: int = int(args[0]) if args.size() > 0 else 10
	var cycles: int = int(args[1]) if args.size() > 1 else 4
	var config: GalaxyConfig = load("res://data/galaxy/galassia_m2.tres")
	var started: int = Time.get_ticks_msec()
	for s: int in seeds:
		var memory := RaiderMemory.new()
		var line: String = "seme %2d:" % s
		for c: int in cycles:
			var g := GalaxySim.new(config, 100 + s, c, memory)
			while not g.ended:
				g.step()
			g.learn()
			memory.cycles_seen += 1
			var sum: Dictionary = g.summary()
			line += "  [specie %d vivi %d regione %d scambi %d guerre %d conquiste %d ibridi %d spenti %d ibridiAI %d]" % [
				sum["species_born"], sum["peak_living"], sum["peak_region"], sum["trades"], sum["wars"],
				sum["conquests"], sum["hybrids"], sum["raider_extinctions"], sum["raider_hybrids"]]
		print(line + "  mem: sistemi %.1f regione %.1f ibridi %.1f" % [memory.tolerance_systems, memory.tolerance_region, memory.hybrid_knowledge])
	print("ms per ciclo: %d" % ((Time.get_ticks_msec() - started) / (seeds * cycles)))
	quit(0)
