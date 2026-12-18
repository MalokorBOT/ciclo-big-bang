extends SceneTree
## Test della simulazione senza grafica.
## Avvio: godot --headless --path . --script res://tests/run_tests.gd
## Esce con codice 0 se tutto passa, 1 altrimenti. L'ultima riga è "Results: N passed, M failed".

const TESTS: Array[String] = [
	"test_local_speeds",
	"test_pause",
	"test_frame_rate_independence",
	"test_hitch_is_clamped",
	"test_universal_is_shared",
	"test_universal_jump",
	"test_seeded_random",
	"test_orbit_math",
	"test_temperature",
	"test_plate_topology",
	"test_system_data_loads",
	"test_cycle_runs_and_is_repeatable",
	"test_close_orbit_breaks_plates",
	"test_nudge_changes_climate",
	"test_raider_memory_evolves_within_limits",
	"test_save_roundtrip",
	"test_shared_universe_state_depends_only_on_time",
	"test_shield_blocks_raider_and_score_counts_life",
	"test_atmosphere",
	"test_galaxy_is_repeatable_and_alive",
	"test_galaxy_bond_and_contact",
	"test_galaxy_raider_learns_hybrids",
	"test_galaxy_system_data",
	"test_voxel_planet_and_creatures",
	"test_surface_water_ice_lava",
	"test_alternative_life",
	"test_big_bang",
	"test_real_physics",
	"test_giants_and_moons",
	"test_ecosystem",
	"test_empty_systems",
	"test_galaxy_features",
	"test_light_years",
	"test_new_chemistry",
	"test_hazards",
	"test_orbit_conservation",
	"test_gardeners",
	"test_match",
	"test_hex",
	"test_board_rules",
	"test_moves",
	"test_table_board",
	"test_table_rules",
	"test_table_bots",
]

const GALAXY_PATH: String = "res://data/galaxy/galassia_m2.tres"

const SYSTEM_PATH: String = "res://data/systems/sistema_m1.tres"

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	# Nel gioco il Razziatore è in pausa; i test lo accendono per continuare a coprire il suo codice.
	RaiderAISystem.enabled = true
	for t: String in TESTS:
		if call(t) != true:  # un errore a runtime interrompe il test e restituisce false
			failed += 1
			push_error("FAIL %s: non è arrivato alla fine (errore a runtime?)" % t)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  %s" % what)
	else:
		failed += 1
		push_error("FAIL  %s" % what)


func _run(clock: SimClock, seconds: float, fps: float) -> int:
	var steps: int = 0
	var frames: int = roundi(seconds * fps)
	for i: int in frames:
		steps += clock.advance(1.0 / fps, 0.0)
	return steps


func test_local_speeds() -> bool:
	for speed: float in [1.0, 4.0, 16.0]:
		var clock := SimClock.new()
		clock.set_speed(speed)
		var steps: int = _run(clock, 10.0, 60.0)
		var expected_years: float = 10.0 * speed * 1000.0
		check(absf(clock.time_years - expected_years) < 0.01, "x%d: 10 s reali = %.0f anni (attesi %.0f)" % [speed, clock.time_years, expected_years])
		check(absi(steps - roundi(100.0 * speed)) <= 1, "x%d: %d passi (attesi %d)" % [speed, steps, roundi(100.0 * speed)])
	return true


func test_pause() -> bool:
	var clock := SimClock.new()
	clock.set_speed(0.0)
	var steps: int = _run(clock, 5.0, 60.0)
	check(clock.time_years == 0.0 and steps == 0 and clock.is_paused(), "pausa: tempo fermo, 0 passi")
	return true


func test_frame_rate_independence() -> bool:
	var results: Array[int] = []
	for fps: float in [30.0, 60.0, 144.0]:
		var clock := SimClock.new()
		clock.set_speed(16.0)
		results.append(_run(clock, 20.0, fps))
	check(absi(results[0] - results[1]) <= 1 and absi(results[1] - results[2]) <= 1, "stessi passi a 30, 60 e 144 FPS: %s" % str(results))
	return true


func test_hitch_is_clamped() -> bool:
	var clock := SimClock.new()
	clock.set_speed(16.0)
	clock.advance(30.0, 0.0)  # uno scatto di 30 secondi
	var limit: float = SimClock.MAX_FRAME_DELTA * 16.0 * SimClock.BASE_YEARS_PER_SECOND
	check(clock.time_years <= limit + 0.001, "uno scatto di 30 s non fa saltare il tempo (%.0f anni)" % clock.time_years)
	return true


func test_universal_is_shared() -> bool:
	var now: float = SimClock.UNIVERSE_EPOCH_UNIX + 12345.5
	var a := SimClock.new()
	var b := SimClock.new()
	a.set_mode(SimClock.Mode.UNIVERSAL)
	b.set_mode(SimClock.Mode.UNIVERSAL)
	b.set_speed(16.0)  # in UNIVERSAL la velocità non si può cambiare
	a.advance(0.016, now)
	b.advance(0.5, now)
	check(a.time_years == b.time_years and absf(a.time_years - 12345500.0) < 0.01, "universale: due dispositivi leggono lo stesso tempo (%.0f anni)" % a.time_years)
	check(a.step_index == b.step_index, "universale: stesso passo (%d)" % a.step_index)
	check(SimClock.universal_time_at(SimClock.UNIVERSE_EPOCH_UNIX - 50.0) == 0.0, "universale: prima del Big Bang il tempo è 0")
	return true


func test_universal_jump() -> bool:
	var clock := SimClock.new()
	clock.set_mode(SimClock.Mode.UNIVERSAL)
	var t0: float = SimClock.UNIVERSE_EPOCH_UNIX + 1000.0
	clock.advance(0.016, t0)
	check(clock.jumped, "universale: all'ingresso il tempo salta all'istante corrente")
	var steps: int = clock.advance(0.016, t0 + 1.0)
	check(steps == 10 and not clock.jumped, "universale: 1 s reale = 1000 anni = 10 passi (%d)" % steps)
	clock.advance(0.016, t0 + 3600.0)
	check(clock.jumped, "universale: dopo un'ora di assenza salta invece di recuperare 36000 passi")
	return true


func test_seeded_random() -> bool:
	var a: RandomNumberGenerator = SimRandom.make(42, "genoma")
	var b: RandomNumberGenerator = SimRandom.make(42, "genoma")
	var c: RandomNumberGenerator = SimRandom.make(42, "abiogenesi")
	var d: RandomNumberGenerator = SimRandom.make(43, "genoma")
	var same: bool = true
	var differs_stream: bool = false
	var differs_seed: bool = false
	for i: int in 20:
		var va: int = a.randi()
		same = same and va == b.randi()
		differs_stream = differs_stream or va != c.randi()
		differs_seed = differs_seed or va != d.randi()
	check(same, "seme: stesso seme e stesso flusso = stessa sequenza")
	check(differs_stream and differs_seed, "seme: flusso o seme diverso = sequenza diversa")
	var first: int = SimRandom.make(42, "genoma").randi()
	check(first == 3251436266, "seme: primo valore fisso su ogni piattaforma (%d)" % first)
	return true


# ---------------- Sistema solare ----------------

func _run_cycle(universe_seed: int, cycle_index: int, memory: RaiderMemory) -> SolarSystemSim:
	var data: SystemData = load(SYSTEM_PATH)
	var sim := SolarSystemSim.new(data, universe_seed, cycle_index, memory)
	var max_steps: int = ceili(data.cycle.cycle_years / SimClock.STEP_YEARS) + 10
	for i: int in max_steps:
		sim.step()
		if sim.phase == SolarSystemSim.Phase.ENDED:
			break
	return sim


func test_orbit_math() -> bool:
	check(is_equal_approx(OrbitMath.period_years(1.0, 1.0), 1.0), "orbita: 1 UA attorno a 1 massa solare = 1 anno")
	var mars: float = OrbitMath.period_years(1.524, 1.0)
	check(absf(mars - 1.881) / 1.881 < 0.01, "orbita: periodo a 1,524 UA = %.3f anni (atteso 1,881 entro l'1%%)" % mars)
	var worst: float = 0.0
	for e: float in [0.0, 0.1, 0.5, 0.85]:
		for k: int in 16:
			var m: float = TAU * k / 16.0
			var ea: float = OrbitMath.eccentric_anomaly(m, e)
			worst = maxf(worst, absf(ea - e * sin(ea) - m))
	check(worst < 1.0e-6, "orbita: equazione di Keplero risolta (errore massimo %s)" % str(worst))
	var peri: Vector2 = OrbitMath.position_au(1.0, 0.2, 0.0)
	var apo: Vector2 = OrbitMath.position_au(1.0, 0.2, PI)
	check(is_equal_approx(peri.length(), 0.8) and is_equal_approx(apo.length(), 1.2), "orbita: perielio 0,8 UA e afelio 1,2 UA con e = 0,2")
	return true


func test_temperature() -> bool:
	var earth: float = RadiationMath.equilibrium_temperature_k(RadiationMath.flux(1.0, 1.0), 0.3)
	check(absf(earth - 255.0) < 2.0, "temperatura: pianeta tipo Terra = %.1f K (attesi circa 255)" % earth)
	var far: float = RadiationMath.equilibrium_temperature_k(RadiationMath.flux(1.0, 4.0), 0.3)
	check(is_equal_approx(far, earth / 2.0), "temperatura: a distanza quadrupla la temperatura dimezza")
	return true


func test_plate_topology() -> bool:
	var ok: bool = PlateTopology.centroids().size() == 20
	for a: int in PlateTopology.PLATE_COUNT:
		var n: PackedInt32Array = PlateTopology.neighbors(a)
		ok = ok and n.size() == 3
		for b: int in n:
			ok = ok and PlateTopology.neighbors(b).has(a)
	check(ok, "placche: 20 placche, ognuna con 3 vicine reciproche")
	return true


func test_system_data_loads() -> bool:
	var data: SystemData = load(SYSTEM_PATH)
	check(data != null and data.star != null and data.planets.size() == 2 and data.cycle != null, "dati: il sistema M1 ha una stella, 2 pianeti e un ciclo")
	return true


func test_cycle_runs_and_is_repeatable() -> bool:
	var a: SolarSystemSim = _run_cycle(7, 0, RaiderMemory.new())
	var b: SolarSystemSim = _run_cycle(7, 0, RaiderMemory.new())
	check(a.phase == SolarSystemSim.Phase.ENDED, "ciclo: arriva alla fine da solo (%d passi)" % a.steps_done)
	check(str(a.summary()) == str(b.summary()), "ciclo: stesso seme = stesso risultato %s" % str(a.summary()))
	var lost: int = a.plates_lost
	check(lost > 0, "ciclo: il collasso della stella stacca placche (%d su 40)" % lost)
	return true


func test_close_orbit_breaks_plates() -> bool:
	var data: SystemData = (load(SYSTEM_PATH) as SystemData).duplicate()
	data.planets = data.planets.duplicate()
	data.planets[0] = data.planets[0].duplicate()
	data.planets[0].semi_major_axis_au = 0.012  # la roccia regge fino a circa 1700 K: bisogna arrivare a ridosso della stella
	var sim := SolarSystemSim.new(data, 3, 0, RaiderMemory.new())
	for i: int in 1500:
		sim.step()
	check(sim.planets[0].attached_plates() < 20, "stress: a 0,012 UA dalla stella (%d K) le placche cedono (ne restano %d)" % [roundi(sim.planets[0].mean_temperature_k), sim.planets[0].attached_plates()])
	check(sim.planets[1].attached_plates() == 20, "stress: il pianeta esterno resta intatto")
	return true


func test_nudge_changes_climate() -> bool:
	var data: SystemData = load(SYSTEM_PATH)
	var sim := SolarSystemSim.new(data, 3, 0, RaiderMemory.new())
	for i: int in 400:
		sim.step()
	var before: float = sim.planets[1].mean_temperature_k
	var done: bool = sim.nudge_orbit(1, -1.0)
	sim.step()
	var after: float = sim.planets[1].mean_temperature_k
	check(done and after > before + 1.0, "giardiniere: avvicinare l'orbita scalda il pianeta (%.1f -> %.1f K)" % [before, after])
	sim.nudge_orbit(1, -1.0)
	sim.nudge_orbit(1, -1.0)
	check(not sim.nudge_orbit(1, -1.0), "giardiniere: finita l'energia non si può più intervenire")
	return true


