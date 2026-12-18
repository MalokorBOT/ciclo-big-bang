extends Node
## Autoload "Cosmos": il ciclo cosmico. Big Bang -> galassia -> collasso delle stelle -> nuovo Big Bang.
## Possiede la galassia del ciclo, la simulazione di dettaglio del sistema osservato
## e ciò che sopravvive ai cicli (memoria dell'AI, eredità del giocatore).

## Un nuovo ciclo è iniziato: galassia nuova.
signal big_bang(cycle_index: int)
## Il giocatore osserva un altro sistema: la scena ricostruisce stella e pianeti da `sim`.
signal system_entered(system: int)
## Il recupero del passato del sistema è finito: da qui gli eventi sono "dal vivo".
signal system_ready(system: int)
## La stella del sistema osservato è collassata.
signal system_lost(system: int)
## Il ciclo è finito: riassunto e stato della memoria AI prima/dopo l'apprendimento.
signal cycle_finished(summary: Dictionary, memory_before: Dictionary, memory_after: Dictionary)
## Coloni o una guerra hanno raggiunto il sistema osservato.
signal colonists_arrived(system: int, species: int)
## La partita è cambiata (nuova Epoca, carta scelta, carte risolte, bottino da scegliere): l'interfaccia si ridisegna.
signal match_changed

const GALAXY_CONFIG: String = "res://data/galaxy/galassia_m2.tres"
## Passi al massimo per fotogramma durante un recupero (per non bloccare il telefono).
const CATCH_UP_STEPS_PER_FRAME: int = 240
const GALAXY_CATCH_UP_PER_FRAME: int = 600
## I giardinieri rivali guidati dal computer: nome e colore. Il giocatore è sempre il numero 0.
const RIVALS: Array[Array] = [["Vael", "ff7a59"], ["Orin", "59c2ff"], ["Sita", "c38bff"]]
const PLAYER_COLOR: Color = Color("e8c46a")

var config: GalaxyConfig
var galaxy: GalaxySim
## Simulazione di dettaglio del sistema osservato.
var sim: SolarSystemSim
var memory: RaiderMemory
var legacy: Dictionary = {}
var cycle_index: int = 0
## Se falso non scrive su disco (test).
var persistent: bool = true
## Vero mentre la simulazione di dettaglio recupera il passato del sistema appena raggiunto.
var catching_up: bool = false
## Vero mentre l'universo condiviso recupera i passi della galassia dall'inizio del ciclo.
var galaxy_catching_up: bool = false
## Sistema che il giocatore sta guardando. Nell'universo condiviso la galassia non lo sa
## (galaxy.focus resta -1): così la sua storia è identica su ogni dispositivo.
var view_index: int = -1
## La partita a carte del ciclo (null nell'universo condiviso). Il tempo scorre solo mentre un'Epoca si svolge.
var card_match: MatchSim
## Vero finché nessuno siede al tavolo: il posto del giocatore lo gioca un bot (test, catture, schermata iniziale).
var autoplay: bool = true
## Vero mentre l'Epoca si svolge: la galassia avanza fino alla fine dell'Epoca.
var epoch_running: bool = false
## Prima partita guidata: la plancia spiega dove toccare, e Accendi riesce quasi sempre (solo qui il caso è aiutato).
var tutorial: bool = false
## Che cosa è successo al giocatore nell'Epoca appena chiusa, in frasi semplici (vuoto prima della prima).
var epoch_report: PackedStringArray = []
var _before: Dictionary = {}
## Secondi reali che dura lo svolgersi di un'Epoca (le più lunghe; le corte durano meno, mai sotto 4 secondi).
const EPOCH_STEPS_PER_SECOND_MAX: float = 240.0
const EPOCH_STEPS_PER_SECOND_MIN: float = 150.0

var _local_memory: RaiderMemory
## Punteggio dei sistemi già lasciati in questo ciclo.
var _banked_score: float = 0.0
var _last_system_summary: Dictionary = {}
var _strike_buffer: float = 0.0


func _ready() -> void:
	config = load(GALAXY_CONFIG)
	var saved: Dictionary = SaveManager.load_or_new()
	memory = saved["memory"]
	legacy = saved["legacy"]
	cycle_index = int(legacy.get("cycles_completed", 0))
	Sim.stepped.connect(_on_stepped)
	Sim.mode_changed.connect(_on_mode_changed)
	_local_memory = memory
	_start_cycle()


func is_universal() -> bool:
	return Sim.clock.mode == SimClock.Mode.UNIVERSAL


