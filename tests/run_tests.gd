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
	"test_hex",
	"test_table_board",
	"test_table_rules",
	"test_table_bots",
	"test_table_sei",
	"test_table_events",
	"test_table_goal",
	"test_table_navigatori",
	"test_table_cavalieri",
	"test_table_esploratori",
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


func test_hex() -> bool:
	check(HexGrid.distance(Vector2i(0, 0), Vector2i(2, -1)) == 2, "esagoni: distanza")
	check(HexGrid.neighbors(Vector2i(0, 0)).size() == 6, "esagoni: sei vicini")
	check(HexGrid.disk(4).size() == 61, "esagoni: 61 caselle in quattro anelli")
	for hex: Vector2i in HexGrid.disk(3):
		check(HexGrid.from_point(HexGrid.to_point(hex, 7.5), 7.5) == hex, "esagoni: centro e casella coincidono %s" % hex)
	check(HexGrid.corners(Vector2.ZERO, 2.0).size() == 6, "esagoni: sei vertici")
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
	check(g.phase == TableGame.Phase.ORDER and g.command({"p": g.current, "verb": "spot", "at": 0}) != "", "tavolo: prima ognuno tira i dadi")
	var rolls: int = 0
	while g.phase == TableGame.Phase.ORDER and rolls < 200:
		check(g.command({"p": (g.current + 1) % 4, "verb": "start_roll"}) != "", "tavolo: si tira uno alla volta")
		g.command({"p": g.current, "verb": "start_roll"})
		rolls += 1
	var top_roll: int = 0
	for q: int in g.contenders:
		top_roll = maxi(top_roll, g.start_roll[q])
	check(rolls >= 4 and g.phase == TableGame.Phase.SYSTEM and g.start_roll[g.current] == top_roll, "tavolo: chi ha tirato più alto sceglie il sistema")
	check(g.offers.size() == 3 and g.command({"p": (g.current + 1) % 4, "verb": "system", "at": 0}) != "" and g.command({"p": g.current, "verb": "spot", "at": 0}) != "", "tavolo: il sistema lo sceglie solo chi ha vinto il tiro, prima di fondare")
	for offer: Dictionary in g.offers:
		var made: TableBoard = TableBoard.make(7, offer["mix"], offer["harbors"], offer["drop"])
		var seen: Array[int] = [0, 0, 0, 0, 0, 0]
		var numbered: int = 0
		for h: int in made.hexes.size():
			seen[made.terrain[h]] += 1
			numbered += 1 if made.token[h] > 0 else 0
			check((made.token[h] == 0) == (made.terrain[h] == TableBoard.Terrain.WASTE), "sistema: numeri solo sulle caselle che producono")
		var reach: int = 0
		for r: int in 5:
			reach += 1 if seen[r] > 0 or (offer["harbors"] as Array).has(r) else 0
		check(made.hexes.size() == 19 and numbered == 19 - seen[5] and reach >= 4 and made.harbor_kind.size() == 9, "sistema %s: 19 caselle, 9 approdi, almeno 4 risorse raggiungibili" % offer["name"])
	var pick: int = 1
	check(g.command({"p": g.current, "verb": "system", "at": pick}) == "" and g.phase == TableGame.Phase.SPOT and g.system == pick, "tavolo: scelto il sistema si passa alla fondazione")
	var mix_now: Array[int] = [0, 0, 0, 0, 0, 0]
	for h: int in g.board.hexes.size():
		mix_now[g.board.terrain[h]] += 1
	check(Array(mix_now) == Array(g.offers[pick]["mix"]), "tavolo: la plancia ha le caselle del sistema scelto")
	check(g.order.size() == 8 and g.order[7] == g.order[0] and g.order[4] == g.order[3], "tavolo: seconda fondazione in ordine inverso")
	var p: int = g.current
	check(g.command({"p": (p + 1) % 4, "verb": "spot", "at": 0}) != "", "tavolo: fuori turno non si gioca")
	check(g.command({"p": p, "verb": "spot", "at": 0}) == "", "tavolo: si fonda il primo avamposto")
	var near: int = g.board.vertex_neighbors[0][0]
	check(not g.spot_free(near), "tavolo: non si fonda accanto a un altro avamposto")
	check(g.command({"p": p, "verb": "trail", "at": g.setup_edges()[0]}) == "", "tavolo: la rotta parte dall'avamposto")
	# Le fondazioni le finiscono i bot; poi si controllano le regole del turno.
	while g.phase <= TableGame.Phase.TRAIL:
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
		check(g.command({"p": p, "verb": "build_trail", "at": g.trail_edges(p)[0]}) != "", "tavolo: senza risorse niente rotta")
		g.hand[p] = PackedInt32Array([1, 0, 0, 1, 0])
		check(g.command({"p": p, "verb": "build_trail", "at": g.trail_edges(p)[0]}) == "" and g.hand_total(p) == 0, "tavolo: la rotta costa Biomassa e Argilla")
		g.hand[p] = PackedInt32Array([4, 0, 0, 0, 0])
		check(g.command({"p": p, "verb": "bank", "give": 0, "get": 4}) == "" or g.ratio(p, 0) < 4, "tavolo: quattro uguali per una dalla riserva")
		g.hand[p] = PackedInt32Array([0, 0, 2, 0, 3])
		var spot: int = g.city_spots(p)[0]
		var before: int = g.public_points(p)
		check(g.command({"p": p, "verb": "build_city", "at": spot}) == "" and g.public_points(p) == before + 1, "tavolo: la città vale un punto in più")
	# Proposta di scambio: l'altro deve rispondere, e solo con un sì le risorse cambiano mano.
	if g.phase == TableGame.Phase.MAIN:
		var other: int = (p + 1) % 4
		g.hand[p] = PackedInt32Array([2, 0, 0, 0, 0])
		g.hand[other] = PackedInt32Array([0, 0, 0, 0, 1])
		check(g.command({"p": p, "verb": "offer", "with": other, "give": [1, 0, 0, 0, 0], "get": [0, 0, 0, 0, 1]}) == "" and g.actor() == other, "tavolo: la proposta aspetta la risposta dell'altro")
		check(g.command({"p": p, "verb": "end"}) != "", "tavolo: con una proposta in attesa non si fa altro")
		check(g.command({"p": other, "verb": "answer", "yes": false}) == "" and g.hand[p][0] == 2 and g.offer.is_empty(), "tavolo: un rifiuto non sposta niente")
		g.command({"p": p, "verb": "offer", "with": other, "give": [1, 0, 0, 0, 0], "get": [0, 0, 0, 0, 1]})
		check(g.command({"p": other, "verb": "answer", "yes": true}) == "" and g.hand[p][4] == 1 and g.hand[other][0] == 1, "tavolo: con un sì le risorse cambiano mano")
		check(g.command({"p": p, "verb": "offer", "with": other, "give": [0, 0, 0, 0, 0], "get": [1, 0, 0, 0, 0]}) != "", "tavolo: non si chiede senza dare")
	# Il sentiero più lungo: cinque lati di fila danno 2 punti.
	var lone := TableGame.new(11)
	while lone.phase <= TableGame.Phase.TRAIL:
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
		check(lone.route_len[me] >= 5 and lone.route_holder == me, "tavolo: cinque lati di fila danno la rotta più lunga")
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


const SIX_NAMES: Array[String] = ["Tu", "Vael", "Orin", "Sita", "Nemi", "Kade"]


func _names(count: int) -> PackedStringArray:
	return PackedStringArray(SIX_NAMES.slice(0, count))


## Una partita con `count` giocatori portata dai bot fino al primo turno, dopo il tiro (fase MAIN), a mani vuote.
func _big_game(game_seed: int, count: int) -> TableGame:
	var g := TableGame.new(game_seed, _names(count))
	var guard: int = 0
	while g.phase != TableGame.Phase.MAIN and guard < 500:
		g.command(TableBot.next_command(g, g.actor()))
		guard += 1
	_empty_hands(g)
	return g


## Controlli comuni a ogni plancia grande: misure, numeri, approdi, costa. Vero se è tutto a posto.
func _big_board_ok(b: TableBoard, mix: Array, drop: Array, specific: int) -> bool:
	var ok: bool = b.big and b.hexes.size() == 30 and b.vertex_pos.size() == 80 and b.edge_a.size() == 109 and b.coast.size() == 38
	var rows: Dictionary[int, int] = {}
	var lands: Array[int] = [0, 0, 0, 0, 0, 0]
	var numbers: Array[int] = []
	numbers.resize(13)
	numbers.fill(0)
	for h: int in b.hexes.size():
		rows[b.hexes[h].y] = int(rows.get(b.hexes[h].y, 0)) + 1
		lands[b.terrain[h]] += 1
		numbers[b.token[h]] += 1
		ok = ok and (b.token[h] == 0) == (b.terrain[h] == TableBoard.Terrain.WASTE)
		if b.token[h] == 6 or b.token[h] == 8:
			for n: int in b.hex_neighbors[h]:
				ok = ok and b.token[n] != 6 and b.token[n] != 8
	for r: int in range(-3, 4):
		ok = ok and int(rows.get(r, 0)) == 6 - absi(r)
	ok = ok and Array(lands) == Array(mix) and b.terrain[b.waste] == TableBoard.Terrain.WASTE
	var wanted: Array[int] = []
	wanted.resize(13)
	wanted.fill(0)
	for n: int in TableBoard.BIG_TOKENS:
		wanted[n] += 1
	for n: Variant in drop:
		wanted[int(n)] -= 1
	wanted[0] = int(mix[5])
	ok = ok and numbers == wanted and numbers[7] == 0
	# Approdi: undici, mai due sullo stesso angolo, tanti generici quanti ne restano tolti quelli di risorsa.
	var generic: int = 0
	var corners: Dictionary[int, bool] = {}
	for i: int in b.harbor_edge.size():
		generic += 1 if b.harbor_kind[i] == TableBoard.ANY else 0
		for v: int in [b.edge_a[b.harbor_edge[i]], b.edge_b[b.harbor_edge[i]]]:
			ok = ok and not corners.has(v) and b.vertex_harbor[v] == b.harbor_kind[i]
			corners[v] = true
		ok = ok and b.coast.has(b.harbor_edge[i])
	ok = ok and b.harbor_edge.size() == 11 and generic == 11 - specific
	# La costa è un giro: ogni lato tocca il seguente.
	for i: int in b.coast.size():
		var e: int = b.coast[i]
		var f: int = b.coast[(i + 1) % b.coast.size()]
		ok = ok and (b.edge_a[e] == b.edge_a[f] or b.edge_a[e] == b.edge_b[f] or b.edge_b[e] == b.edge_a[f] or b.edge_b[e] == b.edge_b[f])
	return ok


## Il gioco base con 5 e 6 giocatori: plancia grande, riserva e mazzo più ricchi, costruzione straordinaria.
func test_table_sei() -> bool:
	# La plancia grande.
	var boards: int = 0
	for s: int in range(1, 25):
		boards += 1 if _big_board_ok(TableBoard.make_big(s), TableBoard.BIG_TERRAIN_MIX, [], 6) else 0
	check(boards == 24, "sei: plancia grande di 30 caselle (3-4-5-6-5-4-3), 6-6-6-5-5 terreni e 2 Desolazioni, 28 numeri, 11 approdi, 6 e 8 mai vicini (%d su 24)" % boards)
	var b: TableBoard = TableBoard.make_big(7)
	var twin: TableBoard = TableBoard.make_big(7)
	check(twin.terrain == b.terrain and twin.token == b.token and twin.harbor_kind == b.harbor_kind and twin.harbor_edge == b.harbor_edge, "sei: stesso seme, stessa plancia grande")
	check(TableBoard.make_big(8).terrain != b.terrain or TableBoard.make_big(8).token != b.token, "sei: seme diverso, plancia grande diversa")
	var box: Rect2 = b.bounds()
	check(absf(box.size.x - 6.0 * HexGrid.SQRT3) < 0.01 and absf(box.size.y - 11.0) < 0.01 and b.centre().distance_to(Vector2(-0.5 * HexGrid.SQRT3, 0.0)) < 0.01, "sei: la plancia grande misura 6 caselle per 7 righe ed è centrata mezza casella a sinistra")
	var small: TableBoard = TableBoard.make(7)
	check(not small.big and small.hexes.size() == 19 and small.centre() == Vector2.ZERO and small.harbor_edge.size() == 9, "sei: la plancia classica resta com'è")
	# I quattro biomi sulla plancia grande.
	var biomes: int = 0
	var seen_biomes: Dictionary[int, bool] = {}
	for s: int in range(1, 9):
		for offer: Dictionary in TableSystem.offers(s, true):
			var mix: Array = offer["mix"]
			var total: int = 0
			for n: Variant in mix:
				total += int(n)
			var specific: int = 0
			for k: Variant in offer["harbors"]:
				specific += 1 if int(k) != TableBoard.ANY else 0
			var made: TableBoard = TableBoard.make(s, mix, offer["harbors"], offer["drop"], 0, 3, true)
			var good: bool = total == 30 and (offer["harbors"] as Array).size() == 11 and (offer["drop"] as Array).size() == int(mix[5]) - 2 and _big_board_ok(made, mix, offer["drop"], specific)
			biomes += 1 if good else 0
			seen_biomes[int(offer["biome"])] = true
	check(biomes == 24 and seen_biomes.size() == 4, "sei: i quattro biomi danno plance grandi giuste (30 caselle, 11 approdi, numeri tolti quante le Desolazioni in più) (%d su 24)" % biomes)
	var classic_offers: Array[Dictionary] = TableSystem.offers(5)
	var big_offers: Array[Dictionary] = TableSystem.offers(5, true)
	var same_names: bool = true
	for i: int in 3:
		same_names = same_names and classic_offers[i]["name"] == big_offers[i]["name"] and classic_offers[i]["biome"] == big_offers[i]["biome"] and (classic_offers[i]["harbors"] as Array).size() == 9
	check(same_names, "sei: stessi sistemi proposti, cambiano solo caselle e approdi")
	# La partita: riserva, mazzo, plancia secondo il numero dei giocatori.
	var four := TableGame.new(3)
	check(not four.big() and four.board.hexes.size() == 19 and four.deck.size() == 25 and four.bank[0] == 19, "sei: in quattro niente cambia (19 caselle, 25 carte, 19 per risorsa)")
	for count: int in [5, 6]:
		var g := TableGame.new(3, _names(count))
		check(g.big() and g.players == count and g.board.big and g.board.hexes.size() == 30 and g.deck.size() == 34 and g.bank[4] == 24 and g.vertex_owner.size() == 80 and g.edge_owner.size() == 109, "sei: in %d plancia grande, 34 carte, 24 per risorsa" % count)
		var guards: int = 0
		for c: int in g.deck:
			guards += 1 if c == TableGame.Dev.GUARD else 0
		check(guards == 20, "sei: in %d venti Guardiani nel mazzo" % count)
		for id: int in [1, 2, 3]:
			var why: String = g.command({"p": 0, "verb": "expansion", "id": id})
			check(why.contains("5 o 6 giocatori") and g.expansion == 0 and g.record.is_empty(), "sei: in %d l'espansione %s è rifiutata" % [count, TableGame.EXPANSION_NAMES[id]])
		check(g.command({"p": 0, "verb": "expansion", "id": 0}) == "" and g.command({"p": 1, "verb": "events", "on": true}) == "" and g.events_on, "sei: in %d gioco base ed eventi cosmici si possono scegliere" % count)
		var rolls: int = 0
		while g.phase == TableGame.Phase.ORDER and rolls < 400:
			g.command({"p": g.current, "verb": "start_roll"})
			rolls += 1
		check(g.phase == TableGame.Phase.SYSTEM and rolls >= count and g.order.size() == 2 * count and g.order[count] == g.order[count - 1] and g.order[2 * count - 1] == g.order[0], "sei: in %d tirano tutti e la fondazione è a serpente" % count)
		while g.phase <= TableGame.Phase.TRAIL:
			g.command(TableBot.next_command(g, g.actor()))
		var placed: int = 0
		var trails: int = 0
		for q: int in count:
			placed += TableGame.OUTPOSTS - g.outposts_left[q]
			trails += TableGame.TRAILS - g.trails_left[q]
		check(g.board.big and g.board.hexes.size() == 30 and placed == 2 * count and trails == 2 * count and g.phase == TableGame.Phase.ROLL and g.turn == 1 and g.current == g.order[0], "sei: in %d due avamposti e due rotte a testa sulla plancia del sistema scelto" % count)
	# Partite intere tra bot: finiscono, il registro le rifà uguali, le carte non si creano né si perdono.
	for count: int in [5, 6]:
		var done: int = 0
		var replays: int = 0
		var kept: int = 0
		var extra_builds: int = 0
		var passes: int = 0
		for s: int in range(1, 5):
			var g := TableGame.new(s, _names(count))
			if s % 2 == 0:
				g.command({"p": 0, "verb": "events", "on": true})
			if TableBot.play_out(g) <= 0:
				continue
			done += 1 if g.winner >= 0 and g.points(g.winner) >= g.goal and g.current == g.winner else 0
			var again: TableGame = TableGame.replay(s, g.record, _names(count))
			replays += 1 if again.digest() == g.digest() and again.winner == g.winner and again.turn == g.turn else 0
			var right: bool = true
			for r: int in TableBoard.RES_COUNT:
				var total: int = g.bank[r]
				for q: int in count:
					total += g.hand[q][r]
				right = right and total == TableGame.BIG_BANK_EACH and g.bank[r] >= 0
			kept += 1 if right else 0
			# Si rigioca il registro per contare che cosa è stato fatto nella costruzione straordinaria.
			var story: TableGame = TableGame.new(s, _names(count))
			for cmd: Dictionary in g.record:
				if story.phase == TableGame.Phase.EXTRA:
					passes += 1 if str(cmd["verb"]) == "pass" else 0
					extra_builds += 1 if str(cmd["verb"]) != "pass" else 0
				story.command(cmd)
		check(done == 4, "sei: quattro partite tra %d bot arrivano in fondo e vince chi è di turno (%d)" % [count, done])
		check(replays == 4, "sei: in %d stesso seme e stesso registro, stessa partita (%d)" % [count, replays])
		check(kept == 4, "sei: in %d le 24 carte di ogni risorsa restano 24" % count)
		check(extra_builds > 0, "sei: in %d i bot costruiscono nella costruzione straordinaria (%d volte, %d passi)" % [count, extra_builds, passes])
	# La costruzione straordinaria, passo per passo.
	var g: TableGame = _big_game(11, 6)
	var first: int = g.current
	var a: int = (first + 2) % 6
	var c: int = (first + 4) % 6
	g.hand[a] = PackedInt32Array([1, 1, 1, 1, 1])
	g.hand[c] = PackedInt32Array([2, 0, 0, 2, 0])
	var turn_before: int = g.turn
	check(g.command({"p": a, "verb": "build_trail", "at": g.trail_edges(a)[0]}) != "" and g.command({"p": first, "verb": "pass"}) != "", "straordinaria: nel turno di un altro non si costruisce, e chi è di turno non passa")
	check(g.command({"p": first, "verb": "end"}) == "" and g.phase == TableGame.Phase.EXTRA and g.actor() == a and g.extra_builder == a and g.current == first and g.turn == turn_before, "straordinaria: finito il turno tocca al primo che può costruire (chi non può è saltato)")
	check(g.extra_options(a) == PackedStringArray(["build_trail", "buy_dev"]) and g.extra_options((first + 1) % 6).is_empty(), "straordinaria: extra_options dice che cosa si può fare")
	check(g.command({"p": c, "verb": "build_trail", "at": g.trail_edges(c)[0]}) != "" and g.command({"p": (first + 1) % 6, "verb": "pass"}) != "" and g.command({"p": first, "verb": "roll"}) != "", "straordinaria: uno alla volta, in ordine di posto")
	var refused: bool = true
	for cmd: Dictionary in [{"verb": "bank", "give": 0, "get": 1}, {"verb": "offer", "with": c, "give": [1, 0, 0, 0, 0], "get": [0, 0, 0, 1, 0]}, {"verb": "dev", "kind": TableGame.Dev.GUARD}, {"verb": "roll"}, {"verb": "end"}, {"verb": "raider", "at": 0}]:
		cmd["p"] = a
		refused = refused and g.command(cmd) != ""
	check(refused and g.phase == TableGame.Phase.EXTRA and g.actor() == a, "straordinaria: niente scambi, carte giocate, dadi o fine turno")
	var deck_before: int = g.deck.size()
	check(g.command({"p": a, "verb": "build_trail", "at": g.trail_edges(a)[0]}) == "" and g.trails_left[a] == TableGame.TRAILS - 3 and g.actor() == a, "straordinaria: si stende una rotta e si resta di mano finché si può fare altro")
	check(g.command({"p": a, "verb": "buy_dev"}) == "" and g.deck.size() == deck_before - 1 and g.dev_total(a) == 1 and g.fresh[a] == PackedInt32Array([0, 0, 0, 0, 0]), "straordinaria: la carta comprata si può giocare dal proprio prossimo turno")
	check(g.phase == TableGame.Phase.EXTRA and g.actor() == c, "straordinaria: finite le possibilità si passa da soli al prossimo che può")
	check(g.command({"p": c, "verb": "build_trail", "at": g.trail_edges(c)[0]}) == "" and g.actor() == c and g.command({"p": c, "verb": "pass"}) == "", "straordinaria: chi può ancora costruire passa con il verbo pass")
	check(g.phase == TableGame.Phase.ROLL and g.current == (first + 1) % 6 and g.turn == turn_before + 1 and g.extra_builder == -1 and g.actor() == g.current, "straordinaria: interpellati tutti comincia il turno del giocatore seguente")
	check(g.command({"p": g.current, "verb": "pass"}) != "", "straordinaria: fuori dalla fase non si passa")
	var verbs: Array[String] = []
	for i: int in range(g.record.size() - 5, g.record.size()):
		verbs.append(str(g.record[i]["verb"]))
	check(verbs == ["end", "build_trail", "buy_dev", "build_trail", "pass"], "straordinaria: nel registro solo i comandi accettati")
	# Nessuno può costruire: il turno passa subito, come in quattro.
	var guard: int = 0
	while g.phase != TableGame.Phase.MAIN and guard < 200:
		g.command(TableBot.next_command(g, g.actor()))
		guard += 1
	_empty_hands(g)
	var mover: int = g.current
	check(g.command({"p": mover, "verb": "end"}) == "" and g.phase == TableGame.Phase.ROLL and g.current == (mover + 1) % 6, "straordinaria: se nessuno può costruire il turno passa subito")
	# Si vince solo nel proprio turno: chi arriva alla meta durante la fase vince quando tocca a lui.
	var w: TableGame = _big_game(12, 5)
	var ender: int = w.current
	var next: int = (ender + 1) % 5
	w.devs[next][TableGame.Dev.FINDING] += 1
	w.goal = w.points(next)
	w.hand[next] = PackedInt32Array([1, 0, 0, 1, 0])
	check(w.points(ender) < w.goal and w.command({"p": ender, "verb": "end"}) == "" and w.phase == TableGame.Phase.EXTRA and w.actor() == next and w.winner == -1, "straordinaria: durante la fase nessuno vince")
	check(w.command({"p": next, "verb": "pass"}) == "" and w.phase == TableGame.Phase.OVER and w.winner == next, "straordinaria: chi ha i punti vince appena comincia il suo turno")
	return true


## Una partita con gli eventi accesi nel bioma voluto, a fondazioni fatte, con una casella lontana da tutti
## (così il Razziatore si sposta senza rubare). Null se nessun seme va bene.
func _event_game(biome: int) -> TableGame:
	for s: int in range(1, 80):
		var g := TableGame.new(s)
		var at: int = -1
		for i: int in g.offers.size():
			if int(g.offers[i]["biome"]) == biome:
				at = i
		if at < 0:
			continue
		g.command({"p": 0, "verb": "events", "on": true})
		while g.phase == TableGame.Phase.ORDER:
			g.command({"p": g.current, "verb": "start_roll"})
		g.command({"p": g.current, "verb": "system", "at": at})
		while g.phase <= TableGame.Phase.TRAIL:
			g.command(TableBot.next_command(g, g.actor()))
		if _quiet_hex(g, -1) >= 0:
			return g
	return null


## Una casella senza costruzioni attorno, diversa da quella del Razziatore e da `skip`.
func _quiet_hex(g: TableGame, skip: int) -> int:
	for h: int in g.board.hexes.size():
		if h == g.raider_hex or h == skip or h == g.banned_hex:
			continue
		var empty: bool = true
		for v: int in g.board.hex_vertices[h]:
			empty = empty and g.vertex_owner[v] == -1
		if empty:
			return h
	return -1