func test_raider_memory_evolves_within_limits() -> bool:
	var memory := RaiderMemory.new()
	var start: Dictionary = memory.to_dict()
	for cycle: int in 5:
		var sim: SolarSystemSim = _run_cycle(11, cycle, memory)
		sim.raider.learn(sim.summary())
	var within: bool = true
	for key: String in RaiderMemory.LIMITS:
		var r: Vector2 = RaiderMemory.LIMITS[key]
		var v: float = memory.get(key)
		within = within and v >= r.x and v <= r.y
	check(within, "AI: dopo 5 cicli tutti i parametri sono nei limiti")
	var changed: bool = false
	for key: String in RaiderMemory.LIMITS:
		changed = changed or not is_equal_approx(float(start[key]), float(memory.get(key)))
	check(changed and memory.cycles_seen == 5, "AI: la memoria è cambiata dopo 5 cicli (tolleranza %.2f -> %.2f)" % [start["tolerance_biomass"], memory.tolerance_biomass])
	check(memory.history.size() == 5, "AI: ricorda i 5 cicli")
	return true


func test_save_roundtrip() -> bool:
	var path: String = "user://test_save.json"
	var memory := RaiderMemory.new()
	memory.tolerance_biomass = 3.3
	memory.aggression = 0.77
	memory.cycles_seen = 4
	memory.remember({"cycle": 3, "peak_biomass": 2.5})
	var legacy: Dictionary = SaveManager.new_legacy()
	legacy["cycles_completed"] = 4
	check(SaveManager.save(memory, legacy, path), "salvataggio: file scritto")
	var loaded: Dictionary = SaveManager.load_or_new(path)
	var m: RaiderMemory = loaded["memory"]
	check(is_equal_approx(m.tolerance_biomass, 3.3) and is_equal_approx(m.aggression, 0.77) and m.cycles_seen == 4 and m.history.size() == 1, "salvataggio: la memoria dell'AI torna identica")
	check(int(loaded["legacy"]["cycles_completed"]) == 4, "salvataggio: l'eredità del giocatore torna identica")
	SaveManager.erase(path)
	return true


func _state_at(universal_years: float) -> String:
	var data: SystemData = load(SYSTEM_PATH)
	var cycle: int = floori(universal_years / data.cycle.cycle_years)
	var sim := SolarSystemSim.new(data, 20261218, cycle, RaiderMemory.new())
	for i: int in floori((universal_years - cycle * data.cycle.cycle_years) / SimClock.STEP_YEARS):
		sim.step()
	var text: String = "%d/%d/%s" % [cycle, sim.steps_done, str(sim.summary())]
	for p: PlanetState in sim.planets:
		text += "/%.4f/%d/%.3f" % [p.mean_temperature_k, p.colonized_plates(), p.total_biomass()]
	return text


func test_shared_universe_state_depends_only_on_time() -> bool:
	var t: float = 3.0 * 480000.0 + 251300.0
	var a: String = _state_at(t)
	check(a == _state_at(t), "universo condiviso: due dispositivi alla stessa ora vedono lo stesso stato")
	check(a.begins_with("3/2513/"), "universo condiviso: ciclo e passo ricavati dall'ora (%s)" % a.substr(0, 7))
	return true


func test_shield_blocks_raider_and_score_counts_life() -> bool:
	var data: SystemData = load(SYSTEM_PATH)
	var sim := SolarSystemSim.new(data, 5, 0, RaiderMemory.new())
	var planet: PlanetState = sim.planets[0]
	planet.integrity.fill(1.0)
	planet.colonies[0] = Colony.new(Genome.random(SimRandom.make(1, "test")), 0.9, 1.0)
	planet.life_alive = true
	planet.corruption[3] = 0.6
	check(sim.purify(0), "protezione: si attiva spendendo un intervento")
	check(is_zero_approx(planet.corruption[3]) and planet.shield_steps == SolarSystemSim.SHIELD_STEPS, "protezione: toglie la corruzione e dura %d passi" % SolarSystemSim.SHIELD_STEPS)
	var memory := RaiderMemory.new()
	memory.tolerance_biomass = 1.0
	memory.tolerance_spread = 3.0
	memory.patience_steps = 60.0
	memory.clamp_all()
	var raider := RaiderAISystem.new(memory)
	planet.colonies[0].biomass = 1.0
	planet.colonies[1] = Colony.new(Genome.random(SimRandom.make(2, "test")), 1.0, 1.0)
	var hits: int = 0
	for i: int in 200:
		hits += raider.step(sim.planets).size()
	var dirty: float = 0.0
	for c: float in planet.corruption:
		dirty = maxf(dirty, c)
	check(hits > 0 and raider.blocked_this_cycle == hits and is_zero_approx(dirty), "protezione: %d colpi del Razziatore respinti, nessuna corruzione" % hits)
	var run: SolarSystemSim = _run_cycle(7, 0, RaiderMemory.new())
	check(run.score > 0.0 and int(run.summary()["score"]) == roundi(run.score), "punteggio: un ciclo con vita lascia un'eredità (%d)" % roundi(run.score))
	return true


func test_atmosphere() -> bool:
	var data: SystemData = load(SYSTEM_PATH)
	var planet := PlanetState.new(data.planets[1])
	planet.integrity.fill(1.0)
	planet.mean_temperature_k = 285.0
	check(is_equal_approx(planet.greenhouse_tau_now(), data.planets[1].greenhouse_tau), "atmosfera: con lo spessore di partenza la serra vale quella dei dati")
	for i: int in 2000:
		AtmosphereSystem.update(planet)
	check(absf(planet.atmosphere - 0.5) < 0.01, "atmosfera: un pianeta intatto e sterile resta in equilibrio (%.2f)" % planet.atmosphere)
	for i: int in 6:
		var colony := Colony.new(Genome.random(SimRandom.make(i, "aria")), 0.9, 1.0)
		colony.responses[Genome.Response.EMIT] = 0.8
		planet.colonies[i] = colony
	for i: int in 2000:
		AtmosphereSystem.update(planet)
	var with_life: float = planet.atmosphere
	check(with_life > 0.6 and planet.greenhouse_tau_now() > data.planets[1].greenhouse_tau, "atmosfera: la vita che emette la ispessisce (%.2f) e alza la serra" % with_life)
	for i: int in PlanetState.PLATES:
		planet.colonies[i] = null
		planet.detached[i] = 1 if i < 16 else 0
	for i: int in 6000:
		AtmosphereSystem.update(planet)
	check(planet.atmosphere < 0.2, "atmosfera: con 16 placche perse si assottiglia (%.2f)" % planet.atmosphere)
	var before: float = planet.atmosphere
	AtmosphereSystem.strike(planet)
	check(planet.atmosphere < before, "atmosfera: un colpo del Razziatore ne strappa una parte")
	return true


# ---------------- Galassia ----------------

func _run_galaxy(universe_seed: int, cycle: int, memory: RaiderMemory) -> GalaxySim:
	var g := GalaxySim.new(load(GALAXY_PATH), universe_seed, cycle, memory)
	while not g.ended:
		g.step()
	return g


func test_galaxy_is_repeatable_and_alive() -> bool:
	var a: GalaxySim = _run_galaxy(100, 0, RaiderMemory.new())
	var b: GalaxySim = _run_galaxy(100, 0, RaiderMemory.new())
	check(str(a.summary()) == str(b.summary()), "galassia: stesso seme = stessa storia %s" % str(a.summary()))
	check(a.species_born >= 2 and a.peak_region >= 2, "galassia: nascono più specie e almeno una si espande in una regione (%d specie, regione di %d)" % [a.species_born, a.peak_region])
	var burning: int = 0
	var heavy_alive: int = 0
	var kinds: Dictionary[int, int] = {}
	for st: StarSystemState in a.systems:
		kinds[st.star_kind] = 1
		if not st.collapsed and not StarCatalog.is_remnant(st.star_kind):
			burning += 1
			if st.star_mass > 1.05:
				heavy_alive += 1
	check(burning > 0 and heavy_alive == 0, "galassia: a fine ciclo (9,6 miliardi di anni) le stelle più grosse del Sole sono morte e le nane brillano ancora (%d)" % burning)
	check(kinds.size() >= 4, "galassia: le stelle sono di tipi diversi (%d tipi)" % kinds.size())
	var contacts: int = 0
	for s: int in 4:
		var g: GalaxySim = _run_galaxy(100 + s, 0, RaiderMemory.new())
		contacts += g.wars_started + g.trades_started
	check(contacts > 0, "galassia: in 4 universi le specie si incontrano (%d tra scambi e guerre)" % contacts)
	return true


func test_galaxy_bond_and_contact() -> bool:
	var g := GalaxySim.new(load(GALAXY_PATH), 7, 0, RaiderMemory.new())
	g.set_focus(0)
	check(g.can_travel_to(3), "vincolo: senza vita il giocatore viaggia liberamente")
	var genome: Genome = Genome.random(SimRandom.make(1, "test"))
	var mine: int = g.focus_report(true, 4.0, genome)
	check(g.bound and g.bound_system == 0 and not g.can_travel_to(3), "vincolo: alla nascita di una specie il giocatore resta bloccato nel sistema")
	check(mine >= 0 and g.species[mine].witnessed, "vincolo: la specie nata è registrata come vista nascere dal giocatore")
	# Un'altra specie in un sistema vicino: il contatto resta in attesa della scelta del giocatore.
	var near: int = -1
	for pair: Vector2i in g.neighbor_pairs:
		if pair.x == 0 or pair.y == 0:
			near = pair.y if pair.x == 0 else pair.x
			break
	if near < 0:
		check(false, "contatto: il sistema 0 ha almeno un vicino")
		return true
	g.systems[0].tech = 0.9
	var other: SpeciesState = g._birth(g.systems[near], Genome.random(SimRandom.make(2, "test")), false)
	other.aggression = 0.1
	g.systems[near].population = 0.5
	for i: int in 20:
		g.focus_report(true, 4.0, genome)
		g.step()
	check(g.pending_contact == Vector2i(mine, other.id), "contatto: l'approccio aspetta la decisione del giocatore")
	var result: float = g.answer_contact(GalaxySim.Approach.TRADE)
	check(result >= GalaxySim.TRADE_FROM and g.pending_contact.x < 0, "contatto: con una specie pacifica lo scambio apre una rotta (relazione %.2f)" % result)
	g.focus_report(false, 0.0, null)
	check(not g.bound and g.can_travel_to(3), "vincolo: con l'estinzione della specie il giocatore è di nuovo libero")
	return true


func test_galaxy_raider_learns_hybrids() -> bool:
	var memory := RaiderMemory.new()
	var made: Array[int] = []
	for cycle: int in 8:
		var g: GalaxySim = _run_galaxy(104, cycle, memory)
		g.learn()
		memory.cycles_seen += 1
		made.append(g.raider_hybrids)
	var within: bool = true
	for key: String in RaiderMemory.LIMITS:
		var r: Vector2 = RaiderMemory.LIMITS[key]
		var v: float = memory.get(key)
		within = within and v >= r.x and v <= r.y
	check(within, "AI galattica: dopo 8 cicli tutti i parametri sono nei limiti")
	check(made[0] == 0 and memory.hybrid_knowledge >= 1.0, "AI galattica: nel primo ciclo non crea ibridi, poi impara (conoscenza %.1f)" % memory.hybrid_knowledge)
	var later: int = 0
	for k: int in range(2, made.size()):
		later += made[k]
	check(later > 0, "AI galattica: nei cicli avanzati crea ibridi di studio (%s)" % str(made))
	return true


func test_galaxy_system_data() -> bool:
	var g := GalaxySim.new(load(GALAXY_PATH), 7, 0, RaiderMemory.new())
	var data: SystemData = g.build_system_data(2)
	var again: SystemData = g.build_system_data(2)
	var last: int = data.planets.size() - 1
	check(data.planets.size() >= 1 and data.planets.size() == again.planets.size()
		and is_equal_approx(data.planets[last].semi_major_axis_au, again.planets[last].semi_major_axis_au), "sistemi: i dati di un sistema si ricostruiscono identici dal seme")
	var sizes: Dictionary[int, int] = {}
	var ordered: bool = true
	for i: int in g.systems.size():
		var d: SystemData = g.build_system_data(i)
		sizes[d.planets.size()] = sizes.get(d.planets.size(), 0) + 1
		for k: int in range(1, d.planets.size()):
			if d.planets[k].parent < 0 and d.planets[k - 1].kind == PlanetData.Kind.ROCKY and d.planets[k].kind == PlanetData.Kind.ROCKY:
				ordered = ordered and d.planets[k].semi_major_axis_au > d.planets[k - 1].semi_major_axis_au * 1.3
	check(sizes.size() >= 3 and ordered, "sistemi: il numero di pianeti varia da sistema a sistema e le orbite non si toccano %s" % str(sizes))
	var sim := SolarSystemSim.new(data, g.systems[2].seed_value, 0, RaiderMemory.new())
	sim.natural_abiogenesis = false
	for i: int in 1500:
		sim.step()
	check(sim.species_born == 0, "sistemi: durante il recupero del passato la vita non nasce da sola")
	var placed: int = sim.seed_life(Genome.random(SimRandom.make(3, "test")), 3)
	check(placed == 3 and sim.dominant_genome() != null, "sistemi: i coloni arrivati dalla galassia vengono posati sulle placche migliori")
	return true


