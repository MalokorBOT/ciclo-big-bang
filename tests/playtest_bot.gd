extends SceneTree
## Bot di prova: gioca molti cicli con strategie diverse e confronta il punteggio.
## Serve a capire se le scelte del giocatore contano e se esiste un trucco che vince sempre.
## Avvio: godot --headless --path . --script res://tests/playtest_bot.gd -- [numero_semi]

const STRATEGIES: Array[String] = ["passivo", "sempre_avvicina", "sempre_allontana", "termostato", "termostato_e_purifica"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seeds: int = int(args[0]) if args.size() > 0 else 20
	var data: SystemData = load("res://data/systems/sistema_m1.tres")
	var max_steps: int = ceili(data.cycle.cycle_years / SimClock.STEP_YEARS) + 10
	for strategy: String in STRATEGIES:
		var scores: Array[float] = []
		var survived: int = 0
		for s: int in seeds:
			var sim := SolarSystemSim.new(data, 500 + s, 0, RaiderMemory.new())
			for i: int in max_steps:
				_act(strategy, sim)
				sim.step()
				if sim.phase == SolarSystemSim.Phase.ENDED:
					break
			scores.append(sim.score)
			if sim.summary()["life_at_collapse"]:
				survived += 1
		scores.sort()
		var total: float = 0.0
		for v: float in scores:
			total += v
		print("%-22s media %6.0f · mediana %6.0f · min %5.0f · max %6.0f · viva al collasso %d%%" % [
			strategy, total / seeds, scores[seeds / 2], scores[0], scores[-1], roundi(100.0 * survived / seeds)])
	quit(0)


func _act(strategy: String, sim: SolarSystemSim) -> void:
	if sim.gardener_energy < 1.0 or sim.phase != SolarSystemSim.Phase.STABLE:
		return
	match strategy:
		"sempre_avvicina":
			sim.nudge_orbit(sim.steps_done % 2, -1.0)
		"sempre_allontana":
			sim.nudge_orbit(sim.steps_done % 2, 1.0)
		"termostato", "termostato_e_purifica":
			if strategy == "termostato_e_purifica":
				for pi: int in sim.planets.size():
					var p: PlanetState = sim.planets[pi]
					if p.life_alive and p.shield_steps == 0 and (sim.max_corruption(pi) >= 0.25 or sim.raider.last_excess > 0.7) and sim.purify(pi):
						return
				# Tiene un intervento di riserva per il prossimo colpo del Razziatore.
				if sim.gardener_energy < 2.0 and sim.total_biomass() > 0.0:
					return
			var worst: int = -1
			var worst_diff: float = 6.0
			for pi: int in sim.planets.size():
				var diff: float = sim.planets[pi].mean_temperature_k - AbiogenesisSystem.IDEAL_TEMPERATURE_K
				# Un pianeta già vivo si tocca solo se il clima sta sfuggendo davvero.
				if sim.planets[pi].life_alive and absf(diff) < 14.0:
					continue
				if absf(diff) > absf(worst_diff) and sim.planets[pi].attached_plates() > 0:
					worst_diff = diff
					worst = pi
			if worst >= 0:
				sim.nudge_orbit(worst, 1.0 if worst_diff > 0.0 else -1.0)