## Punteggio del ciclo: sistemi curati di persona più la vita delle specie viste nascere.
func cycle_score() -> float:
	return _banked_score + galaxy.score + (sim.score if sim != null else 0.0)


## Un comando del giocatore alla galassia (nave, direttiva, contatto). "" se eseguito, altrimenti il motivo del rifiuto.
func command(cmd: Dictionary) -> String:
	if is_universal() or galaxy.gardeners.is_empty():
		return "Nell'universo condiviso si può solo osservare."
	cmd["g"] = 0
	return galaxy.command(cmd)


## Il giardiniere del giocatore, null nell'universo condiviso.
func player() -> GardenerState:
	return galaxy.gardeners[0] if galaxy != null and not galaxy.gardeners.is_empty() else null


## Classifica dei giardinieri: la vita lasciata dalla stirpe di ognuno, contata allo stesso modo per tutti.
func ranking() -> Array[Dictionary]:
	var rows: Array[Dictionary] = galaxy.ranking()
	if card_match != null:
		# Nella partita l'Arca vale un quinto di eredità in più.
		for row: Dictionary in rows:
			row["score"] = card_match.score_of(row["id"])
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["score"] > b["score"] if a["score"] != b["score"] else a["id"] < b["id"])
	return rows


## L'eredità della partita in una forma che il file di salvataggio (JSON) sa scrivere.
func _legacy_for_save(rows: Array[Dictionary]) -> Array:
	var out: Array = []
	for row: Dictionary in rows:
		var imprints: Array = []
		for id: StringName in row["imprints"] as Array[StringName]:
			imprints.append(String(id))
		var scars: Array = []
		for id: StringName in row["scars"] as Array[StringName]:
			scars.append(String(id))
		out.append({"imprints": imprints, "scars": scars, "echo": row["echo"], "losses": row["losses"]})
	return out


func current_system() -> StarSystemState:
	return galaxy.systems[view_index] if view_index >= 0 else null


## Vero mentre si recupera il passato: gli eventi non vanno annunciati.
func is_quiet() -> bool:
	return catching_up or galaxy_catching_up


# ---------------- Avanzamento ----------------

func _on_stepped(_step: int, _time_years: float) -> void:
	if is_universal() or galaxy == null:
		return
	if card_match != null and not epoch_running:
		return
	galaxy.step()
	_step_focus_live()
	if card_match != null and (galaxy.steps_done >= card_match.epoch_end_step() or galaxy.ended):
		_close_epoch()


# ---------------- Partita a carte ----------------

## Una persona si siede al tavolo: da qui il suo posto non lo gioca più un bot. Se la partita non è ancora
## cominciata davvero, si ridistribuiscono le carte.
func take_seat() -> void:
	autoplay = false
	if card_match != null and galaxy.steps_done == 0:
		for g: GardenerState in galaxy.gardeners:
			g.care = 1.0
		epoch_running = false
		_new_match()


func _new_match() -> void:
	var past: Array[Dictionary] = []
	for row: Variant in legacy.get("match", []) as Array:
		past.append(row as Dictionary)
	card_match = MatchSim.new(galaxy, past)
	_begin_epoch()


func _begin_epoch() -> void:
	card_match.begin_epoch()
	if autoplay:
		card_match._bot_turn(card_match.seats[0])
	_try_resolve()
	match_changed.emit()


## Il giocatore sceglie una carta della mano. "" se accettata.
## target: per le carte che mandano una nave, il sistema scelto sulla mappa (-1 = il più vicino).
func play_card(hand_index: int, target: int = -1) -> String:
	if card_match == null or epoch_running:
		return "Non è il momento di giocare una carta."
	var why: String = card_match.choose(0, hand_index, target)
	if why == "":
		_try_resolve()
		match_changed.emit()
	return why


## Il giocatore fa una mossa (fissa o speciale). "" se accettata. target: per Espandi, il sistema scelto.
func play_move(id: StringName, target: int = -1) -> String:
	if card_match == null or epoch_running:
		return "Non è il momento."
	var why: String = card_match.choose_move(0, id, target)
	if why == "":
		_try_resolve()
		if tutorial and id == &"seme":
			galaxy.gardeners[0].care = 40.0
		match_changed.emit()
	return why


func pass_epoch() -> void:
	if card_match == null or epoch_running or card_match.loot_pending():
		return
	card_match.pass_turn(0)
	_try_resolve()
	match_changed.emit()