func test_voxel_planet_and_creatures() -> bool:
	var builder := VoxelPlanetBuilder.new(42, 8)
	builder.build()
	var again := VoxelPlanetBuilder.new(42, 8)
	again.build()
	var other := VoxelPlanetBuilder.new(43, 8)
	other.build()
	check(builder.count > 400 and builder.vertices == again.vertices and builder.voxel_data == again.voxel_data and builder.voxel_data != other.voxel_data,
		"voxel: stesso seme = stesso pianeta, seme diverso = pianeta diverso (%d cubetti)" % builder.count)
	var plates: Dictionary[int, int] = {}
	var basins: int = 0
	var max_radius: float = 0.0
	for k: int in builder.vertices.size():
		plates[int(builder.voxel_data[k * 4 + 1])] = 1
		basins += int(builder.voxel_data[k * 4] < VoxelPlanetBuilder.SEA_SCALE * 0.5)
		max_radius = maxf(max_radius, builder.vertices[k].length())
	check(plates.size() == 20 and basins > 200 and basins < builder.vertices.size() * 3 / 4 and max_radius > 0.95 and max_radius < 1.2,
		"voxel: tutte e 20 le regioni hanno cubetti, ci sono bacini per i mari (%d vertici), raggio massimo %.2f" % [basins, max_radius])
	# Solo le facce che danno sul vuoto: mai più di tre per cubetto in media, e ogni faccia ha 4 vertici e 2 triangoli.
	check(builder.faces < builder.count * 3 and builder.vertices.size() == builder.faces * 4 and builder.indices.size() == builder.faces * 6
		and builder.mesh().get_surface_count() == 1, "voxel: %d facce visibili per %d cubetti, una mesh sola" % [builder.faces, builder.count])
	var t0: int = Time.get_ticks_msec()
	var fine := VoxelPlanetBuilder.new(42, PlanetView.FINE_RADIUS)
	fine.build()
	var ms: int = Time.get_ticks_msec() - t0
	check(fine.faces * 2 < 60000 and ms < 2500, "voxel: il pianeta da vicino ha %d triangoli (erano 121.000 con cubetti più grossi), costruito in %d ms" % [fine.faces * 2, ms])
	# La zona sotto la camera, costruita a pezzi, è la stessa a ogni richiesta e sta dentro la sua calotta.
	var cap := VoxelPlanetBuilder.new(42, PlanetView.PATCH_RADIUS)
	cap.begin(Vector3(0.3, 0.8, 0.5), PlanetView.PATCH_ANGLE)
	var frames: int = 1
	while not cap.step(PlanetView.PATCH_CELLS_PER_FRAME):
		frames += 1
	var inside: bool = true
	for k: int in range(0, cap.vertices.size(), 97):
		inside = inside and cap.vertices[k].normalized().dot(cap.cap_dir) > cos(PlanetView.PATCH_ANGLE + 0.05)
	var cap_again := VoxelPlanetBuilder.new(42, PlanetView.PATCH_RADIUS)
	cap_again.begin(Vector3(0.3, 0.8, 0.5), PlanetView.PATCH_ANGLE)
	while not cap_again.step(1 << 30):
		pass
	check(cap.faces > 2000 and inside and frames > 3 and cap.vertices == cap_again.vertices,
		"voxel: la zona fine ha %d triangoli, costruita in %d fotogrammi, sempre uguale" % [cap.faces * 2, frames])
	var rng: RandomNumberGenerator = SimRandom.make(9, "esseri")
	var shapes: Dictionary[int, int] = {}
	var sessile: int = 0
	for i: int in 40:
		var g: Genome = Genome.random(rng)
		shapes[CreatureBuilder.signature(g)] = 1
		sessile += int(CreatureBuilder.is_sessile(g))
		if CreatureBuilder.build(g).get_surface_count() != 1:
			check(false, "esseri: ogni genoma produce un corpo")
	check(shapes.size() >= 30 and sessile > 3 and sessile < 37, "esseri: 40 genomi danno %d forme diverse, %d fissi e gli altri mobili" % [shapes.size(), sessile])
	var g1: Genome = Genome.random(rng)
	check(CreatureBuilder.signature(g1) == CreatureBuilder.signature(g1.mutated(rng, 0.0)), "esseri: stesso genoma = stessa forma")
	return true



func test_surface_water_ice_lava() -> bool:
	var data: SystemData = load(SYSTEM_PATH)
	var rng: RandomNumberGenerator = SimRandom.make(5, "test")
	var planet := PlanetState.new(data.planets[1])
	planet.integrity.fill(1.0)
	planet.water = 0.6
	planet.temperature_k.fill(290.0)
	planet.mean_temperature_k = 290.0
	SurfaceSystem.update(planet, rng, 0.0)
	check(planet.ocean > 0.5 and planet.ice_cover < 0.01 and planet.rain > 0.3, "superficie: a 290 K l'acqua è liquida e piove (mari %.2f, pioggia %.2f)" % [planet.ocean, planet.rain])
	var wet: float = AbiogenesisSystem.suitability_of(planet, 0)
	planet.temperature_k.fill(240.0)
	planet.mean_temperature_k = 240.0
	SurfaceSystem.update(planet, rng, 0.0)
	check(planet.ice_cover > 0.5 and planet.ocean < 0.01 and planet.rain < 0.01, "superficie: a 240 K tutto ghiaccia e non piove")
	planet.temperature_k.fill(290.0)
	planet.mean_temperature_k = 290.0
	planet.water = 0.0
	SurfaceSystem.update(planet, rng, 0.0)
	check(AbiogenesisSystem.suitability_of(planet, 0) < wet * 0.3, "superficie: senz'acqua la vita è molto meno probabile")
	planet.water = 0.6
	planet.atmosphere = 0.02
	SurfaceSystem.update(planet, rng, 0.0)
	check(planet.ocean < 0.01, "superficie: senza atmosfera l'acqua non resta liquida")
	planet.atmosphere = 0.5
	planet.temperature_k.fill(1600.0)
	planet.mean_temperature_k = 1600.0
	var before: float = planet.water
	for i: int in 200:
		SurfaceSystem.update(planet, rng, 0.0)
	check(planet.lava_cover() > 0.9 and planet.water < before, "superficie: a 1600 K la roccia fonde e l'acqua evapora via (lava %.2f)" % planet.lava_cover())
	check(SurfaceSystem.world_type(planet) == "Mondo di lava", "superficie: il tipo di mondo segue lo stato (%s)" % SurfaceSystem.world_type(planet))
	planet.temperature_k.fill(290.0)
	var eruptions: int = 0
	for i: int in 3000:
		eruptions += SurfaceSystem.update(planet, rng, 1.0).size()
	check(eruptions > 0, "superficie: i vulcani eruttano ogni tanto (%d in 300.000 anni)" % eruptions)
	return true


func test_alternative_life() -> bool:
	var data: SystemData = load(SYSTEM_PATH)
	var rng: RandomNumberGenerator = SimRandom.make(11, "chimica")
	# Un mondo gelido senz'acqua liquida ma con laghi di metano: la finestra si apre lo stesso.
	var source: PlanetData = data.planets[1].duplicate()
	source.hydrocarbons = 0.9
	source.minerals = 0.0
	var cold := PlanetState.new(source)
	cold.integrity.fill(1.0)
	cold.temperature_k.fill(105.0)
	cold.mean_temperature_k = 105.0
	cold.mean_flux = 0.02
	cold.atmosphere = 0.7
	cold.water = 0.6
	SurfaceSystem.update(cold, rng, 0.0)
	var s: float = AbiogenesisSystem.suitability_of(cold, 0)
	check(cold.ocean < 0.01 and s > AbiogenesisSystem.WINDOW_THRESHOLD, "vita diversa: a 105 K, senz'acqua liquida, la vita può nascere nel metano (idoneità %.2f)" % s)
	var g: Genome = Genome.random(rng)
	LifeChemistry.adapt(g, cold, 0, rng)
	check(LifeChemistry.medium_of(g) == LifeChemistry.Medium.METHANE and absf(g.preferred_temperature_k() - 105.0) < 20.0,
		"vita diversa: chi nasce lì vive nel metano e preferisce il freddo (%d K)" % roundi(g.preferred_temperature_k()))
	check(LifeChemistry.energy_of(g) != LifeChemistry.Energy.LIGHT, "vita diversa: con poca luce si nutre d'altro (%s)" % LifeChemistry.ENERGY_NAMES[LifeChemistry.energy_of(g)])
	cold.colonies[0] = Colony.new(g, 0.3, 1.0)
	for i: int in 400:
		GenomeSystem.update(cold, rng)
	check(cold.colonies[0] != null, "vita diversa: la colonia nel metano sopravvive 40.000 anni")
	# Senza nessun mezzo adatto non nasce niente.
	source.hydrocarbons = 0.0
	cold.atmosphere = 0.2
	check(AbiogenesisSystem.suitability_of(cold, 1) < 0.1, "vita diversa: senza un mezzo adatto la finestra resta chiusa")
	# Mente collettiva: colonie connesse e vicine si uniscono.
	var planet := PlanetState.new(data.planets[1])
	var first: int = Genome.SENSOR_COUNT * Genome.RESPONSE_COUNT + Genome.RESPONSE_COUNT
	for i: int in PlanetState.PLATES:
		var mind: Genome = Genome.random(rng)
		mind.genes[first + Genome.Trait.CONNECTION] = 0.8 if i < 10 else -0.8
		planet.colonies[i] = Colony.new(mind, 0.8, 1.0)
	GenomeSystem.update_mind(planet)
	check(planet.collective and planet.mind_links >= GenomeSystem.MIND_THRESHOLD and planet.mind_links <= 10,
		"mente collettiva: %d regioni connesse formano una mente sola" % planet.mind_links)
	for i: int in PlanetState.PLATES:
		planet.colonies[i].genome.genes[first + Genome.Trait.CONNECTION] = -0.8
	GenomeSystem.update_mind(planet)
	check(not planet.collective and planet.mind_links == 0, "mente collettiva: senza il gene di connessione non nasce")
	var old := Genome.new()
	old.genes.resize(33)
	check(LifeChemistry.medium_of(old) == LifeChemistry.Medium.WATER and LifeChemistry.energy_of(old) == LifeChemistry.Energy.LIGHT
		and LifeChemistry.material_of(old) == LifeChemistry.Matter.CARBON, "vita diversa: i genomi salvati prima restano vita ad acqua, luce e carbonio")
	return true


