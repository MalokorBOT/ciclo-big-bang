extends Node
## Bot di prova sull'intero gioco: gioca più cicli di fila attraverso l'autoload Cosmos
## (viaggi, vincolo, contatti) e stampa cosa succede. Serve a vedere se il gioco regge e se la
## memoria del Razziatore cambia da un ciclo all'altro.
## Avvio: godot --headless --path . res://tests/galaxy_bot.tscn -- [cicli] [strategia]
## Strategie: "passivo" (non tocca nulla), "giardiniere" (cura il clima, viaggia, sceglie i contatti).

var _cycles: int = 3
var _strategy: String = "giardiniere"
var _travels: int = 0
var _bound_steps: int = 0
var _contacts: int = 0
var _errors: int = 0
var _ships: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_cycles = int(args[0])
	if args.size() > 1:
		_strategy = args[1]
	Cosmos.persistent = false
	Sim.set_speed(0.0)
	Cosmos.reset_everything()
	Cosmos.cycle_finished.connect(_on_cycle_finished)
	print("strategia: %s" % _strategy)


func _process(_delta: float) -> void:
	# Un fotogramma = molti passi, comandati a mano: niente attese in tempo reale.
	for i: int in 400:
		if Cosmos.catching_up:
			Cosmos._catch_up_focus()
			continue
		if _strategy == "giardiniere":
			_act()
		Cosmos._on_stepped(0, 0.0)
		if Cosmos.galaxy.bound:
			_bound_steps += 1
		var sim: SolarSystemSim = Cosmos.sim
		if not Cosmos.catching_up and sim.phase != SolarSystemSim.Phase.ENDED and sim.steps_done != Cosmos.galaxy.steps_done:
			_errors += 1
		if Cosmos.galaxy.ended:
			break


func _act() -> void:
	var g: GalaxySim = Cosmos.galaxy
	var sim: SolarSystemSim = Cosmos.sim
	if g.pending_contact.x >= 0:
		var other: SpeciesState = g.species[g.pending_contact.y]
		_contacts += 1
		g.answer_contact(GalaxySim.Approach.TRADE if other.aggression < 0.45 else GalaxySim.Approach.OBSERVE)
	# La sua stirpe: scienza finché non viaggia, poi espansione; ogni nave pronta parte verso il primo mondo raggiungibile.
	var me: GardenerState = Cosmos.player()
	if me != null and g.lineage_of(0) != null:
		var targets: PackedInt32Array = g.ship_targets(0)
		if not targets.is_empty() and Cosmos.command({"verb": "ship", "to": targets[0]}) == "":
			_ships += 1
		var wanted: int = GalaxySim.Doctrine.EXPANSION if me.ships_sent > 0 or not targets.is_empty() else GalaxySim.Doctrine.SCIENCE
		if me.doctrine != wanted and g.steps_done >= me.doctrine_ready_at:
			Cosmos.command({"verb": "doctrine", "value": wanted})
	# Libero e qui non c'è più niente da fare: cerca il sistema sterile con la stella più longeva.
	if not g.bound and (sim.phase >= SolarSystemSim.Phase.COLLAPSE or Cosmos.current_system().has_life()):
		var best: int = -1
		var best_left: int = 600
		for s: StarSystemState in g.systems:
			if s.collapsed or s.has_life() or s.index == Cosmos.view_index:
				continue
			if s.collapse_step - g.steps_done > best_left:
				best_left = s.collapse_step - g.steps_done
				best = s.index
		if best >= 0 and Cosmos.travel_to(best):
			_travels += 1
		return
	# Un sasso grosso in arrivo su un mondo vivo: lo devia. Un brillamento o una supernova: protegge il mondo più vivo.
	for event: Dictionary in sim.hazards:
		if event["averted"] or (event["power"] as float) < 0.4:
			continue
		if (event["kind"] as int) == HazardSystem.Kind.IMPACT and sim.planets[event["planet"]].life_alive and sim.deflect():
			return
		if (event["kind"] as int) != HazardSystem.Kind.IMPACT and (event["at"] as int) - sim.steps_done < 10:
			var richest: int = -1
			for pi: int in sim.planets.size():
				if sim.planets[pi].life_alive and sim.planets[pi].shield_steps == 0 and (richest < 0 or sim.planets[pi].total_biomass() > sim.planets[richest].total_biomass()):
					richest = pi
			if richest >= 0 and sim.purify(richest):
				return
	if sim.phase != SolarSystemSim.Phase.STABLE:
		return
	for pi: int in sim.planets.size():
		var p: PlanetState = sim.planets[pi]
		if p.life_alive and p.shield_steps == 0 and sim.max_corruption(pi) >= 0.25 and sim.purify(pi):
			return
	if sim.gardener_energy < 2.0 and sim.total_biomass() > 0.0:
		return
	var worst: int = -1
	var worst_diff: float = 6.0
	for pi: int in sim.planets.size():
		var diff: float = sim.planets[pi].mean_temperature_k - AbiogenesisSystem.IDEAL_TEMPERATURE_K
		if sim.planets[pi].life_alive and absf(diff) < 14.0:
			continue
		# Solo i pianeti che uno spostamento può davvero portare nella fascia giusta.
		if absf(diff) > 40.0:
			continue
		if absf(diff) > absf(worst_diff) and sim.planets[pi].attached_plates() > 0:
			worst_diff = diff
			worst = pi
	if worst >= 0:
		sim.nudge_orbit(worst, 1.0 if worst_diff > 0.0 else -1.0)


func _on_cycle_finished(summary: Dictionary, before: Dictionary, after: Dictionary) -> void:
	var mine: int = 0
	print("ciclo %d: eredità %d | specie %d, vivi max %d, regione max %d, scambi %d, guerre %d, ibridi %d, colpi AI %d, ibridi AI %d" % [
		int(summary["cycle"]) + 1, summary["score"], summary["species_born"], summary["peak_living"], summary["peak_region"],
		summary["trades"], summary["wars"], summary["hybrids"], summary["raider_strikes"], summary["raider_hybrids"]])
	print("   giocatore: viaggi %d, passi vincolato %d, contatti decisi %d, sfasamenti %d" % [_travels, _bound_steps, _contacts, _errors])
	print("   Razziatore: sistemi %.1f>%.1f regione %.1f>%.1f biomassa %.2f>%.2f aggressività %.2f>%.2f ibridi %.1f>%.1f" % [
		before["tolerance_systems"], after["tolerance_systems"], before["tolerance_region"], after["tolerance_region"],
		before["tolerance_biomass"], after["tolerance_biomass"], before["aggression"], after["aggression"],
		before["hybrid_knowledge"], after["hybrid_knowledge"]])
	var places: PackedStringArray = []
	for row: Dictionary in summary.get("ranking", []):
		places.append("%s %d" % [row["name"], roundi(row["score"])])
	print("   classifica: %s | navi mandate dal giocatore %d" % [", ".join(places), _ships])
	_ships = 0
	_travels = 0
	_bound_steps = 0
	_contacts = 0
	if int(summary["cycle"]) + 1 >= _cycles:
		print("Results: bot finito, sfasamenti %d" % _errors)
		get_tree().quit(1 if _errors > 0 else 0)