func purge_card(hand_index: int) -> String:
	if card_match == null or epoch_running:
		return "Non è il momento."
	var why: String = card_match.purge(0, hand_index)
	match_changed.emit()
	return why


func take_loot(index: int) -> String:
	if card_match == null:
		return "Niente bottino."
	var why: String = card_match.take_loot(0, index)
	if why == "" and not card_match.ended and not card_match.loot_pending():
		_begin_epoch()
	return why


func _try_resolve() -> void:
	if card_match.all_chosen():
		_before = _snapshot()
		card_match.resolve()
		epoch_running = true


func _close_epoch() -> void:
	epoch_running = false
	card_match.close_epoch()
	epoch_report = _make_report()
	if card_match.ended:
		match_changed.emit()
		return
	if autoplay and card_match.loot_pending():
		card_match.take_loot(0, 0)
	if card_match.loot_pending():
		match_changed.emit()
	else:
		_begin_epoch()


## Lo stato del giocatore in questo momento: serve a dire che cosa è cambiato dopo l'Epoca.
func _snapshot() -> Dictionary:
	var sp: SpeciesState = galaxy.lineage_of(0)
	var worlds: Array[StarSystemState] = card_match.worlds_of(0)
	var population: float = 0.0
	for s: StarSystemState in worlds:
		population += s.population
	var place: int = 1
	for row: Dictionary in ranking():
		if row["id"] == 0:
			break
		place += 1
	return {"species": sp.display_name if sp != null else "", "worlds": worlds.size(), "population": population,
		"score": card_match.score_of(0), "place": place}


func _make_report() -> PackedStringArray:
	var now: Dictionary = _snapshot()
	var seat: MatchSeat = card_match.seats[0]
	var lines: PackedStringArray = []
	var had: String = _before.get("species", "")
	var has: String = now["species"]
	if had == "" and has != "":
		lines.append("È nata la tua stirpe: i %s." % has)
	elif had != "" and has == "":
		lines.append("La tua stirpe, i %s, si è estinta. Cura un altro sistema." % had)
	elif has == "":
		lines.append("Nel tuo sistema, %s, la vita non è ancora nata." % galaxy.systems[galaxy.gardeners[0].home].display_name if galaxy.gardeners[0].home >= 0 else "Nel tuo sistema la vita non è ancora nata.")
	else:
		var before_worlds: int = _before.get("worlds", 0)
		if now["worlds"] != before_worlds:
			lines.append("I %s vivono in %d sistemi (prima %d)." % [has, now["worlds"], before_worlds])
		var change: int = roundi((float(now["population"]) - float(_before.get("population", 0.0))) * 100.0)
		if change != 0:
			lines.append("Popolazione %s%d%%." % ["+" if change > 0 else "", change])
	lines.append("Vita lasciata: +%d. Sei %d° su %d." % [roundi(float(now["score"]) - float(_before.get("score", 0.0))), now["place"], galaxy.gardeners.size()])
	if seat.pruned and card_match.pruned_gardener == 0 and card_match.alert == MatchSim.Alert.PRUNE:
		lines.append("L'IA ti ha potato: crescevi troppo in fretta.")
	elif seat.quarantined:
		lines.append("L'IA ti tiene d'occhio: per un'Epoca niente navi.")
	return lines


## Quanti passi al secondo scorrono mentre un'Epoca si svolge.
func epoch_pace() -> float:
	if card_match == null or card_match.epoch < 0:
		return 0.0
	var steps: float = galaxy.total_steps * MatchSim.EPOCH_SHARE[card_match.epoch]
	return clampf(steps / 10.0, EPOCH_STEPS_PER_SECOND_MIN, EPOCH_STEPS_PER_SECOND_MAX)


## Universo condiviso: lo stato dipende solo dall'ora reale e dal seme, quindi è uguale per tutti.
## Qui il Razziatore non usa la memoria salvata sul dispositivo, che sarebbe diversa per ognuno.
func _process(_delta: float) -> void:
	if is_universal():
		var wanted_cycle: int = floori(Sim.clock.time_years / config.cycle_years)
		if wanted_cycle != cycle_index:
			cycle_index = wanted_cycle
			memory = RaiderMemory.new()
			_start_cycle()
		var target: int = floori((Sim.clock.time_years - cycle_index * config.cycle_years) / SimClock.STEP_YEARS)
		var missing: int = target - galaxy.steps_done
		galaxy_catching_up = missing > GALAXY_CATCH_UP_PER_FRAME
		for i: int in mini(missing, GALAXY_CATCH_UP_PER_FRAME):
			galaxy.step()
			_step_focus_live()
	elif card_match != null and not autoplay:
		# Con una persona al tavolo il tempo lo decide la partita: scorre mentre l'Epoca si svolge, altrimenti aspetta.
		var wanted: float = epoch_pace() * SimClock.STEP_YEARS / SimClock.BASE_YEARS_PER_SECOND if epoch_running and not catching_up else 0.0
		if not is_equal_approx(Sim.clock.speed, wanted):
			Sim.set_speed(wanted)
	_catch_up_focus()