func test_big_bang() -> bool:
	# 200 semi: sempre tutti i sistemi, dentro la mappa, non sovrapposti, nessuno isolato; ogni seme dà una galassia diversa.
	var worst_gap: float = 0.0
	var closest: float = INF
	var farthest: float = 0.0
	var short: int = 0
	var shapes: Dictionary[String, bool] = {}
	var kinds: Dictionary[int, int] = {}
	var dust: int = 0
	var gas_left: int = 0
	var early_heavy: int = 0
	var poor_rock: float = 0.0
	var rich_rock: float = 0.0
	for seed_value: int in 200:
		var b := BigBangSim.new(SimRandom.make(seed_value, "prova"), 14)
		for i: int in BigBangSim.FRAGMENTS:
			if b.element[i] == BigBangSim.Element.GAS:
				gas_left += 1
			elif b.enriched_at[i] < 0.25:
				early_heavy += 1
		if b.system_position.size() != 14:
			short += 1
			continue
		shapes[str(b.system_position)] = true
		var rng: RandomNumberGenerator = SimRandom.make(seed_value, "tipi")
		for a: int in 14:
			farthest = maxf(farthest, b.system_position[a].length())
			var nearest: float = INF
			for c: int in 14:
				if a != c:
					nearest = minf(nearest, b.system_position[a].distance_to(b.system_position[c]))
			closest = minf(closest, nearest)
			worst_gap = maxf(worst_gap, nearest)
			var kind: int = roundi(b.system_mass[a] / b.mean_mass * 4.0)
			kinds[kind] = kinds.get(kind, 0) + 1
		for i: int in BigBangSim.FRAGMENTS:
			if b.system_of[i] < 0:
				dust += 1
	var share_gas: float = float(gas_left) / (200.0 * BigBangSim.FRAGMENTS)
	check(early_heavy == 0, "big bang: all'inizio c'è solo gas; gli elementi pesanti compaiono solo dopo le prime stelle")
	check(share_gas > 0.2 and share_gas < 0.8, "big bang: una parte del gas non viene mai arricchita (%d%%)" % roundi(share_gas * 100.0))
	check(is_equal_approx(BigBangSim.expansion(0.125), 0.25), "big bang: lo spazio cresce come il tempo elevato a 2/3")
	check(short == 0 and shapes.size() == 200, "big bang: 200 semi danno 200 galassie diverse, tutte con tutti i sistemi (%d incomplete)" % short)
	check(closest >= 4.0 and farthest <= 130.0 and worst_gap <= BigBangSim.MAX_GAP + 1.0,
		"big bang: stelle separate (min %.1f), dentro la mappa (max %.0f) e mai isolate (vuoto max %.0f)" % [closest, farthest, worst_gap])
	check(kinds.size() >= 6, "big bang: gli addensamenti raccolgono masse molto diverse (%d fasce)" % kinds.size())
	var dust_share: float = float(dust) / (200.0 * BigBangSim.FRAGMENTS)
	check(dust_share > 0.05 and dust_share < 0.7, "big bang: una parte della materia resta polvere (%d%%)" % roundi(dust_share * 100.0))
	var one := BigBangSim.new(SimRandom.make(5, "prova"), 14)
	var two := BigBangSim.new(SimRandom.make(5, "prova"), 14)
	check(str(one.system_position) == str(two.system_position) and str(one.system_matter) == str(two.system_matter), "big bang: stesso seme = stessa esplosione")
	# La materia raccolta cambia i pianeti: più ghiaccio = più acqua.
	var g := GalaxySim.new(load(GALAXY_PATH), 7, 0, RaiderMemory.new())
	g.systems[2].matter = PackedFloat32Array([1.0, 0.3, 1.0, 1.0, 1.0])
	var dry: SystemData = g.build_system_data(2)
	g.systems[2].matter = PackedFloat32Array([1.0, 2.0, 1.0, 1.0, 1.0])
	var wet: SystemData = g.build_system_data(2)
	var dry_water: float = 0.0
	var wet_water: float = 0.0
	for pd: PlanetData in dry.planets:
		dry_water += pd.water_start
	for pd: PlanetData in wet.planets:
		wet_water += pd.water_start
	# Senza polvere di stelle (silicio e metallo) i mondi di roccia sono più pochi e più piccoli.
	for index: int in g.systems.size():
		for rich: bool in [false, true]:
			g.systems[index].matter = PackedFloat32Array([1.0, 1.0, 1.0, 1.8, 1.8]) if rich else PackedFloat32Array([1.0, 1.0, 1.0, 0.3, 0.3])
			for pd: PlanetData in g.build_system_data(index).planets:
				if pd.kind == PlanetData.Kind.ROCKY and pd.parent < 0:
					if rich:
						rich_rock += pd.mass_earth
					else:
						poor_rock += pd.mass_earth
	check(rich_rock > poor_rock * 1.3, "big bang: più polvere di stelle = più roccia nei pianeti (%.1f contro %.1f masse terrestri)" % [rich_rock, poor_rock])
	check(wet_water > dry_water, "big bang: una nube ricca di ghiaccio dà pianeti con più acqua (%.2f contro %.2f)" % [wet_water, dry_water])
	return true


## Ogni legge di Astro contro un valore misurato.
func _near(value: float, expected: float, tolerance: float, label: String) -> void:
	check(absf(value - expected) <= tolerance * absf(expected), "fisica: %s = %s (misurato %s)" % [label, String.num(value, 4), String.num(expected, 4)])


func test_real_physics() -> bool:
	_near(Astro.luminosity(1.0), 1.0, 0.01, "luminosità del Sole")
	_near(Astro.luminosity(2.06), 25.4, 0.35, "luminosità di Sirio A (2,06 masse solari)")
	_near(Astro.luminosity(0.12), 0.0017, 0.4, "luminosità di Proxima Centauri")
	_near(Astro.lifetime_years(1.0), 1.0e10, 0.01, "vita del Sole in anni")
	check(Astro.lifetime_years(10.0) < 5.0e7 and Astro.lifetime_years(0.2) > 1.0e11, "fisica: una stella da 10 masse solari vive meno di 50 milioni di anni, una nana rossa più di 100 miliardi")
	_near(Astro.star_temperature_k(Astro.luminosity(2.06), Astro.star_radius(2.06)), 9940.0, 0.12, "temperatura di Sirio A")
	_near(Astro.snow_line_au(1.0), 2.7, 0.01, "linea della neve del Sole (UA)")
	_near(Astro.planet_radius(1.0), 1.0, 0.02, "raggio della Terra")
	_near(Astro.planet_radius(317.8), 11.2, 0.25, "raggio di Giove (raggi terrestri)")
	_near(Astro.planet_radius(17.1), 3.88, 0.15, "raggio di Nettuno")
	_near(Astro.escape_velocity_kms(317.8, 11.2), 59.5, 0.02, "velocità di fuga di Giove (km/s)")
	_near(Astro.equilibrium_temperature_k(1.0, 1.0, 0.3), 255.0, 0.01, "temperatura di equilibrio della Terra")
	_near(255.0 * Astro.greenhouse_factor(0.85), 288.0, 0.01, "temperatura al suolo della Terra con l'effetto serra")
	_near(Astro.equilibrium_temperature_k(1.0, 0.723, 0.77) * Astro.greenhouse_factor(150.0), 737.0, 0.05, "temperatura al suolo di Venere")
	# Chi trattiene che cosa (criterio di Jeans).
	check(Astro.gas_retention(1.0, 1.0, 288.0, 28.0) > 0.95 and Astro.gas_retention(1.0, 1.0, 1000.0, 2.3) < 0.05,
		"fisica: la Terra trattiene l'azoto ma perde l'idrogeno")
	check(Astro.gas_retention(0.0123, 0.273, 270.0, 28.0) < 0.2, "fisica: la Luna non trattiene un'atmosfera")
	check(Astro.gas_retention(0.0225, 0.404, 94.0, 28.0) > 0.9 and Astro.gas_retention(0.0225, 0.404, 94.0, 16.0) > 0.5,
		"fisica: Titano, piccolo ma gelido, trattiene azoto e metano")
	check(Astro.gas_retention(317.8, 11.2, 165.0, 2.3) > 0.99, "fisica: Giove trattiene idrogeno ed elio")
	_near(Astro.hill_radius_au(1.0, 1.0, 1.0), 0.01, 0.02, "raggio di Hill della Terra (UA)")
	_near(Astro.hill_radius_au(5.2, 317.8, 1.0), 0.355, 0.03, "raggio di Hill di Giove (UA)")
	_near(Astro.roche_limit_radii(0.687, 0.93), 2.2, 0.03, "limite di Roche di Saturno per il ghiaccio (gli anelli arrivano a 2,3 raggi)")
	_near(Astro.moon_period_days(421700.0, 317.8), 1.769, 0.02, "periodo di Io (giorni)")
	_near(Astro.tidal_heat_wm2(317.8, 0.245, 671100.0, 0.009), 0.2, 0.3, "calore di marea di Europa (W/m²)")
	_near(Astro.roche_limit_au(1.0, 1.0, 1.0), 0.0047, 0.05, "limite di Roche della Terra attorno al Sole (UA)")
	check(Astro.remnant_mass(1.0) < 0.6 and Astro.remnant_mass(12.0) > 1.4 and Astro.remnant_mass(12.0) < 2.2 and Astro.remnant_mass(30.0) > 5.0,
		"fisica: il Sole lascerà una nana bianca di mezza massa solare, una stella da 12 una stella di neutroni, una da 30 un buco nero")
	return true


func test_giants_and_moons() -> bool:
	# 40 galassie: esistono giganti gassosi, giganti di ghiaccio e lune; ogni luna orbita dentro la sfera di Hill
	# del suo pianeta (oltre la stella gliela strapperebbe) e fuori dal pianeta stesso.
	var gas: int = 0
	var ice: int = 0
	var moons: int = 0
	var ringed: int = 0
	var outside: int = 0
	var hidden_seas: int = 0
	for seed_value: int in 40:
		var g := GalaxySim.new(load(GALAXY_PATH), seed_value, 0, RaiderMemory.new())
		for s: StarSystemState in g.systems:
			var d: SystemData = g.build_system_data_for(s)
			for p: PlanetData in d.planets:
				gas += 1 if p.kind == PlanetData.Kind.GAS_GIANT else 0
				ice += 1 if p.kind == PlanetData.Kind.ICE_GIANT else 0
				ringed += 1 if p.rings else 0
				hidden_seas += 1 if p.subsurface_ocean > 0.3 else 0
				if p.parent < 0:
					continue
				moons += 1
				var host: PlanetData = d.planets[p.parent]
				var hill_km: float = Astro.hill_radius_au(host.semi_major_axis_au * (1.0 - host.eccentricity), host.mass_earth, d.star.mass_solar) / Astro.EARTH_RADIUS_AU * Astro.EARTH_RADIUS_KM
				if p.moon_distance_km > hill_km * 0.5 or p.moon_distance_km < host.radius_earth * Astro.EARTH_RADIUS_KM * 1.2:
					outside += 1
	check(gas > 40 and ice > 20, "formazione: nascono giganti gassosi (%d) e giganti di ghiaccio (%d)" % [gas, ice])
	check(moons > 200 and ringed > 20, "formazione: nascono lune (%d) e anelli (%d)" % [moons, ringed])
	check(outside == 0, "formazione: ogni luna sta dentro la sfera di Hill del suo pianeta e fuori dal pianeta (%d fuori posto)" % outside)
	check(hidden_seas > 10, "formazione: le maree scaldano oceani nascosti sotto il ghiaccio (%d mondi)" % hidden_seas)
	return true


func test_ecosystem() -> bool:
	# Una regione con tanti produttori: prima compaiono i pascolatori, poi i predatori, e nessuno esplode.
	var planet := PlanetState.new(PlanetData.new())
	var rng: RandomNumberGenerator = SimRandom.make(3, "eco")
	planet.colonies[0] = Colony.new(Genome.random(rng), 0.8, 1.0)
	var c: Colony = planet.colonies[0]
	var first_grazer: int = -1
	var first_hunter: int = -1
	var top_grazers: float = 0.0
	for step: int in 4000:
		c.age_steps += 1
		c.biomass = 0.8
		EcosystemSystem.update(planet, rng)
		if first_grazer < 0 and c.grazers > 0.0:
			first_grazer = step
		if first_hunter < 0 and c.hunters > 0.0:
			first_hunter = step
		top_grazers = maxf(top_grazers, c.grazers)
	check(first_grazer >= EcosystemSystem.GRAZER_AGE and first_hunter > first_grazer, "ecosistema: prima i pascolatori (passo %d), poi i predatori (passo %d)" % [first_grazer, first_hunter])
	check(c.grazers > 0.03 and c.hunters > 0.01 and top_grazers < 0.9, "ecosistema: la catena completa resta in equilibrio (pascolatori %.2f, predatori %.2f)" % [c.grazers, c.hunters])
	var with_hunters: float = c.grazers
	# Senza predatori i pascolatori sono di più.
	c.hunters = 0.0
	c.age_steps = 0
	for step: int in 400:
		c.biomass = 0.8
		EcosystemSystem.update(planet, rng)
	check(c.grazers > with_hunters * 1.15, "ecosistema: senza predatori i pascolatori aumentano (%.2f contro %.2f)" % [c.grazers, with_hunters])
	# Se il cibo crolla, la catena crolla dall'alto.
	for step: int in 600:
		c.age_steps = 0
		c.biomass = 0.03
		EcosystemSystem.update(planet, rng)
	check(c.grazers == 0.0 and c.hunters == 0.0, "ecosistema: senza produttori spariscono pascolatori e predatori")
	return true