## Fa finta che chi è di turno abbia tirato 7 e sposta il Razziatore: passa dal comando vero.
func _seven(g: TableGame, hex: int, victim: int = -1) -> String:
	g.phase = TableGame.Phase.RAIDER
	g.raider_from_seven = true
	return g.command({"p": g.current, "verb": "raider", "at": hex, "victim": victim})


func _empty_hands(g: TableGame) -> void:
	for q: int in g.players:
		g.hand[q] = PackedInt32Array([0, 0, 0, 0, 0])


func test_table_goal() -> bool:
	var g := TableGame.new(7)
	check(g.goal == 10, "meta: 10 punti di regola")
	check(g.command({"p": 1, "verb": "goal", "points": 4}) != "" and g.command({"p": 1, "verb": "goal", "points": 21}) != "" and g.goal == 10, "meta: fuori da 5..20 rifiutata")
	check(g.command({"p": 3, "verb": "goal", "points": 7}) == "" and g.goal == 7 and g.record.size() == 1, "meta: si cambia prima del primo tiro e va nel registro")
	g.command({"p": g.current, "verb": "start_roll"})
	check(g.command({"p": 0, "verb": "goal", "points": 12}) != "" and g.goal == 7, "meta: rifiutata dopo il primo tiro")
	# Partite intere: a 7 finiscono prima che a 13, il vincitore ha almeno la meta, il registro ricostruisce la stessa partita.
	var ok: int = 0
	var short_turns: int = 0
	var long_turns: int = 0
	for s: int in range(1, 7):
		for points: int in [7, 13]:
			var m := TableGame.new(s)
			m.command({"p": 0, "verb": "goal", "points": points})
			TableBot.play_out(m)
			var again: TableGame = TableGame.replay(s, m.record)
			if m.phase == TableGame.Phase.OVER and m.points(m.winner) >= points and again.digest() == m.digest() and again.goal == points:
				ok += 1
			if points == 7:
				short_turns += m.turn
			else:
				long_turns += m.turn
	check(ok == 12, "meta: 12 partite finite alla meta scelta e ricostruite dal registro (%d)" % ok)
	check(short_turns < long_turns, "meta: a 7 punti si finisce prima che a 13 (%d contro %d turni)" % [short_turns, long_turns])
	return true


## Navigatori: una partita con l'espansione accesa, a fondazioni fatte (le fanno i bot).
func _nav_ready(s: int) -> TableGame:
	var g := TableGame.new(s)
	g.command({"p": 0, "verb": "expansion", "id": 1})
	while g.phase == TableGame.Phase.ORDER:
		g.command({"p": g.current, "verb": "start_roll"})
	g.command({"p": g.current, "verb": "system", "at": 0})
	while g.phase <= TableGame.Phase.TRAIL:
		g.command(TableBot.next_command(g, g.actor()))
	return g


## Toglie tutti i pezzi e mette `p` di turno dopo il tiro, a mani vuote: da qui i test costruiscono la scena che serve.
func _nav_wipe(g: TableGame, p: int) -> void:
	g.vertex_owner.fill(-1)
	g.vertex_level.fill(0)
	g.edge_owner.fill(-1)
	g.edge_ship.fill(0)
	g.ship_turn.fill(-1)
	g.gold_due.fill(0)
	g.pirate_hex = -1
	g.ship_moved = false
	g.free_trails = 0
	g.dev_played = false
	g.current = p
	g.phase = TableGame.Phase.MAIN
	_empty_hands(g)
	g._update_routes()


## Vero se il lato tocca una casella di Vuoto vera (non solo il bordo).
func _nav_void_edge(b: TableBoard, e: int) -> bool:
	for h: int in b.edge_hexes[e]:
		if b.sea[h] == 1:
			return true
	return false


## Una fila di `length` lati a partire da un angolo, senza ripassare da un angolo: di Vuoto (`sea`) o tra due terre.
func _nav_path(b: TableBoard, start: int, length: int, sea: bool, seen: PackedInt32Array = PackedInt32Array()) -> PackedInt32Array:
	if length == 0:
		return PackedInt32Array()
	var been: PackedInt32Array = seen.duplicate()
	been.append(start)
	for e: int in b.vertex_edges[start]:
		var w: int = b.edge_other(e, start)
		var fits: bool = _nav_void_edge(b, e) if sea else (b.edge_land(e) and not b.edge_sea(e))
		if not fits or been.has(w):
			continue
		var rest: PackedInt32Array = _nav_path(b, w, length - 1, sea, been)
		if rest.size() == length - 1:
			var out := PackedInt32Array([e])
			out.append_array(rest)
			return out
	return PackedInt32Array([-1])


func _nav_set_ship(g: TableGame, p: int, e: int) -> void:
	g.edge_owner[e] = p
	g.edge_ship[e] = 1
	g.ship_turn[e] = 0


func _nav_set_post(g: TableGame, p: int, v: int, level: int = 1) -> void:
	g.vertex_owner[v] = p
	g.vertex_level[v] = level


func test_table_navigatori() -> bool:
	# Il verbo: prima del primo tiro, da qualunque posto, e va nel registro.
	var g := TableGame.new(7)
	check(g.expansion == 0 and g.command({"p": 1, "verb": "expansion", "id": 4}) != "" and g.command({"p": 1, "verb": "expansion", "id": -1}) != "" and g.record.is_empty(), "navigatori: un'espansione che non c'è è rifiutata")
	check(g.command({"p": 2, "verb": "expansion", "id": 1}) == "" and g.expansion == 1 and g.record.size() == 1, "navigatori: si accende prima del primo tiro e va nel registro")
	check(g.command({"p": 3, "verb": "expansion", "id": 0}) == "" and g.expansion == 0 and g.command({"p": 0, "verb": "expansion", "id": 1}) == "", "navigatori: si può spegnere e riaccendere")
	check(g.command({"p": 0, "verb": "build_ship", "at": 0}) != "" and g.command({"p": 0, "verb": "gold", "res": 0}) != "", "navigatori: niente Navette né Giacimenti prima di giocare")
	g.command({"p": g.current, "verb": "start_roll"})
	check(g.command({"p": 0, "verb": "expansion", "id": 0}) != "" and g.expansion == 1, "navigatori: rifiutata dopo il primo tiro")
	var plain := TableGame.new(7)
	check(plain.command({"p": 0, "verb": "expansion", "id": 0}) == "" and plain.ship_edges(0).is_empty() and not plain.can_pirate() and plain.pirate_hexes().is_empty(), "navigatori: spenta, niente Navette e niente Corsaro")

	# La plancia: 37 caselle, una terra principale, 3 o 4 Frammenti, 2 Giacimenti, approdi sulla costa principale.
	var shape_ok: int = 0
	var land_ok: int = 0
	var gold_ok: int = 0
	var token_ok: int = 0
	var harbor_ok: int = 0
	var same_ok: int = 0
	var boards: int = 0
	for s: int in range(1, 31):
		for offer: Dictionary in TableSystem.offers(s):
			boards += 1
			var b: TableBoard = TableBoard.make(s, offer["mix"], offer["harbors"], offer["drop"], 1)
			shape_ok += 1 if b.hexes.size() == 37 and b.vertex_pos.size() == 96 and b.edge_a.size() == 132 and b.sea.size() == 37 and b.island.size() == 37 else 0
			var sizes: Array[int] = []
			for i: int in b.islands + 1:
				sizes.append(0)
			var apart: bool = true
			var golds: Array[int] = []
			var wastes: int = 0
			var tokens_right: bool = true
			for h: int in 37:
				apart = apart and (b.sea[h] == 1) == (b.island[h] == -1) and (b.sea[h] == 1) == (b.terrain[h] == TableBoard.Terrain.VOID)
				if b.island[h] >= 0:
					sizes[b.island[h]] += 1
					for n: int in b.hex_neighbors[h]:
						apart = apart and (b.island[n] == -1 or b.island[n] == b.island[h])
				if b.terrain[h] == TableBoard.Terrain.GOLD:
					golds.append(b.island[h])
				if b.terrain[h] == TableBoard.Terrain.WASTE:
					wastes += 1 if b.island[h] == 0 and h == b.waste else 100
				var producing: bool = b.island[h] >= 0 and b.terrain[h] != TableBoard.Terrain.WASTE
				tokens_right = tokens_right and (b.token[h] >= 2 and b.token[h] <= 12 and b.token[h] != 7) == producing and (producing or b.token[h] == 0) and b.yields(h) == producing
			var small_ok: bool = b.islands >= 3 and b.islands <= 4
			for i: int in range(1, b.islands + 1):
				small_ok = small_ok and sizes[i] >= 2 and sizes[i] <= 3
			var centre: int = b.hexes.find(Vector2i.ZERO)
			land_ok += 1 if apart and small_ok and sizes[0] >= 13 and sizes[0] <= 15 and b.island[centre] == 0 else 0
			gold_ok += 1 if golds.size() == 2 and golds[0] > 0 and golds[1] > 0 and golds[0] != golds[1] and wastes == 1 else 0
			token_ok += 1 if tokens_right and not b._hot_neighbors() else 0
			var used: Dictionary[int, bool] = {}
			var harbors_right: bool = b.harbor_edge.size() == 9 and b.harbor_kind.size() == 9
			for e: int in b.harbor_edge:
				var on_main: bool = false
				for h: int in b.edge_hexes[e]:
					on_main = on_main or b.island[h] == 0
				harbors_right = harbors_right and on_main and b.edge_sea(e) and b.edge_land(e) and not used.has(b.edge_a[e]) and not used.has(b.edge_b[e])
				used[b.edge_a[e]] = true
				used[b.edge_b[e]] = true
			var kinds_sorted: Array = Array(b.harbor_kind)
			var wanted: Array = (offer["harbors"] as Array).duplicate()
			kinds_sorted.sort()
			wanted.sort()
			harbor_ok += 1 if harbors_right and kinds_sorted == wanted else 0
			var again: TableBoard = TableBoard.make(s, offer["mix"], offer["harbors"], offer["drop"], 1)
			same_ok += 1 if again.terrain == b.terrain and again.token == b.token and again.island == b.island and again.harbor_edge == b.harbor_edge and again.harbor_kind == b.harbor_kind else 0
	check(boards == 90 and shape_ok == boards, "navigatori: 37 caselle, 96 angoli, 132 lati (%d su %d)" % [shape_ok, boards])
	check(land_ok == boards, "navigatori: terra principale di 13-15 caselle col centro, 3-4 Frammenti di 2-3 caselle separati dal Vuoto (%d su %d)" % [land_ok, boards])
	check(gold_ok == boards, "navigatori: 2 Giacimenti su due Frammenti diversi, 1 Desolazione sulla terra principale (%d su %d)" % [gold_ok, boards])
	check(token_ok == boards, "navigatori: un numero su ogni terra che produce, niente nel Vuoto, 6 e 8 mai vicini (%d su %d)" % [token_ok, boards])
	check(harbor_ok == boards, "navigatori: 9 approdi del sistema sulla costa della terra principale, mai due sullo stesso angolo (%d su %d)" % [harbor_ok, boards])
	check(same_ok == boards, "navigatori: stesso seme, stessa plancia")
	var classic: TableBoard = TableBoard.make(7)
	var all_land: bool = classic.sea.size() == 19 and classic.islands == 0 and classic.expansion == 0
	for h: int in 19:
		all_land = all_land and classic.sea[h] == 0 and classic.island[h] == 0
	check(all_land and classic.edge_land(0) and classic.vertex_land(0) and classic.vertex_island(0) == 0, "navigatori: la plancia classica resta tutta terra")

	# Fondazione: solo sulla terra principale; dopo l'avamposto, rotta di terra oppure Navetta.
	var setup := TableGame.new(4)
	setup.command({"p": 1, "verb": "expansion", "id": 1})
	while setup.phase == TableGame.Phase.ORDER:
		setup.command({"p": setup.current, "verb": "start_roll"})
	setup.command({"p": setup.current, "verb": "system", "at": 1})
	var sb: TableBoard = setup.board
	check(sb.expansion == 1 and setup.vertex_owner.size() == 96 and setup.edge_owner.size() == 132 and setup.edge_ship.size() == 132 and setup.pirate_hex == -1 and sb.sea[setup.raider_hex] == 0, "navigatori: scelto il sistema nasce la plancia grande; il Corsaro parte fuori")
	var far: int = -1
	var coastal: int = -1
	var only_main: bool = true
	for v: int in sb.vertex_pos.size():
		if sb.vertex_island(v) > 0 and far < 0:
			far = v
	for v: int in setup.free_spots():
		only_main = only_main and sb.vertex_island(v) == 0
		if coastal < 0:
			for e: int in sb.vertex_edges[v]:
				if _nav_void_edge(sb, e):
					coastal = v
	var first: int = setup.current
	check(only_main and far >= 0 and setup.command({"p": first, "verb": "spot", "at": far}) != "", "navigatori: i primi avamposti solo sulla terra principale")
	check(coastal >= 0 and setup.command({"p": first, "verb": "spot", "at": coastal}) == "", "navigatori: si fonda sulla costa")
	var ship_side: PackedInt32Array = setup.setup_ship_edges()
	var land_side: PackedInt32Array = setup.setup_edges()
	var sides_ok: bool = not ship_side.is_empty() and not land_side.is_empty()
	for e: int in ship_side:
		sides_ok = sides_ok and sb.edge_sea(e)
	for e: int in land_side:
		sides_ok = sides_ok and sb.edge_land(e)
	var dry: int = -1
	for e: int in sb.vertex_edges[coastal]:
		if not sb.edge_sea(e):
			dry = e
	check(sides_ok and (dry < 0 or setup.command({"p": first, "verb": "ship", "at": dry}) != ""), "navigatori: alla fondazione la Navetta vuole un lato sul Vuoto, la rotta un lato di terra")
	check(setup.command({"p": first, "verb": "ship", "at": ship_side[0]}) == "" and setup.edge_ship[ship_side[0]] == 1 and setup.ships_left[first] == 14 and setup.trails_left[first] == 15 and setup.phase == TableGame.Phase.SPOT, "navigatori: la Navetta al posto della prima rotta")
	while setup.phase <= TableGame.Phase.TRAIL:
		setup.command(TableBot.next_command(setup, setup.actor()))
	check(setup.phase == TableGame.Phase.ROLL and TableGame.replay(4, setup.record).digest() == setup.digest(), "navigatori: fondazioni finite e ricostruite dal registro")

	# Una scena costruita a mano: un avamposto sulla costa, una fila di lati nel Vuoto e una di lati tra due terre.
	var n: TableGame = null
	var home: int = -1
	var lane := PackedInt32Array()
	var road := PackedInt32Array()
	for s: int in range(1, 20):
		n = _nav_ready(s)
		for v: int in n.board.vertex_pos.size():
			if n.board.vertex_island(v) != 0:
				continue
			lane = _nav_path(n.board, v, 4, true)
			road = _nav_path(n.board, v, 2, false)
			if lane.size() == 4 and road.size() == 2:
				home = v
				break
		if home >= 0:
			break
	check(home >= 0, "navigatori: si trova una costa con Vuoto davanti e terra dietro")
	if home < 0:
		return true
	var nb: TableBoard = n.board
	var me: int = n.current
	var foe: int = (me + 1) % n.players
	_nav_wipe(n, me)
	_nav_set_post(n, me, home)
	var no_sea_trail: bool = true
	for e: int in n.trail_edges(me):
		no_sea_trail = no_sea_trail and nb.edge_land(e)
	check(n.ship_edges(me).has(lane[0]) and not n.ship_edges(me).has(road[0]) and not n.ship_edges(me).has(lane[2]) and no_sea_trail and n.trail_edges(me).has(road[0]), "navigatori: la Navetta parte dall'avamposto su un lato di Vuoto, la rotta su un lato di terra")
	check(n.command({"p": me, "verb": "build_ship", "at": lane[0]}) != "" and n.edge_owner[lane[0]] == -1, "navigatori: senza risorse niente Navetta")
	n.hand[me] = PackedInt32Array([3, 3, 0, 3, 0])
	check(n.command({"p": me, "verb": "build_ship", "at": road[0]}) != "", "navigatori: niente Navetta su un lato tra due terre")
	check(n.command({"p": me, "verb": "build_ship", "at": lane[2]}) != "", "navigatori: niente Navetta staccata dalla propria rete")
	if not nb.edge_land(lane[1]):
		check(n.command({"p": me, "verb": "build_trail", "at": lane[1]}) != "", "navigatori: niente rotta di terra nel Vuoto")
	check(n.command({"p": me, "verb": "build_ship", "at": lane[0]}) == "" and n.edge_ship[lane[0]] == 1 and n.ships_left[me] == 14 and n.hand[me] == PackedInt32Array([2, 2, 0, 3, 0]) and n.ships_built(me) == 1, "navigatori: la Navetta costa 1 Biomassa e 1 Fibre")
	check(n.command({"p": me, "verb": "build_trail", "at": lane[0]}) != "" and n.command({"p": me, "verb": "build_ship", "at": lane[0]}) != "", "navigatori: un lato di costa tiene una rotta o una Navetta, mai due pezzi")
	var guard_hex: int = -1
	for h: int in nb.edge_hexes[lane[1]]:
		if nb.sea[h] == 1:
			guard_hex = h
	n.pirate_hex = guard_hex
	check(n.pirate_near(lane[1]) and not n.ship_edges(me).has(lane[1]) and n.command({"p": me, "verb": "build_ship", "at": lane[1]}).begins_with("Il Corsaro"), "navigatori: il Corsaro blocca le Navette sui lati della sua casella")
	n.pirate_hex = -1
	check(n.command({"p": me, "verb": "build_ship", "at": lane[1]}) == "" and n.route_len[me] == 2, "navigatori: la Navetta continua un'altra Navetta")
	# Un avamposto rivale in mezzo spezza la rete: da lì non si prosegue.
	var mid: int = nb.edge_a[lane[2]] if nb.edge_a[lane[2]] == nb.edge_a[lane[1]] or nb.edge_a[lane[2]] == nb.edge_b[lane[1]] else nb.edge_b[lane[2]]
	_nav_set_post(n, foe, mid)
	check(not n.ship_edges(me).has(lane[2]), "navigatori: un avamposto rivale ferma le Navette")
	n.vertex_owner[mid] = -1
	n.vertex_level[mid] = 0

	# Spostare una Navetta: solo quella in fondo, non nel turno in cui è arrivata, una per turno, non accanto al Corsaro.
	check(n.movable_ships(me).is_empty() and n.command({"p": me, "verb": "move_ship", "from": lane[1], "at": lane[2]}) != "", "navigatori: una Navetta appena costruita non si sposta")
	n.ship_turn[lane[0]] = 0
	n.ship_turn[lane[1]] = 0
	check(n.movable_ships(me) == PackedInt32Array([lane[1]]) and not n.ship_free(me, lane[0]) and n.ship_moves(me, lane[0]).is_empty(), "navigatori: si sposta solo la Navetta in fondo alla fila")
	var spots: PackedInt32Array = n.ship_moves(me, lane[1])
	check(not spots.is_empty() and not spots.has(lane[1]) and not spots.has(lane[2]) and n.command({"p": me, "verb": "move_ship", "from": lane[0], "at": spots[0]}) != "", "navigatori: la Navetta in mezzo non si sposta")
	check(n.command({"p": me, "verb": "move_ship", "from": lane[1], "at": lane[3]}) != "" and n.command({"p": me, "verb": "move_ship", "from": lane[1], "at": lane[2]}) != "", "navigatori: si sposta solo dove se ne potrebbe costruire una (tolta lei)")
	n.pirate_hex = guard_hex
	check(n.command({"p": me, "verb": "move_ship", "from": lane[1], "at": spots[0]}).begins_with("Il Corsaro") and n.movable_ships(me).is_empty(), "navigatori: il Corsaro tiene ferme le Navette che tocca")
	n.pirate_hex = -1
	n.phase = TableGame.Phase.ROLL
	check(n.command({"p": me, "verb": "move_ship", "from": lane[1], "at": spots[0]}) != "", "navigatori: le Navette si spostano dopo il tiro")
	n.phase = TableGame.Phase.MAIN
	var hand_before: PackedInt32Array = n.hand[me].duplicate()
	check(n.command({"p": me, "verb": "move_ship", "from": lane[1], "at": spots[0]}) == "" and n.edge_owner[lane[1]] == -1 and n.edge_ship[lane[1]] == 0 and n.edge_owner[spots[0]] == me and n.edge_ship[spots[0]] == 1 and n.hand[me] == hand_before and n.ships_left[me] == 13, "navigatori: la Navetta cambia lato senza pagare")
	check(n.ship_moved and n.command({"p": me, "verb": "move_ship", "from": spots[0], "at": lane[1]}) != "" and n.movable_ships(me).is_empty(), "navigatori: una sola Navetta spostata per turno")

	# La rotta più lunga: rotte di terra e Navette contano insieme, ma si uniscono solo in un proprio avamposto.
	_nav_wipe(n, me)
	_nav_set_post(n, me, home)
	for i: int in 3:
		_nav_set_ship(n, me, lane[i])
	for e: int in road:
		n.edge_owner[e] = me
	n._update_routes()
	check(n.route_len[me] == 5 and n.route_holder == me and n.public_points(me) == 3, "navigatori: 2 rotte e 3 Navette unite dall'avamposto fanno una rotta di 5")
	n.vertex_owner[home] = -1
	n.vertex_level[home] = 0
	n._update_routes()
	check(n.route_len[me] == 3 and n.route_holder == -1, "navigatori: senza avamposto rotte e Navette non si uniscono")
	_nav_set_post(n, foe, home)
	n._update_routes()
	check(n.route_len[me] == 3, "navigatori: un avamposto rivale non unisce")

	# «Due rotte»: i due pezzi gratis possono essere una Navetta e una rotta di terra.
	_nav_wipe(n, me)
	_nav_set_post(n, me, home)
	n.devs[me][TableGame.Dev.TRAILS] = 1
	check(n.command({"p": me, "verb": "dev", "kind": TableGame.Dev.TRAILS}) == "" and n.free_trails == 2, "navigatori: «Due rotte» dà due pezzi gratis")
	check(n.command({"p": me, "verb": "build_ship", "at": lane[0]}) == "" and n.command({"p": me, "verb": "build_trail", "at": road[0]}) == "" and n.free_trails == 0 and n.hand_total(me) == 0 and n.ships_left[me] == 12, "navigatori: una Navetta e una rotta senza pagare")

	# Il Corsaro: chi muove sceglie tra Razziatore (terra) e Corsaro (Vuoto); il Corsaro ruba a chi ha una Navetta lì.
	_nav_wipe(n, me)
	_nav_set_ship(n, foe, lane[1])
	n.hand[foe] = PackedInt32Array([0, 0, 3, 0, 0])
	var other_void: int = -1
	var some_land: int = -1
	for h: int in nb.hexes.size():
		if nb.sea[h] == 1 and h != guard_hex and other_void < 0 and n.pirate_victims(h, me).is_empty():
			other_void = h
		if nb.sea[h] == 0 and h != n.raider_hex and some_land < 0:
			some_land = h
	check(not n.can_pirate() and n.command({"p": me, "verb": "pirate", "at": guard_hex, "victim": foe}) != "", "navigatori: il Corsaro non si muove senza un 7 o un Guardiano")
	n.phase = TableGame.Phase.RAIDER
	var seas: PackedInt32Array = n.pirate_hexes()
	var lands: PackedInt32Array = n.raider_hexes()
	var split_ok: bool = n.can_pirate() and not seas.is_empty() and not lands.is_empty()
	for h: int in seas:
		split_ok = split_ok and nb.sea[h] == 1
	for h: int in lands:
		split_ok = split_ok and nb.sea[h] == 0
	check(split_ok, "navigatori: il Razziatore sceglie tra le terre, il Corsaro tra le caselle di Vuoto")
	check(n.command({"p": me, "verb": "pirate", "at": some_land, "victim": -1}) != "" and n.command({"p": me, "verb": "raider", "at": guard_hex, "victim": -1}) != "" and n.phase == TableGame.Phase.RAIDER, "navigatori: il Corsaro non va sulla terra né il Razziatore nel Vuoto")
	check(n.pirate_victims(guard_hex, me) == PackedInt32Array([foe]) and n.command({"p": me, "verb": "pirate", "at": guard_hex, "victim": -1}) != "", "navigatori: se c'è una Navetta da derubare va scelto il derubato")
	var raider_was: int = n.raider_hex
	check(n.command({"p": me, "verb": "pirate", "at": guard_hex, "victim": foe}) == "" and n.pirate_hex == guard_hex and n.hand[me][2] == 1 and n.hand[foe][2] == 2 and n.phase == TableGame.Phase.MAIN and n.raider_hex == raider_was, "navigatori: il Corsaro si sposta e ruba una risorsa; il Razziatore resta dov'è")
	n.phase = TableGame.Phase.RAIDER
	check(n.command({"p": me, "verb": "pirate", "at": guard_hex, "victim": foe}) != "", "navigatori: il Corsaro deve cambiare casella")
	check(n.command({"p": me, "verb": "pirate", "at": other_void, "victim": -1}) == "" and n.pirate_hex == other_void and n.hand_total(me) == 1, "navigatori: dove non ci sono Navette il Corsaro non ruba")
	# Un 7 risolto con il Corsaro chiude il 7 come il Razziatore (e fa scattare l'evento, se la regola è accesa).
	n.events_on = true
	n.phase = TableGame.Phase.RAIDER
	n.raider_from_seven = true
	n.closed_harbor = 2
	n.last_event = {}
	check(n.command({"p": me, "verb": "pirate", "at": guard_hex, "victim": foe}) == "" and not n.raider_from_seven and n.closed_harbor != 2 and not n.last_event.is_empty() and n.phase == TableGame.Phase.MAIN, "navigatori: il 7 risolto con il Corsaro fa scattare l'evento cosmico")
	n.events_on = false
	n.closed_harbor = -1
	n.banned_hex = -1
	n.contract.fill(0)

	# I Giacimenti: 1 risorsa a scelta per avamposto, 2 per città; finché non si sceglie non si fa altro.
	_nav_wipe(n, me)
	var mine: int = nb.terrain.find(TableBoard.Terrain.GOLD)
	var third: int = (me + 2) % n.players
	_nav_set_post(n, me, nb.hex_vertices[mine][0])
	_nav_set_post(n, foe, nb.hex_vertices[mine][3], 2)
	var bank_before: int = 0
	for r: int in 5:
		bank_before += n.bank[r]
	n._produce(nb.token[mine])
	check(n.gold_due[me] == 1 and n.gold_due[foe] == 2 and n.gold_pending() and n.actor() == me and n.hand_total(me) + n.hand_total(foe) == 0 and n.last_gold.size() == 2, "navigatori: il Giacimento deve 1 risorsa all'avamposto e 2 alla città")
	check(n.gold_production(me) == TableBoard.pips(nb.token[mine]) and n.gold_production(foe) == 2 * TableBoard.pips(nb.token[mine]) and n.production(me) == PackedInt32Array([0, 0, 0, 0, 0]), "navigatori: la resa dei Giacimenti si conta a parte")
	check(n.command({"p": me, "verb": "end"}) != "" and n.command({"p": me, "verb": "buy_dev"}) != "" and n.command({"p": me, "verb": "bank", "give": 0, "get": 1}) == "Prima si scelgono le risorse dei Giacimenti.", "navigatori: prima si scelgono le risorse dei Giacimenti")
	check(n.command({"p": third, "verb": "gold", "res": 0}) != "" and n.command({"p": me, "verb": "gold", "res": 5}) != "" and n.command({"p": me, "verb": "gold"}) != "", "navigatori: sceglie solo chi ne deve, e una risorsa vera")
	var metal_before: int = n.bank[4]
	n.bank[4] = 0
	check(n.command({"p": foe, "verb": "gold", "res": 4}) != "", "navigatori: non si sceglie una risorsa che la riserva non ha")
	n.bank[4] = metal_before
	check(n.command({"p": foe, "verb": "gold", "res": 4}) == "" and n.actor() == me and n.command({"p": me, "verb": "gold", "res": 0}) == "" and n.actor() == foe and n.gold_pending(), "navigatori: una risorsa per comando, in qualunque ordine tra chi ne deve")
	check(n.command({"p": foe, "verb": "gold", "res": 1}) == "" and not n.gold_pending() and n.actor() == me and n.hand[me] == PackedInt32Array([1, 0, 0, 0, 0]) and n.hand[foe] == PackedInt32Array([0, 1, 0, 0, 1]) and n.gold_taken[foe] == 2, "navigatori: scelte fatte, 1 all'avamposto e 2 alla città")
	var bank_after: int = 0
	for r: int in 5:
		bank_after += n.bank[r]
	check(bank_after == bank_before - 3 and n.command({"p": me, "verb": "gold", "res": 0}) != "" and n.command({"p": me, "verb": "end"}) == "", "navigatori: le risorse vengono dalla riserva, poi il turno riprende")
	n.raider_hex = mine
	n._produce(nb.token[mine])
	check(not n.gold_pending(), "navigatori: il Razziatore ferma anche il Giacimento")
	n.raider_hex = nb.waste

	# I Frammenti: il primo avamposto su ognuno vale 2 punti in più, una volta per giocatore e per Frammento.
	_nav_wipe(n, me)
	var isle_a: int = -1
	var isle_b: int = -1
	for v: int in nb.vertex_pos.size():
		var land: int = nb.vertex_island(v)
		if land > 0 and isle_a < 0:
			isle_a = v
		elif land > 0 and isle_a >= 0 and land != nb.vertex_island(isle_a) and isle_b < 0:
			isle_b = v
	var land_a: int = nb.vertex_island(isle_a)
	_nav_set_ship(n, me, nb.vertex_edges[isle_a][0])
	n.hand[me] = PackedInt32Array([1, 1, 1, 1, 0])
	check(n.outpost_spots(me).has(isle_a) and n.command({"p": me, "verb": "build_outpost", "at": isle_a}) == "" and n.points(me) == 3 and n.public_points(me) == 3 and n.island_bonus[me] == 2 and n.island_found(me, land_a), "navigatori: il primo avamposto su un Frammento vale 1 + 2 punti")
	var second: int = -1
	for v: int in nb.vertex_pos.size():
		if nb.vertex_island(v) == land_a and n.spot_free(v) and second < 0:
			second = v
	_nav_set_ship(n, me, nb.vertex_edges[second][0])
	n.hand[me] = PackedInt32Array([1, 1, 1, 1, 0])
	check(n.command({"p": me, "verb": "build_outpost", "at": second}) == "" and n.points(me) == 4 and n.island_bonus[me] == 2, "navigatori: il secondo avamposto sullo stesso Frammento vale solo 1 punto")
	_nav_set_ship(n, me, nb.vertex_edges[isle_b][0])
	n.hand[me] = PackedInt32Array([1, 1, 1, 1, 0])
	check(n.command({"p": me, "verb": "build_outpost", "at": isle_b}) == "" and n.points(me) == 7 and n.island_bonus[me] == 4, "navigatori: un altro Frammento, altri 2 punti")
	_nav_set_ship(n, foe, nb.vertex_edges[isle_b][1])
	var foe_spot: int = -1
	for v: int in n.outpost_spots(foe):
		if nb.vertex_island(v) == land_a:
			foe_spot = v
	var d: Dictionary = n.points_detail(me)
	check(int(d["islands"]) == 4 and int(d["outposts"]) == 3 and int(d["outposts"]) + int(d["cities"]) + int(d["cards"]) + int(d["longest"]) + int(d["guard"]) + int(d["islands"]) == int(d["total"]) and int(d["total"]) == n.points(me) and int(n.points_detail(foe)["islands"]) == 0 and foe_spot == -1, "navigatori: i punti dei Frammenti stanno nel dettaglio e sommano al totale")

	# Partite intere tra bot: finiscono tutte, il registro le ricostruisce, anche con eventi e meta a 13.
	var done: int = 0
	var replays: int = 0
	var sums: int = 0
	var ships: int = 0
	var reached: int = 0
	var differs: int = 0
	for s: int in range(1, 13):
		var m := TableGame.new(s)
		m.command({"p": s % 4, "verb": "expansion", "id": 1})
		if s % 2 == 0:
			m.command({"p": 0, "verb": "events", "on": true})
		if s % 3 == 0:
			m.command({"p": 0, "verb": "goal", "points": 13})
		if TableBot.play_out(m) <= 0:
			continue
		done += 1 if m.phase == TableGame.Phase.OVER and m.points(m.winner) >= m.goal else 0
		var again: TableGame = TableGame.replay(s, m.record)
		replays += 1 if again.digest() == m.digest() and again.expansion == 1 and again.events_on == (s % 2 == 0) and again.goal == (13 if s % 3 == 0 else 10) and again.board.island == m.board.island else 0
		var without: Array[Dictionary] = []
		for cmd: Dictionary in m.record:
			if str(cmd["verb"]) != "expansion":
				without.append(cmd)
		differs += 1 if TableGame.replay(s, without).digest() != m.digest() else 0
		var good: bool = true
		var held: int = 0
		for q: int in m.players:
			var pd: Dictionary = m.points_detail(q)
			good = good and int(pd["outposts"]) + int(pd["cities"]) + int(pd["cards"]) + int(pd["longest"]) + int(pd["guard"]) + int(pd["islands"]) == m.points(q)
			good = good and m.gold_due[q] == 0 and m.ships_left[q] >= 0 and m.trails_left[q] >= 0
			held += m.hand_total(q)
			ships += m.ships_built(q)
			reached += 1 if m.island_bonus[q] > 0 else 0
		for r: int in 5:
			held += m.bank[r]
		var pieces: bool = true
		for e: int in m.edge_owner.size():
			pieces = pieces and (m.edge_ship[e] == 0 or (m.edge_owner[e] >= 0 and m.board.edge_sea(e))) and (m.edge_owner[e] == -1 or m.edge_ship[e] == 1 or m.board.edge_land(e))
		for v: int in m.vertex_owner.size():
			pieces = pieces and (m.vertex_owner[v] == -1 or m.board.vertex_land(v))
		sums += 1 if good and held == 95 and pieces else 0
	check(done == 12, "navigatori: dodici partite tra bot arrivano in fondo (%d)" % done)
	check(replays == 12, "navigatori: stesso seme e stesso registro, stessa partita, anche con eventi e meta a 13 (%d)" % replays)
	check(differs == 12, "navigatori: l'espansione entra nell'impronta della partita")
	check(sums == 12, "navigatori: punti, risorse e pezzi tornano a fine partita (%d)" % sums)
	check(ships > 0 and reached > 0, "navigatori: i bot lanciano Navette e raggiungono i Frammenti (%d Navette, %d arrivi)" % [ships, reached])
	return true