## Un passo "dal vivo" del sistema osservato, agganciato a quello della galassia.
func _step_focus_live() -> void:
	if sim == null or catching_up or view_index < 0:
		return
	if sim.phase == SolarSystemSim.Phase.ENDED or sim.steps_done != galaxy.steps_done - 1:
		return
	var state: StarSystemState = galaxy.systems[view_index]
	if is_universal():
		# Solo da guardare: la vita del sistema la decide la galassia, uguale per tutti.
		sim.step()
		var seen_alive: bool = sim.dominant_genome() != null
		if state.has_life() and not seen_alive:
			sim.seed_life(galaxy.species[state.species_id].genome, 2)
		elif not state.has_life() and seen_alive:
			sim.clear_life()
		return
	# Guerre e colpi arrivati dalla galassia diventano corruzione sulle placche.
	if state.corruption > 0.02:
		_strike_buffer += state.corruption
		state.corruption = 0.0
	if _strike_buffer >= 0.25:
		sim.galactic_strike(minf(_strike_buffer, 0.8))
		_strike_buffer = 0.0
	sim.step()
	var alive: bool = false
	for p: PlanetState in sim.planets:
		alive = alive or p.life_alive
	# Coloni arrivati mentre il giocatore guarda un sistema sterile.
	if not alive and state.species_id >= 0 and not galaxy.species[state.species_id].witnessed:
		if sim.seed_life(galaxy.species[state.species_id].genome, 2) > 0:
			alive = true
			colonists_arrived.emit(state.index, state.species_id)
	galaxy.focus_report(alive, sim.total_biomass(), sim.dominant_genome())


## Recupero del passato di un sistema appena raggiunto, un po' per fotogramma.
func _catch_up_focus() -> void:
	if not catching_up or sim == null:
		return
	for i: int in CATCH_UP_STEPS_PER_FRAME:
		if sim.steps_done >= galaxy.steps_done or sim.phase == SolarSystemSim.Phase.ENDED:
			break
		sim.step()
	if sim.steps_done >= galaxy.steps_done or sim.phase == SolarSystemSim.Phase.ENDED:
		catching_up = false
		var state: StarSystemState = galaxy.systems[view_index]
		sim.natural_abiogenesis = not is_universal()
		if state.species_id >= 0:
			sim.seed_life(galaxy.species[state.species_id].genome, 1 + int(state.population * 6.0))
		system_ready.emit(state.index)


# ---------------- Viaggio ----------------

## Sposta l'osservazione su un altro sistema. Falso se il giocatore è vincolato o la stella è collassata.
func travel_to(index: int) -> bool:
	if index == view_index or not galaxy.can_travel_to(index):
		return false
	_leave_focus()
	_enter(index)
	return true


func _leave_focus() -> void:
	if sim == null or view_index < 0:
		return
	var state: StarSystemState = galaxy.systems[view_index]
	state.axis_offsets.resize(sim.planets.size())
	for i: int in sim.planets.size():
		state.axis_offsets[i] = sim.planets[i].axis_offset_au
	_banked_score += sim.score
	_last_system_summary = sim.summary()


func _enter(index: int) -> void:
	var state: StarSystemState = galaxy.systems[index]
	view_index = index
	state.visited = true
	galaxy.focus = -1 if is_universal() else index
	if not galaxy.gardeners.is_empty():
		galaxy.command({"verb": "home", "g": 0, "system": index})
	sim = SolarSystemSim.new(galaxy.build_system_data(index), state.seed_value, cycle_index, memory)
	for i: int in mini(sim.planets.size(), state.axis_offsets.size()):
		sim.planets[i].axis_offset_au = state.axis_offsets[i]
	sim.natural_abiogenesis = false
	sim.cycle_ended.connect(_on_star_collapsed, CONNECT_DEFERRED)
	sim.orbit_nudged.connect(func(_planet: int) -> void: legacy["orbit_nudges"] = int(legacy.get("orbit_nudges", 0)) + 1)
	catching_up = true
	_strike_buffer = 0.0
	system_entered.emit(index)