func test_empty_systems() -> bool:
	# Il caos decide: su 40 galassie ci sono sistemi senza pianeti, con uno solo, e pieni. Meno polvere di stelle = più vuoti.
	var empty: int = 0
	var single: int = 0
	var full: int = 0
	var belts: int = 0
	var total: int = 0
	var life_in_empty: int = 0
	var empty_poor: int = 0
	var empty_rich: int = 0
	for seed_value: int in 40:
		var g := GalaxySim.new(load(GALAXY_PATH), seed_value, 0, RaiderMemory.new())
		for s: StarSystemState in g.systems:
			total += 1
			var d: SystemData = g.build_system_data_for(s)
			empty += 1 if s.planet_count == 0 else 0
			single += 1 if s.planet_count == 1 else 0
			full += 1 if s.planet_count >= 5 else 0
			belts += 1 if d.debris_belt_au > 0.0 else 0
			if s.planet_count == 0 and (s.orbit_fit > 0.0 or not d.planets.is_empty()):
				life_in_empty += 1
		if seed_value < 6:
			while not g.ended:
				g.step()
			for s: StarSystemState in g.systems:
				if s.planet_count == 0 and s.species_id >= 0:
					life_in_empty += 1
	var star: StarData = StarCatalog.make_star(StarCatalog.Kind.YELLOW_DWARF, 1.0, "Prova")
	for k: int in 300:
		var rng: RandomNumberGenerator = SimRandom.make(k, "vuoti")
		if SystemFormation.build(star, PackedFloat32Array([1.4, 0.5, 0.5, 0.45, 0.45]), rng).is_empty():
			empty_poor += 1
		rng = SimRandom.make(k, "vuoti")
		if SystemFormation.build(star, PackedFloat32Array([0.8, 1.2, 1.2, 1.6, 1.6]), rng).is_empty():
			empty_rich += 1
	var share: float = float(empty) / total
	check(share > 0.1 and share < 0.45, "caos: una parte delle stelle non ha pianeti (%d%%), alcune hanno una fascia di detriti (%d)" % [roundi(share * 100.0), belts])
	check(single > 10 and full > 10 and belts > 5, "caos: ci sono sistemi con un solo pianeta (%d) e sistemi pieni (%d)" % [single, full])
	check(empty_poor > empty_rich * 2, "caos: con poca polvere di stelle i sistemi vuoti sono molti di più (%d contro %d su 300)" % [empty_poor, empty_rich])
	check(life_in_empty == 0, "caos: dove non ci sono pianeti la vita non nasce e nessuno ci si stabilisce")
	# Un sistema vuoto si può comunque guardare: la simulazione di dettaglio gira senza corpi.
	var lonely := SystemData.new()
	lonely.star = star
	lonely.cycle = CycleConfig.new()
	var sim := SolarSystemSim.new(lonely, 1, 0, RaiderMemory.new())
	for step: int in 300:
		sim.step()
	check(sim.planets.is_empty() and sim.total_biomass() == 0.0, "caos: la simulazione regge un sistema senza pianeti")
	return true


func test_galaxy_features() -> bool:
	# Nebulose, ammassi e buco nero centrale nascono dal Big Bang simulato e sono gli stessi a parità di seme.
	var nebulae: int = 0
	var lit_wrong: int = 0
	var clusters_wrong: int = 0
	var cores_wrong: int = 0
	var outside: int = 0
	var belts_with_planets: int = 0
	for seed_value: int in 20:
		var g := GalaxySim.new(load(GALAXY_PATH), seed_value, 0, RaiderMemory.new())
		var f: GalaxyFeatures = g.features
		nebulae += f.count_of(GalaxyFeatures.Kind.EMISSION_NEBULA) + f.count_of(GalaxyFeatures.Kind.DARK_NEBULA) + f.count_of(GalaxyFeatures.Kind.DUST_CLOUD)
		cores_wrong += 0 if f.count_of(GalaxyFeatures.Kind.CORE) == 1 else 1
		var massive: int = 0
		for s: StarSystemState in g.systems:
			massive += 1 if g.birth.system_mass[s.index] / g.birth.mean_mass >= GalaxyFeatures.CLUSTER_MASS else 0
			var d: SystemData = g.build_system_data_for(s)
			belts_with_planets += 1 if d.debris_belt_au > 0.0 and s.planet_count > 0 else 0
		clusters_wrong += 0 if f.count_of(GalaxyFeatures.Kind.OPEN_CLUSTER) == massive else 1
		for o: Dictionary in f.objects:
			outside += 1 if (o["position"] as Vector2).length() > BigBangSim.GALAXY_RADIUS * 1.6 else 0
			if o["kind"] == GalaxyFeatures.Kind.EMISSION_NEBULA:
				var near_hot: bool = false
				for s: StarSystemState in g.systems:
					if (s.star_kind == StarCatalog.Kind.WHITE_STAR or s.star_kind == StarCatalog.Kind.BLUE_GIANT) and s.position.distance_to(o["position"]) < GalaxyFeatures.HOT_STAR_REACH:
						near_hot = true
				lit_wrong += 0 if near_hot else 1
	var a := GalaxySim.new(load(GALAXY_PATH), 5, 0, RaiderMemory.new())
	var b := GalaxySim.new(load(GALAXY_PATH), 5, 0, RaiderMemory.new())
	var same: bool = a.features.objects.size() == b.features.objects.size() and a.features.field_stars == b.features.field_stars
	for i: int in mini(a.features.objects.size(), b.features.objects.size()):
		same = same and a.features.objects[i]["name"] == b.features.objects[i]["name"] and a.features.objects[i]["position"] == b.features.objects[i]["position"]
	check(a.systems.size() >= 20, "galassia: almeno 20 sistemi (%d)" % a.systems.size())
	check(nebulae >= 100 and outside == 0, "corpi celesti: ogni galassia ha le sue nebulose (%d in 20 galassie), tutte dentro la mappa" % nebulae)
	check(lit_wrong == 0, "corpi celesti: una nebulosa brilla solo se ha vicino una stella calda")
	check(clusters_wrong == 0 and cores_wrong == 0, "corpi celesti: un ammasso aperto dove è caduta tanta materia, un solo buco nero centrale")
	check(belts_with_planets > 5, "corpi celesti: fasce di asteroidi dentro l'orbita del primo gigante gassoso (%d)" % belts_with_planets)
	check(same, "corpi celesti: stesso seme, stessi corpi")
	return true


func test_light_years() -> bool:
	# Le distanze sono in anni luce e le navi ci mettono distanza / velocità: niente arriva prima della luce.
	check(is_equal_approx(Astro.light_years(96.0), 48000.0), "anni luce: il disco della galassia ha un raggio di 48.000 anni luce")
	check(absf(Astro.travel_years(4.2, 0.003) - 1400.0) < 1.0, "anni luce: a 900 km/s la stella più vicina al Sole dista 1.400 anni di viaggio")
	var too_fast: int = 0
	for k: int in 21:
		var v: float = Astro.ship_speed_c(k / 20.0)
		too_fast += 1 if v >= 1.0 or v <= 0.0 else 0
	check(too_fast == 0 and Astro.ship_speed_c(1.0) > Astro.ship_speed_c(0.5), "anni luce: le navi restano sempre sotto la velocità della luce, e la tecnologia le fa più veloci")
	# Le funzioni anonime copiano i numeri: i contatori stanno in un dizionario, che è condiviso.
	var n: Dictionary[String, int] = {"launched": 0, "landed": 0, "lost": 0, "wrong_time": 0, "early": 0}
	var nearest_min: float = 1.0e9
	var nearest_max: float = 0.0
	for seed_value: int in 6:
		var g := GalaxySim.new(load(GALAXY_PATH), seed_value, 0, RaiderMemory.new())
		for s: StarSystemState in g.systems:
			var near: float = 1.0e9
			for t: StarSystemState in g.systems:
				if t != s:
					near = minf(near, Astro.light_years(s.position.distance_to(t.position)))
			nearest_min = minf(nearest_min, near)
			nearest_max = maxf(nearest_max, near)
		var due: Dictionary[int, int] = {}
		g.ship_launched.connect(func(from_system: int, to_system: int, _species: int, arrive_step: int) -> void:
			n["launched"] += 1
			due[to_system] = arrive_step
			var ly: float = Astro.light_years(g.systems[from_system].position.distance_to(g.systems[to_system].position))
			var steps: int = arrive_step - g.steps_done
			var light_steps: float = ly / (SimClock.STEP_YEARS * SimClock.REAL_YEARS_PER_YEAR)
			if steps < 1 or float(steps) < light_steps or absf(steps - ly / Astro.ship_speed_c(g.systems[from_system].tech) / 1.0e6) > 1.0:
				n["wrong_time"] += 1)
		g.colonized.connect(func(system: int, _species: int, _from: int) -> void:
			n["landed"] += 1
			if not due.has(system) or g.steps_done < due[system]:
				n["early"] += 1)
		g.ship_lost.connect(func(_system: int, _species: int) -> void: n["lost"] += 1)
		while not g.ended:
			g.step()
		# Le funzioni collegate tengono la galassia in vita: si staccano, o resta memoria occupata all'uscita.
		for sig: Signal in [g.ship_launched, g.colonized, g.ship_lost]:
			for c: Dictionary in sig.get_connections():
				sig.disconnect(c["callable"])
	check(nearest_min > 2000.0 and nearest_max < 40000.0, "anni luce: tra un sistema e il più vicino ci sono da %d a %d anni luce" % [roundi(nearest_min), roundi(nearest_max)])
	check(n["launched"] > 10 and n["wrong_time"] == 0, "anni luce: %d navi partite, ognuna con il tempo di viaggio giusto" % n["launched"])
	check(n["landed"] > 5 and n["early"] == 0, "anni luce: %d navi arrivate, nessuna prima del tempo (%d viaggi inutili)" % [n["landed"], n["lost"]])
	return true


func _bare_world(kelvin: float, air: float) -> PlanetState:
	var data: SystemData = load(SYSTEM_PATH)
	var source: PlanetData = data.planets[1].duplicate()
	source.hydrocarbons = 0.0
	source.minerals = 0.0
	source.ammonia = 0.0
	source.sulfur = 0.0
	var world := PlanetState.new(source)
	world.integrity.fill(1.0)
	world.temperature_k.fill(kelvin)
	world.mean_temperature_k = kelvin
	world.mean_flux = 0.3
	world.atmosphere = air
	world.water = 0.0
	return world


func test_new_chemistry() -> bool:
	var rng: RandomNumberGenerator = SimRandom.make(21, "solventi")
	# Ammoniaca: liquida solo tra 195 e 240 K.
	var cold: PlanetState = _bare_world(215.0, 0.6)
	cold.data.ammonia = 0.8
	check(LifeChemistry.best_medium(cold, 0) == LifeChemistry.Medium.AMMONIA and AbiogenesisSystem.suitability_of(cold, 0) > AbiogenesisSystem.WINDOW_THRESHOLD,
		"solventi: a 215 K la vita può nascere nell'ammoniaca liquida")
	cold.temperature_k.fill(270.0)
	check(LifeChemistry.medium_available(cold, 0, LifeChemistry.Medium.AMMONIA) < 0.01, "solventi: a 270 K l'ammoniaca è evaporata, lì non nasce niente")
	# Acido solforico: serve caldo e aria spessa.
	var hot: PlanetState = _bare_world(400.0, 0.8)
	hot.data.sulfur = 0.9
	var g: Genome = Genome.random(rng)
	LifeChemistry.adapt(g, hot, 0, rng)
	check(LifeChemistry.medium_of(g) == LifeChemistry.Medium.ACID and absf(g.preferred_temperature_k() - 400.0) < 40.0,
		"solventi: a 400 K con vulcani e aria spessa la vita nasce nell'acido solforico (%d K)" % roundi(g.preferred_temperature_k()))
	hot.atmosphere = 0.05
	check(LifeChemistry.medium_available(hot, 0, LifeChemistry.Medium.ACID) < 0.01, "solventi: senza aria spessa l'acido non resta liquido")
	check(LifeChemistry.Matter.size() == 5 and LifeChemistry.MATERIAL_NAMES[LifeChemistry.Matter.BORON] == "boro"
		and LifeChemistry.MEDIUM_TEMP.size() == LifeChemistry.Medium.size() and LifeChemistry.MATERIAL_DAMAGE.size() == LifeChemistry.Matter.size(),
		"solventi: il boro è una materia possibile, e ogni mezzo ha i suoi numeri")
	# Indicatori: la vita terrestre non è strana; quella di diamante nella lava sì, ed è caldissima.
	var earth: Genome = Genome.random(rng)
	earth.genes.fill(0.0)
	var first: int = Genome.SENSOR_COUNT * Genome.RESPONSE_COUNT + Genome.RESPONSE_COUNT
	var alien: Genome = Genome.random(rng)
	alien.genes.fill(0.0)
	alien.genes[first + Genome.Trait.MEDIUM] = 0.95
	alien.genes[first + Genome.Trait.MATERIAL] = 0.95
	alien.genes[first + Genome.Trait.ENERGY] = -0.95
	var home: PackedFloat32Array = LifeChemistry.indicators(earth)
	var far: PackedFloat32Array = LifeChemistry.indicators(alien)
	var in_range: bool = true
	for v: float in home + far:
		in_range = in_range and v >= 0.0 and v <= 1.0
	check(in_range and home[3] < 0.01 and far[3] > 0.9 and far[0] > home[0] + 0.3 and far[2] < home[2],
		"indicatori: vita terrestre stranezza %d%%, vita di diamante nella lava stranezza %d%%, più calda e meno fragile" % [roundi(home[3] * 100.0), roundi(far[3] * 100.0)])
	return true


