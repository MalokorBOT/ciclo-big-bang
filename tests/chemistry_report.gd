extends SceneTree
## Che vita nasce, e dove? Fa girare per intero ogni sistema di più galassie, senza giocatore,
## e conta le nascite per tipo di stella e per chimica.
## Avvio: godot --headless --path . --script res://tests/chemistry_report.gd -- 3

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var galaxies: int = int(args[0]) if args.size() > 0 else 2
	var by_star: Dictionary[String, Array] = {}
	var by_chem: Dictionary[String, int] = {}
	var minds: int = 0
	var alive_end: int = 0
	var destroyed: int = 0
	var planets: int = 0
	for seed_value: int in galaxies:
		var g := GalaxySim.new(load("res://data/galaxy/galassia_m2.tres"), 500 + seed_value, 0, RaiderMemory.new())
		for s: StarSystemState in g.systems:
			var data: SystemData = g.build_system_data(s.index)
			var sim := SolarSystemSim.new(data, s.seed_value, 0, RaiderMemory.new())
			var steps: int = mini(s.collapse_step, g.total_steps)
			var mind_seen: Dictionary[int, bool] = {}
			sim.mind_awakened.connect(func(p: int) -> void: mind_seen[p] = true)
			for i: int in steps:
				sim.step()
			var name: String = StarCatalog.kind_name(s.star_kind)
			if not by_star.has(name):
				by_star[name] = [0, 0]
			by_star[name][0] += 1
			var born: bool = false
			for p: PlanetState in sim.planets:
				planets += 1
				if p.attached_plates() == 0:
					destroyed += 1
				if not p.origin.is_empty():
					born = true
					var key: String = LifeChemistry.describe(p.origin["genome"])
					by_chem[key] = by_chem.get(key, 0) + 1
				if p.life_alive:
					alive_end += 1
			minds += mind_seen.size()
			if born:
				by_star[name][1] += 1
	print("--- sistemi con vita per tipo di stella ---")
	for name: String in by_star:
		print("%-20s %d su %d" % [name, by_star[name][1], by_star[name][0]])
	print("--- origini (una per pianeta) ---")
	var keys: Array = by_chem.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by_chem[a] > by_chem[b])
	for key: String in keys:
		print("%3d  %s" % [by_chem[key], key])
	print("pianeti %d · distrutti %d · con vita alla fine %d · menti collettive %d" % [planets, destroyed, alive_end, minds])
	quit(0)