## Primo sistema del ciclo: uno dei più adatti alla vita tra quelli con la stella più longeva.
func _home_system() -> int:
	var best: int = 0
	var best_value: float = -1.0
	for s: StarSystemState in galaxy.systems:
		# Conta quanto il sistema offre davvero alla vita (0,3 è il minimo di chi non offre niente) e quanto dura la stella.
		var value: float = maxf(s.orbit_fit - 0.3, 0.001 * s.planet_count) * minf(1.0, float(s.collapse_step) / galaxy.total_steps)
		# A parità, meglio una stella tranquilla: nane gialle e arancioni.
		if s.star_kind != StarCatalog.Kind.YELLOW_DWARF and s.star_kind != StarCatalog.Kind.ORANGE_DWARF:
			value *= 0.6
		if value > best_value:
			best_value = value
			best = s.index
	return best


func _on_star_collapsed(summary: Dictionary) -> void:
	_last_system_summary = summary
	_banked_score += sim.score
	sim.score = 0.0
	system_lost.emit(view_index)


# ---------------- Ciclo ----------------

func _start_cycle() -> void:
	galaxy = GalaxySim.new(config, Sim.universe_seed, cycle_index, memory)
	galaxy.cycle_ended.connect(_on_cycle_ended, CONNECT_DEFERRED)
	# Contro i bot: tu e tre rivali, ognuno con un sistema da curare. Nell'universo condiviso non c'è chi comanda.
	if not is_universal():
		galaxy.add_gardener("Tu", false, PLAYER_COLOR)
		for rival: Array in RIVALS:
			galaxy.add_gardener(rival[0], true, Color(rival[1] as String))
	_banked_score = 0.0
	_last_system_summary = {}
	sim = null
	view_index = -1
	card_match = null
	epoch_running = false
	epoch_report = []
	big_bang.emit(cycle_index)
	_enter(_home_system())
	if not is_universal():
		_new_match()


func _on_mode_changed(mode: SimClock.Mode) -> void:
	catching_up = false
	galaxy_catching_up = false
	if mode == SimClock.Mode.UNIVERSAL:
		cycle_index = -1  # forza la ricostruzione in _process, in base all'ora
	else:
		memory = _local_memory
		cycle_index = int(legacy.get("cycles_completed", 0))
		_start_cycle()


func _on_cycle_ended(summary: Dictionary) -> void:
	if is_universal():
		return  # il ciclo successivo parte da _process, in base all'ora
	var before: Dictionary = memory.to_dict()
	_leave_focus()
	summary["score"] = roundi(_banked_score + galaxy.score)
	summary["ranking"] = ranking()
	if card_match != null:
		summary["match"] = card_match.summary()
		summary["score"] = roundi(card_match.score_of(0))
		legacy["match"] = _legacy_for_save(card_match.legacy_out())
	if not galaxy.gardeners.is_empty() and (summary["ranking"] as Array)[0]["id"] == 0 and (summary["ranking"] as Array)[0]["score"] > 0.0:
		legacy["cycles_won"] = int(legacy.get("cycles_won", 0)) + 1
	# Il Razziatore impara a due scale: dalle placche dell'ultimo sistema osservato e dalla galassia.
	var seen: Dictionary = summary.duplicate()
	seen.merge(_last_system_summary, true)
	seen["score"] = summary["score"]
	sim.raider.learn(seen)
	galaxy.learn()
	legacy["cycles_completed"] = int(legacy.get("cycles_completed", 0)) + 1
	legacy["species_witnessed"] = int(legacy.get("species_witnessed", 0)) + int(summary.get("species_born", 0))
	legacy["best_score"] = maxi(int(legacy.get("best_score", 0)), int(summary["score"]))
	if persistent:
		SaveManager.save(memory, legacy)
	cycle_finished.emit(summary, before, memory.to_dict())
	cycle_index += 1
	_start_cycle()


## Butta via il ciclo in corso e ne comincia uno nuovo (Nuova partita dal menu): l'eredità resta com'era.
func restart_cycle() -> void:
	autoplay = true
	_start_cycle()


## Cancella memoria ed eredità e riparte dal ciclo 0.
func reset_everything() -> void:
	SaveManager.erase()
	memory = RaiderMemory.new()
	_local_memory = memory
	legacy = SaveManager.new_legacy()
	cycle_index = 0
	_start_cycle()