## Una partita con Città e Cavalieri a fondazioni fatte, nel turno di chi comincia, già dopo il tiro.
func _kg(game_seed: int) -> TableGame:
	var g := TableGame.new(game_seed)
	g.command({"p": 0, "verb": "expansion", "id": 2})
	while g.phase <= TableGame.Phase.TRAIL:
		g.command(TableBot.next_command(g, g.actor()))
	g.phase = TableGame.Phase.MAIN
	return g


## Toglie tutto dalla plancia e dalle mani: resta la partita nel turno di chi è di turno, dopo il tiro.
func _k_blank(g: TableGame) -> void:
	g.vertex_owner.fill(-1)
	g.vertex_level.fill(0)
	g.edge_owner.fill(-1)
	g.knight_owner.fill(-1)
	g.knight_rank.fill(0)
	g.knight_active.fill(0)
	g.knight_turn.fill(-1)
	g.knight_up.fill(-1)
	g.walls.fill(0)
	g.metro_holder.fill(-1)
	g.metro_vertex.fill(-1)
	g.pending.clear()
	g.offer = {}
	g.merchant_hex = -1
	g.merchant_owner = -1
	g.convoy = PackedInt32Array()
	g.free_trails = 0
	g.route_holder = -1
	for q: int in g.players:
		g.hand[q] = PackedInt32Array([0, 0, 0, 0, 0])
		g.goods[q] = PackedInt32Array([0, 0, 0])
		g.improve[q] = PackedInt32Array([0, 0, 0])
		g.progress[q] = PackedInt32Array()
		g.trails_left[q] = TableGame.TRAILS
		g.outposts_left[q] = TableGame.OUTPOSTS
		g.cities_left[q] = TableGame.CITIES
		g.discard_need[q] = 0
		g.defender[q] = 0
		g.point_cards[q] = 0
	g.phase = TableGame.Phase.MAIN


## Fa finta che sia uscito quel tiro (dado bianco, dado rosso, dado degli eventi) e lo fa risolvere alle regole.
func _k_roll(g: TableGame, white: int, red: int, event: int) -> void:
	g.phase = TableGame.Phase.ROLL
	g.dice = Vector2i(white, red)
	g.red_die = red
	g.event_die = event
	g.last_gains.clear()
	g.roll_stage = 1
	TableKnights.advance(g)


## Il tiro che dà quel totale (mai 7), con la faccia Flotta.
func _k_number(g: TableGame, total: int) -> void:
	_k_roll(g, total - mini(6, total - 1), mini(6, total - 1), TableKnights.EVENT_FLEET)


## Dà la carta al giocatore e la gioca con il comando vero; se è rifiutata la toglie di nuovo.
func _k_card(g: TableGame, p: int, kind: int, extra: Dictionary = {}) -> String:
	g.progress[p].append(kind)
	var cmd: Dictionary = {"p": p, "verb": "progress", "kind": kind}
	cmd.merge(extra)
	var why: String = g.command(cmd)
	if why != "":
		g.progress[p].remove_at(g.progress[p].size() - 1)
	return why


## Una fila di angoli collegati (n lati): [angoli, lati].
func _k_line(g: TableGame, n: int) -> Array:
	var verts := PackedInt32Array([0])
	var edges := PackedInt32Array()
	_k_grow(g, verts, edges, n)
	return [verts, edges]


func _k_grow(g: TableGame, verts: PackedInt32Array, edges: PackedInt32Array, n: int) -> bool:
	if edges.size() == n:
		return true
	var v: int = verts[verts.size() - 1]
	for e: int in g.board.vertex_edges[v]:
		var w: int = g.board.edge_other(e, v)
		if verts.has(w):
			continue
		verts.append(w)
		edges.append(e)
		if _k_grow(g, verts, edges, n):
			return true
		verts.remove_at(verts.size() - 1)
		edges.remove_at(edges.size() - 1)
	return false


## Una casella di quel terreno con il numero (non sotto il Razziatore), -1 se non c'è.
func _k_hex(g: TableGame, terrain: int) -> int:
	for h: int in g.board.hexes.size():
		if g.board.terrain[h] == terrain and g.board.token[h] > 0 and h != g.raider_hex:
			return h
	return -1


## Un angolo libero di quella casella senza approdo, diverso da `skip`.
func _k_inland(g: TableGame, hex: int, skip: int = -1) -> int:
	for v: int in g.board.hex_vertices[hex]:
		if v != skip and g.board.vertex_harbor[v] < 0 and g.vertex_owner[v] == -1:
			return v
	return -1


func _k_city(g: TableGame, p: int, v: int, level: int = 2) -> void:
	g.vertex_owner[v] = p
	g.vertex_level[v] = level