func test_hazards() -> bool:
	var g := GalaxySim.new(load(GALAXY_PATH), 0, 0, RaiderMemory.new())
	var pick: int = -1
	for s: StarSystemState in g.systems:
		var d: SystemData = g.build_system_data_for(s)
		if s.planet_count >= 2 and not d.planets[0].is_giant() and s.collapse_step > g.total_steps and pick < 0:
			pick = s.index
	var data: SystemData = g.build_system_data(pick)
	var red: StarData = StarCatalog.make_star(StarCatalog.Kind.RED_DWARF, 0.3, "Rossa")
	var sun: StarData = StarCatalog.make_star(StarCatalog.Kind.YELLOW_DWARF, 1.0, "Gialla")
	var hole: StarData = StarCatalog.make_star(StarCatalog.Kind.BLACK_HOLE, 10.0, "Nera")
	check(HazardSystem.flare_factor(red) > HazardSystem.flare_factor(sun) and HazardSystem.flare_factor(hole) == 0.0,
		"pericoli: le nane rosse hanno più brillamenti del Sole, i buchi neri nessuno")
	# Con una fascia di detriti arrivano più sassi.
	var counts := PackedInt32Array([0, 0])
	for k: int in 2:
		var d2: SystemData = data.duplicate()
		d2.debris_belt_au = 2.0 if k == 1 else 0.0
		var quiet := SolarSystemSim.new(d2, 7, 0, RaiderMemory.new())
		var rng: RandomNumberGenerator = SimRandom.make(3, "sassi")
		for step: int in 40000:
			for event: Dictionary in HazardSystem.schedule(quiet, rng):
				counts[k] += 1 if event["kind"] == HazardSystem.Kind.IMPACT else 0
	check(counts[1] > counts[0] * 2 and counts[0] > 10, "pericoli: con una fascia di detriti gli impatti sono molti di più (%d contro %d)" % [counts[1], counts[0]])
	# Un impatto uccide dove cade; deviato, non succede niente.
	var sim := SolarSystemSim.new(data, 7, 0, RaiderMemory.new())
	sim.hazards_enabled = false
	for step: int in 400:
		sim.step()
	var world: PlanetState = sim.planets[0]
	var rng2: RandomNumberGenerator = SimRandom.make(4, "colpi")
	var plain: Genome = Genome.random(rng2)
	plain.genes.fill(0.0)
	world.colonies[3] = Colony.new(plain, 2.0, 1.0)
	world.liquid[3] = 0.5
	var rock: Dictionary = {"kind": HazardSystem.Kind.IMPACT, "planet": 0, "plate": 3, "at": sim.steps_done + 5, "power": 0.8, "icy": true, "averted": false}
	var water_before: float = world.water
	var lost: float = HazardSystem.strike(sim, rock, rng2)
	check(lost > 1.5 and world.colonies[3].biomass < 0.5 and world.lava[3] > 0.5 and world.water > water_before,
		"pericoli: una cometa enorme cancella la vita dove cade, apre un lago di lava e porta acqua (persa %.1f)" % lost)
	# Radiazione: chi vive sotto il ghiaccio è al riparo, e lo scudo ferma tutto.
	var surface: float = HazardSystem.exposure(world, 3, plain)
	world.liquid[3] = 0.0
	world.subsurface = 0.6
	var hidden: float = HazardSystem.exposure(world, 3, plain)
	check(hidden < surface * 0.5, "pericoli: sotto il ghiaccio arriva molto meno danno (%.2f contro %.2f)" % [hidden, surface])
	world.colonies[3].biomass = 2.0
	world.radiation = 1.0
	world.atmosphere = 0.1
	world.shield_steps = 100
	var flare: Dictionary = {"kind": HazardSystem.Kind.FLARE, "planet": -1, "plate": -1, "at": 0, "power": 1.0, "icy": false, "averted": false}
	for p: PlanetState in sim.planets:
		p.shield_steps = 100
	var shielded: float = HazardSystem.strike(sim, flare, rng2)
	for p: PlanetState in sim.planets:
		p.shield_steps = 0
	var open: float = HazardSystem.strike(sim, flare, rng2)
	check(shielded == 0.0 and open > 0.05, "pericoli: un brillamento non passa lo scudo; senza scudo fa danni (%.2f)" % open)
	# Verbi del giocatore: deviare e mandare una cometa costano un intervento.
	sim.hazards_enabled = true
	sim.hazards.append({"kind": HazardSystem.Kind.IMPACT, "planet": 0, "plate": 5, "at": sim.steps_done + 3, "power": 0.9, "icy": false, "averted": false})
	var energy: float = sim.gardener_energy
	var did: bool = sim.deflect()
	var again: bool = sim.deflect()
	for step: int in 5:
		sim.step()
	check(did and not again and sim.hazards_averted == 1 and is_equal_approx(sim.gardener_energy, energy - 1.0 + 5.0 / SolarSystemSim.GARDENER_RECHARGE_STEPS),
		"pericoli: l'asteroide deviato non cade, e deviarlo costa un intervento")
	var dry: float = world.water
	var sent: bool = sim.send_comet(0)
	var giant: int = -1
	for pi: int in sim.planets.size():
		if sim.planets[pi].data.is_giant():
			giant = pi
	check(sent and is_equal_approx(world.water, minf(1.0, dry + SolarSystemSim.COMET_WATER)) and (giant < 0 or not sim.send_comet(giant)),
		"pericoli: la cometa guidata porta acqua su un mondo di roccia, non su un gigante")
	check(sim.log.size() >= 2 and (sim.log[sim.log.size() - 1]["text"] as String).contains("cometa"), "registro: gli interventi restano scritti (%d voci)" % sim.log.size())
	# Un ciclo intero con i pericoli accesi: qualcosa succede, e lo stesso seme dà la stessa storia.
	var a := SolarSystemSim.new(data, 9, 0, RaiderMemory.new())
	var b := SolarSystemSim.new(data, 9, 0, RaiderMemory.new())
	for step: int in 3000:
		a.step()
		b.step()
	check(a.hazards_struck > 3 and a.hazards_struck == b.hazards_struck and is_equal_approx(a.total_biomass(), b.total_biomass()),
		"pericoli: in 3 miliardi di anni ne arrivano %d, e lo stesso seme dà la stessa storia" % a.hazards_struck)
	return true


func test_orbit_conservation() -> bool:
	# Lungo un'orbita molto schiacciata energia e momento angolare non cambiano (unità: UA, anni, masse solari).
	var a: float = 1.7
	var e: float = 0.6
	var mass: float = 0.8
	var period: float = OrbitMath.period_years(a, mass)
	var gm: float = 4.0 * PI * PI * mass
	var e_min: float = 1.0e9
	var e_max: float = -1.0e9
	var l_min: float = 1.0e9
	var l_max: float = -1.0e9
	# I vettori sono a 32 bit: il passo per misurare la velocità non può essere troppo piccolo.
	var h: float = 0.003
	for k: int in 360:
		var m: float = TAU * k / 360.0
		var r: Vector2 = OrbitMath.position_au(a, e, m)
		var v: Vector2 = (OrbitMath.position_au(a, e, m + h) - OrbitMath.position_au(a, e, m - h)) / (2.0 * h) * (TAU / period)
		var energy: float = 0.5 * v.length_squared() - gm / r.length()
		var spin: float = r.cross(v)
		e_min = minf(e_min, energy)
		e_max = maxf(e_max, energy)
		l_min = minf(l_min, spin)
		l_max = maxf(l_max, spin)
	var de: float = absf((e_max - e_min) / e_min)
	var dl: float = absf((l_max - l_min) / l_min)
	check(de < 0.002 and dl < 0.002, "orbite: lungo un'orbita energia e momento angolare si conservano (ΔE/E %.5f, ΔL/L %.5f)" % [de, dl])
	_near(e_min, -gm / (2.0 * a), absf(gm / (2.0 * a)) * 0.002, "orbite: l'energia è quella della formula, -GM/2a")
	return true


## Una partita con tre giardinieri: una "persona" guidata da una regola fissa e due bot.
func _gardener_game(seed_value: int, log: Array[Dictionary]) -> GalaxySim:
	var g := GalaxySim.new(load(GALAXY_PATH), seed_value, 0, RaiderMemory.new())
	g.add_gardener("Persona", false, Color.WHITE)
	g.add_gardener("Bot A", true, Color.RED)
	g.add_gardener("Bot B", true, Color.BLUE)
	var replay: bool = not log.is_empty()
	var next: int = 0
	if not replay:
		g.command({"verb": "home", "g": 0, "system": g._best_home(0)})
	while not g.ended:
		if replay:
			while next < log.size() and (log[next]["step"] as int) == g.steps_done:
				g.replay_command(log[next])
				next += 1
		elif g.steps_done % 40 == 0:
			# La "persona": se resta senza stirpe cambia sistema, sceglie una direttiva, manda navi lontano (non al più vicino).
			if g.lineage_of(0) == null:
				if g.systems[g.gardeners[0].home].collapsed or g.systems[g.gardeners[0].home].species_id >= 0:
					g.command({"verb": "home", "g": 0, "system": maxi(g._best_home(0), 0)})
			else:
				g.command({"verb": "doctrine", "g": 0, "value": GalaxySim.Doctrine.SCIENCE if g.steps_done < 3000 else GalaxySim.Doctrine.EXPANSION})
				var targets: PackedInt32Array = g.ship_targets(0)
				if not targets.is_empty():
					g.command({"verb": "ship", "g": 0, "to": targets[targets.size() - 1]})
			if g.pending_contact.x >= 0:
				g.command({"verb": "contact", "g": 0, "approach": GalaxySim.Approach.TRADE})
		g.step()
	return g


func _galaxy_print(g: GalaxySim) -> String:
	var parts: PackedStringArray = []
	for s: StarSystemState in g.systems:
		parts.append("%d:%d:%.5f:%.5f" % [s.index, s.species_id, s.population, s.tech])
	for k: GardenerState in g.gardeners:
		parts.append("g%d:%.3f:%d:%d" % [k.id, k.score, k.ships_sent, k.species])
	return "|".join(parts)


