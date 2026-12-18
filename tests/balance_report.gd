extends SceneTree
## Rapporto di bilanciamento: fa girare molti universi senza grafica e riassume cosa succede.
## Avvio: godot --headless --path . --script res://tests/balance_report.gd -- [numero_semi]

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seeds: int = int(args[0]) if args.size() > 0 else 100
	var data: SystemData = load("res://data/systems/sistema_m1.tres")
	var max_steps: int = ceili(data.cycle.cycle_years / SimClock.STEP_YEARS) + 10
	var born: int = 0
	var survived_to_collapse: int = 0
	var extinct_before: int = 0
	var struck: int = 0
	var first_life: Array[float] = []
	var peaks: Array[float] = []
	var strikes: Array[float] = []
	var lost: Array[float] = []
	var started: int = Time.get_ticks_msec()
	for s: int in seeds:
		var sim := SolarSystemSim.new(data, 1000 + s, 0, RaiderMemory.new())
		for i: int in max_steps:
			sim.step()
			if sim.phase == SolarSystemSim.Phase.ENDED:
				break
		var sum: Dictionary = sim.summary()
		if sim.species_born > 0:
			born += 1
			first_life.append(sim.first_life_step / 10.0)
			peaks.append(sim.peak_biomass)
			if sum["life_at_collapse"]:
				survived_to_collapse += 1
			else:
				extinct_before += 1
		if sim.raider.strikes_this_cycle > 0:
			struck += 1
		strikes.append(sim.raider.strikes_this_cycle)
		lost.append(sim.plates_lost)
	var ms: int = Time.get_ticks_msec() - started
	print("Universi: %d (%.0f ms l'uno)" % [seeds, float(ms) / seeds])
	print("Vita nata: %d%%" % roundi(100.0 * born / seeds))
	print("  prima scintilla (secondi a x1): %s" % _stats(first_life))
	print("  picco di biomassa: %s" % _stats(peaks))
	print("  viva al collasso: %d%% dei cicli con vita, estinta prima: %d%%" % [
		roundi(100.0 * survived_to_collapse / maxi(born, 1)), roundi(100.0 * extinct_before / maxi(born, 1))])
	print("AI ha colpito nel %d%% dei cicli; colpi: %s" % [roundi(100.0 * struck / seeds), _stats(strikes)])
	print("Placche perse: %s" % _stats(lost))
	quit(0)


func _stats(values: Array[float]) -> String:
	if values.is_empty():
		return "-"
	values.sort()
	var total: float = 0.0
	for v: float in values:
		total += v
	return "min %.1f · mediana %.1f · media %.1f · max %.1f" % [
		values[0], values[values.size() / 2], total / values.size(), values[-1]]