func _k_sorted(list: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = list.duplicate()
	out.sort()
	return out


func test_table_cavalieri() -> bool:
	# --- Il verbo, i punti per vincere, gli eventi ---
	var g := TableGame.new(11)
	check(g.command({"p": 1, "verb": "expansion", "id": 4}) != "" and g.command({"p": 1, "verb": "expansion", "id": 2}) == "" and g.expansion == 2 and g.goal == 13, "cavalieri: si accende con il verbo expansion e porta il traguardo a 13")
	check(g.command({"p": 0, "verb": "events", "on": true}) != "" and not g.events_on, "cavalieri: gli eventi cosmici non si accendono insieme")
	check(g.command({"p": 0, "verb": "expansion", "id": 0}) == "" and g.goal == 10 and g.command({"p": 0, "verb": "goal", "points": 11}) == "" and g.command({"p": 0, "verb": "expansion", "id": 2}) == "" and g.goal == 11, "cavalieri: spenta torna a 10; un traguardo scelto a mano resta")
	check(g.command({"p": 0, "verb": "goal", "points": 15}) == "" and g.goal == 15, "cavalieri: il traguardo si può ancora cambiare dopo")
	var with_events := TableGame.new(11)
	with_events.command({"p": 0, "verb": "events", "on": true})
	with_events.command({"p": 0, "verb": "expansion", "id": 2})
	check(not with_events.events_on, "cavalieri: accendendola gli eventi cosmici si spengono")
	check(TableKnights.PROGRESS_NAMES.size() == 25 and TableKnights.PROGRESS_TEXT.size() == 25 and TableKnights.PROGRESS_TRACK.size() == 25 and TableKnights.PROGRESS_MIX.size() == 25 and TableKnights.PROGRESS_INPUT.size() == 25 and TableKnightsBot.KEEP.size() == 25, "cavalieri: 25 tipi di carta progresso, con nome, testo, ramo e copie")

	# --- Fondazione: la seconda è una città; i mazzi sono tre da 18 ---
	g = _kg(11)
	var a: int = g.current
	var b: int = (a + 1) % 4
	var c: int = (a + 2) % 4
	var d: int = (a + 3) % 4
	var setup_ok: bool = true
	for q: int in 4:
		setup_ok = setup_ok and g.points_detail(q)["outpost_count"] == 1 and g.points_detail(q)["city_count"] == 1 and g.cities_left[q] == 3 and g.outposts_left[q] == 4 and g.points(q) == 3
	check(setup_ok, "cavalieri: ognuno parte con un avamposto e una città (3 punti)")
	var decks_ok: bool = g.progress_decks.size() == 3
	var copies: Array[int] = []
	copies.resize(25)
	copies.fill(0)
	for t: int in 3:
		decks_ok = decks_ok and g.progress_decks[t].size() == 18
		for card: int in g.progress_decks[t]:
			decks_ok = decks_ok and TableKnights.PROGRESS_TRACK[card] == t
			copies[card] += 1
	check(decks_ok and copies == TableKnights.PROGRESS_MIX, "cavalieri: tre mazzi da 18 carte, ognuno con le carte del suo ramo")
	check(g.command({"p": a, "verb": "buy_dev"}) != "" and g.command({"p": a, "verb": "dev", "kind": 0}) != "", "cavalieri: le carte del gioco base non si comprano e non si giocano")
	var base := TableGame.new(11)
	check(base.command({"p": 0, "verb": "knight", "at": 0}) != "" and base.command({"p": 0, "verb": "improve", "track": 0}) != "" and base.pending.is_empty() and base.goal == 10, "cavalieri: spenta, i suoi comandi non esistono")

	# --- Produzione: la città su Selva, Prateria, Vette dà 1 risorsa e 1 merce; altrove 2 risorse ---
	var prod_ok: int = 0
	for terrain: int in 5:
		_k_blank(g)
		var h: int = _k_hex(g, terrain)
		var v: int = g.board.hex_vertices[h][0]
		var w: int = g.board.hex_vertices[h][3]
		_k_city(g, a, v, 2)
		_k_city(g, b, w, 1)
		var want_res: Array = [0, 0, 0, 0, 0]
		var want_goods: Array = [0, 0, 0]
		var want_b: int = 0
		for near: int in g.board.hexes.size():
			if g.board.token[near] != g.board.token[h] or near == g.raider_hex or g.board.terrain[near] >= 5:
				continue
			var kind: int = TableKnights.GOOD_TERRAIN.find(g.board.terrain[near])
			if g.board.hex_vertices[near].has(v):
				want_res[g.board.terrain[near]] += 1 if kind >= 0 else 2
				if kind >= 0:
					want_goods[kind] += 1
			if g.board.hex_vertices[near].has(w):
				want_b += 1
		_k_number(g, g.board.token[h])
		prod_ok += 1 if Array(g.hand[a]) == want_res and Array(g.goods[a]) == want_goods and g.hand_total(b) == want_b and TableKnights.goods_total(g, b) == 0 and g.phase == TableGame.Phase.MAIN else 0
	check(prod_ok == 5, "cavalieri: produzione di città e avamposti sui cinque terreni (%d su 5)" % prod_ok)
	check(g.fleet == 5 and g.attacks == 0, "cavalieri: ogni faccia Flotta fa avanzare gli invasori di un passo")

	# --- Scienza 3: chi non riceve niente sceglie una risorsa (scelta in sospeso) ---
	_k_blank(g)
	g.fleet = 0
	var quiet: int = _k_hex(g, TableBoard.Terrain.CLAY)
	_k_city(g, a, g.board.hex_vertices[quiet][0], 1)
	g.improve[b][0] = 3
	g.improve[c][0] = 2
	_k_number(g, g.board.token[quiet])
	check(g.pending.size() == 1 and g.actor() == b and TableKnights.pending_now(g)["kind"] == "pick" and g.phase == TableGame.Phase.MAIN, "cavalieri: Scienza 3 dà una scelta a chi non ha ricevuto niente")
	check(g.command({"p": a, "verb": "end"}) != "" and g.command({"p": a, "verb": "pick", "res": 0}) != "" and g.command({"p": b, "verb": "pick", "res": 9}) != "" and g.command({"p": b, "verb": "draw", "track": 0}) != "", "cavalieri: finché c'è una scelta in sospeso vale solo quella, e solo per chi deve farla")
	check(g.command({"p": b, "verb": "pick", "res": 4}) == "" and g.hand[b][4] == 1 and g.pending.is_empty() and g.actor() == a, "cavalieri: la risorsa scelta arriva e il turno riprende")
	_k_roll(g, 3, 4, TableKnights.EVENT_FLEET)
	check(g.pending.is_empty() and g.phase == TableGame.Phase.MAIN, "cavalieri: con il 7 Scienza 3 non dà niente")

	# --- Il 7: le merci contano, le Mura alzano il limite, il Razziatore aspetta il primo attacco ---
	_k_blank(g)
	g.fleet = 0
	_k_city(g, a, g.board.hex_vertices[quiet][0], 2)
	_k_city(g, b, g.board.hex_vertices[quiet][2], 2)
	g.hand[a] = PackedInt32Array([2, 2, 2, 0, 0])
	g.goods[a] = PackedInt32Array([1, 1, 0])
	g.hand[b] = PackedInt32Array([3, 3, 2, 0, 0])
	g.walls[g.board.hex_vertices[quiet][2]] = 1
	var raider_was: int = g.raider_hex
	_k_roll(g, 3, 4, 0)
	check(g.phase == TableGame.Phase.DISCARD and g.discard_need[a] == 4 and g.discard_need[b] == 0 and TableKnights.hand_limit(g, a) == 7 and TableKnights.hand_limit(g, b) == 9, "cavalieri: 8 carte tra risorse e merci si scartano; con le Mura il limite sale a 9")
	check(g.command({"p": a, "verb": "discard", "cards": [2, 2, 0, 0, 0]}) == "" and g.phase == TableGame.Phase.MAIN and g.raider_hex == raider_was and g.command({"p": a, "verb": "raider", "at": quiet}) != "", "cavalieri: prima del primo attacco il 7 fa scartare ma il Razziatore non si muove")
	g.hand[a] = PackedInt32Array([2, 2, 2, 0, 0])
	g.goods[a] = PackedInt32Array([1, 1, 2])
	g.first_attack = true
	_k_roll(g, 1, 6, 0)
	check(g.discard_need[a] == 5 and g.command({"p": a, "verb": "discard", "cards": [2, 2, 0, 0, 0]}) != "" and g.command({"p": a, "verb": "discard", "cards": [1, 0, 0, 0, 0], "goods": [1, 0, 3]}) != "", "cavalieri: lo scarto deve tornare con il conto e con le carte che si hanno")
	var goods_bank_was: int = g.goods_bank[2]
	check(g.command({"p": a, "verb": "discard", "cards": [1, 1, 0, 0, 0], "goods": [1, 0, 2]}) == "" and g.goods[a] == PackedInt32Array([0, 1, 0]) and g.goods_bank[2] == goods_bank_was + 2 and g.phase == TableGame.Phase.RAIDER, "cavalieri: si scartano anche le merci; dopo il primo attacco il 7 muove il Razziatore")
	g.hand[b] = PackedInt32Array([0, 0, 0, 0, 0])
	g.goods[b] = PackedInt32Array([0, 0, 1])
	check(g.command({"p": a, "verb": "raider", "at": quiet, "victim": b}) == "" and g.goods[a][2] == 1 and g.goods[b][2] == 0 and g.phase == TableGame.Phase.MAIN, "cavalieri: il Razziatore ruba anche le merci")
	g.first_attack = false
	g.raider_hex = g.board.waste

	# --- Mura ---
	_k_blank(g)
	var line: Array = _k_line(g, 8)
	var lv: PackedInt32Array = line[0]
	var le: PackedInt32Array = line[1]
	check(lv.size() == 9 and le.size() == 8, "cavalieri: (prova) una fila di otto lati sulla plancia")
	for i: int in [0, 2, 4, 6]:
		_k_city(g, a, lv[i], 2)
	_k_city(g, a, lv[8], 1)
	g.hand[a] = PackedInt32Array([0, 0, 0, 7, 0])
	check(g.command({"p": a, "verb": "wall", "at": lv[8]}) != "" and g.command({"p": a, "verb": "wall", "at": lv[1]}) != "" and TableKnights.wall_spots(g, a).size() == 4, "cavalieri: le Mura vanno solo su una propria città")
	check(g.command({"p": a, "verb": "wall", "at": lv[0]}) == "" and g.hand[a][3] == 5 and g.command({"p": a, "verb": "wall", "at": lv[0]}) != "" and g.command({"p": a, "verb": "wall", "at": lv[2]}) == "" and g.command({"p": a, "verb": "wall", "at": lv[4]}) == "", "cavalieri: le Mura costano 2 Argilla, una per città")
	check(g.command({"p": a, "verb": "wall", "at": lv[6]}) != "" and TableKnights.walls_of(g, a) == 3 and TableKnights.hand_limit(g, a) == 13 and TableKnights.wall_spots(g, a).is_empty() and g.hand[a][3] == 1, "cavalieri: al massimo tre Mura, e il limite di mano sale a 13")

	# --- Sviluppi e Metropoli ---
	_k_blank(g)
	_k_city(g, a, lv[0], 1)
	g.goods[a] = PackedInt32Array([9, 9, 9])
	check(g.command({"p": a, "verb": "improve", "track": 0}) != "" and TableKnights.improvable(g, a).is_empty(), "cavalieri: senza città niente Sviluppi")
	_k_city(g, a, lv[0], 2)
	check(g.command({"p": a, "verb": "improve", "track": 3}) != "" and g.command({"p": b, "verb": "improve", "track": 0}) != "" and TableKnights.improvable(g, a).size() == 3 and TableKnights.improve_cost(g, a, 1) == 1, "cavalieri: lo Sviluppo lo compra chi è di turno, in un ramo che esiste")
	g.goods[a] = PackedInt32Array([0, 6, 0])
	var cloth_bank: int = g.goods_bank[1]
	check(TableKnights.card_ratio(g, a, 6) == 4 and g.command({"p": a, "verb": "improve", "track": 1}) == "" and g.command({"p": a, "verb": "improve", "track": 1}) == "" and g.goods[a][1] == 3 and g.command({"p": a, "verb": "improve", "track": 1}) == "" and g.goods[a][1] == 0 and g.improve[a][1] == 3 and g.goods_bank[1] == cloth_bank + 6, "cavalieri: il livello N costa N merci del ramo")
	g.goods[a] = PackedInt32Array([4, 1, 2])
	check(TableKnights.card_ratio(g, a, 5) == 2 and TableKnights.card_ratio(g, a, 7) == 2 and g.command({"p": a, "verb": "bank", "give": 5, "get": 2}) == "" and g.goods[a][0] == 2 and g.hand[a][2] == 1 and g.command({"p": a, "verb": "bank", "give": 6, "get": 2}) != "" and g.command({"p": a, "verb": "bank", "give": 7, "get": 6}) == "" and g.goods[a][1] == 2, "cavalieri: Commercio 3 scambia le merci 2 a 1 con la riserva")
	check(TableKnights.card_ratio(g, b, 5) == 4, "cavalieri: senza Commercio 3 le merci si scambiano 4 a 1")
	g.improve[a] = PackedInt32Array([3, 0, 0])
	g.goods[a] = PackedInt32Array([9, 0, 0])
	check(g.command({"p": a, "verb": "improve", "track": 0}) == "" and g.metro_holder[0] == a and g.metro_vertex[0] == lv[0] and g.pending.is_empty() and g.points(a) == 4 and g.points_detail(a)["metropolis"] == 2 and TableKnights.is_metropolis(g, lv[0]), "cavalieri: al livello 4 arriva la Metropoli (+2 punti); con una sola città va lì da sola")
	g.improve[a][1] = 3
	g.goods[a] = PackedInt32Array([0, 9, 0])
	check(g.command({"p": a, "verb": "improve", "track": 1}) != "" and g.improve[a][1] == 3, "cavalieri: per un'altra Metropoli serve una città che non ne ha")
	_k_city(g, a, lv[2], 2)
	_k_city(g, a, lv[4], 2)
	check(g.command({"p": a, "verb": "improve", "track": 1}) == "" and g.metro_holder[1] == a and g.metro_vertex[1] == -1 and TableKnights.pending_now(g)["kind"] == "metropolis" and TableKnights.pending_spots(g) == _k_sorted(PackedInt32Array([lv[2], lv[4]])) and g.points(a) == 10, "cavalieri: con più città la Metropoli chiede dove andare")
	check(g.command({"p": a, "verb": "metropolis", "at": lv[0]}) != "" and g.command({"p": a, "verb": "end"}) != "" and g.command({"p": a, "verb": "metropolis", "at": lv[4]}) == "" and g.metro_vertex[1] == lv[4] and g.pending.is_empty(), "cavalieri: la Metropoli va su una città che non ne ha già una")
	# Un altro arriva a 5 e la strappa a chi è rimasto a 4; a 5 è al sicuro.
	g.command({"p": a, "verb": "end"})
	g.phase = TableGame.Phase.MAIN
	_k_city(g, b, lv[6], 2)
	g.improve[b][0] = 3
	g.goods[b] = PackedInt32Array([9, 0, 0])
	check(g.current == b and g.command({"p": b, "verb": "improve", "track": 0}) == "" and g.metro_holder[0] == a and g.points(b) == 2, "cavalieri: arrivare a 4 dopo un altro non dà la Metropoli")
	check(g.command({"p": b, "verb": "improve", "track": 0}) == "" and g.improve[b][0] == 5 and g.metro_holder[0] == b and g.metro_vertex[0] == lv[6] and not TableKnights.is_metropolis(g, lv[0]) and g.points(b) == 4 and g.points(a) == 8, "cavalieri: chi arriva a 5 strappa la Metropoli a chi è fermo a 4")
	g.improve[a][0] = 4
	g.goods[a] = PackedInt32Array([5, 0, 0])
	g.current = a
	check(g.command({"p": a, "verb": "improve", "track": 0}) == "" and g.improve[a][0] == 5 and g.metro_holder[0] == b and g.command({"p": a, "verb": "improve", "track": 0}) != "", "cavalieri: una Metropoli a livello 5 non si perde più; il sesto livello non c'è")

	# --- Dado degli eventi: le carte progresso ---
	_k_blank(g)
	g.fleet = 0
	g.current = a
	g.improve[a][2] = 1
	g.improve[b][2] = 3
	g.improve[c][2] = 0
	g.improve[d][2] = 5
	var top_cards := PackedInt32Array()
	for i: int in 2:
		top_cards.append(g.progress_decks[2][g.progress_decks[2].size() - 1 - i])
	var points_in_top: int = (1 if TableKnights.is_point(top_cards[0]) else 0) + (1 if TableKnights.is_point(top_cards[1]) else 0)
	_k_roll(g, 1, 3, 2)
	check(g.progress[a].is_empty() and g.progress[c].is_empty() and g.progress[b].size() + g.point_cards[b] == 1 and g.progress[d].size() + g.point_cards[d] == 1 and g.progress_decks[2].size() == 16, "cavalieri: pesca chi ha livello L almeno 1 e dado rosso entro L+1")
	check((g.progress[b] == PackedInt32Array([top_cards[0]]) or (TableKnights.is_point(top_cards[0]) and g.point_cards[b] == 1)) and g.point_cards[b] + g.point_cards[d] == points_in_top, "cavalieri: si pesca in giro da chi ha tirato; le carte da 1 punto si rivelano subito")
	_k_roll(g, 2, 2, 2)
	check(g.progress[a].size() + g.point_cards[a] == 1 and g.progress[c].is_empty(), "cavalieri: con il dado rosso a 2 pesca anche chi è al livello 1")
	_k_roll(g, 1, 1, TableKnights.EVENT_FLEET)
	check(g.progress_decks[2].size() + g.progress[a].size() + g.progress[b].size() + g.progress[d].size() + g.point_cards[a] + g.point_cards[b] + g.point_cards[d] == 18 and g.fleet == 1, "cavalieri: con la faccia Flotta non si pesca")
	# Il punto rivelato e il limite di quattro carte.
	_k_blank(g)
	g.improve[a][2] = 5
	g.progress_decks[2].append(TableKnights.Card.POINT_D)
	_k_roll(g, 1, 1, 2)
	check(g.point_cards[a] == 1 and g.progress[a].is_empty() and g.points(a) == 1 and g.points_detail(a)["progress"] == 1, "cavalieri: la carta da 1 punto non resta in mano e vale subito")
	g.progress[a] = PackedInt32Array([TableKnights.Card.CRANE, TableKnights.Card.WALL, TableKnights.Card.SWAP, TableKnights.Card.GRAIN])
	g.progress_decks[2].append(TableKnights.Card.ORE)
	var deck_was: int = g.progress_decks[2].size()
	_k_roll(g, 1, 1, 2)
	check(g.progress[a].size() == 5 and TableKnights.pending_now(g)["kind"] == "progress_discard" and g.actor() == a and g.command({"p": a, "verb": "progress_discard", "kind": TableKnights.Card.TRAILS}) != "" and g.command({"p": a, "verb": "progress", "kind": TableKnights.Card.GRAIN}) != "", "cavalieri: la quinta carta progresso obbliga a scartarne una")
	check(g.command({"p": a, "verb": "progress_discard", "kind": TableKnights.Card.SWAP}) == "" and g.progress[a] == PackedInt32Array([TableKnights.Card.CRANE, TableKnights.Card.WALL, TableKnights.Card.GRAIN, TableKnights.Card.ORE]) and g.progress_decks[0][0] == TableKnights.Card.SWAP and g.progress_decks[2].size() == deck_was - 1 and g.pending.is_empty() and g.phase == TableGame.Phase.MAIN, "cavalieri: la carta scartata torna sotto il suo mazzo e il tiro riprende")

	# --- Sentinelle ---
	_k_blank(g)
	g.fleet = 0
	_k_city(g, a, lv[0], 1)
	g.edge_owner[le[0]] = a
	g.edge_owner[le[1]] = a
	var spots_now: PackedInt32Array = TableKnights.knight_spots(g, a)
	check(spots_now.has(lv[1]) and spots_now.has(lv[2]) and not spots_now.has(lv[0]) and not spots_now.has(lv[3]), "cavalieri: la Sentinella va su un angolo libero toccato da una propria rotta")
	check(g.command({"p": a, "verb": "knight", "at": lv[1]}) != "", "cavalieri: senza Fibre e Metalli niente Sentinella")
	g.hand[a] = PackedInt32Array([0, 5, 5, 0, 5])
	check(g.command({"p": a, "verb": "knight", "at": lv[3]}) != "" and g.command({"p": a, "verb": "knight", "at": lv[0]}) != "" and g.command({"p": b, "verb": "knight", "at": lv[1]}) != "", "cavalieri: non su una costruzione, non lontano dalle rotte, non fuori turno")
	check(g.command({"p": a, "verb": "knight", "at": lv[1]}) == "" and g.knight_owner[lv[1]] == a and g.knight_rank[lv[1]] == 1 and g.knight_active[lv[1]] == 0 and g.hand[a] == PackedInt32Array([0, 4, 5, 0, 4]) and TableKnights.strength(g, a) == 0, "cavalieri: la Sentinella costa 1 Fibre e 1 Metalli e nasce spenta")
	check(g.command({"p": a, "verb": "knight", "at": lv[1]}) != "" and g.command({"p": a, "verb": "knight", "at": lv[2]}) == "" and TableKnights.knight_spots(g, a).is_empty(), "cavalieri: una Sentinella per angolo")
	g.edge_owner[le[2]] = a
	check(g.command({"p": a, "verb": "knight", "at": lv[3]}) != "" and TableKnights.knight_why(g, a, lv[3]) != "", "cavalieri: al massimo due Sentinelle di grado 1")
	check(g.command({"p": a, "verb": "promote", "at": lv[1]}) == "" and g.knight_rank[lv[1]] == 2 and g.knight_active[lv[1]] == 0 and g.hand[a] == PackedInt32Array([0, 2, 5, 0, 2]) and g.command({"p": a, "verb": "promote", "at": lv[1]}) != "", "cavalieri: promuovere costa come arruolare, una volta per turno, e non cambia lo stato")
	check(g.command({"p": a, "verb": "knight_move", "from": lv[1], "at": lv[3]}) != "" and g.command({"p": a, "verb": "activate", "at": lv[1]}) == "" and g.hand[a][2] == 4 and g.knight_active[lv[1]] == 1 and TableKnights.strength(g, a) == 2 and g.command({"p": a, "verb": "activate", "at": lv[1]}) != "", "cavalieri: attivare costa 1 Nutrienti; una Sentinella spenta non agisce")
	check(not TableKnights.can_act(g, a, lv[1]) and g.command({"p": a, "verb": "knight_move", "from": lv[1], "at": lv[3]}) != "" and TableKnights.acting_knights(g, a).is_empty(), "cavalieri: la Sentinella attivata in questo turno agisce dal prossimo")
	g.turn += 4
	check(g.command({"p": a, "verb": "promote", "at": lv[1]}) != "" and TableKnights.promotable(g, a) == PackedInt32Array([lv[2]]), "cavalieri: il grado 3 chiede Difesa al livello 3")
	g.improve[a][2] = 3
	check(g.command({"p": a, "verb": "promote", "at": lv[1]}) == "" and g.knight_rank[lv[1]] == 3 and g.knight_active[lv[1]] == 1 and TableKnights.strength(g, a) == 3, "cavalieri: con Difesa 3 la Sentinella arriva al grado 3 e resta attiva")
	check(TableKnights.can_act(g, a, lv[1]) and TableKnights.knight_moves(g, a, lv[1]) == PackedInt32Array([lv[3]]) and g.command({"p": a, "verb": "knight_move", "from": lv[1], "at": lv[4]}) != "" and g.command({"p": a, "verb": "knight_move", "from": lv[1], "at": lv[2]}) != "", "cavalieri: la Sentinella si muove solo su angoli liberi della sua rete")
	check(g.command({"p": a, "verb": "knight_move", "from": lv[1], "at": lv[3]}) == "" and g.knight_owner[lv[1]] == -1 and g.knight_owner[lv[3]] == a and g.knight_rank[lv[3]] == 3 and g.knight_active[lv[3]] == 0, "cavalieri: dopo lo spostamento la Sentinella si spegne")
	# La Sentinella blocca chi vuole fondare e le rotte dei rivali.
	g.edge_owner[le[3]] = b
	g.edge_owner[le[4]] = b
	_k_city(g, b, lv[5], 1)
	g._update_routes()
	var side3: int = -1
	for e: int in g.board.vertex_edges[lv[3]]:
		if e != le[2] and e != le[3]:
			side3 = e
	var blocked_now: bool = not g.spot_free(lv[3]) and not g._reaches(b, lv[3], -1) and not TableKnights.knight_spots(g, b).has(lv[3]) and (side3 == -1 or not g.trail_edges(b).has(side3))
	g.edge_owner[le[2]] = b
	g._update_routes()
	var cut_len: int = g.route_len[b]
	TableKnights._clear(g, lv[3])
	g._update_routes()
	check(blocked_now and g._reaches(b, lv[3], -1) and (side3 == -1 or g.trail_edges(b).has(side3)), "cavalieri: sull'angolo di una Sentinella non si fonda e i rivali non passano")
	check(cut_len == 2 and g.route_len[b] == 3, "cavalieri: una Sentinella rivale spezza la rotta (%d poi %d)" % [cut_len, g.route_len[b]])
	# Scacciare: la Sentinella più debole va dove può (una sola via: da sola; più vie: sceglie; nessuna: persa).
	g.edge_owner[le[2]] = a
	TableKnights._place(g, a, lv[2], 2, 1)
	TableKnights._place(g, b, lv[3], 1, 1)
	check(TableKnights.knight_displaces(g, a, lv[2]) == PackedInt32Array([lv[3]]) and TableKnights.knight_moves(g, a, lv[2]).has(lv[1]), "cavalieri: si può scacciare una Sentinella rivale più debole raggiunta dalle proprie rotte")
	g.knight_rank[lv[3]] = 2
	check(TableKnights.knight_displaces(g, a, lv[2]).is_empty() and g.command({"p": a, "verb": "knight_move", "from": lv[2], "at": lv[3]}) != "", "cavalieri: una Sentinella di pari grado non si scaccia")
	g.knight_rank[lv[3]] = 1
	check(g.command({"p": a, "verb": "knight_move", "from": lv[2], "at": lv[3]}) == "" and g.knight_owner[lv[3]] == a and g.knight_active[lv[3]] == 0 and g.knight_owner[lv[4]] == b and g.knight_active[lv[4]] == 1 and g.pending.is_empty(), "cavalieri: la Sentinella scacciata va sull'unico angolo libero della sua rete e resta com'era")
	# Più vie: sceglie il padrone.
	TableKnights._clear(g, lv[3])
	TableKnights._clear(g, lv[4])
	TableKnights._place(g, a, lv[2], 2, 1)
	TableKnights._place(g, b, lv[3], 1, 0)
	g.edge_owner[le[5]] = b
	g.vertex_owner[lv[5]] = -1
	g.vertex_level[lv[5]] = 0
	check(g.command({"p": a, "verb": "knight_move", "from": lv[2], "at": lv[3]}) == "" and TableKnights.pending_now(g)["kind"] == "relocate" and g.actor() == b and TableKnights.pending_spots(g) == PackedInt32Array([lv[4], lv[5], lv[6]]) and TableKnights.knights_of(g, b).is_empty(), "cavalieri: con più angoli liberi il padrone sceglie dove mandare la Sentinella scacciata")
	check(g.command({"p": b, "verb": "relocate", "at": lv[1]}) != "" and g.command({"p": a, "verb": "relocate", "at": lv[5]}) != "" and g.command({"p": b, "verb": "relocate", "at": lv[6]}) == "" and g.knight_owner[lv[6]] == b and g.knight_rank[lv[6]] == 1 and g.knight_active[lv[6]] == 0 and g.pending.is_empty() and g.actor() == a, "cavalieri: la Sentinella scacciata si rimette sulla propria rete")
	# Nessuna via: persa.
	TableKnights._clear(g, lv[3])
	TableKnights._clear(g, lv[6])
	TableKnights._place(g, a, lv[2], 2, 1)
	TableKnights._place(g, b, lv[3], 1, 1)
	g.edge_owner[le[3]] = -1
	check(g.command({"p": a, "verb": "knight_move", "from": lv[2], "at": lv[3]}) == "" and TableKnights.knights_of(g, b).is_empty() and g.pending.is_empty(), "cavalieri: senza angoli liberi la Sentinella scacciata è persa")
	# Cacciare il Razziatore.
	_k_blank(g)
	var guard_v: int = g.board.hex_vertices[g.raider_hex][0]
	TableKnights._place(g, a, guard_v, 1, 1)
	_k_city(g, b, g.board.hex_vertices[quiet][0], 1)
	g.hand[b][0] = 1
	g.first_attack = false
	check(not TableKnights.can_chase(g, a, guard_v) and g.command({"p": a, "verb": "knight_chase", "at": guard_v}) != "", "cavalieri: prima del primo attacco il Razziatore non si caccia")
	g.first_attack = true
	check(TableKnights.can_chase(g, a, guard_v) and g.command({"p": a, "verb": "knight_chase", "at": guard_v}) == "" and g.phase == TableGame.Phase.RAIDER and g.knight_active[guard_v] == 0, "cavalieri: una Sentinella attiva accanto al Razziatore lo caccia e si spegne")
	check(g.command({"p": a, "verb": "raider", "at": quiet, "victim": b}) == "" and g.raider_hex == quiet and g.hand[a][0] == 1 and g.phase == TableGame.Phase.MAIN, "cavalieri: chi caccia il Razziatore lo sposta e ruba come sempre")
	g.raider_hex = g.board.waste
	g.first_attack = false

	# --- La Flotta ---
	# 1. Respinta, un solo migliore: gettone Difensore.
	_k_blank(g)
	g.fleet = 6
	g.attacks = 0
	g.repelled = 0
	_k_city(g, a, lv[0], 2)
	_k_city(g, b, lv[2], 2)
	TableKnights._place(g, a, lv[4], 2, 1)
	TableKnights._place(g, b, lv[5], 1, 1)
	TableKnights._place(g, c, lv[6], 3, 0)
	check(TableKnights.fleet_strength(g) == 2 and TableKnights.defence_total(g) == 3, "cavalieri: forza della Flotta = città, difesa = gradi delle Sentinelle attive")
	_k_roll(g, 1, 1, TableKnights.EVENT_FLEET)
	check(g.attacks == 1 and g.repelled == 1 and g.fleet == 0 and g.first_attack and g.defender[a] == 1 and g.defender[b] == 0 and g.points(a) == 3 and g.points_detail(a)["defender"] == 1 and g.pending.is_empty(), "cavalieri: Flotta respinta, il più forte da solo è Difensore (+1 punto)")
	check(TableKnights.strength(g, a) == 0 and TableKnights.strength(g, b) == 0 and g.knight_active[lv[4]] == 0 and g.vertex_level[lv[0]] == 2 and bool(g.last_attack["won"]) and g.last_attack["heroes"] == PackedInt32Array([a]), "cavalieri: dopo l'attacco tutte le Sentinelle si spengono")
	# 2. Respinta a pari merito: i pari pescano una carta a scelta.
	g.fleet = 6
	g.knight_active[lv[4]] = 1
	g.knight_rank[lv[4]] = 1
	g.knight_active[lv[5]] = 1
	_k_roll(g, 1, 1, TableKnights.EVENT_FLEET)
	check(g.attacks == 2 and g.repelled == 2 and g.defender[a] == 1 and g.pending.size() == 2 and g.actor() == a and TableKnights.pending_now(g)["kind"] == "draw" and g.phase == TableGame.Phase.ROLL, "cavalieri: a pari merito niente gettone, i più forti pescano una carta")
	var deck1: int = g.progress_decks[1].size()
	check(g.command({"p": b, "verb": "draw", "track": 1}) != "" and g.command({"p": a, "verb": "draw", "track": 5}) != "" and g.command({"p": a, "verb": "roll"}) != "" and g.command({"p": a, "verb": "draw", "track": 1}) == "" and g.progress[a].size() == 1 and g.progress_decks[1].size() == deck1 - 1 and g.actor() == b, "cavalieri: ognuno sceglie il mazzo, in giro da chi ha tirato")
	check(g.command({"p": b, "verb": "draw", "track": 1}) == "" and g.progress[b].size() == 1 and g.pending.is_empty() and g.phase == TableGame.Phase.MAIN and g.actor() == a, "cavalieri: finite le scelte il tiro riprende con la produzione")
	# 3. Sfondata: perde una città chi difende meno tra chi ne ha una senza Metropoli.
	_k_blank(g)
	g.fleet = 6
	_k_city(g, a, lv[0], 2)
	_k_city(g, b, lv[2], 2)
	_k_city(g, c, lv[4], 2)
	_k_city(g, d, lv[6], 2)
	g.walls[lv[2]] = 1
	g.metro_holder[0] = c
	g.metro_vertex[0] = lv[4]
	TableKnights._place(g, a, lv[1], 1, 1)
	TableKnights._place(g, d, lv[7], 1, 1)
	g.cities_left[b] = 3
	g.outposts_left[b] = 4
	_k_roll(g, 1, 1, TableKnights.EVENT_FLEET)
	check(g.attacks == 3 and g.repelled == 2 and not bool(g.last_attack["won"]) and g.vertex_level[lv[2]] == 1 and g.vertex_owner[lv[2]] == b and g.walls[lv[2]] == 0 and g.cities_left[b] == 4 and g.outposts_left[b] == 3 and g.sacked[b] == 1, "cavalieri: Flotta più forte, chi difende meno perde una città (torna avamposto) e le sue Mura")
	check(g.vertex_level[lv[4]] == 2 and g.vertex_level[lv[0]] == 2 and g.vertex_level[lv[6]] == 2 and g.sacked[c] == 0 and g.last_attack["losers"] == PackedInt32Array([b]) and g.defender == PackedInt32Array([0, 0, 0, 0]) and TableKnights.strength(g, a) == 0, "cavalieri: la Metropoli non si saccheggia, e chi ha difeso tiene le sue città")
	# Due città: sceglie il padrone; senza pedine di avamposto la città sparisce.
	_k_blank(g)
	g.fleet = 6
	_k_city(g, a, lv[0], 2)
	_k_city(g, a, lv[2], 2)
	_k_city(g, b, lv[4], 2)
	g.outposts_left[b] = 0
	g.current = a
	_k_roll(g, 1, 1, TableKnights.EVENT_FLEET)
	check(g.vertex_owner[lv[4]] == -1 and g.vertex_level[lv[4]] == 0 and TableKnights.pending_now(g)["kind"] == "sack" and g.actor() == a and TableKnights.pending_spots(g) == _k_sorted(PackedInt32Array([lv[0], lv[2]])), "cavalieri: a pari difesa perdono tutti; senza pedine di avamposto la città sparisce; con due città si sceglie")
	check(g.command({"p": a, "verb": "sack", "at": lv[4]}) != "" and g.command({"p": a, "verb": "sack", "at": lv[2]}) == "" and g.vertex_level[lv[2]] == 1 and g.vertex_level[lv[0]] == 2 and g.pending.is_empty() and g.phase == TableGame.Phase.MAIN, "cavalieri: la città ceduta la sceglie chi la perde")
	# Niente difensori e niente città: nessun premio.
	_k_blank(g)
	g.fleet = 6
	_k_roll(g, 1, 1, TableKnights.EVENT_FLEET)
	check(g.pending.is_empty() and g.defender == PackedInt32Array([0, 0, 0, 0]) and bool(g.last_attack["won"]), "cavalieri: senza città e senza Sentinelle l'attacco passa a vuoto")
	g.first_attack = false

	# --- Scambi con le merci ---
	_k_blank(g)
	g.current = a
	g.hand[a] = PackedInt32Array([2, 0, 0, 0, 0])
	g.goods[a] = PackedInt32Array([0, 4, 0])
	g.hand[b] = PackedInt32Array([0, 0, 1, 0, 0])
	g.goods[b] = PackedInt32Array([1, 0, 0])
	check(g.command({"p": a, "verb": "bank", "give": 6, "get": 4}) == "" and g.goods[a][1] == 0 and g.hand[a][4] == 1 and g.command({"p": a, "verb": "bank", "give": 6, "get": 4}) != "" and g.command({"p": a, "verb": "bank", "give": 0, "get": 8}) != "", "cavalieri: le merci si scambiano 4 a 1 con la riserva")
	check(g.command({"p": a, "verb": "offer", "with": b, "give": [1, 0, 0, 0, 0], "get": [0, 0, 0, 0, 0], "get_goods": [2, 0, 0]}) == "" and g.actor() == b and g.command({"p": b, "verb": "answer", "yes": true}) == "" and g.goods[b][0] == 1 and g.hand[a][0] == 2, "cavalieri: uno scambio che l'altro non può onorare salta")
	check(g.command({"p": a, "verb": "offer", "with": b, "give": [1, 0, 0, 0, 0], "get": [0, 0, 0, 0, 0], "give_goods": [0, 1, 0]}) != "" and g.command({"p": a, "verb": "offer", "with": b, "give": [0, 0, 0, 0, 0], "get": [0, 0, 0, 0, 0]}) != "", "cavalieri: non si offrono merci che non si hanno, né scambi a vuoto")
	check(g.command({"p": a, "verb": "offer", "with": b, "give": [1, 0, 0, 0, 0], "get": [0, 0, 1, 0, 0], "get_goods": [1, 0, 0]}) == "" and g.command({"p": b, "verb": "answer", "yes": true}) == "" and g.goods[a][0] == 1 and g.goods[b][0] == 0 and g.hand[a] == PackedInt32Array([1, 0, 1, 0, 1]) and g.hand[b] == PackedInt32Array([1, 0, 0, 0, 0]), "cavalieri: nelle proposte tra giocatori entrano anche le merci")
	check(g.command({"p": a, "verb": "offer", "with": b, "give": [1, 0, 0, 0, 0], "get": [1, 0, 0, 0, 0]}) != "" and g.command({"p": a, "verb": "offer", "with": b, "give": [1, 0, 0, 0, 0], "get": [0, 0, 0, 0, 0], "get_goods": [0, 0, 0]}) != "", "cavalieri: i vecchi comandi di scambio valgono ancora, con le stesse regole")

	# --- Le carte progresso, una per una ---
	# Trasmutatore: prima del tiro, decide i due dadi.
	_k_blank(g)
	check(_k_card(g, a, TableKnights.Card.DICE, {"a": 3, "b": 2}) != "", "carta Trasmutatore: non dopo il tiro")
	g.phase = TableGame.Phase.ROLL
	var serial: int = g.roll_serial
	check(_k_card(g, a, TableKnights.Card.DICE, {"a": 0, "b": 2}) != "" and _k_card(g, a, TableKnights.Card.GRAIN) != "" and _k_card(g, a, TableKnights.Card.DICE, {"a": 3, "b": 2}) == "" and g.dice == Vector2i(3, 2) and g.red_die == 2 and g.event_die >= 0 and g.roll_serial == serial + 1 and g.phase == TableGame.Phase.MAIN and g.progress[a].is_empty() and g.progress_decks[0][0] == TableKnights.Card.DICE, "carta Trasmutatore: prima del tiro decide i dadi di produzione, e torna sotto il mazzo")
	g.fleet = 0
	# Gru orbitale: uno Sviluppo con una merce in meno.
	_k_blank(g)
	_k_city(g, a, lv[0], 2)
	g.improve[a][2] = 2
	g.goods[a] = PackedInt32Array([0, 0, 2])
	check(TableKnights.improvable(g, a).is_empty() and TableKnights.progress_targets(g, a, TableKnights.Card.CRANE) == PackedInt32Array([0, 1, 2]) and _k_card(g, a, TableKnights.Card.CRANE, {"a": 5}) != "" and _k_card(g, a, TableKnights.Card.CRANE, {"a": 2}) == "" and g.improve[a][2] == 3 and g.goods[a][2] == 0, "carta Gru orbitale: lo Sviluppo costa una merce in meno")
	g.improve[a][0] = 2
	check(_k_card(g, a, TableKnights.Card.CRANE, {"a": 0}) != "" and g.improve[a][0] == 2, "carta Gru orbitale: le altre merci si pagano")
	# Genio civile: Mura gratis.
	check(_k_card(g, a, TableKnights.Card.WALL, {"at": lv[1]}) != "" and _k_card(g, a, TableKnights.Card.WALL, {"at": lv[0]}) == "" and g.walls[lv[0]] == 1 and g.hand_total(a) == 0 and _k_card(g, a, TableKnights.Card.WALL, {"at": lv[0]}) != "", "carta Genio civile: Mura senza pagare")
	# Riallineamento: scambia due numeri, non 2, 6, 8, 12.
	var free_hexes: PackedInt32Array = TableKnights.swap_hexes(g)
	var hot: int = -1
	for h: int in g.board.hexes.size():
		if g.board.token[h] == 6 or g.board.token[h] == 8:
			hot = h
	var first_token: int = g.board.token[free_hexes[0]]
	var other_hex: int = -1
	for h: int in free_hexes:
		if g.board.token[h] != first_token:
			other_hex = h
	var other_token: int = g.board.token[other_hex]
	var digest_before: String = g.digest()
	check(_k_card(g, a, TableKnights.Card.SWAP, {"a": free_hexes[0], "b": hot}) != "" and _k_card(g, a, TableKnights.Card.SWAP, {"a": free_hexes[0], "b": free_hexes[0]}) != "" and _k_card(g, a, TableKnights.Card.SWAP, {"a": g.board.waste, "b": other_hex}) != "" and _k_card(g, a, TableKnights.Card.SWAP, {"a": free_hexes[0], "b": other_hex}) == "" and g.board.token[free_hexes[0]] == other_token and g.board.token[other_hex] == first_token and g.digest() != digest_before, "carta Riallineamento: scambia i numeri di due caselle, mai 2, 6, 8 e 12")
	# Serre idroponiche e Trivelle profonde.
	_k_blank(g)
	var fertile: int = _k_hex(g, TableBoard.Terrain.FERTILE)
	check(_k_card(g, a, TableKnights.Card.GRAIN) != "", "carta Serre idroponiche: serve un Bassopiano accanto")
	_k_city(g, a, g.board.hex_vertices[fertile][0], 1)
	var fertile_cells: int = TableKnights.terrain_touch(g, a, TableBoard.Terrain.FERTILE)
	check(fertile_cells >= 1 and _k_card(g, a, TableKnights.Card.GRAIN) == "" and g.hand[a][2] == 2 * fertile_cells, "carta Serre idroponiche: 2 Nutrienti per ogni Bassopiano accanto")
	_k_city(g, a, g.board.hex_vertices[_k_hex(g, TableBoard.Terrain.PEAK)][0], 2)
	g.hand[a] = PackedInt32Array([0, 0, 0, 0, 0])
	var peak_cells: int = TableKnights.terrain_touch(g, a, TableBoard.Terrain.PEAK)
	check(peak_cells >= 1 and _k_card(g, a, TableKnights.Card.ORE) == "" and g.hand[a][4] == 2 * peak_cells, "carta Trivelle profonde: 2 Metalli per ogni casella Vette accanto")
	# Biostampa: città a prezzo ridotto.
	_k_blank(g)
	_k_city(g, a, lv[0], 1)
	g.outposts_left[a] = 4
	g.hand[a] = PackedInt32Array([0, 0, 1, 0, 1])
	check(_k_card(g, a, TableKnights.Card.CITY, {"at": lv[0]}) != "" and TableKnights.progress_targets(g, a, TableKnights.Card.CITY).is_empty(), "carta Biostampa: servono 2 Metalli e 1 Nutrienti")
	g.hand[a] = PackedInt32Array([0, 0, 1, 0, 2])
	check(_k_card(g, a, TableKnights.Card.CITY, {"at": lv[1]}) != "" and _k_card(g, a, TableKnights.Card.CITY, {"at": lv[0]}) == "" and g.vertex_level[lv[0]] == 2 and g.hand_total(a) == 0 and g.cities_left[a] == 3 and g.outposts_left[a] == 5, "carta Biostampa: l'avamposto diventa città pagando meno")
	# Archivio stellare e Carta dei coloni: non si giocano.
	check(_k_card(g, a, TableKnights.Card.POINT_S) != "" and _k_card(g, a, TableKnights.Card.POINT_D) != "", "carte da 1 punto: non si giocano")
	# Tracciatori: due rotte gratis.
	g.edge_owner[le[0]] = a
	g.trails_left[a] = 14
	check(_k_card(g, a, TableKnights.Card.TRAILS) == "" and g.free_trails == 2 and g.command({"p": a, "verb": "build_trail", "at": le[1]}) == "" and g.command({"p": a, "verb": "build_trail", "at": le[2]}) == "" and g.free_trails == 0 and g.hand_total(a) == 0 and g.command({"p": a, "verb": "build_trail", "at": le[3]}) != "", "carta Tracciatori: due rotte senza pagare")
	# Armaiolo: due promozioni gratis, con le regole di sempre.
	TableKnights._place(g, a, lv[1], 1, 0)
	TableKnights._place(g, a, lv[2], 1, 1)
	TableKnights._place(g, a, lv[3], 2, 0)
	check(_k_card(g, a, TableKnights.Card.PROMOTE, {"a": lv[1], "b": lv[1]}) != "" and _k_card(g, a, TableKnights.Card.PROMOTE, {"a": lv[3], "b": lv[1]}) != "" and _k_card(g, a, TableKnights.Card.PROMOTE, {"a": lv[1], "b": lv[2]}) != "" and g.knight_rank[lv[1]] == 1, "carta Armaiolo: non oltre due Sentinelle per grado, niente grado 3 senza Difesa 3")
	check(_k_card(g, a, TableKnights.Card.PROMOTE, {"a": lv[1], "b": -1}) == "" and g.knight_rank[lv[1]] == 2 and g.knight_active[lv[1]] == 0 and g.hand_total(a) == 0, "carta Armaiolo: una promozione senza pagare")
	g.improve[a][2] = 3
	g.turn += 4
	check(_k_card(g, a, TableKnights.Card.PROMOTE, {"a": lv[3], "b": lv[2]}) == "" and g.knight_rank[lv[3]] == 3 and g.knight_rank[lv[2]] == 2 and g.knight_active[lv[2]] == 1, "carta Armaiolo: due promozioni insieme")
	# Scalo franco: una risorsa a ogni rivale con merci, in cambio di una merce.
	_k_blank(g)
	g.hand[a] = PackedInt32Array([0, 2, 0, 0, 0])
	check(_k_card(g, a, TableKnights.Card.FORCE, {"a": 1}) != "", "carta Scalo franco: serve un rivale con merci")
	g.goods[b] = PackedInt32Array([1, 0, 2])
	g.goods[c] = PackedInt32Array([0, 1, 0])
	g.goods[d] = PackedInt32Array([1, 0, 0])
	check(_k_card(g, a, TableKnights.Card.FORCE, {"a": 0}) != "" and _k_card(g, a, TableKnights.Card.FORCE, {"a": 1}) == "" and g.hand[a][1] == 0 and g.goods[a] == PackedInt32Array([0, 1, 1]) and g.hand[b][1] == 1 and g.hand[c][1] == 1 and g.goods[b] == PackedInt32Array([1, 0, 1]) and g.goods[d] == PackedInt32Array([1, 0, 0]), "carta Scalo franco: dà una risorsa e riceve una merce, in giro, finché ne ha")
	# Mediatore: due carte a scelta da chi ha più punti.
	_k_blank(g)
	_k_city(g, b, lv[0], 2)
	g.hand[b] = PackedInt32Array([1, 0, 0, 0, 0])
	g.goods[b] = PackedInt32Array([0, 0, 2])
	g.hand[c] = PackedInt32Array([3, 0, 0, 0, 0])
	check(TableKnights.progress_targets(g, a, TableKnights.Card.TAKE2) == PackedInt32Array([b]) and _k_card(g, a, TableKnights.Card.TAKE2, {"victim": c, "a": 0, "b": 0}) != "" and _k_card(g, a, TableKnights.Card.TAKE2, {"victim": b, "a": 0, "b": 0}) != "" and _k_card(g, a, TableKnights.Card.TAKE2, {"victim": b, "a": 1, "b": 7}) != "", "carta Mediatore: solo a chi ha più punti, solo carte che ha")
	check(_k_card(g, a, TableKnights.Card.TAKE2, {"victim": b, "a": 7, "b": 7}) == "" and g.goods[a][2] == 2 and g.goods[b][2] == 0 and g.hand[b][0] == 1, "carta Mediatore: prende due carte a scelta, anche merci")
	check(_k_card(g, a, TableKnights.Card.TAKE2, {"victim": b, "a": 0, "b": -1}) == "" and g.hand[a][0] == 1 and g.hand_total(b) == 0 and TableKnights.progress_targets(g, a, TableKnights.Card.TAKE2).is_empty(), "carta Mediatore: se il rivale ha una carta sola prende quella")
	# Emporio: 2 a 1 su quella risorsa e 1 punto, finché non lo sposta un altro.
	_k_blank(g)
	var wild: int = _k_hex(g, TableBoard.Terrain.WILD)
	var shop_a: int = _k_inland(g, wild)
	_k_city(g, a, shop_a, 1)
	var shop_b: int = -1
	for v: int in g.board.hex_vertices[wild]:
		var rich: int = 0
		for h: int in g.board.vertex_hexes[v]:
			rich += 1 if g.board.terrain[h] < 5 else 0
		if v != shop_a and g.board.vertex_harbor[v] < 0 and rich >= 2:
			shop_b = v
	_k_city(g, b, shop_b, 1)
	g.hand[a] = PackedInt32Array([2, 0, 0, 0, 0])
	check(g.ratio(a, 0) == 4 and _k_card(g, a, TableKnights.Card.EMPORIUM, {"at": g.board.waste}) != "" and _k_card(g, a, TableKnights.Card.EMPORIUM, {"at": wild}) == "" and g.merchant_owner == a and g.merchant_hex == wild and g.ratio(a, 0) == 2 and g.ratio(b, 0) == 4 and g.points(a) == 2 and g.points_detail(a)["merchant"] == 1, "carta Emporio: 2 a 1 sulla risorsa della casella e 1 punto")
	check(g.command({"p": a, "verb": "bank", "give": 0, "get": 4}) == "" and g.hand[a] == PackedInt32Array([0, 0, 0, 0, 1]), "carta Emporio: lo scambio 2 a 1 passa dalla riserva")
	g.command({"p": a, "verb": "end"})
	g.phase = TableGame.Phase.MAIN
	check(g.current == b and _k_card(g, b, TableKnights.Card.EMPORIUM, {"at": wild}) != "", "carta Emporio: deve cambiare casella")
	var b_hexes: PackedInt32Array = TableKnights.emporium_hexes(g, b)
	check(not b_hexes.is_empty() and _k_card(g, b, TableKnights.Card.EMPORIUM, {"at": b_hexes[0]}) == "" and g.merchant_owner == b and g.points(a) == 1 and g.points(b) == 2, "carta Emporio: chi lo sposta si prende anche il punto")
	# Convoglio: 2 a 1 per un turno su una risorsa o una merce.
	_k_blank(g)
	g.current = a
	g.hand[a] = PackedInt32Array([0, 0, 0, 4, 0])
	g.goods[a] = PackedInt32Array([2, 0, 0])
	check(_k_card(g, a, TableKnights.Card.CONVOY, {"a": 9}) != "" and _k_card(g, a, TableKnights.Card.CONVOY, {"a": 3}) == "" and g.ratio(a, 3) == 2 and g.ratio(b, 3) == 4 and g.command({"p": a, "verb": "bank", "give": 3, "get": 0}) == "" and g.hand[a] == PackedInt32Array([1, 0, 0, 2, 0]), "carta Convoglio: una risorsa 2 a 1 per questo turno")
	check(_k_card(g, a, TableKnights.Card.CONVOY, {"a": 5}) == "" and TableKnights.card_ratio(g, a, 5) == 2 and g.command({"p": a, "verb": "bank", "give": 5, "get": 6}) == "" and g.goods[a] == PackedInt32Array([0, 1, 0]), "carta Convoglio: vale anche per una merce")
	g.command({"p": a, "verb": "end"})
	check(g.convoy.is_empty() and g.ratio(a, 3) == 4 and TableKnights.card_ratio(g, a, 5) == 4, "carta Convoglio: finisce con il turno")
	g.current = a
	g.phase = TableGame.Phase.MAIN
	# Requisizione ed Esclusiva.
	_k_blank(g)
	g.hand[b] = PackedInt32Array([0, 0, 0, 3, 0])
	g.hand[c] = PackedInt32Array([0, 0, 0, 1, 0])
	g.goods[b] = PackedInt32Array([0, 3, 0])
	g.goods[d] = PackedInt32Array([0, 1, 0])
	check(_k_card(g, a, TableKnights.Card.RES_MONO, {"a": 5}) != "" and _k_card(g, a, TableKnights.Card.RES_MONO, {"a": 3}) == "" and g.hand[a][3] == 3 and g.hand[b][3] == 1 and g.hand[c][3] == 0, "carta Requisizione: ogni rivale dà 2 di quella risorsa (o quelle che ha)")
	check(_k_card(g, a, TableKnights.Card.GOODS_MONO, {"a": 1}) != "" and _k_card(g, a, TableKnights.Card.GOODS_MONO, {"a": 6}) == "" and g.goods[a][1] == 2 and g.goods[b][1] == 2 and g.goods[d][1] == 0, "carta Esclusiva: ogni rivale dà 1 di quella merce")
	# Emissario: sposta il Razziatore e ruba a tutti quelli della casella.
	_k_blank(g)
	_k_city(g, b, g.board.hex_vertices[wild][0], 1)
	_k_city(g, c, g.board.hex_vertices[wild][2], 2)
	_k_city(g, a, g.board.hex_vertices[wild][4], 1)
	g.hand[b] = PackedInt32Array([0, 2, 0, 0, 0])
	g.goods[c] = PackedInt32Array([0, 0, 1])
	g.first_attack = false
	check(_k_card(g, a, TableKnights.Card.RAID_ALL, {"at": wild}) != "" and TableKnights.progress_targets(g, a, TableKnights.Card.RAID_ALL).is_empty(), "carta Emissario: non prima del primo attacco")
	g.first_attack = true
	check(_k_card(g, a, TableKnights.Card.RAID_ALL, {"at": g.raider_hex}) != "" and _k_card(g, a, TableKnights.Card.RAID_ALL, {"at": wild}) == "" and g.raider_hex == wild and g.hand[a][1] == 1 and g.goods[a][2] == 1 and g.hand[b][1] == 1 and g.goods[c][2] == 0 and g.phase == TableGame.Phase.MAIN, "carta Emissario: una carta da ogni rivale che ha costruito lì")
	g.raider_hex = g.board.waste
	g.first_attack = false
	# Diserzione: toglie una Sentinella rivale e ne mette una propria dello stesso grado.
	_k_blank(g)
	_k_city(g, a, lv[0], 1)
	g.edge_owner[le[0]] = a
	TableKnights._place(g, b, lv[5], 2, 1)
	TableKnights._place(g, a, lv[7], 1, 0)
	check(_k_card(g, a, TableKnights.Card.DEFECT, {"at": lv[7], "b": -1}) != "" and _k_card(g, a, TableKnights.Card.DEFECT, {"at": lv[5], "b": lv[4]}) != "" and _k_card(g, a, TableKnights.Card.DEFECT, {"at": lv[5], "b": lv[1]}) == "" and g.knight_owner[lv[5]] == -1 and g.knight_owner[lv[1]] == a and g.knight_rank[lv[1]] == 2 and g.knight_active[lv[1]] == 1 and g.hand_total(a) == 0, "carta Diserzione: la Sentinella rivale sparisce e ne nasce una propria uguale")
	TableKnights._place(g, b, lv[5], 3, 0)
	TableKnights._place(g, a, lv[6], 3, 0)
	TableKnights._place(g, a, lv[8], 3, 0)
	TableKnights._place(g, a, lv[3], 2, 0)
	g.edge_owner[le[1]] = a
	check(TableKnights._defect_rank(g, a, 3) == 1 and _k_card(g, a, TableKnights.Card.DEFECT, {"at": lv[5], "b": lv[2]}) == "" and g.knight_rank[lv[2]] == 1 and g.knight_active[lv[2]] == 0 and TableKnights.knights_of(g, b).is_empty(), "carta Diserzione: senza pedine di quel grado ne mette una più bassa")
	TableKnights._place(g, b, lv[5], 1, 0)
	check(_k_card(g, a, TableKnights.Card.DEFECT, {"at": lv[5], "b": -1}) == "" and TableKnights.knights_of(g, b).is_empty() and TableKnights.knights_of(g, a).size() == 6, "carta Diserzione: si può anche solo togliere")
	# Negoziatore: toglie una rotta aperta; la propria si rimette altrove.
	_k_blank(g)
	_k_city(g, a, lv[0], 1)
	_k_city(g, b, lv[8], 1)
	for i: int in [0, 1, 2]:
		g.edge_owner[le[i]] = a
	g.trails_left[a] = 12
	for i: int in [6, 7]:
		g.edge_owner[le[i]] = b
	g.trails_left[b] = 13
	check(TableKnights.open_trails(g) == _k_sorted(PackedInt32Array([le[2], le[6]])), "carta Negoziatore: sono aperte solo le rotte con un capo libero")
	check(_k_card(g, a, TableKnights.Card.UNTRAIL, {"at": le[0]}) != "" and _k_card(g, a, TableKnights.Card.UNTRAIL, {"at": le[6], "b": le[3]}) != "" and _k_card(g, a, TableKnights.Card.UNTRAIL, {"at": le[6]}) == "" and g.edge_owner[le[6]] == -1 and g.trails_left[b] == 14, "carta Negoziatore: toglie la rotta aperta di un rivale")
	var side: int = -1
	for e: int in g.trail_edges(a):
		if g.board.edge_a[e] != lv[3] and g.board.edge_b[e] != lv[3]:
			side = e
	check(side >= 0 and _k_card(g, a, TableKnights.Card.UNTRAIL, {"at": le[2], "b": le[2]}) != "" and _k_card(g, a, TableKnights.Card.UNTRAIL, {"at": le[2], "b": le[5]}) != "" and _k_card(g, a, TableKnights.Card.UNTRAIL, {"at": le[2], "b": side}) == "" and g.edge_owner[le[2]] == -1 and g.edge_owner[side] == a and g.trails_left[a] == 12, "carta Negoziatore: la propria rotta aperta si rimette altrove senza pagare")
	# Sotterfugio: scaccia una Sentinella rivale accanto a una propria rotta, senza Sentinelle proprie.
	_k_blank(g)
	_k_city(g, a, lv[0], 1)
	g.edge_owner[le[0]] = a
	g.edge_owner[le[1]] = a
	check(TableKnights.open_trails(g) == PackedInt32Array([le[1]]), "carta Negoziatore: (prova) la rotta in fondo è aperta")
	TableKnights._place(g, a, lv[2], 1, 0)
	check(TableKnights.open_trails(g).is_empty(), "carta Negoziatore: una rotta che arriva a una propria Sentinella non è aperta")
	TableKnights._clear(g, lv[2])
	g.edge_owner[le[2]] = b
	TableKnights._place(g, b, lv[2], 3, 1)
	TableKnights._place(g, b, lv[6], 1, 1)
	check(TableKnights.progress_targets(g, a, TableKnights.Card.DISPLACE) == PackedInt32Array([lv[2]]) and _k_card(g, a, TableKnights.Card.DISPLACE, {"at": lv[6]}) != "" and _k_card(g, a, TableKnights.Card.DISPLACE, {"at": lv[2]}) == "" and g.knight_owner[lv[2]] == -1 and g.knight_owner[lv[3]] == b and g.knight_rank[lv[3]] == 3 and g.knight_active[lv[3]] == 1, "carta Sotterfugio: scaccia una Sentinella rivale, che si sposta sulla sua rete")
	# Guasto indotto: chi ha almeno i punti di chi gioca scarta metà mano.
	_k_blank(g)
	_k_city(g, a, lv[0], 1)
	_k_city(g, b, lv[2], 2)
	_k_city(g, c, lv[4], 1)
	g.hand[a] = PackedInt32Array([6, 0, 0, 0, 0])
	g.hand[b] = PackedInt32Array([2, 0, 0, 0, 0])
	g.goods[b] = PackedInt32Array([0, 0, 3])
	g.hand[c] = PackedInt32Array([0, 3, 0, 0, 0])
	g.hand[d] = PackedInt32Array([5, 0, 0, 0, 0])
	var bank_before: int = g.bank[0]
	check(_k_card(g, a, TableKnights.Card.HALVE) == "" and g.phase == TableGame.Phase.DISCARD and g.discard_need[a] == 0 and g.discard_need[b] == 2 and g.discard_need[c] == 1 and g.discard_need[d] == 0, "carta Guasto indotto: scarta metà chi ha almeno i punti di chi gioca")
	check(g.command({"p": a, "verb": "end"}) != "" and g.command({"p": b, "verb": "discard", "cards": [2, 0, 0, 0, 0]}) == "" and g.phase == TableGame.Phase.DISCARD and g.command({"p": c, "verb": "discard", "cards": [0, 1, 0, 0, 0]}) == "" and g.phase == TableGame.Phase.MAIN and g.bank[0] == bank_before + 2 and g.raider_hex == g.board.waste and g.hand[a][0] == 6, "carta Guasto indotto: le carte vanno alla riserva e il turno riprende")
	g.hand[b] = PackedInt32Array([1, 0, 0, 0, 0])
	g.goods[b] = PackedInt32Array([0, 0, 0])
	g.hand[c] = PackedInt32Array([1, 0, 0, 0, 0])
	check(_k_card(g, a, TableKnights.Card.HALVE) != "", "carta Guasto indotto: non si gioca a vuoto")
	# Intercettazione: una carta progresso a scelta dal rivale.
	_k_blank(g)
	g.progress[b] = PackedInt32Array([TableKnights.Card.MUSTER, TableKnights.Card.GRAIN])
	check(TableKnights.progress_targets(g, a, TableKnights.Card.PEEK) == PackedInt32Array([b]) and _k_card(g, a, TableKnights.Card.PEEK, {"victim": c, "a": TableKnights.Card.GRAIN}) != "" and _k_card(g, a, TableKnights.Card.PEEK, {"victim": b, "a": TableKnights.Card.ORE}) != "" and _k_card(g, a, TableKnights.Card.PEEK, {"victim": b, "a": TableKnights.Card.GRAIN}) == "" and g.progress[a] == PackedInt32Array([TableKnights.Card.GRAIN]) and g.progress[b] == PackedInt32Array([TableKnights.Card.MUSTER]), "carta Intercettazione: prende una carta progresso a scelta")
	g.progress[a] = PackedInt32Array([TableKnights.Card.CRANE, TableKnights.Card.WALL, TableKnights.Card.SWAP, TableKnights.Card.GRAIN])
	check(_k_card(g, a, TableKnights.Card.PEEK, {"victim": b, "a": TableKnights.Card.MUSTER}) == "" and g.progress[a].size() == 5 and TableKnights.pending_now(g)["kind"] == "progress_discard" and g.command({"p": a, "verb": "progress_discard", "kind": TableKnights.Card.MUSTER}) == "" and g.progress[a].size() == 4, "carta Intercettazione: oltre le quattro carte se ne scarta una")
	# Adunata: attiva tutte le proprie Sentinelle.
	_k_blank(g)
	check(_k_card(g, a, TableKnights.Card.MUSTER) != "", "carta Adunata: servono Sentinelle spente")
	TableKnights._place(g, a, lv[1], 1, 0)
	TableKnights._place(g, a, lv[3], 2, 0)
	TableKnights._place(g, b, lv[5], 1, 0)
	check(_k_card(g, a, TableKnights.Card.MUSTER) == "" and TableKnights.strength(g, a) == 3 and TableKnights.strength(g, b) == 0 and g.hand_total(a) == 0 and TableKnights.acting_knights(g, a).is_empty(), "carta Adunata: attiva tutte le proprie Sentinelle senza pagare")
	# Patto di alleanza: chi ha più punti dà 2 carte a sua scelta.
	_k_blank(g)
	_k_city(g, a, lv[0], 1)
	_k_city(g, b, lv[2], 2)
	_k_city(g, c, lv[4], 1)
	_k_city(g, d, lv[6], 2)
	g.hand[b] = PackedInt32Array([0, 3, 0, 0, 0])
	g.goods[b] = PackedInt32Array([1, 0, 0])
	g.hand[c] = PackedInt32Array([4, 0, 0, 0, 0])
	g.hand[d] = PackedInt32Array([0, 0, 0, 0, 1])
	check(_k_card(g, a, TableKnights.Card.TRIBUTE) == "" and g.phase == TableGame.Phase.DISCARD and g.discard_to == a and g.discard_need[b] == 2 and g.discard_need[c] == 0 and g.discard_need[d] == 1 and g.actor() == mini(b, d), "carta Patto di alleanza: deve 2 carte chi ha più punti")
	check(g.command({"p": b, "verb": "discard", "cards": [0, 1, 0, 0, 0], "goods": [1, 0, 0]}) == "" and g.command({"p": d, "verb": "discard", "cards": [0, 0, 0, 0, 1]}) == "" and g.phase == TableGame.Phase.MAIN and g.hand[a] == PackedInt32Array([0, 1, 0, 0, 1]) and g.goods[a][0] == 1 and g.discard_to == -1, "carta Patto di alleanza: le carte scelte arrivano a chi l'ha giocata")
	g.hand[b] = PackedInt32Array([0, 0, 0, 0, 0])
	check(_k_card(g, a, TableKnights.Card.TRIBUTE) != "", "carta Patto di alleanza: non si gioca a vuoto")
	# Chi può giocare che cosa: fuori turno, in sospeso, senza la carta.
	_k_blank(g)
	g.progress[a] = PackedInt32Array([TableKnights.Card.RES_MONO, TableKnights.Card.TRIBUTE, TableKnights.Card.DICE])
	g.progress[b] = PackedInt32Array([TableKnights.Card.RES_MONO])
	check(TableKnights.progress_playable(g, a, TableKnights.Card.RES_MONO) and not TableKnights.progress_playable(g, a, TableKnights.Card.GOODS_MONO) and not TableKnights.progress_playable(g, a, TableKnights.Card.TRIBUTE) and not TableKnights.progress_playable(g, a, TableKnights.Card.DICE) and not TableKnights.progress_playable(g, b, TableKnights.Card.RES_MONO), "cavalieri: progress_playable dice quali carte si possono giocare adesso")
	check(g.command({"p": a, "verb": "progress", "kind": TableKnights.Card.GOODS_MONO, "a": 5}) != "" and g.command({"p": b, "verb": "progress", "kind": TableKnights.Card.RES_MONO, "a": 0}) != "" and g.command({"p": a, "verb": "progress", "kind": 99}) != "", "cavalieri: una carta la gioca chi ce l'ha, nel suo turno")
	check(g.command({"p": a, "verb": "progress", "kind": TableKnights.Card.RES_MONO, "a": 0}) == "" and g.progress[a].size() == 2, "cavalieri: la carta giocata lascia la mano")

	# --- Punti: niente guardia più grande; il traguardo ---
	_k_blank(g)
	g.current = a
	_k_city(g, a, lv[0], 2)
	_k_city(g, a, lv[2], 2)
	_k_city(g, a, lv[4], 1)
	g.metro_holder[0] = a
	g.metro_vertex[0] = lv[0]
	g.defender[a] = 2
	g.point_cards[a] = 1
	var detail: Dictionary = g.points_detail(a)
	check(g.points(a) == 10 and g.public_points(a) == 10 and detail["total"] == 10 and detail["cities"] == 4 and detail["outposts"] == 1 and detail["metropolis"] == 2 and detail["defender"] == 2 and detail["progress"] == 1 and detail["merchant"] == 0 and detail["guard"] == 0 and detail["cards"] == 0 and g.guard_holder == -1, "cavalieri: punti da città, Metropoli, Difensore e carte; niente guardia più grande")
	g.metro_holder[1] = a
	g.metro_vertex[1] = -1
	g.pending.append({"kind": "metropolis", "p": a, "track": 1})
	g.defender[a] = 3
	check(g.points(a) == 13 and g.phase == TableGame.Phase.MAIN and g.command({"p": a, "verb": "metropolis", "at": lv[2]}) == "" and g.phase == TableGame.Phase.OVER and g.winner == a and g.pending.is_empty(), "cavalieri: a 13 punti si vince, dopo aver fatto le scelte in sospeso")

	# --- Partite intere tra bot: finiscono, e il registro le rifà uguali ---
	var done: int = 0
	var replays: int = 0
	var clean: int = 0
	var differs: int = 0
	var sums: int = 0
	var knights_built: int = 0
	var cards_played: int = 0
	var improvements: int = 0
	var fleet_attacks: int = 0
	for s: int in range(1, 15):
		var bots := TableGame.new(s)
		bots.command({"p": s % 4, "verb": "expansion", "id": 2})
		if TableBot.play_out(bots) <= 0:
			continue
		done += 1
		replays += 1 if TableGame.replay(s, bots.record).digest() == bots.digest() else 0
		clean += 1 if bots.pending.is_empty() and bots.points(bots.winner) >= 13 and bots.roll_stage == 0 else 0
		var plain := TableGame.new(s)
		TableBot.play_out(plain)
		differs += 1 if plain.digest() != bots.digest() else 0
		# Le carte non si creano e non si distruggono: mani + riserva tornano sempre.
		var right: bool = true
		for r: int in 5:
			var total: int = bots.bank[r]
			for q: int in 4:
				total += bots.hand[q][r]
			right = right and total == TableGame.BANK_EACH and bots.bank[r] >= 0
		for k: int in 3:
			var total: int = bots.goods_bank[k]
			for q: int in 4:
				total += bots.goods[q][k]
			right = right and total == TableKnights.GOODS_EACH and bots.goods_bank[k] >= 0
		var cards_total: int = 0
		for t: int in 3:
			cards_total += bots.progress_decks[t].size()
		for q: int in 4:
			cards_total += bots.progress[q].size() + bots.point_cards[q]
			right = right and bots.progress[q].size() <= TableKnights.PROGRESS_LIMIT
			var board_cities: int = 0
			var board_outposts: int = 0
			for v: int in bots.vertex_owner.size():
				board_cities += 1 if bots.vertex_owner[v] == q and bots.vertex_level[v] == 2 else 0
				board_outposts += 1 if bots.vertex_owner[v] == q and bots.vertex_level[v] == 1 else 0
			right = right and board_cities + bots.cities_left[q] == TableGame.CITIES and board_outposts + bots.outposts_left[q] == TableGame.OUTPOSTS
			for rank: int in [1, 2, 3]:
				right = right and TableKnights.knight_count(bots, q, rank) <= TableKnights.KNIGHTS_PER_RANK
			right = right and TableKnights.walls_of(bots, q) <= TableKnights.WALLS_MAX
		for t: int in 3:
			var holder: int = bots.metro_holder[t]
			right = right and (holder == -1 or (bots.metro_vertex[t] >= 0 and bots.vertex_owner[bots.metro_vertex[t]] == holder and bots.vertex_level[bots.metro_vertex[t]] == 2 and bots.improve[holder][t] >= 4))
		sums += 1 if right and cards_total == 54 else 0
		fleet_attacks += bots.attacks
		for cmd: Dictionary in bots.record:
			knights_built += 1 if str(cmd["verb"]) == "knight" else 0
			cards_played += 1 if str(cmd["verb"]) == "progress" else 0
			improvements += 1 if str(cmd["verb"]) == "improve" else 0
	check(done == 14, "cavalieri: quattordici partite tra bot arrivano in fondo (%d)" % done)
	check(replays == 14, "cavalieri: stesso seme e stesso registro, stessa partita (%d)" % replays)
	check(clean == 14, "cavalieri: chi vince ha almeno 13 punti e non restano scelte in sospeso (%d)" % clean)
	check(differs == 14, "cavalieri: l'espansione entra nell'impronta della partita")
	check(sums == 14, "cavalieri: risorse, merci, carte progresso, pezzi e Metropoli tornano a fine partita (%d)" % sums)
	check(knights_built > 0 and cards_played > 0 and improvements > 0 and fleet_attacks > 0, "cavalieri: i bot arruolano Sentinelle, comprano Sviluppi, giocano carte e affrontano la Flotta (%d, %d, %d, %d)" % [knights_built, improvements, cards_played, fleet_attacks])
	return true


## Pirati ed Esploratori: una partita con le fondazioni già fatte dai bot, ferma al primo tiro.
func _x_game(game_seed: int, missions: int = 3) -> TableGame:
	var g := TableGame.new(game_seed)
	g.command({"p": 0, "verb": "expansion", "id": TableExplorers.ID})
	if missions != 3:
		g.command({"p": 0, "verb": "missions", "count": missions})
	var guard: int = 0
	while g.phase != TableGame.Phase.ROLL and guard < 400:
		g.command(TableBot.next_command(g, g.actor()))
		guard += 1
	return g


## Un lato che tocca il Vuoto su una casella (-1 = non ce n'è).
func _x_edge_of(g: TableGame, hex: int) -> int:
	for e: int in g.board.hex_edges[hex]:
		if g.board.edge_sea(e) and not TableExplorers.edge_unknown(g, e):
			return e
	return -1


func _x_hand(g: TableGame, p: int, cards: Array) -> void:
	for r: int in 5:
		g.bank[r] += g.hand[p][r] - int(cards[r])
		g.hand[p][r] = int(cards[r])


func test_table_esploratori() -> bool:
	var T := TableBoard.Terrain
	var X := TableExplorers
	# --- Il verbo, le missioni e il traguardo ---
	var o := TableGame.new(7)
	check(o.command({"p": 1, "verb": "missions", "count": 2}) != "" and o.record.is_empty(), "esploratori: le missioni senza l'espansione sono rifiutate")
	check(o.command({"p": 1, "verb": "events", "on": true}) == "" and o.command({"p": 2, "verb": "expansion", "id": 3}) == "" and o.expansion == 3 and o.missions == 3 and o.goal == 17 and not o.events_on, "esploratori: si accende con expansion 3, tre missioni, 17 punti, eventi spenti")
	check(o.command({"p": 0, "verb": "events", "on": true}) != "" and not o.events_on, "esploratori: gli eventi cosmici sono rifiutati")
	var goals: Array[int] = []
	for n: int in [0, 1, 2, 3]:
		o.command({"p": 0, "verb": "missions", "count": n})
		goals.append(o.goal)
	check(goals == [12, 14, 15, 17] and o.command({"p": 0, "verb": "missions", "count": 4}) != "" and o.command({"p": 0, "verb": "missions", "count": -1}) != "", "esploratori: 12, 14, 15, 17 punti secondo le missioni (%s)" % [goals])
	o.command({"p": 0, "verb": "goal", "points": 11})
	o.command({"p": 0, "verb": "missions", "count": 1})
	check(o.goal == 11 and o.missions == 1, "esploratori: un traguardo scelto a mano resta")
	o.command({"p": 0, "verb": "goal", "points": 14})
	check(o.command({"p": 0, "verb": "expansion", "id": 0}) == "" and o.goal == 10 and o.missions == 0, "esploratori: spenta, si torna a 10 punti e niente missioni")
	o.command({"p": 0, "verb": "expansion", "id": 3})
	check(o.command({"p": 0, "verb": "expansion", "id": 2}) == "" and o.goal == 13 and o.command({"p": 0, "verb": "expansion", "id": 3}) == "" and o.goal == 17, "esploratori: passando da e a Città e Cavalieri il traguardo segue (13, 17)")
	o.command({"p": o.current, "verb": "start_roll"})
	check(o.command({"p": 0, "verb": "missions", "count": 1}) != "" and o.missions == 3, "esploratori: le missioni si decidono prima del primo tiro")
	check(TableGame.EXPANSION_NAMES[3] == "Pirati ed Esploratori" and TableGame.EXPANSION_TEXT.size() == 4 and X.MISSION_NAMES.size() == 3 and X.CARGO_NAMES.size() == 4 and X.PERK_NAMES.size() == 3 and TableBoard.TERRAIN_NAMES.size() == T.size(), "esploratori: nomi e testi ci sono")

	# --- La plancia: 30 semi per 3 sistemi ---
	var boards: int = 0
	var shape_ok: int = 0
	var home_ok: int = 0
	var apart_ok: int = 0
	var nature_ok: int = 0
	var council_ok: int = 0
	var harbor_ok: int = 0
	var same_ok: int = 0
	var few_ok: int = 0
	for s: int in range(1, 31):
		for offer: Dictionary in TableSystem.offers(s):
			boards += 1
			var b: TableBoard = TableBoard.make(s, offer["mix"], offer["harbors"], offer["drop"], 3, 3)
			shape_ok += 1 if b.hexes.size() == 37 and b.vertex_pos.size() == 96 and b.edge_a.size() == 132 and b.hidden.size() == 37 and b.nature.size() == 37 and b.waste == -1 else 0
			var home: int = 0
			var kinds: Dictionary[int, bool] = {}
			var home_right: bool = true
			var apart: bool = true
			var sizes: Array[int] = [0, 0, 0]
			var counts: Dictionary[int, int] = {}
			var per_region: Array = [{}, {}, {}]
			var perks: Array[int] = []
			var banks: int = 0
			var banks_right: bool = true
			for h: int in 37:
				if b.island[h] == 0:
					home += 1
					kinds[b.terrain[h]] = true
					home_right = home_right and b.hidden[h] == 0 and b.sea[h] == 0 and b.terrain[h] < 5 and b.token[h] >= 2 and b.token[h] <= 12 and b.token[h] != 7 and b.region[h] == 0
				if b.hidden[h] == 1:
					sizes[b.region[h]] += 1
					counts[b.nature[h]] = int(counts.get(b.nature[h], 0)) + 1
					(per_region[b.region[h]] as Dictionary)[b.nature[h]] = true
					apart = apart and b.region[h] >= 1 and b.terrain[h] == T.UNKNOWN and b.shown_terrain(h) == T.UNKNOWN and b.token[h] == 0 and b.sea[h] == 0 and b.island[h] == -1 and not b.is_land(h)
					for n: int in b.hex_neighbors[h]:
						apart = apart and b.island[n] != 0 and (b.hidden[n] == 0 or b.region[n] == b.region[h])
					if b.nature[h] == T.COLONY:
						perks.append(b.perk[h])
				elif b.island[h] != 0:
					apart = apart and b.sea[h] == 1 and (b.terrain[h] == T.VOID or b.terrain[h] == T.PLASMA) and b.shown_terrain(h) == b.terrain[h]
					if b.terrain[h] == T.PLASMA:
						banks += 1
						banks_right = banks_right and b.token[h] > 0 and not b.hex_neighbors[h].has(b.council_hex)
			home_ok += 1 if home >= 9 and home <= 11 and kinds.size() == 5 and home_right and not b._hot_neighbors() else 0
			apart_ok += 1 if apart and sizes[0] == 0 and sizes[1] >= 5 and sizes[2] >= 5 else 0
			var lands: int = 0
			for t: int in 5:
				lands += int(counts.get(t, 0))
			perks.sort()
			var each: bool = true
			for k: int in [1, 2]:
				each = each and (per_region[k] as Dictionary).has(T.GOLD) and (per_region[k] as Dictionary).has(T.LAIR) and (per_region[k] as Dictionary).has(T.COLONY)
			nature_ok += 1 if int(counts.get(T.GOLD, 0)) == 2 and int(counts.get(T.LAIR, 0)) == 2 and int(counts.get(T.COLONY, 0)) == 3 and int(counts.get(T.PLASMA, 0)) == 1 and int(counts.get(T.VOID, 0)) <= 2 and lands >= 4 and perks == [0, 1, 2] and each and banks == 2 and b.reveal_tokens.size() >= lands + 4 else 0
			var void_near: int = 0
			for n: int in b.hex_neighbors[b.council_hex]:
				void_near += 1 if b.sea[n] == 1 else 0
			council_ok += 1 if b.island[b.council_hex] == 0 and void_near >= 2 and banks_right else 0
			var harbors_right: bool = b.harbor_edge.size() >= 7
			for e: int in b.harbor_edge:
				var on_home: bool = false
				for h: int in b.edge_hexes[e]:
					on_home = on_home or b.island[h] == 0
				harbors_right = harbors_right and on_home and b.edge_sea(e)
			harbor_ok += 1 if harbors_right else 0
			var twin: TableBoard = TableBoard.make(s, offer["mix"], offer["harbors"], offer["drop"], 3, 3)
			same_ok += 1 if twin.terrain == b.terrain and twin.nature == b.nature and twin.token == b.token and twin.hidden == b.hidden and twin.reveal_tokens == b.reveal_tokens and twin.council_hex == b.council_hex and twin.perk == b.perk else 0
			# Con meno missioni spariscono Colonie, Banchi di plasma e Covi, in quest'ordine.
			var right: bool = true
			for m: int in 3:
				var less: TableBoard = TableBoard.make(s, offer["mix"], offer["harbors"], offer["drop"], 3, m)
				var seen: Dictionary[int, int] = {}
				for h: int in 37:
					var t: int = less.nature[h] if less.hidden[h] == 1 else less.terrain[h]
					seen[t] = int(seen.get(t, 0)) + 1
				right = right and int(seen.get(T.COLONY, 0)) == 0 and int(seen.get(T.PLASMA, 0)) == (3 if m >= 2 else 0) and int(seen.get(T.LAIR, 0)) == (2 if m >= 1 else 0) and int(seen.get(T.GOLD, 0)) == 2
			few_ok += 1 if right else 0
	check(boards == 90 and shape_ok == boards, "esploratori: 37 caselle, niente Desolazione (%d su %d)" % [shape_ok, boards])
	check(home_ok == boards, "esploratori: terra di casa da 9 a 11 caselle scoperte, con le cinque risorse e i numeri (%d)" % home_ok)
	check(apart_ok == boards, "esploratori: due regioni inesplorate coperte, staccate da casa da almeno una casella di Vuoto (%d)" % apart_ok)
	check(nature_ok == boards, "esploratori: sotto i settori 2 Giacimenti, 2 Covi, 3 Colonie con i tre vantaggi, 1 Banco, terre; 2 Banchi accanto a casa (%d)" % nature_ok)
	check(council_ok == boards, "esploratori: il Consiglio sta a casa sul Vuoto e i Banchi non lo toccano (%d)" % council_ok)
	check(harbor_ok == boards, "esploratori: gli approdi stanno sulla costa di casa (%d)" % harbor_ok)
	check(same_ok == boards, "esploratori: stesso seme, stessa plancia e stessi settori (%d)" % same_ok)
	check(few_ok == boards, "esploratori: con meno missioni non ci sono Colonie, Banchi e Covi (%d)" % few_ok)

	# --- Fondazione: un avamposto e uno Spazioporto a testa, sulla terra di casa ---
	var g: TableGame = _x_game(11)
	var b: TableBoard = g.board
	var setup_right: bool = g.phase == TableGame.Phase.ROLL and g.turn == 1 and g.raider_hex == -1 and g.pirate_hex == -1 and g.pending.is_empty()
	for q: int in 4:
		var ports: PackedInt32Array = X.spaceports_of(g, q)
		var outposts: int = 0
		for v: int in g.vertex_owner.size():
			outposts += 1 if g.vertex_owner[v] == q and g.vertex_level[v] == 1 else 0
			setup_right = setup_right and (g.vertex_owner[v] == -1 or b.vertex_island(v) == 0)
		setup_right = setup_right and ports.size() == 1 and outposts == 1 and b.vertex_coast(ports[0]) and g.points(q) == 3 and g.outposts_left[q] == X.OUTPOSTS - 1 and g.cities_left[q] == X.SPACEPORTS - 1 and g.hand_total(q) >= 1
		setup_right = setup_right and X.ship_count(g, q) + (TableGame.TRAILS - g.trails_left[q]) == 2
		for s: int in X.ships_of(g, q):
			setup_right = setup_right and X.docked(g, s) and g.xship_moves[s] == X.SPEED and g.xship_cargo[s].is_empty()
	check(setup_right, "esploratori: dopo le fondazioni ognuno ha un avamposto con la rotta e uno Spazioporto sul Vuoto con rotta o Navetta, 3 punti")
	var p: int = g.current
	var q1: int = (p + 1) % 4
	check(X.ship_count(g, p) == 1, "esploratori: il bot fa partire una Navetta dallo Spazioporto")
	var s0: int = X.ships_of(g, p)[0]
	g.phase = TableGame.Phase.MAIN
	_x_hand(g, p, [6, 6, 6, 6, 6])
	var no_cards: bool = g.command({"p": p, "verb": "buy_dev"}) != "" and g.command({"p": p, "verb": "dev", "kind": 0}) != "" and g.command({"p": p, "verb": "build_city", "at": X.spaceports_of(g, p)[0]}) != "" and g.command({"p": p, "verb": "raider", "at": 0}) != "" and g.command({"p": p, "verb": "gold", "res": 0}) != "" and g.command({"p": p, "verb": "move_ship", "from": 0, "at": 1}) != ""
	check(no_cards and g.hand_total(p) == 30 and g.route_holder == -1 and g.guard_holder == -1 and g.dev_total(p) == 0, "esploratori: niente carte, città, Razziatore, rotta più lunga")

	# --- Spazioporto ---
	var mine: int = -1
	var inland: int = -1
	for v: int in g.vertex_owner.size():
		if g.vertex_owner[v] == p and g.vertex_level[v] == 1:
			mine = v
		if g.vertex_owner[v] == -1 and b.vertex_island(v) == 0 and not b.vertex_coast(v) and inland == -1:
			inland = v
	check(inland >= 0 and X.spaceport_why(g, p, inland) != "", "esploratori: lo Spazioporto nasce solo da un proprio avamposto")
	g.vertex_owner[inland] = p
	g.vertex_level[inland] = 1
	check(g.command({"p": p, "verb": "spaceport", "at": inland}) != "" and not X.spaceport_spots(g, p).has(inland), "esploratori: uno Spazioporto lontano dal Vuoto è rifiutato")
	g.vertex_owner[inland] = -1
	g.vertex_level[inland] = 0
	if not b.vertex_coast(mine):
		# L'avamposto del bot è nell'interno: per la prova lo si sposta sulla costa.
		g.vertex_owner[mine] = -1
		g.vertex_level[mine] = 0
		for v: int in g.vertex_owner.size():
			if g.spot_free(v) and b.vertex_island(v) == 0 and b.vertex_coast(v):
				mine = v
				break
		g.vertex_owner[mine] = p
		g.vertex_level[mine] = 1
	var before_points: int = g.points(p)
	_x_hand(g, p, [0, 0, 1, 0, 2])
	var poor: bool = g.command({"p": p, "verb": "spaceport", "at": mine}) != ""
	_x_hand(g, p, [0, 0, 2, 0, 2])
	check(poor and g.command({"p": p, "verb": "spaceport", "at": mine}) == "" and g.vertex_level[mine] == 2 and g.hand_total(p) == 0 and g.points(p) == before_points + 1 and g.cities_left[p] == X.SPACEPORTS - 2, "esploratori: Spazioporto per 2 Nutrienti e 2 Metalli, vale 2 punti")
	# Produce come un avamposto: 1 per casella vicina.
	var cell: int = -1
	for h: int in b.vertex_hexes[mine]:
		if b.terrain[h] < 5:
			cell = h
	var had: int = g.hand[p][b.terrain[cell]]
	var expected: int = 0
	for h: int in 37:
		if b.token[h] == b.token[cell] and b.terrain[h] == b.terrain[cell]:
			for v: int in b.hex_vertices[h]:
				expected += 1 if g.vertex_owner[v] == p else 0
	X._produce(g, b.token[cell])
	check(expected >= 1 and g.hand[p][b.terrain[cell]] == had + expected, "esploratori: lo Spazioporto prende 1 risorsa per casella, come un avamposto")

	# --- Navette: costruire ---
	var docks: PackedInt32Array = X.dock_edges(g, p)
	var far_edge: int = -1
	for e: int in b.edge_a.size():
		if b.edge_sea(e) and not docks.has(e) and far_edge == -1:
			far_edge = e
	_x_hand(g, p, [5, 5, 0, 0, 0])
	var ship_bad: bool = g.command({"p": p, "verb": "build_ship", "at": far_edge}) != "" and g.command({"p": q1, "verb": "build_ship", "at": docks[0]}) != ""
	var ship_ok: bool = g.command({"p": p, "verb": "build_ship", "at": docks[0]}) == "" and g.command({"p": p, "verb": "build_ship", "at": docks[docks.size() - 1]}) == ""
	check(ship_bad and ship_ok and X.ship_count(g, p) == 3 and g.hand[p][0] == 3 and g.hand[p][1] == 3 and g.xship_moves[X.ships_of(g, p)[2]] == X.SPEED, "esploratori: Navetta per 1 Biomassa e 1 Fibre accanto a un proprio Spazioporto, pronta a muovere")
	check(g.command({"p": p, "verb": "build_ship", "at": docks[0]}) != "" and X.ship_edges(g, p).is_empty() and X.ships(g).size() == g.xship_owner.size() and X.ships_on(g, docks[0]).size() >= 1, "esploratori: al massimo tre Navette, e più Navette possono stare sullo stesso lato")

	# --- Navette: muovere ---
	var from: int = g.xship_edge[s0]
	var steps: PackedInt32Array = X.sail_steps(g, s0)
	var reach: PackedInt32Array = X.ship_reach(g, p, s0)
	var reach_right: bool = not steps.is_empty() and not reach.is_empty()
	var dist: PackedInt32Array = X.sail_map(g, from)[0]
	for e: int in reach:
		var path: PackedInt32Array = X.ship_path(g, s0, e)
		reach_right = reach_right and b.edge_sea(e) and dist[e] >= 1 and dist[e] <= X.SPEED and path.size() == dist[e] and path[path.size() - 1] == e
	check(reach_right, "esploratori: ship_reach dà i lati raggiungibili con i passi rimasti e ship_path la strada")
	var not_near: int = -1
	for e: int in b.edge_a.size():
		if b.edge_sea(e) and not steps.has(e) and e != from and not_near == -1:
			not_near = e
	var plain_step: int = -1
	for e: int in steps:
		if not X.edge_unknown(g, e):
			plain_step = e
	check(g.command({"p": p, "verb": "sail", "ship": s0, "to": not_near}) != "" and g.command({"p": q1, "verb": "sail", "ship": s0, "to": plain_step}) != "" and g.command({"p": p, "verb": "sail", "ship": 99, "to": plain_step}) != "", "esploratori: un passo alla volta, solo con la propria Navetta")
	g.xship_moves[s0] = 1
	check(g.command({"p": p, "verb": "sail", "ship": s0, "to": plain_step}) == "" and g.xship_edge[s0] == plain_step and g.xship_moves[s0] == 0 and g.command({"p": p, "verb": "sail", "ship": s0, "to": from}) != "", "esploratori: ogni passo costa un passo, a zero la Navetta è ferma")
	var acts: Dictionary = X.ship_actions(g, p, s0)
	check(int(acts["moves"]) == 0 and (acts["steps"] as PackedInt32Array).is_empty() and acts.has("land") and acts.has("deliver") and acts.has("tribute_steps") and X.ship_actions(g, q1, s0)["cargo"] == PackedInt32Array(), "esploratori: ship_actions riassume quello che una Navetta può fare")

	# --- Esplorazione: ogni settore si scopre arrivandoci accanto ---
	var found: Dictionary[int, int] = {}
	var reveal_right: bool = true
	var reached: int = 0
	var hidden_start: int = X.hidden_left(g)
	for h: int in 37:
		if b.hidden[h] == 0:
			continue
		var target: int = -1
		var start: int = -1
		for u: int in b.hex_edges[h]:
			if not b.edge_sea(u):
				continue
			for n: int in X._steps_from(g, u):
				if not X.edge_unknown(g, n):
					target = u
					start = n
		if target == -1:
			continue
		reached += 1
		var nature: int = b.nature[h]
		var hand_before: int = g.hand_total(p)
		var credit_before: int = g.credits[p]
		var serial: int = g.reveal_serial
		g.xship_edge[s0] = start
		g.xship_moves[s0] = 3
		var why: String = g.command({"p": p, "verb": "sail", "ship": s0, "to": target})
		found[nature] = int(found.get(nature, 0)) + 1
		var land: bool = nature < 5
		reveal_right = reveal_right and why == "" and b.hidden[h] == 0 and b.terrain[h] == nature and b.shown_terrain(h) == nature and g.xship_moves[s0] == 0 and g.reveal_serial > serial and g.last_reveal.y == p
		reveal_right = reveal_right and g.hand_total(p) == hand_before + (1 if land else 0) and g.credits[p] == credit_before + (2 if nature == T.GOLD else 0)
		reveal_right = reveal_right and (b.token[h] > 0) == (land or nature == T.GOLD or nature == T.PLASMA) and (b.sea[h] == 1) == (nature == T.VOID or nature == T.PLASMA) and b.is_land(h) == (nature != T.VOID and nature != T.PLASMA)
		if land:
			reveal_right = reveal_right and g.hand[p][nature] >= 1
	check(reveal_right and reached >= hidden_start - 2 and X.hidden_left(g) == hidden_start - reached, "esploratori: un passo accanto a un settore lo scopre, ferma la Navetta e dà 1 risorsa o 2 Crediti (%d settori su %d)" % [reached, hidden_start])
	check(found.has(T.GOLD) and found.has(T.LAIR) and found.has(T.COLONY) and found.has(T.PLASMA), "esploratori: sotto i settori c'erano Giacimenti, Covi, Colonie e Banchi (%s)" % [found])
	for h: int in 37:
		b.reveal(h)

	# --- Pionieri ---
	var dock: int = X.dock_edges(g, p)[0]
	g.xship_edge[s0] = plain_step
	_x_hand(g, p, [2, 2, 2, 2, 0])
	var away: bool = g.command({"p": p, "verb": "settler", "ship": s0}) != ""
	g.xship_edge[s0] = dock
	var left_before: int = g.outposts_left[p]
	check(away and g.command({"p": p, "verb": "settler", "ship": s0}) == "" and g.xship_cargo[s0] == PackedInt32Array([X.Cargo.SETTLER]) and g.hand_total(p) == 4 and g.outposts_left[p] == left_before - 1, "esploratori: il Pioniere costa come un avamposto e si imbarca allo Spazioporto")
	var shore: int = -1
	var shore_vertex: int = -1
	for e: int in b.edge_a.size():
		if not b.edge_sea(e):
			continue
		for v: int in [b.edge_a[e], b.edge_b[e]]:
			if g.spot_free(v) and b.vertex_island(v) > 0:
				shore = e
				shore_vertex = v
	var other_end: int = b.edge_other(shore, shore_vertex)
	var elsewhere: int = -1
	for v: int in g.vertex_owner.size():
		if g.spot_free(v) and v != shore_vertex and v != other_end and elsewhere == -1:
			elsewhere = v
	g.xship_edge[s0] = shore
	var points_before: int = g.points(p)
	var wrong: bool = g.command({"p": p, "verb": "land", "ship": s0, "at": elsewhere}) != ""
	check(shore >= 0 and wrong and X.land_spots(g, s0).has(shore_vertex) and g.command({"p": p, "verb": "land", "ship": s0, "at": shore_vertex}) == "" and g.vertex_owner[shore_vertex] == p and g.vertex_level[shore_vertex] == 1 and g.points(p) == points_before + 1 and g.xship_cargo[s0].is_empty() and g.xship_edge[s0] == shore, "esploratori: il Pioniere scende a un capo del lato e fonda un avamposto, la Navetta resta")
	check(g.command({"p": p, "verb": "land", "ship": s0, "at": other_end}) != "" and not g.trail_edges(p).is_empty(), "esploratori: senza Pioniere non si sbarca; dal nuovo avamposto partono le rotte")
	# Una rotta di terra alla vecchia maniera sulla terra nuova.
	_x_hand(g, p, [1, 0, 0, 1, 0])
	var trail_a: int = -1
	for e: int in b.vertex_edges[shore_vertex]:
		if g.trail_edges(p).has(e):
			trail_a = e
	check(trail_a >= 0 and g.command({"p": p, "verb": "build_trail", "at": trail_a}) == "" and g.edge_owner[trail_a] == p and g.hand_total(p) == 0, "esploratori: le rotte di terra funzionano sulle terre raggiunte")

	# --- Equipaggi e carico ---
	g.xship_edge[s0] = plain_step
	_x_hand(g, p, [0, 3, 0, 0, 3])
	var crew_away: bool = g.command({"p": p, "verb": "crew", "ship": s0}) != ""
	g.xship_edge[s0] = dock
	var two: bool = g.command({"p": p, "verb": "crew", "ship": s0}) == "" and g.command({"p": p, "verb": "crew", "ship": s0}) == ""
	check(crew_away and two and g.hand[p][1] == 1 and g.hand[p][4] == 1 and X.cargo_free(g, s0) == 0 and g.command({"p": p, "verb": "crew", "ship": s0}) != "" and g.command({"p": p, "verb": "settler", "ship": s0}) != "", "esploratori: l'Equipaggio costa 1 Fibre e 1 Metalli; una Navetta porta due carichi")

	# --- Covi ---
	var lairs: Array[int] = []
	var colonies: Array[int] = []
	var bank_hexes: Array[int] = []
	var gold_hex: int = -1
	for h: int in 37:
		if b.terrain[h] == T.LAIR and _x_edge_of(g, h) >= 0:
			lairs.append(h)
		if b.terrain[h] == T.COLONY and _x_edge_of(g, h) >= 0:
			colonies.append(h)
		if b.terrain[h] == T.PLASMA:
			bank_hexes.append(h)
		if b.terrain[h] == T.GOLD:
			gold_hex = h
	check(lairs.size() == 2 and colonies.size() >= 2 and bank_hexes.size() == 3 and gold_hex >= 0, "esploratori: Covi, Colonie e Banchi scoperti sono raggiungibili dal Vuoto")
	var far_from: bool = g.command({"p": p, "verb": "unload_crew", "ship": s0, "hex": lairs[0]}) != ""
	g.xship_edge[s0] = _x_edge_of(g, lairs[0])
	var credit0: int = g.credits[p]
	var first_two: bool = g.command({"p": p, "verb": "unload_crew", "ship": s0, "hex": lairs[0]}) == "" and g.command({"p": p, "verb": "unload_crew", "ship": s0, "hex": lairs[0]}) == ""
	var open_still: bool = g.lair_crews[lairs[0]].size() == 2 and b.terrain[lairs[0]] == T.LAIR and g.mission_points[p][0] == 0 and g.command({"p": p, "verb": "unload_crew", "ship": s0, "hex": lairs[0]}) != ""
	g.xship_cargo[s0].append(X.Cargo.CREW)
	var third: bool = g.command({"p": p, "verb": "unload_crew", "ship": s0, "hex": lairs[0]}) == ""
	check(far_from and first_two and open_still and third and g.mission_points[p][0] == 3 and g.credits[p] == credit0 + 2 and b.terrain[lairs[0]] == T.GOLD and b.token[lairs[0]] > 0 and g.lairs_conquered == 1 and g.lair_crews[lairs[0]].is_empty(), "esploratori: al terzo Equipaggio il Covo cade: 1 punto missione l'uno, 2 Crediti, e diventa Giacimento")
	g.lair_crews[lairs[1]] = PackedInt32Array([q1, q1])
	g.xship_edge[s0] = _x_edge_of(g, lairs[1])
	g.xship_cargo[s0].append(X.Cargo.CREW)
	var q_credit: int = g.credits[q1]
	check(g.command({"p": p, "verb": "unload_crew", "ship": s0, "hex": lairs[1]}) == "" and g.mission_points[q1][0] == 2 and g.mission_points[p][0] == 4 and g.credits[q1] == q_credit + 2 and g.credits[p] == credit0 + 2, "esploratori: i 2 Crediti vanno a chi ha messo più Equipaggi, i punti a ognuno per i suoi")
	check(X.encomio(g, 0) == p and g.points(p) == points_before + 1 + 4 + 1, "esploratori: i punti missione contano e chi è in testa da solo ha l'Encomio (+1)")

	# --- Giacimenti e Crediti ---
	_x_hand(g, p, [0, 0, 0, 0, 0])
	for q: int in 4:
		g.credits[q] = 0
	var gold_v: PackedInt32Array = b.hex_vertices[gold_hex]
	for v: int in gold_v:
		g.vertex_owner[v] = -1
		g.vertex_level[v] = 0
	g.vertex_owner[gold_v[0]] = p
	g.vertex_level[gold_v[0]] = 1
	g.vertex_owner[gold_v[3]] = q1
	g.vertex_level[gold_v[3]] = 2
	var hands: Array[int] = []
	for q: int in 4:
		hands.append(g.hand_total(q))
	X._produce(g, b.token[gold_hex])
	var credit_right: bool = g.credits[p] >= 1 and g.credits[q1] >= 2
	for q: int in 4:
		var got: int = g.hand_total(q) - hands[q]
		var from_gold: int = 0
		for item: Vector3i in g.last_gold:
			from_gold += item.z if item.y == q else 0
		credit_right = credit_right and g.credits[q] == from_gold + (1 if got == 0 and from_gold == 0 else 0) and g.last_credits[q] == g.credits[q]
	check(credit_right, "esploratori: il Giacimento dà 1 Credito per avamposto e 2 per Spazioporto; chi non riceve niente prende 1 Credito")
	_x_hand(g, p, [0, 0, 0, 0, 0])
	g.credits[p] = 3
	check(g.command({"p": p, "verb": "credit_buy", "res": 4}) == "" and g.hand[p][4] == 1 and g.credits[p] == 1 and g.command({"p": p, "verb": "credit_buy", "res": 4}) != "" and g.command({"p": q1, "verb": "credit_buy", "res": 4}) != "", "esploratori: 2 Crediti comprano una risorsa a scelta, nel proprio turno")
	g.credits[p] = 50
	check(g.hand_total(p) == 1, "esploratori: i Crediti non sono carte in mano")
	g.credits[p] = 0

	# --- Plasma ---
	var bank_hex: int = bank_hexes[0]
	g.xship_cargo[s0] = PackedInt32Array()
	g.xship_edge[s0] = _x_edge_of(g, bank_hex)
	g.plasma_at[bank_hex] = 0
	var empty_bank: bool = g.command({"p": p, "verb": "load", "ship": s0, "hex": bank_hex}) != ""
	X._produce(g, b.token[bank_hex])
	X._produce(g, b.token[bank_hex])
	var appeared: bool = g.plasma_at[bank_hex] == 1
	var loaded: bool = g.command({"p": p, "verb": "load", "ship": s0, "hex": bank_hex}) == "" and g.plasma_at[bank_hex] == 0 and g.xship_cargo[s0] == PackedInt32Array([X.Cargo.PLASMA])
	check(empty_bank and appeared and loaded and g.command({"p": p, "verb": "load", "ship": s0, "hex": bank_hex}) != "", "esploratori: il Plasma compare quando esce il numero del Banco (uno solo) e si carica da un suo lato")
	var early: bool = g.command({"p": p, "verb": "deliver", "ship": s0}) != ""
	var council_edge: int = X.council_edges(g)[0]
	g.xship_edge[s0] = council_edge
	check(early and X.can_deliver(g, s0) and g.command({"p": p, "verb": "deliver", "ship": s0}) == "" and g.mission_points[p][1] == 1 and g.plasma_delivered[p] == 1 and g.xship_cargo[s0].is_empty() and g.command({"p": p, "verb": "deliver", "ship": s0}) != "", "esploratori: il Plasma consegnato al Consiglio vale 1 punto missione")

	# --- Spezie e vantaggi ---
	var colony: int = colonies[0]
	g.xship_cargo[s0] = PackedInt32Array([X.Cargo.CREW, X.Cargo.CREW])
	g.xship_edge[s0] = _x_edge_of(g, colony)
	var perk: int = b.perk[colony]
	var traded: bool = g.command({"p": p, "verb": "trade_crew", "ship": s0, "hex": colony}) == ""
	check(traded and g.xship_cargo[s0].count(X.Cargo.SPICE) == 1 and g.xship_cargo[s0].count(X.Cargo.CREW) == 1 and X.has_perk(g, p, perk) and not X.has_perk(g, q1, perk) and g.command({"p": p, "verb": "trade_crew", "ship": s0, "hex": colony}) != "" and X.colony_hexes(g, s0).is_empty(), "esploratori: un Equipaggio in Colonia dà una Spezia e il vantaggio, una volta sola per Colonia")
	g.xship_edge[s0] = council_edge
	check(g.command({"p": p, "verb": "deliver", "ship": s0}) == "" and g.mission_points[p][2] == 1 and g.spice_delivered[p] == 1 and g.xship_cargo[s0] == PackedInt32Array([X.Cargo.CREW]), "esploratori: la Spezia consegnata vale 1 punto missione")
	g.perks[p] = 0
	var plain_perks: bool = X.speed(g, p) == 4 and X.fight_need(g, p) == 4 and not X.can_tribute(g, p)
	g.perks[p] = 7
	check(plain_perks and X.speed(g, p) == 5 and X.fight_need(g, p) == 3 and X.can_tribute(g, p), "esploratori: i tre vantaggi: 5 passi, Corsaro battuto con 3, un tributo gratis")
	g.perks[p] = 0
	var detail: Dictionary = g.points_detail(p)
	check(int(detail["missions"]) == 6 and int(detail["encomi"]) == 3 and int(detail["spaceports"]) == 2 * int(detail["spaceport_count"]) and int(detail["total"]) == g.points(p) and int(detail["total"]) == int(detail["outposts"]) + int(detail["spaceports"]) + int(detail["missions"]) + int(detail["encomi"]), "esploratori: il dettaglio dei punti torna (%s)" % [detail])
	g.mission_points[q1][1] = 1
	check(X.encomio(g, 1) == -1 and X.encomio(g, 2) == p and X.encomio(g, 0) == p, "esploratori: a pari merito l'Encomio non è di nessuno")
	g.mission_points[q1][1] = 0

	# --- Il Corsaro: mossa, furto, tributo, scontro ---
	g.xship_cargo[s0] = PackedInt32Array()
	var lane: int = -1
	var lane_edge: int = -1
	var lane_from: int = -1
	for h: int in 37:
		if b.sea[h] == 0:
			continue
		for e: int in b.hex_edges[h]:
			for n: int in X._steps_from(g, e):
				if not b.hex_edges[h].has(n) and lane == -1:
					lane = h
					lane_edge = e
					lane_from = n
	if X.ship_count(g, q1) == 0:
		X._new_ship(g, q1, lane_edge)
	var q_ship: int = X.ships_of(g, q1)[0]
	g.xship_edge[q_ship] = lane_edge
	for s: int in g.xship_owner.size():
		if s != q_ship and b.hex_edges[lane].has(g.xship_edge[s]):
			g.xship_edge[s] = lane_from
	_x_hand(g, q1, [1, 1, 1, 0, 0])
	_x_hand(g, p, [0, 0, 0, 0, 0])
	g.phase = TableGame.Phase.RAIDER
	var land_cell: int = b.council_hex
	var pirate_bad: bool = g.command({"p": p, "verb": "pirate", "at": land_cell, "victim": -1}) != "" and g.command({"p": p, "verb": "pirate", "at": lane, "victim": -1}) != "" and g.command({"p": p, "verb": "raider", "at": land_cell, "victim": -1}) != "" and g.command({"p": q1, "verb": "pirate", "at": lane, "victim": p}) != ""
	check(pirate_bad and g.can_pirate() and g.pirate_hexes().has(lane) and g.pirate_victims(lane, p) == PackedInt32Array([q1]) and g.command({"p": p, "verb": "pirate", "at": lane, "victim": q1}) == "" and g.pirate_hex == lane and g.hand_total(p) == 1 and g.hand_total(q1) == 2 and g.phase == TableGame.Phase.MAIN, "esploratori: dopo il 7 il Corsaro va nel Vuoto e ruba a chi ha una Navetta su quella casella")
	g.xship_edge[s0] = lane_from
	g.xship_moves[s0] = 4
	g.credits[p] = 0
	var blocked: bool = g.command({"p": p, "verb": "sail", "ship": s0, "to": lane_edge}) != "" and g.command({"p": p, "verb": "sail", "ship": s0, "to": lane_edge, "tribute": true}) != "" and X.needs_tribute(g, s0, lane_edge) and not X.ship_reach(g, p, s0).has(lane_edge) and X.ship_reach(g, p, s0, true).has(lane_edge)
	g.credits[p] = 2
	var paid: bool = g.command({"p": p, "verb": "sail", "ship": s0, "to": lane_edge, "tribute": true}) == "" and g.credits[p] == 1 and g.xship_edge[s0] == lane_edge
	var leave: bool = g.command({"p": p, "verb": "sail", "ship": s0, "to": lane_from}) != "" and g.command({"p": p, "verb": "sail", "ship": s0, "to": lane_from, "tribute": true}) == "" and g.credits[p] == 0
	check(blocked and paid and leave, "esploratori: per arrivare su un lato del Corsaro o partirne serve 1 Credito di tributo a passo")
	g.perks[p] = 1 << X.Perk.TRIBUTE
	g.tribute_used = false
	var free_once: bool = g.command({"p": p, "verb": "sail", "ship": s0, "to": lane_edge, "tribute": true}) == "" and g.tribute_used and g.credits[p] == 0 and g.command({"p": p, "verb": "sail", "ship": s0, "to": lane_from, "tribute": true}) != ""
	check(free_once, "esploratori: con il Salvacondotto un tributo per turno è gratis")
	g.perks[p] = 0
	var no_crew: bool = g.command({"p": p, "verb": "fight", "ship": s0}) != ""
	g.xship_cargo[s0] = PackedInt32Array([X.Cargo.CREW])
	var wins: int = 0
	var losses: int = 0
	var fight_right: bool = no_crew and X.can_fight(g, s0)
	for i: int in 40:
		g.pirate_hex = lane
		g.xship_moves[s0] = 2
		g.credits[p] = 0
		g.perks[p] = (1 << X.Perk.FIGHT) if i >= 20 else 0
		fight_right = fight_right and g.command({"p": p, "verb": "fight", "ship": s0}) == ""
		var die: int = int(g.last_fight["die"])
		var won: bool = bool(g.last_fight["won"])
		fight_right = fight_right and won == (die >= (3 if i >= 20 else 4)) and int(g.last_fight["need"]) == (3 if i >= 20 else 4)
		if won:
			wins += 1
			fight_right = fight_right and g.pirate_hex == -1 and g.credits[p] == 1 and g.xship_moves[s0] == 2 and g.command({"p": p, "verb": "fight", "ship": s0}) != ""
		else:
			losses += 1
			fight_right = fight_right and g.pirate_hex == lane and g.credits[p] == 0 and g.xship_moves[s0] == 0 and g.command({"p": p, "verb": "fight", "ship": s0}) != ""
	g.perks[p] = 0
	check(fight_right and wins > 0 and losses > 0 and g.xship_cargo[s0] == PackedInt32Array([X.Cargo.CREW]), "esploratori: con un Equipaggio si affronta il Corsaro: 4 o più lo scaccia (+1 Credito), se no la Navetta si ferma (%d vinti, %d persi)" % [wins, losses])
	g.pirate_hex = lane
	g.xship_moves[s0] = 4
	var far_ship: int = X.ships_of(g, p)[1]
	g.xship_cargo[far_ship] = PackedInt32Array([X.Cargo.CREW])
	g.xship_moves[far_ship] = 4
	var far_spot: int = -1
	for e: int in b.edge_a.size():
		g.xship_edge[far_ship] = e
		if b.edge_sea(e) and not X.pirate_beside(g, far_ship):
			far_spot = e
			break
	check(far_spot >= 0 and g.command({"p": p, "verb": "fight", "ship": far_ship}) != "", "esploratori: lontano dal Corsaro non lo si affronta")
	g.pirate_hex = -1

	# --- Il giro: i passi tornano al proprio turno; vittoria ---
	g.xship_moves[s0] = 0
	g.perks[p] = 1 << X.Perk.SPEED
	g.xship_cargo[far_ship] = PackedInt32Array()
	check(g.command({"p": p, "verb": "end"}) == "" and g.current == q1 and g.xship_moves[q_ship] == 4 and g.xship_moves[s0] == 0 and not g.tribute_used, "esploratori: a fine turno tocca al prossimo e le sue Navette hanno i passi")
	var guard: int = 0
	while not (g.current == p and g.phase == TableGame.Phase.ROLL) and g.phase != TableGame.Phase.OVER and guard < 2000:
		g.command(TableBot.next_command(g, g.actor()))
		guard += 1
	check(g.current == p and g.xship_moves[s0] == 5, "esploratori: al proprio turno le Navette riprendono i passi (5 con le Vele solari)")
	if g.phase != TableGame.Phase.OVER:
		g.phase = TableGame.Phase.MAIN
		g.mission_points[p][2] = 17
		g.credits[p] = 2
	check(g.command({"p": p, "verb": "credit_buy", "res": 0}) == "" and g.phase == TableGame.Phase.OVER and g.winner == p, "esploratori: i punti missione fanno vincere")

	# --- Senza missioni: niente Covi, Banchi, Colonie; si vince a 12 ---
	var bare: TableGame = _x_game(5, 0)
	var bare_right: bool = bare.goal == 12 and bare.missions == 0 and not X.mission_on(bare, 0)
	for h: int in 37:
		var t: int = bare.board.nature[h] if bare.board.hidden[h] == 1 else bare.board.terrain[h]
		bare_right = bare_right and t != T.LAIR and t != T.COLONY and t != T.PLASMA
	check(bare_right and X.encomio(bare, 0) == -1, "esploratori: con zero missioni la plancia non ha Covi, Banchi né Colonie")

	# --- Partite intere tra bot: finiscono, e stesso seme + stesso registro = stessa partita ---
	var done: int = 0
	var replays: int = 0
	var clean: int = 0
	var sums: int = 0
	var differs: int = 0
	var sevens: int = 0
	var seven_right: bool = true
	var ships_built: int = 0
	var landed: int = 0
	var revealed: int = 0
	var delivered: int = 0
	var conquered: int = 0
	var fights: int = 0
	var games: Array = []
	for s: int in range(1, 13):
		games.append([s, 3])
	for s: int in range(13, 17):
		games.append([s, s % 3])
	for item: Array in games:
		var game_seed: int = item[0]
		var bots := TableGame.new(game_seed)
		bots.command({"p": 0, "verb": "expansion", "id": 3})
		if int(item[1]) != 3:
			bots.command({"p": 0, "verb": "missions", "count": int(item[1])})
		if TableBot.play_out(bots) < 0:
			continue
		done += 1
		# Il registro si rigioca un comando alla volta: così si controllano anche i 7.
		var again := TableGame.new(game_seed)
		for cmd: Dictionary in bots.record:
			var verb: String = str(cmd["verb"])
			var totals: Array[int] = []
			for q: int in 4:
				totals.append(again.hand_total(q))
			seven_right = seven_right and again.command(cmd) == "" and verb != "raider" and verb != "buy_dev" and verb != "build_city"
			if verb == "roll" and again.dice.x + again.dice.y == 7:
				sevens += 1
				for q: int in 4:
					seven_right = seven_right and again.discard_need[q] == (totals[q] / 2 if totals[q] > 7 else 0)
				seven_right = seven_right and (again.phase == TableGame.Phase.DISCARD or again.phase == TableGame.Phase.RAIDER)
			ships_built += 1 if verb == "build_ship" else 0
			landed += 1 if verb == "land" else 0
			fights += 1 if verb == "fight" else 0
		replays += 1 if again.digest() == bots.digest() and TableGame.replay(game_seed, bots.record).digest() == bots.digest() else 0
		clean += 1 if bots.points(bots.winner) >= bots.goal and bots.goal == X.GOALS[int(item[1])] and bots.pending.is_empty() and bots.route_holder == -1 and bots.guard_holder == -1 and bots.raider_hex == -1 else 0
		var plain := TableGame.new(game_seed)
		TableBot.play_out(plain)
		differs += 1 if plain.digest() != bots.digest() else 0
		var right: bool = true
		for r: int in 5:
			var total: int = bots.bank[r]
			for q: int in 4:
				total += bots.hand[q][r]
			right = right and total == TableGame.BANK_EACH and bots.bank[r] >= 0
		for q: int in 4:
			var level1: int = 0
			var level2: int = 0
			for v: int in bots.vertex_owner.size():
				level1 += 1 if bots.vertex_owner[v] == q and bots.vertex_level[v] == 1 else 0
				level2 += 1 if bots.vertex_owner[v] == q and bots.vertex_level[v] == 2 else 0
			var aboard: int = 0
			for ship: int in X.ships_of(bots, q):
				aboard += X.cargo_count(bots, ship, X.Cargo.SETTLER)
				right = right and bots.xship_cargo[ship].size() <= X.CARGO_MAX and bots.board.edge_sea(bots.xship_edge[ship])
			right = right and level1 + aboard + bots.outposts_left[q] == X.OUTPOSTS and level2 + bots.cities_left[q] == X.SPACEPORTS and X.ship_count(bots, q) <= X.SHIPS_MAX and bots.credits[q] >= 0 and bots.dev_total(q) == 0
			delivered += bots.plasma_delivered[q] + bots.spice_delivered[q]
		for h: int in 37:
			right = right and (bots.board.hidden[h] == 1) == (bots.board.terrain[h] == T.UNKNOWN) and bots.lair_crews[h].size() < X.LAIR_CREWS
			revealed += 1 if bots.board.region[h] > 0 and bots.board.hidden[h] == 0 else 0
		sums += 1 if right else 0
		conquered += bots.lairs_conquered
	check(done == 16, "esploratori: sedici partite tra bot arrivano in fondo (%d)" % done)
	check(replays == 16, "esploratori: stesso seme e stesso registro, stessa partita (%d)" % replays)
	check(clean == 16, "esploratori: chi vince ha i punti del traguardo, niente scelte in sospeso (%d)" % clean)
	check(differs == 16, "esploratori: l'espansione entra nell'impronta della partita")
	check(sums == 16, "esploratori: risorse, pezzi, Navette e carichi tornano a fine partita (%d)" % sums)
	check(sevens > 0 and seven_right, "esploratori: con il 7 chi ha più di 7 carte ne scarta metà, poi si muove il Corsaro (%d sette)" % sevens)
	check(ships_built > 0 and landed > 0 and revealed > 100 and delivered > 0 and conquered > 0 and fights > 0, "esploratori: i bot costruiscono Navette, esplorano, sbarcano Pionieri, consegnano, conquistano Covi e affrontano il Corsaro (%d, %d, %d, %d, %d, %d)" % [ships_built, revealed, landed, delivered, conquered, fights])
	return true


func test_table_events() -> bool:
	# La regola si sceglie prima del primo tiro iniziale, da qualunque posto.
	var g := TableGame.new(5)
	check(not g.events_on and g.command({"p": 2, "verb": "events", "on": true}) == "" and g.events_on, "eventi: si accendono prima del tiro iniziale")
	check(g.command({"p": 1, "verb": "events", "on": false}) == "" and not g.events_on and g.record.size() == 2, "eventi: si possono rispegnere, e il comando va nel registro")
	g.command({"p": g.current, "verb": "start_roll"})
	check(g.command({"p": 0, "verb": "events", "on": true}) != "" and not g.events_on, "eventi: rifiutati dopo il primo tiro iniziale")
	check(TableGame.EVENT_NAMES.size() == 4 and TableGame.EVENT_TEXT.size() == 4, "eventi: un nome e una regola per bioma")
	# Partite intere tra bot con gli eventi accesi: registro, punti e conteggio dei tiri.
	var done: int = 0
	var replays: int = 0
	var fired: int = 0
	var detail_ok: int = 0
	var rolls_ok: int = 0
	var differs: int = 0
	for s: int in range(1, 9):
		var m := TableGame.new(s)
		m.command({"p": 0, "verb": "events", "on": true})
		if TableBot.play_out(m) <= 0:
			continue
		done += 1
		var again: TableGame = TableGame.replay(s, m.record)
		replays += 1 if again.digest() == m.digest() and again.events_on and again.last_event == m.last_event else 0
		fired += 0 if m.last_event.is_empty() else 1
		var plain: Array[Dictionary] = []
		for cmd: Dictionary in m.record:
			if str(cmd["verb"]) != "events":
				plain.append(cmd)
		differs += 1 if TableGame.replay(s, plain).digest() != m.digest() else 0
		var good: bool = true
		for q: int in m.players:
			var d: Dictionary = m.points_detail(q)
			good = good and int(d["total"]) == m.points(q) and int(d["outposts"]) + int(d["cities"]) + int(d["cards"]) + int(d["longest"]) + int(d["guard"]) == m.points(q)
			good = good and int(d["outposts"]) + int(d["cities"]) + int(d["longest"]) + int(d["guard"]) == m.public_points(q)
		detail_ok += 1 if good else 0
		var thrown: int = 0
		for cmd: Dictionary in m.record:
			thrown += 1 if str(cmd["verb"]) == "roll" else 0
		var counted: int = 0
		for n: int in m.roll_counts:
			counted += n
		rolls_ok += 1 if counted == thrown and thrown > 0 and m.roll_counts[0] + m.roll_counts[1] == 0 and m.roll_counts.size() == 13 else 0
	check(done == 8, "eventi: otto partite tra bot con gli eventi arrivano in fondo")
	check(replays == 8, "eventi: stesso seme e stesso registro, stessa partita anche con gli eventi")
	check(fired >= 6, "eventi: nelle partite scatta almeno un evento (%d su 8)" % fired)
	check(differs == 8, "eventi: la regola accesa entra nell'impronta della partita")
	check(detail_ok == 8, "punti: il dettaglio somma sempre al punteggio")
	check(rolls_ok == 8, "tiri: il conteggio somma ai tiri di produzione")

	# Tempesta di spore.
	var neb: TableGame = _event_game(TableSystem.Biome.NEBULA)
	check(neb != null, "spore: si trova una partita nella Nebulosa Viva")
	if neb != null:
		_empty_hands(neb)
		var roller: int = neb.current
		var townsman: int = (roller + 1) % neb.players
		for v: int in neb.vertex_owner.size():
			if neb.vertex_owner[v] == townsman:
				neb.vertex_level[v] = 2
		neb.closed_harbor = 3
		check(_seven(neb, _quiet_hex(neb, -1)) == "" and neb.phase == TableGame.Phase.MAIN, "spore: il 7 si risolve")
		var right: bool = true
		var any_gain: int = 0
		for q: int in neb.players:
			var want := PackedInt32Array([0, 0, 0, 0, 0])
			var n: int = 0
			for v: int in neb.vertex_owner.size():
				if neb.vertex_owner[v] != q or neb.vertex_level[v] != 1 or n >= 2:
					continue
				for h: int in neb.board.vertex_hexes[v]:
					var t: int = neb.board.terrain[h]
					if h != neb.raider_hex and (t == TableBoard.Terrain.WILD or t == TableBoard.Terrain.FERTILE):
						want[t] += 1
						n += 1
						break
			right = right and neb.hand[q] == want
			any_gain += n
		check(right and any_gain > 0, "spore: +1 per avamposto accanto a Selva o Bassopiano, al massimo 2 a testa (%d in tutto)" % any_gain)
		check(neb.hand_total(townsman) == 0, "spore: le città non raccolgono")
		check(neb.closed_harbor == -1, "eventi: l'approdo chiuso riapre al 7 successivo")
		check(int(neb.last_event["biome"]) == TableSystem.Biome.NEBULA and str(neb.last_event["text"]).begins_with("Tempesta di spore") and int(neb.last_event["turn"]) == neb.turn, "spore: l'evento è raccontato")
		var held: int = 0
		var in_bank: int = 0
		for q: int in neb.players:
			held += neb.hand_total(q)
		for r: int in 5:
			in_bank += neb.bank[r]
		check(held == any_gain and in_bank <= 95 - any_gain, "spore: le risorse vengono dalla riserva")
		# Un Guardiano non fa scattare l'evento.
		var turn_before: Dictionary = neb.last_event.duplicate()
		_empty_hands(neb)
		neb.phase = TableGame.Phase.RAIDER
		neb.raider_from_seven = false
		neb.command({"p": neb.current, "verb": "raider", "at": _quiet_hex(neb, -1), "victim": -1})
		var none: int = 0
		for q: int in neb.players:
			none += neb.hand_total(q)
		check(none == 0 and neb.last_event == turn_before, "eventi: il Guardiano sposta il Razziatore senza evento")

	# Brillamento coronale.
	var forge: TableGame = _event_game(TableSystem.Biome.FORGE)
	check(forge != null, "brillamento: si trova una partita nella Cintura di Fornace")
	if forge != null:
		var a: int = forge.current
		var b: int = (a + 1) % 4
		var c: int = (a + 2) % 4
		var d: int = (a + 3) % 4
		forge.hand[a] = PackedInt32Array([0, 0, 0, 3, 2])
		forge.hand[b] = PackedInt32Array([2, 1, 3, 2, 2])
		forge.hand[c] = PackedInt32Array([1, 0, 2, 3, 3])
		forge.hand[d] = PackedInt32Array([0, 0, 0, 0, 0])
		check(_seven(forge, _quiet_hex(forge, -1)) == "", "brillamento: il 7 si risolve")
		check(forge.hand[a] == PackedInt32Array([1, 0, 0, 2, 2]), "brillamento: più Argilla, ne perde una e prende la risorsa più scarsa")
		check(forge.hand[b] == PackedInt32Array([2, 1, 3, 2, 2]), "brillamento: con 4 tra Metalli e Argilla non succede niente")
		check(forge.hand[c] == PackedInt32Array([1, 1, 2, 3, 2]), "brillamento: a pari merito si perdono i Metalli")
		check(forge.hand_total(d) == 0 and str(forge.last_event["name"]) == "Brillamento coronale", "brillamento: chi non ha niente non c'entra")

	# Eco dei Razziatori.
	var wreck: TableGame = _event_game(TableSystem.Biome.WRECKS)
	check(wreck != null, "eco: si trova una partita nell'Anello dei Relitti")
	if wreck != null:
		_empty_hands(wreck)
		var thief: int = wreck.current
		var prey: int = (thief + 1) % 4
		wreck.hand[prey] = PackedInt32Array([0, 1, 0, 0, 0])
		var target: int = -1
		for h: int in wreck.board.hexes.size():
			if h != wreck.raider_hex and wreck.raider_victims(h, thief).has(prey):
				target = h
				break
		check(target >= 0 and _seven(wreck, target, prey) == "" and wreck.hand[thief][1] == 1, "eco: il 7 con furto si risolve")
		check(wreck.contract[prey] == 1 and wreck.contract[thief] == 0, "eco: il derubato ha il contratto di recupero")
		var near: int = -1
		for i: int in wreck.board.harbor_edge.size():
			if wreck.board.harbor_kind[i] == TableBoard.ANY:
				continue
			var dist: float = wreck.board.hex_center(target).distance_to(wreck.board.edge_mid(wreck.board.harbor_edge[i]))
			if near == -1 or dist < wreck.board.hex_center(target).distance_to(wreck.board.edge_mid(wreck.board.harbor_edge[near])) - 0.001:
				near = i
		check(near >= 0 and wreck.closed_harbor == near, "eco: chiude l'approdo 2 a 1 più vicino al Razziatore")
		# L'approdo chiuso non dà il suo cambio.
		var kind: int = wreck.board.harbor_kind[near]
		var dock: int = wreck.board.edge_a[wreck.board.harbor_edge[near]]
		var dock_owner: int = wreck.vertex_owner[dock]
		wreck.vertex_owner[dock] = thief
		var shut_ratio: int = wreck.ratio(thief, kind)
		wreck.closed_harbor = -1
		var open_ratio: int = wreck.ratio(thief, kind)
		wreck.closed_harbor = near
		wreck.vertex_owner[dock] = dock_owner
		check(open_ratio == 2 and shut_ratio > 2, "eco: l'approdo chiuso non conta per il cambio (%d invece di 2)" % shut_ratio)
		# Il contratto: la rotta costa una risorsa in meno, quella che manca.
		wreck.current = prey
		wreck.phase = TableGame.Phase.MAIN
		wreck.hand[prey] = PackedInt32Array([1, 0, 0, 0, 0])
		check(wreck.trail_cost(prey) == [1, 0, 0, 0, 0] and wreck.trail_cost(thief) == TableGame.COST_TRAIL, "eco: il contratto condona la risorsa che si ha di meno")
		wreck.free_trails = 1
		check(wreck.command({"p": prey, "verb": "build_trail", "at": wreck.trail_edges(prey)[0]}) == "" and wreck.contract[prey] == 1 and wreck.hand_total(prey) == 1, "eco: una rotta gratuita non consuma il contratto")
		check(wreck.command({"p": prey, "verb": "build_trail", "at": wreck.trail_edges(prey)[0]}) == "" and wreck.contract[prey] == 0 and wreck.hand_total(prey) == 0, "eco: la rotta pagata con il contratto costa una sola risorsa")
		wreck.hand[prey] = PackedInt32Array([1, 0, 0, 0, 0])
		check(wreck.command({"p": prey, "verb": "build_trail", "at": wreck.trail_edges(prey)[0]}) != "", "eco: finito il contratto la rotta torna a costo pieno")

	# Stasi gravitazionale.
	var void_game: TableGame = _event_game(TableSystem.Biome.VOID)
	check(void_game != null, "stasi: si trova una partita nel Vuoto Criogenico")
	if void_game != null:
		_empty_hands(void_game)
		var mover: int = void_game.current
		var rival: int = (mover + 2) % 4
		var generic: int = void_game.board.harbor_kind.find(TableBoard.ANY)
		var special: int = -1
		for i: int in void_game.board.harbor_kind.size():
			if void_game.board.harbor_kind[i] != TableBoard.ANY and i > generic and special == -1:
				special = i
		for i: int in [generic, special]:
			var v: int = void_game.board.edge_a[void_game.board.harbor_edge[i]]
			void_game.vertex_owner[v] = rival
			void_game.vertex_level[v] = 1
		var expect: int = -1
		for i: int in void_game.board.harbor_edge.size():
			if void_game.harbor_owned(i, rival) and void_game.board.harbor_kind[i] != TableBoard.ANY and expect == -1:
				expect = i
		var start: int = void_game.raider_hex
		check(generic >= 0 and special > generic and _seven(void_game, _quiet_hex(void_game, -1)) == "", "stasi: il 7 si risolve")
		check(void_game.banned_hex == start, "stasi: la casella lasciata è vietata al prossimo 7")
		check(void_game.closed_harbor == expect and expect >= 0, "stasi: chiude un approdo 2 a 1 del rivale più avanti")
		# Un Guardiano può tornarci; un 7 no.
		void_game.phase = TableGame.Phase.RAIDER
		void_game.raider_from_seven = false
		check(void_game.raider_hexes().has(start), "stasi: il divieto non vale per il Guardiano")
		void_game.raider_from_seven = true
		check(not void_game.raider_hexes().has(start) and void_game.raider_hexes().size() == 17, "stasi: la casella vietata non è tra quelle possibili")
		check(void_game.command({"p": mover, "verb": "raider", "at": start, "victim": -1}) != "", "stasi: il comando verso la casella vietata è rifiutato")
		check(int(TableBot.next_command(void_game, mover)["at"]) != start, "stasi: il bot rispetta il divieto")
		var from: int = void_game.raider_hex
		check(_seven(void_game, _quiet_hex(void_game, -1)) == "" and void_game.banned_hex == from, "stasi: al 7 successivo il divieto passa alla nuova casella lasciata")
	return true