func test_gardeners() -> bool:
	# Senza giardinieri la galassia è quella di sempre: nessuna specie ha un padrone.
	var wild := GalaxySim.new(load(GALAXY_PATH), 0, 0, RaiderMemory.new())
	for step: int in 3000:
		wild.step()
	var owned: int = 0
	for sp: SpeciesState in wild.species:
		owned += 1 if sp.gardener >= 0 else 0
	check(wild.gardeners.is_empty() and owned == 0 and wild.command({"verb": "ship", "g": 0, "to": 1}) != "" and wild.command_log.is_empty(),
		"giardinieri: senza giardinieri nessuna specie ha un padrone e i comandi sono rifiutati")
	# Una partita vera, poi la stessa ricostruita dal solo registro dei comandi.
	var best: GalaxySim = null
	var best_seed: int = 0
	for seed_value: int in 6:
		var game: GalaxySim = _gardener_game(seed_value, [])
		if best == null or game.gardeners[0].ships_sent > best.gardeners[0].ships_sent:
			best = game
			best_seed = seed_value
	var verbs: Dictionary = {}
	for entry: Dictionary in best.command_log:
		verbs[entry["verb"]] = int(verbs.get(entry["verb"], 0)) + 1
	check(best.gardeners[0].ships_sent >= 1 and verbs.has("ship") and verbs.has("doctrine") and verbs.has("home"),
		"giardinieri: la persona cura un sistema, dà direttive e manda %d navi (seme %d, comandi %s)" % [best.gardeners[0].ships_sent, best_seed, str(verbs)])
	var bots_ships: int = best.gardeners[1].ships_sent + best.gardeners[2].ships_sent
	check(bots_ships >= 1 and best.gardeners[1].home != best.gardeners[2].home, "giardinieri: i bot curano sistemi diversi e mandano navi (%d)" % bots_ships)
	var again: GalaxySim = _gardener_game(best_seed, best.command_log)
	check(_galaxy_print(again) == _galaxy_print(best), "giardinieri: stesso seme e stesso registro di comandi ricostruiscono la stessa galassia (%d comandi)" % best.command_log.size())
	var other: GalaxySim = _gardener_game(best_seed, best.command_log.slice(0, maxi(best.command_log.size() / 2, 1)))
	check(_galaxy_print(other) != _galaxy_print(best), "giardinieri: con metà dei comandi la storia è un'altra (le scelte contano)")
	# Le regole di una nave: non verso un sistema abitato, non due volte di fila, non troppo lontano.
	var g := GalaxySim.new(load(GALAXY_PATH), best_seed, 0, RaiderMemory.new())
	g.add_gardener("Persona", false, Color.WHITE)
	check(g.ship_refusal(0, 1) != "" and g.command({"verb": "doctrine", "g": 0, "value": 2}) != "", "giardinieri: senza stirpe niente navi e niente direttive")
	var sp: SpeciesState = g._birth(g.systems[3], Genome.random(SimRandom.make(1, "stirpe")), false)
	sp.gardener = 0
	g.gardeners[0].species = sp.id
	g.systems[3].population = 0.9
	g.systems[3].tech = 0.9
	var near: int = g._nearest_target(g.systems[3])
	var far: int = -1
	for t: StarSystemState in g.systems:
		if t.index != 3 and g.systems[3].position.distance_to(t.position) > g.reach_of(g.systems[3]):
			far = t.index
	check(near >= 0 and g.ship_refusal(0, near) == "" and g.ship_refusal(0, 3) != "" and (far < 0 or g.ship_refusal(0, far) != ""),
		"giardinieri: la nave parte solo verso un sistema libero e raggiungibile")
	var before: float = g.systems[3].population
	var sent: String = g.command({"verb": "ship", "g": 0, "to": near})
	check(sent == "" and g.ships.size() == 1 and g.systems[3].population < before and g.command({"verb": "ship", "g": 0, "to": near}) != "" and g.ship_targets(0).is_empty(),
		"giardinieri: partita la nave, la prossima va aspettata")
	# Le direttive cambiano davvero le cose.
	var grow: float = g._factor(sp.id, GalaxySim.GROWTH_FACTOR)
	g.command({"verb": "doctrine", "g": 0, "value": GalaxySim.Doctrine.DEFENSE})
	check(g.gardeners[0].doctrine == GalaxySim.Doctrine.DEFENSE and g._factor(sp.id, GalaxySim.GUARD_FACTOR) > 1.5 and g._factor(sp.id, GalaxySim.GROWTH_FACTOR) < grow
		and g.command({"verb": "doctrine", "g": 0, "value": GalaxySim.Doctrine.GROWTH}) != "",
		"giardinieri: la Difesa raddoppia la tenuta in guerra, rallenta la crescita, e non si cambia idea subito")
	return true


func _match_game(seed_value: int, legacy: Array[Dictionary] = []) -> MatchSim:
	var g := GalaxySim.new(load(GALAXY_PATH), seed_value, 0, RaiderMemory.new())
	g.add_gardener("Persona", false, Color.WHITE)
	g.add_gardener("Bot A", true, Color.RED)
	g.add_gardener("Bot B", true, Color.BLUE)
	g.add_gardener("Bot C", true, Color.GREEN)
	var m := MatchSim.new(g, legacy)
	# La "persona" gioca come un bot: stesse regole, stessa scelta.
	m.play_headless(func(game: MatchSim, who: int) -> void: game._bot_turn(game.seats[who]))
	return m


func _match_print(m: MatchSim) -> String:
	var parts: PackedStringArray = [_galaxy_print(m.galaxy), "%.3f" % m.threat_index, str(m.peak_alert), str(m.pruned_gardener)]
	for seat: MatchSeat in m.seats:
		parts.append("%s|%s|%s|%s|%.3f" % [seat.resources, seat.draw, seat.hand, seat.discard, seat.signature])
	return "/".join(parts)


func test_match() -> bool:
	# Le carte sono dati coerenti: costo di quattro risorse, Atto 1..4, testo corto, nomi dei file secondo la specifica.
	var ids: Dictionary[StringName, bool] = {}
	for c: CardData in CardCatalog.all_cards():
		check(c.cost.size() == 4 and c.tier >= 1 and c.tier <= 4, "carta %s: costo e Atto validi" % c.id)
		check(c.text.length() > 0 and c.text.length() <= 140, "carta %s: testo breve" % c.id)
		check(not ids.has(c.id), "carta %s: id unico" % c.id)
		ids[c.id] = true
	check(CardCatalog.card(&"rotta").front_asset() == "card_espansione_rotta_front", "nome del fronte secondo la specifica")
	check(CardCatalog.card(&"rotta").back_asset() == "card_tattico_back", "nome del retro secondo la specifica")
	for id: StringName in CardCatalog.START_DECK:
		check(ids.has(id), "mazzo iniziale: %s esiste" % id)
	for pool: Array in CardCatalog.LOOT:
		for id: StringName in pool:
			check(ids.has(id), "bottino: %s esiste" % id)
	check(is_equal_approx(MatchSim.EPOCH_SHARE.reduce(func(a: float, b: float) -> float: return a + b, 0.0), 1.0), "le Epoche coprono tutto il ciclo")
	check(MatchSim.EPOCH_SHARE.size() == MatchSim.EPOCH_ACT.size(), "ogni Epoca ha il suo Atto")

	# Una partita intera tra bot: finisce, dura 8 Epoche, le carte non si perdono né si duplicano.
	var m: MatchSim = _match_game(3)
	check(m.ended and m.galaxy.ended, "la partita finisce insieme al ciclo")
	check(m.epoch == m.epoch_count() - 1, "8 Epoche giocate (%d)" % (m.epoch + 1))
	var played: int = 0
	for seat: MatchSeat in m.seats:
		# 10 carte di partenza + 3 bottini, meno quelle tolte: mai sotto il minimo, mai sopra.
		check(seat.deck_size() >= 6 and seat.deck_size() <= 13, "mazzo di %d: %d carte" % [seat.gardener, seat.deck_size()])
		check(seat.hand.size() <= MatchSim.HAND_SIZE_LATE, "mano entro il limite")
		for r: int in 4:
			check(seat.resources[r] >= 0 and seat.resources[r] <= MatchSim.MAX_RESOURCE, "risorse entro i limiti")
		check(seat.signature >= 0.0, "firma mai negativa")
		for b: int in 4:
			played += seat.played_by_branch[b]
	check(played >= 16, "si giocano carte (%d in 8 Epoche in 4)" % played)
	var rows: Array[Dictionary] = m.ranking()
	check(rows.size() == 4 and rows[0]["score"] >= rows[3]["score"], "classifica ordinata")

	# Stesso seme = stessa partita; seme diverso = partita diversa.
	check(_match_print(_match_game(3)) == _match_print(m), "stesso seme, stessa partita")
	check(_match_print(_match_game(4)) != _match_print(m), "seme diverso, partita diversa")

	# Regole singole, su una partita appena aperta.
	var g := GalaxySim.new(load(GALAXY_PATH), 5, 0, RaiderMemory.new())
	g.add_gardener("Persona", false, Color.WHITE)
	g.add_gardener("Bot", true, Color.RED)
	var t := MatchSim.new(g)
	t.begin_epoch()
	var seat: MatchSeat = t.seats[0]
	check(seat.hand.size() == MatchSim.HAND_SIZE, "si pesca fino a 3")
	check(not t.all_chosen(), "si aspetta la scelta della persona")
	seat.hand.assign([&"rotta", &"raccolto", &"seme"])
	check(t.choose(0, 0) != "", "una carta dell'Atto III resta coperta nell'Atto I")
	seat.resources = PackedInt32Array([0, 0, 0, 0])
	check(t.choose(0, 2) != "", "senza Materia il Seme non si gioca")
	var before: int = seat.deck_size()
	check(t.purge(0, 1) == "" and seat.deck_size() == before - 1, "una carta debole si toglie dal mazzo")
	check(t.purge(0, 0) != "", "una sola carta tolta per Epoca")
	seat.resources = PackedInt32Array([1, 0, 0, 0])
	check(t.choose(0, 1) == "" and t.all_chosen(), "scelta valida: tutti pronti")
	t.resolve()
	check(seat.resources[CardData.Res.MATTER] == 0 and seat.discard.has(&"seme"), "la carta si paga e va negli scarti")
	check(is_equal_approx(g.gardeners[0].care, 4.0), "il Seme moltiplica le occasioni di vita")
	check(t.choose(0, 0) != "", "dopo la risoluzione non si gioca più")

	# IA Equilibratrice: nel primo Atto non guarda; poi sale per gradi e pota solo chi è in testa alla firma.
	seat.signature = 40.0
	while g.steps_done < t.epoch_end_step():
		g.step()
	t.close_epoch()
	check(t.alert == MatchSim.Alert.HIDDEN, "Atto I: l'IA è invisibile anche con una firma enorme")
	t.epoch = 3
	t.resolved = true
	seat.signature = 26.0
	t.close_epoch()
	check(t.alert == MatchSim.Alert.ALARM and seat.quarantined, "Atto II: firma alta, allarme e quarantena")
	t.epoch = 4
	t.resolved = true
	seat.signature = 20.0
	seat.deflect = true
	t.close_epoch()
	check(t.alert == MatchSim.Alert.PRUNE and t.pruned_gardener == -1 and seat.signature < 20.0, "la Deviazione ferma la Potatura")
	seat.deflect = false
	seat.signature = 30.0
	t.resolved = true
	t.close_epoch()
	check(t.pruned_gardener == 0 and seat.pruned and not t.seats[1].pruned, "la Potatura colpisce solo chi ha la firma più alta")

	# Eredità: tratti (al massimo 2), cicatrici (al massimo 3), echi di materia; chi eredita rende l'IA più paziente.
	var legacy: Array[Dictionary] = m.legacy_out()
	check(legacy.size() == 4, "un'eredità per giardiniere")
	for row: Dictionary in legacy:
		check((row["imprints"] as Array).size() >= 1 and (row["imprints"] as Array).size() <= 2, "1 o 2 tratti")
		check((row["scars"] as Array).size() <= 3, "al massimo 3 cicatrici")
	var winner: int = rows[0]["id"]
	check(legacy[winner]["losses"] == 0 and legacy[rows[3]["id"]]["losses"] == 1, "si contano le sconfitte di fila")
	var g2 := GalaxySim.new(load(GALAXY_PATH), 3, 1, RaiderMemory.new())
	for i: int in 4:
		g2.add_gardener("G%d" % i, true, Color.WHITE)
	legacy[rows[3]["id"]]["losses"] = 2
	var next := MatchSim.new(g2, legacy)
	check(next.patience >= 4.0, "ogni tratto ereditato alza la soglia dell'IA (%.0f)" % next.patience)
	check(next.seats[winner].imprints.size() >= 1, "i tratti passano al ciclo dopo")
	check(g2.gardeners[rows[3]["id"]].care > 1.0, "due sconfitte di fila: mondo-rifugio")
	return true


func test_hex() -> bool:
	check(HexGrid.distance(Vector2i(0, 0), Vector2i(2, -1)) == 2, "esagoni: distanza")
	check(HexGrid.neighbors(Vector2i(0, 0)).size() == 6, "esagoni: sei vicini")
	check(HexGrid.disk(4).size() == 61, "esagoni: 61 caselle in quattro anelli")
	for hex: Vector2i in HexGrid.disk(3):
		check(HexGrid.from_point(HexGrid.to_point(hex, 7.5), 7.5) == hex, "esagoni: centro e casella coincidono %s" % hex)
	var g := GalaxySim.new(load(GALAXY_PATH), 7, 0, RaiderMemory.new())
	var board := HexGrid.new(g.systems)
	var again := HexGrid.new(g.systems)
	var seen: Dictionary[Vector2i, bool] = {}
	var kinds: Dictionary[int, bool] = {}
	for s: StarSystemState in g.systems:
		check(not seen.has(board.hex_of[s.index]), "plancia: una casella per sistema (%s)" % s.display_name)
		seen[board.hex_of[s.index]] = true
		check(board.hex_of[s.index] == again.hex_of[s.index], "plancia: stessa galassia, stessa casella")
		check(board.point_of(s.index).distance_to(s.position) <= board.hex_size * HexGrid.SQRT3 * 2.5, "plancia: %s resta vicino al suo posto vero" % s.display_name)
		check(board.system_at[board.hex_of[s.index]] == s.index, "plancia: casella e sistema si ritrovano")
		kinds[board.resource_of[s.index]] = true
	check(kinds.size() >= 3, "plancia: almeno tre risorse diverse sul tavolo (%d)" % kinds.size())
	check(kinds.has(CardData.Res.MATTER) and kinds.has(CardData.Res.BIOMASS), "plancia: ci sono sia Materia sia Biomassa")
	for other: int in board.adjacent_systems(0):
		check(HexGrid.distance(board.hex_of[0], board.hex_of[other]) == 1, "plancia: i vicini stanno a una casella")
	return true


func test_board_rules() -> bool:
	# La plancia è una regola: le caselle producono e le navi non saltano oltre due caselle.
	var g := GalaxySim.new(load(GALAXY_PATH), 7, 0, RaiderMemory.new())
	g.add_gardener("Tu", true, Color.WHITE)
	for name: String in ["A", "B", "C"]:
		g.add_gardener(name, true, Color.GRAY)
	var m := MatchSim.new(g)
	m.begin_epoch()
	var home: int = g.gardeners[0].home
	check(home >= 0, "plancia: il giocatore ha un sistema da curare")
	var out: PackedInt32Array = m.yield_of(0)
	check(out[m.board.resource_of[home]] == 1 and out[0] + out[1] + out[2] + out[3] == 1, "plancia: il sistema curato rende 1 della sua risorsa")
	m.seats[0].quarantined = true
	out = m.yield_of(0)
	check(out[0] + out[1] + out[2] + out[3] == 0, "plancia: in quarantena le caselle non rendono")
	m.seats[0].quarantined = false
	check(m.route_targets(0).is_empty(), "plancia: senza stirpe nessuna rotta")
	# Partite intere: ogni nave partita da una carta è arrivata entro due caselle da un sistema della stirpe.
	var far: int = 0
	var ships: int = 0
	for match_seed: int in [3, 11, 19]:
		var g2 := GalaxySim.new(load(GALAXY_PATH), match_seed, 0, RaiderMemory.new())
		g2.add_gardener("Tu", true, Color.WHITE)
		for name: String in ["A", "B", "C"]:
			g2.add_gardener(name, true, Color.GRAY)
		var m2 := MatchSim.new(g2)
		m2.play_headless()
		for cmd: Dictionary in g2.command_log:
			if (cmd["verb"] as String) == "ship":
				ships += 1
		for seat: MatchSeat in m2.seats:
			# Ogni rotta possibile sta entro due caselle da un sistema della stirpe.
			for t: int in m2.route_targets(seat.gardener):
				var nearest: int = 99
				for w: StarSystemState in m2.worlds_of(seat.gardener):
					nearest = mini(nearest, HexGrid.distance(m2.board.hex_of[w.index], m2.board.hex_of[t]))
				if nearest > MatchSim.ROUTE_RANGE:
					far += 1
			for r: int in 4:
				check(seat.resources[r] >= 0 and seat.resources[r] <= MatchSim.MAX_RESOURCE, "plancia: risorse entro i limiti")
	check(far == 0, "plancia: nessuna rotta oltre due caselle")
	print("  navi partite in tre partite: %d" % ships)
	return true


func test_moves() -> bool:
	# Le mosse fisse si giocano per nome, senza averle in mano, e si pagano come le carte.
	var g := GalaxySim.new(load(GALAXY_PATH), 7, 0, RaiderMemory.new())
	g.add_gardener("Tu", true, Color.WHITE)
	for name: String in ["A", "B", "C"]:
		g.add_gardener(name, true, Color.GRAY)
	var m := MatchSim.new(g)
	m.begin_epoch()
	var seat: MatchSeat = m.seats[0]
	seat.resources = PackedInt32Array([3, 0, 0, 0])
	check(m.move_refusal(0, &"seme") == "", "mosse: Accendi si può fare con 1 Materia")
	check(m.move_refusal(0, &"studio") != "", "mosse: Studia senza Dati è rifiutata")
	check(m.move_refusal(0, &"arca") != "", "mosse: una carta che non è una mossa è rifiutata")
	var hand_before: int = seat.hand.size()
	check(m.choose_move(0, &"seme") == "" and seat.chosen == MatchSim.MOVE, "mosse: la scelta è registrata")
	m.resolve()
	check(seat.resources[CardData.Res.MATTER] == 2 and seat.last_played == &"seme", "mosse: la mossa si paga e viene giocata")
	check(seat.hand.size() == hand_before, "mosse: la mano non viene toccata")
	# Una mossa speciale vale una volta sola.
	while g.steps_done < m.epoch_end_step() and not g.ended:
		g.step()
	m.close_epoch()
	while m.loot_pending():
		for other: MatchSeat in m.seats:
			if not other.loot.is_empty():
				m.take_loot(other.gardener, 0)
	m.begin_epoch()
	seat.specials = [&"fornace"]
	check(m.choose_move(0, &"fornace") == "", "mosse: una speciale posseduta si può giocare")
	m.resolve()
	check(seat.specials.is_empty() and seat.last_played == &"fornace", "mosse: la speciale si consuma")
	var total: int = 0
	for t: Vector3i in m.tile_yields(0):
		total += t.z
	var sum: int = 0
	for r: int in 4:
		sum += m.yield_of(0)[r]
	check(total == sum, "mosse: la resa per casella somma alla resa totale")
	return true


func test_table_board() -> bool:
	var b: TableBoard = TableBoard.make(7)
	check(b.hexes.size() == 19 and b.vertex_pos.size() == 54 and b.edge_a.size() == 72, "plancia: 19 caselle, 54 angoli, 72 lati")
	check(b.coast.size() == 30 and b.harbor_edge.size() == 9, "plancia: 30 lati di costa, 9 approdi")
	var lands := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var sum_pips: int = 0
	for h: int in b.hexes.size():
		lands[b.terrain[h]] += 1
		sum_pips += TableBoard.pips(b.token[h])
	check(Array(lands) == TableBoard.TERRAIN_MIX, "plancia: 4-4-4-3-3 terreni e una Desolazione")
	check(sum_pips == 58 and b.token[b.waste] == 0, "plancia: tutti i 18 numeri, nessuno sulla Desolazione")
	var shared: bool = false
	for v: int in b.vertex_pos.size():
		shared = shared or b.vertex_neighbors[v].size() < 2 or b.vertex_neighbors[v].size() > 3
	check(not shared, "plancia: ogni angolo ha 2 o 3 vicini")
	var same: TableBoard = TableBoard.make(7)
	check(same.terrain == b.terrain and same.token == b.token and same.harbor_kind == b.harbor_kind, "plancia: stesso seme, stessa plancia")
	check(TableBoard.make(8).terrain != b.terrain or TableBoard.make(8).token != b.token, "plancia: seme diverso, plancia diversa")
	return true


func test_table_rules() -> bool:
	var g := TableGame.new(3)
	var p: int = g.current
	check(g.command({"p": (p + 1) % 4, "verb": "spot", "at": 0}) != "", "tavolo: fuori turno non si gioca")
	check(g.command({"p": p, "verb": "spot", "at": 0}) == "", "tavolo: si fonda il primo avamposto")
	var near: int = g.board.vertex_neighbors[0][0]
	check(not g.spot_free(near), "tavolo: non si fonda accanto a un altro avamposto")
	check(g.command({"p": p, "verb": "trail", "at": g.setup_edges()[0]}) == "", "tavolo: il sentiero parte dall'avamposto")
	# Le fondazioni le finiscono i bot; poi si controllano le regole del turno.
	while g.phase == TableGame.Phase.SPOT or g.phase == TableGame.Phase.TRAIL:
		g.command(TableBot.next_command(g, g.actor()))
	var placed: int = 0
	var cards: int = 0
	for q: int in 4:
		placed += TableGame.OUTPOSTS - g.outposts_left[q]
		cards += g.hand_total(q)
	check(placed == 8 and g.phase == TableGame.Phase.ROLL and g.turn == 1, "tavolo: otto avamposti, poi si tirano i dadi")
	check(cards > 0 and cards <= 12, "tavolo: la seconda fondazione dà le prime risorse")
	p = g.current
	check(g.command({"p": p, "verb": "end"}) != "", "tavolo: non si passa senza tirare")
	check(g.command({"p": p, "verb": "roll"}) == "" and g.dice.x >= 1 and g.dice.y <= 6, "tavolo: si tirano due dadi")
	var bank_total: int = 0
	for r: int in 5:
		bank_total += g.bank[r]
	var held: int = 0
	for q: int in 4:
		held += g.hand_total(q)
	check(bank_total + held == 95, "tavolo: le risorse non si creano dal nulla")
	# Costi: senza risorse non si costruisce, con le risorse sì.
	if g.phase == TableGame.Phase.MAIN:
		g.hand[p] = PackedInt32Array([0, 0, 0, 0, 0])
		check(g.command({"p": p, "verb": "build_trail", "at": g.trail_edges(p)[0]}) != "", "tavolo: senza risorse niente sentiero")
		g.hand[p] = PackedInt32Array([1, 0, 0, 1, 0])
		check(g.command({"p": p, "verb": "build_trail", "at": g.trail_edges(p)[0]}) == "" and g.hand_total(p) == 0, "tavolo: il sentiero costa Biomassa e Argilla")
		g.hand[p] = PackedInt32Array([4, 0, 0, 0, 0])
		check(g.command({"p": p, "verb": "bank", "give": 0, "get": 4}) == "" or g.ratio(p, 0) < 4, "tavolo: quattro uguali per una dalla riserva")
		g.hand[p] = PackedInt32Array([0, 0, 2, 0, 3])
		var spot: int = g.city_spots(p)[0]
		var before: int = g.public_points(p)
		check(g.command({"p": p, "verb": "build_city", "at": spot}) == "" and g.public_points(p) == before + 1, "tavolo: la città vale un punto in più")
	# Il sentiero più lungo: cinque lati di fila danno 2 punti.
	var lone := TableGame.new(11)
	while lone.phase == TableGame.Phase.SPOT or lone.phase == TableGame.Phase.TRAIL:
		lone.command(TableBot.next_command(lone, lone.actor()))
	var me: int = lone.current
	lone.command({"p": me, "verb": "roll"})
	if lone.phase == TableGame.Phase.MAIN:
		for i: int in 12:
			if lone.route_len[me] >= 5:
				break
			lone.hand[me] = PackedInt32Array([1, 0, 0, 1, 0])
			var open: PackedInt32Array = lone.trail_edges(me)
			var best: int = open[0]
			var best_len: int = -1
			for e: int in open:
				lone.edge_owner[e] = me
				lone._update_routes()
				if lone.route_len[me] > best_len:
					best_len = lone.route_len[me]
					best = e
				lone.edge_owner[e] = -1
			lone._update_routes()
			lone.command({"p": me, "verb": "build_trail", "at": best})
		check(lone.route_len[me] >= 5 and lone.route_holder == me, "tavolo: cinque lati di fila danno il sentiero più lungo")
	return true


func test_table_bots() -> bool:
	var done: int = 0
	var replays: int = 0
	var over_goal: int = 0
	for s: int in range(1, 9):
		var g := TableGame.new(s)
		if TableBot.play_out(g) > 0:
			done += 1
			over_goal += 1 if g.points(g.winner) >= TableGame.GOAL else 0
			replays += 1 if TableGame.replay(s, g.record).digest() == g.digest() else 0
	check(done == 8, "tavolo: otto partite tra bot arrivano in fondo")
	check(over_goal == 8, "tavolo: chi vince ha almeno 10 punti")
	check(replays == 8, "tavolo: stesso seme e stesso registro, stessa partita")
	return true
