class_name GalaxySim
extends RefCounted
## Una galassia per un ciclo cosmico, a basso livello di dettaglio. Matematica pura: gira in headless.
## Ogni sistema è pochi numeri (vita, sviluppo, corruzione); solo quello osservato dal giocatore
## ha una SolarSystemSim completa, che comanda i suoi numeri tramite focus_report().
##
## Ordine di ogni passo: collasso delle stelle -> nascita della vita -> crescita -> espansione ->
## contatti -> scambi e guerre -> sonde e ibridi -> Razziatore -> punteggio.

signal life_born(system: int, species: int)
signal life_extinct(system: int, species: int)
signal star_collapsed(system: int)
signal colonized(system: int, species: int, from_system: int)
## kind: Approach scelto o risultante. a e b sono id di specie.
signal contact_made(a: int, b: int, relation: float)
## Il giocatore deve decidere come la sua specie si presenta a un'altra.
signal contact_pending(own_species: int, other_species: int)
signal conquered(system: int, by_species: int)
signal probe_sent(from_system: int, to_system: int, species: int)
signal hybrid_created(system: int, by_species: int)
signal raider_acted(action: RaiderAction, system: int, strength: float)
signal bound_changed(bound: bool, system: int)
signal cycle_ended(summary: Dictionary)

enum Approach { TRADE, OBSERVE, INTIMIDATE, CONFLICT }
enum RaiderAction { OBSERVE, TOLERATE, CONTAIN, REAP, HYBRID }

const APPROACH_NAMES: Array[String] = ["Scambio", "Osservazione", "Intimidazione", "Conflitto"]
const RAIDER_ACTION_NAMES: Array[String] = ["Osserva", "Tollera", "Contiene", "Miete", "Crea un ibrido"]
const TRADE_FROM: float = 0.3
const WAR_FROM: float = -0.3
const TECH_FOR_TRAVEL: float = 0.5
const TECH_FOR_PROBES: float = 0.65
const ABDUCTIONS_FOR_HYBRID: int = 2
## Passi concessi al giocatore per decidere un contatto prima che valga "Osservazione".
const CONTACT_TIMEOUT_STEPS: int = 400
const SYLLABLES: Array[String] = ["ka", "re", "mi", "tho", "ul", "en", "sa", "vi", "or", "ne", "ta", "lu", "ix", "be", "do", "ar", "ze", "ph", "yo", "ga"]

var config: GalaxyConfig
var universe_seed: int = 0
var cycle_index: int = 0
var memory: RaiderMemory
var systems: Array[StarSystemState] = []
var species: Array[SpeciesState] = []
## Coppie di sistemi abbastanza vicini da entrare in contatto.
var neighbor_pairs: Array[Vector2i] = []
## Relazioni tra specie: chiave da pair_key() -> valore da -1 (guerra) a +1 (scambio).
var relations: Dictionary[int, float] = {}
var steps_done: int = 0
var total_steps: int = 0
## L'esplosione da cui è nata questa galassia (frammenti, addensamenti, materia).
var birth: BigBangSim
var ended: bool = false

# --- Giocatore ---
## Sistema osservato in dettaglio (-1 = nessuno).
var focus: int = -1
## Vero se il giocatore è vincolato al sistema `bound_system` da una specie nata sotto i suoi occhi.
var bound: bool = false
var bound_system: int = -1
## Contatto in attesa di decisione: x = specie del giocatore, y = l'altra. (-1, -1) = nessuno.
var pending_contact: Vector2i = Vector2i(-1, -1)
var _pending_since: int = 0
var score: float = 0.0

# --- Razziatore ---
var raider_thought: String = "Osserva la galassia."
var raider_excess: float = 0.0
var raider_last_action: RaiderAction = RaiderAction.OBSERVE
var raider_strikes: int = 0
var raider_hybrids: int = 0
var _raider_wait: int = 0

# --- Statistiche del ciclo ---
var peak_living: int = 0
var peak_region: int = 0
var species_born: int = 0
var wars_started: int = 0
var trades_started: int = 0
var hybrids_by_species: int = 0
var conquests: int = 0
## Sistemi in cui la vita è stata spenta dai colpi del Razziatore.
var raider_extinctions: int = 0

var _rng: RandomNumberGenerator


func _init(p_config: GalaxyConfig, p_universe_seed: int, p_cycle_index: int, p_memory: RaiderMemory) -> void:
	config = p_config
	universe_seed = p_universe_seed
	cycle_index = p_cycle_index
	memory = p_memory
	total_steps = ceili(config.cycle_years / SimClock.STEP_YEARS)
	_rng = SimRandom.make(universe_seed, "galassia/%d" % cycle_index)
	_generate()


func time_years() -> float:
	return steps_done * SimClock.STEP_YEARS


func progress() -> float:
	return clampf(float(steps_done) / total_steps, 0.0, 1.0)


static func pair_key(a: int, b: int) -> int:
	return mini(a, b) * 100000 + maxi(a, b)


func relation(a: int, b: int) -> float:
	return relations.get(pair_key(a, b), 0.0)


func has_relation(a: int, b: int) -> bool:
	return relations.has(pair_key(a, b))


func living_systems() -> int:
	var count: int = 0
	for s: StarSystemState in systems:
		if s.has_life():
			count += 1
	return count


func region_size(species_id: int) -> int:
	var count: int = 0
	for s: StarSystemState in systems:
		if s.has_life() and s.species_id == species_id:
			count += 1
	return count


## Finestra di vita astratta di un sistema non osservato, 0..1.
func window_of(s: StarSystemState) -> float:
	return s.orbit_fit * (0.5 + 0.5 * sin(TAU * steps_done / s.window_period + s.window_phase))


func can_travel_to(index: int) -> bool:
	return not bound and index >= 0 and index < systems.size() and not systems[index].collapsed


func set_focus(index: int) -> void:
	focus = index
	if index >= 0:
		systems[index].visited = true


# ---------------- Generazione ----------------

func _generate() -> void:
	# La galassia nasce dall'esplosione: posizioni, tipi di stella e materia vengono da lì.
	birth = BigBangSim.new(_rng, config.system_count)
	for i: int in config.system_count:
		var s := StarSystemState.new()
		s.index = i
		s.seed_value = _rng.randi()
		s.display_name = _make_name()
		s.position = birth.system_position[i]
		s.matter = birth.system_matter[i]
		s.star_kind = birth.star_kind(i, _rng)
		var info: Dictionary = StarCatalog.INFO[s.star_kind]
		s.star_mass = _rng.randf_range(info["mass"][0], info["mass"][1])
		s.orbit_fit = _rng.randf_range(0.55, 1.0)
		s.window_period = _rng.randf_range(1400.0, 3600.0)
		s.window_phase = _rng.randf_range(0.0, TAU)
		# Ogni tipo ha la sua durata: le giganti muoiono presto, le nane rosse quasi mai, i resti non collassano più.
		s.collapse_step = int(total_steps * _rng.randf_range(info["life"][0], info["life"][1]))
		systems.append(s)
	for a: int in systems.size():
		for b: int in range(a + 1, systems.size()):
			if systems[a].position.distance_to(systems[b].position) <= config.contact_range:
				neighbor_pairs.append(Vector2i(a, b))


func _make_name() -> String:
	var text: String = ""
	for k: int in _rng.randi_range(2, 3):
		text += SYLLABLES[_rng.randi_range(0, SYLLABLES.size() - 1)]
	return text.capitalize()


## Dati completi di un sistema per la simulazione di dettaglio. Stesso seme = stessi pianeti.
## Ogni sistema ha da 1 a 5 pianeti, diversi per distanza, forma dell'orbita, taglia, acqua e vulcani.
func build_system_data(index: int) -> SystemData:
	var s: StarSystemState = systems[index]
	var rng := RandomNumberGenerator.new()
	rng.seed = s.seed_value
	var star := StarData.new()
	star.display_name = s.display_name
	star.mass_solar = s.star_mass
	var info: Dictionary = StarCatalog.INFO[s.star_kind]
	star.kind = s.star_kind
	star.luminosity_solar = StarCatalog.luminosity(s.star_kind, s.star_mass)
	star.temperature_k = info["temp"]
	star.radius_solar = info["size"]
	star.display_size = info["size"]
	star.color = info["color"]
	star.radiation = info["radiation"]
	star.remnant = info["remnant"]
	var data := SystemData.new()
	data.star = star
	# Da 1 a 5 pianeti. Le distanze partono vicino alla stella e crescono di un fattore casuale;
	# poi tutto il sistema viene spostato perché il pianeta più vicino alla fascia abitabile
	# ci cada dentro (orbit_fit alto) o un po' fuori (orbit_fit basso).
	var scale: float = StarCatalog.orbit_scale(star.luminosity_solar)
	var roll: float = rng.randf()
	var count: int = 1
	for limit: float in [0.1, 0.35, 0.68, 0.9]:
		if roll > limit:
			count += 1
	var axes := PackedFloat32Array()
	var axis: float = rng.randf_range(0.32, 0.6)
	for i: int in count:
		axes.append(axis)
		axis *= rng.randf_range(1.4, 1.75)
	var habitable: float = 0.9
	var nearest: int = 0
	for i: int in count:
		if absf(log(axes[i] / habitable)) < absf(log(axes[nearest] / habitable)):
			nearest = i
	var miss: float = (1.0 - s.orbit_fit) * 0.22
	var shift: float = habitable * (1.0 + rng.randf_range(-miss, miss)) / axes[nearest]
	var planets: Array[PlanetData] = []
	for i: int in count:
		var p := PlanetData.new()
		var a: float = axes[i] * shift
		# zone: -1 molto dentro la fascia abitabile, 0 dentro, +1 molto fuori.
		var zone: float = clampf(log(a / habitable) / log(2.5), -1.0, 1.0)
		p.display_name = _planet_name(s.display_name, i + 1)
		p.semi_major_axis_au = a * scale
		p.eccentricity = rng.randf_range(0.01, 0.07) if i == nearest else rng.randf_range(0.02, 0.26)
		p.phase_at_epoch = rng.randf_range(0.0, TAU)
		p.mass_earth = rng.randf_range(0.3, 2.2)
		p.radius_earth = clampf(pow(p.mass_earth, 0.3) * rng.randf_range(0.9, 1.1), 0.6, 1.45)
		p.obliquity_deg = rng.randf_range(3.0, 32.0)
		p.eccentricity_amplitude = rng.randf_range(0.02, 0.05) if i == nearest else rng.randf_range(0.04, 0.12)
		p.eccentricity_period_years = rng.randf_range(55000.0, 120000.0)
		p.obliquity_amplitude_deg = rng.randf_range(2.0, 8.0)
		p.obliquity_period_years = rng.randf_range(28000.0, 48000.0)
		p.periapsis_deg = rng.randf_range(0.0, 360.0)
		p.precession_period_years = rng.randf_range(140000.0, 420000.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		p.inclination_deg = rng.randf_range(-7.0, 7.0)
		p.hydrocarbons = clampf(rng.randf_range(-0.2, 1.0), 0.0, 1.0)
		p.minerals = clampf(rng.randf_range(-0.1, 1.0), 0.0, 1.0)
		p.volcanism = clampf(0.15 + 0.3 * p.mass_earth + rng.randf_range(-0.1, 0.25), 0.05, 1.0)
		if zone < -0.25:
			# Interno: roccia calda e chiara, poca acqua.
			p.base_color = Color.from_hsv(rng.randf_range(0.02, 0.11), rng.randf_range(0.35, 0.6), rng.randf_range(0.5, 0.72))
			p.albedo = rng.randf_range(0.35, 0.55)
			p.greenhouse_k = rng.randf_range(8.0, 20.0)
			p.water_start = rng.randf_range(0.02, 0.25)
			p.atmosphere_start = rng.randf_range(0.15, 0.6)
		elif zone < 0.3:
			# Fascia abitabile: mondi misti, spesso con mari.
			p.base_color = Color.from_hsv(rng.randf_range(0.06, 0.16), rng.randf_range(0.25, 0.5), rng.randf_range(0.45, 0.65))
			p.albedo = rng.randf_range(0.26, 0.4)
			p.greenhouse_k = rng.randf_range(22.0, 34.0)
			p.water_start = rng.randf_range(0.3, 0.8)
			p.atmosphere_start = rng.randf_range(0.4, 0.65)
		else:
			# Esterno: freddo, molta acqua che resta ghiaccio.
			p.base_color = Color.from_hsv(rng.randf_range(0.5, 0.66), rng.randf_range(0.15, 0.4), rng.randf_range(0.45, 0.7))
			p.albedo = rng.randf_range(0.3, 0.55)
			p.greenhouse_k = rng.randf_range(25.0, 45.0)
			p.water_start = rng.randf_range(0.4, 0.95)
			p.atmosphere_start = rng.randf_range(0.2, 0.7)
		# La materia raccolta dal Big Bang decide di cosa sono fatti i pianeti di questo sistema.
		p.atmosphere_start = clampf(p.atmosphere_start * lerpf(0.6, 1.4, (s.matter[BigBangSim.Element.GAS] - 0.25) / 2.25 * 2.0), 0.0, 1.0)
		p.water_start = clampf(p.water_start * s.matter[BigBangSim.Element.ICE], 0.0, 1.0)
		p.hydrocarbons = clampf(p.hydrocarbons * s.matter[BigBangSim.Element.CARBON], 0.0, 1.0)
		p.minerals = clampf(p.minerals * s.matter[BigBangSim.Element.SILICON], 0.0, 1.0)
		p.volcanism = clampf(p.volcanism * lerpf(0.7, 1.3, clampf(s.matter[BigBangSim.Element.METAL] - 0.5, 0.0, 1.0)), 0.05, 1.0)
		planets.append(p)
	data.planets = planets
	var cycle := CycleConfig.new()
	cycle.cycle_years = s.collapse_step * SimClock.STEP_YEARS
	# Il collasso dura circa quanto nel ciclo breve di M1 (48.000 anni), qualunque sia la vita della stella.
	cycle.collapse_fraction = clampf(48000.0 / cycle.cycle_years, 0.03, 0.2)
	cycle.formation_fraction = clampf(19200.0 / cycle.cycle_years, 0.01, 0.1)
	cycle.collapse_luminosity_boost = 1.0 if star.remnant else 30.0
	if star.remnant:
		# Un resto stellare non cambia più: luce costante.
		cycle.luminosity_start = 1.0
		cycle.luminosity_end = 1.0
	data.cycle = cycle
	return data


const ROMAN: Array[String] = ["I", "II", "III", "IV", "V", "VI"]


static func _planet_name(star_name: String, number: int) -> String:
	return "%s %s" % [star_name, ROMAN[clampi(number - 1, 0, ROMAN.size() - 1)]]


# ---------------- Passo ----------------

func step() -> void:
	if ended:
		return
	steps_done += 1
	_collapse_stars()
	_spark_life()
	_grow()
	if steps_done % 10 == 0:
		_expand()
		_contacts()
	_trade_and_war()
	if steps_done % 50 == 0:
		_probes_and_hybrids()
	_resolve_pending_contact()
	_raider()
	_score_and_stats()
	if steps_done >= total_steps:
		ended = true
		cycle_ended.emit(summary())


func _collapse_stars() -> void:
	for s: StarSystemState in systems:
		if not s.collapsed and steps_done >= s.collapse_step:
			if s.species_id >= 0:
				_remove_life(s)
			s.collapsed = true
			s.population = 0.0
			s.tech = 0.0
			star_collapsed.emit(s.index)


func _spark_life() -> void:
	for s: StarSystemState in systems:
		if s.collapsed or s.species_id >= 0 or s.index == focus:
			continue
		var w: float = window_of(s)
		if w > 0.6 and _rng.randf() < config.spark_chance * (w - 0.6) / 0.4:
			_birth(s, Genome.random(_rng), false)


func _birth(s: StarSystemState, genome: Genome, witnessed: bool) -> SpeciesState:
	var sp := SpeciesState.new(species.size(), _make_name(), s.index, genome)
	sp.witnessed = witnessed
	species.append(sp)
	species_born += 1
	s.species_id = sp.id
	s.population = maxf(s.population, 0.05)
	s.tech = 0.0
	life_born.emit(s.index, sp.id)
	return sp


func _remove_life(s: StarSystemState) -> void:
	var sid: int = s.species_id
	s.species_id = -1
	s.population = 0.0
	s.tech = 0.0
	s.hybrid_of = -1
	if region_size(sid) == 0:
		species[sid].alive = false
	life_extinct.emit(s.index, sid)
	if bound and bound_system == s.index:
		bound = false
		bound_system = -1
		bound_changed.emit(false, s.index)


func _grow() -> void:
	for s: StarSystemState in systems:
		if not s.has_life():
			s.corruption = maxf(0.0, s.corruption - 0.0005)
			continue
		if s.index != focus:
			# Fuori dalla finestra la vita rallenta ma non sparisce: è già adattata.
			var w: float = 0.4 + 0.6 * window_of(s)
			s.population += config.growth_rate * w * (1.0 - s.population) - s.corruption * 0.006
			s.population = clampf(s.population, 0.0, 1.0)
		s.tech = minf(1.0, s.tech + config.tech_rate * s.population * (1.0 - s.corruption))
		s.corruption = maxf(0.0, s.corruption - 0.0005)
		if s.population <= 0.01 and s.index != focus:
			if s.corruption > 0.1:
				raider_extinctions += 1
			_remove_life(s)


## Viaggio interstellare: una specie abbastanza sviluppata popola un sistema sterile vicino.
func _expand() -> void:
	for s: StarSystemState in systems:
		if not s.has_life() or s.tech < TECH_FOR_TRAVEL or s.population < 0.5:
			continue
		if _rng.randf() > 0.02 * (0.5 + species[s.species_id].aggression):
			continue
		var reach: float = config.travel_range * s.tech
		var best: StarSystemState = null
		var best_distance: float = reach
		for t: StarSystemState in systems:
			if t.collapsed or t.species_id >= 0:
				continue
			var d: float = s.position.distance_to(t.position)
			if d < best_distance:
				best_distance = d
				best = t
		if best == null:
			continue
		s.population -= 0.15
		best.species_id = s.species_id
		best.population = 0.12
		best.tech = s.tech * 0.6
		colonized.emit(best.index, s.species_id, s.index)


func _contacts() -> void:
	for pair: Vector2i in neighbor_pairs:
		var a: StarSystemState = systems[pair.x]
		var b: StarSystemState = systems[pair.y]
		if not a.has_life() or not b.has_life() or a.species_id == b.species_id:
			continue
		if has_relation(a.species_id, b.species_id):
			continue
		# Serve che almeno una delle due sappia viaggiare, altrimenti non si vedono.
		if maxf(a.tech, b.tech) < TECH_FOR_TRAVEL * 0.6:
			continue
		var own: int = _player_species_in(a.species_id, b.species_id)
		if own >= 0 and pending_contact.x < 0:
			# L'approccio lo sceglie il giocatore: intanto le due specie si osservano.
			relations[pair_key(a.species_id, b.species_id)] = 0.0
			pending_contact = Vector2i(own, b.species_id if own == a.species_id else a.species_id)
			_pending_since = steps_done
			contact_pending.emit(pending_contact.x, pending_contact.y)
		elif own < 0:
			_set_relation(a.species_id, b.species_id, _natural_relation(species[a.species_id], species[b.species_id]))


## -1 se nessuna delle due è la specie a cui il giocatore è vincolato, altrimenti il suo id.
func _player_species_in(a: int, b: int) -> int:
	if not bound or bound_system < 0:
		return -1
	var mine: int = systems[bound_system].species_id
	if mine == a or mine == b:
		return mine
	return -1


## Le specie simulate reagiscono in base a genoma e memoria degli incontri passati.
func _natural_relation(a: SpeciesState, b: SpeciesState) -> float:
	var value: float = 1.1 - (a.aggression + b.aggression)
	value += a.encounter_memory.get(b.id, 0.0) + b.encounter_memory.get(a.id, 0.0)
	value += _rng.randf_range(-0.2, 0.2)
	return clampf(value, -1.0, 1.0)


func _set_relation(a: int, b: int, value: float) -> void:
	var key: int = pair_key(a, b)
	var before: float = relations.get(key, 0.0)
	relations[key] = clampf(value, -1.0, 1.0)
	if value >= TRADE_FROM and before < TRADE_FROM:
		trades_started += 1
	if value <= WAR_FROM and before > WAR_FROM:
		wars_started += 1
	contact_made.emit(a, b, relations[key])


## Il giocatore decide come la sua specie si presenta. Restituisce la relazione che ne risulta.
func answer_contact(approach: Approach) -> float:
	if pending_contact.x < 0:
		return 0.0
	var mine: SpeciesState = species[pending_contact.x]
	var other: SpeciesState = species[pending_contact.y]
	var value: float = 0.0
	match approach:
		Approach.TRADE:
			# Una specie aggressiva approfitta di chi si presenta disarmato.
			value = 0.8 - other.aggression * 1.3 + other.encounter_memory.get(mine.id, 0.0)
		Approach.OBSERVE:
			value = 0.1 - maxf(0.0, other.aggression - 0.7)
		Approach.INTIMIDATE:
			# Funziona solo se si è davvero più forti: altrimenti è guerra.
			value = 0.35 if _species_strength(mine.id) > _species_strength(other.id) * 1.2 else -0.7
		Approach.CONFLICT:
			value = -1.0
	other.encounter_memory[mine.id] = clampf(other.encounter_memory.get(mine.id, 0.0) + (0.2 if value > 0.0 else -0.3), -1.0, 1.0)
	pending_contact = Vector2i(-1, -1)
	_set_relation(mine.id, other.id, value)
	return relation(mine.id, other.id)


func _resolve_pending_contact() -> void:
	if pending_contact.x < 0:
		return
	var gone: bool = not species[pending_contact.x].alive or not species[pending_contact.y].alive
	if gone:
		pending_contact = Vector2i(-1, -1)
	elif steps_done - _pending_since > CONTACT_TIMEOUT_STEPS:
		answer_contact(Approach.OBSERVE)


func _species_strength(species_id: int) -> float:
	var total: float = 0.0
	for s: StarSystemState in systems:
		if s.has_life() and s.species_id == species_id:
			total += s.strength()
	return total


func _trade_and_war() -> void:
	for pair: Vector2i in neighbor_pairs:
		var a: StarSystemState = systems[pair.x]
		var b: StarSystemState = systems[pair.y]
		if not a.has_life() or not b.has_life() or a.species_id == b.species_id:
			continue
		var rel: float = relation(a.species_id, b.species_id)
		if rel >= TRADE_FROM:
			# Rotta economica: scambio di risorse e conoscenze.
			for s: StarSystemState in [a, b]:
				if s.index != focus:
					s.population = minf(1.0, s.population + 0.0008 * rel)
				s.tech = minf(1.0, s.tech + 0.0003 * rel)
		elif rel <= WAR_FROM:
			var sa: float = a.strength() * (1.5 if b.hybrid_of == a.species_id else 1.0)
			var sb: float = b.strength() * (1.5 if a.hybrid_of == b.species_id else 1.0)
			_war_damage(a, sb * -rel, b.species_id)
			if b.has_life():
				_war_damage(b, sa * -rel, a.species_id)


func _war_damage(target: StarSystemState, force: float, attacker: int) -> void:
	if target.index == focus:
		# Nel sistema osservato la guerra arriva come corruzione: la vede la simulazione di dettaglio.
		target.corruption = minf(1.0, target.corruption + 0.0015 * force)
		return
	if steps_done < target.truce_until:
		return
	target.population -= 0.004 * force
	if target.population <= 0.02 and species[attacker].alive:
		var loser: int = target.species_id
		_remove_life(target)
		target.species_id = attacker
		target.population = 0.2
		target.tech = 0.3
		target.truce_until = steps_done + 600
		conquests += 1
		species[loser].encounter_memory[attacker] = -1.0
		conquered.emit(target.index, attacker)


## Sonde, rapimenti e ibridi: una specie curiosa e sviluppata studia le vicine.
func _probes_and_hybrids() -> void:
	for pair: Vector2i in neighbor_pairs:
		for order: int in 2:
			var from: StarSystemState = systems[pair.x if order == 0 else pair.y]
			var to: StarSystemState = systems[pair.y if order == 0 else pair.x]
			if not from.has_life() or not to.has_life() or from.species_id == to.species_id:
				continue
			var sp: SpeciesState = species[from.species_id]
			if from.tech < TECH_FOR_PROBES or to.hybrid_of == sp.id:
				continue
			if _rng.randf() > 0.25 * sp.curiosity:
				continue
			sp.abductions += 1
			probe_sent.emit(from.index, to.index, sp.id)
			if sp.abductions % ABDUCTIONS_FOR_HYBRID == 0:
				to.hybrid_of = sp.id
				hybrids_by_species += 1
				from.tech = minf(1.0, from.tech + 0.08)
				hybrid_created.emit(to.index, sp.id)
				# Se l'altra specie se ne accorge, i rapporti peggiorano.
				if _rng.randf() < 0.4 and has_relation(from.species_id, to.species_id):
					_set_relation(from.species_id, to.species_id, relation(from.species_id, to.species_id) - 0.5)


# ---------------- Razziatore ----------------

func _raider() -> void:
	if not RaiderAISystem.enabled:
		return
	_raider_wait += 1
	if _raider_wait < int(memory.patience_steps) * 2:
		return
	_raider_wait = 0
	# 1. Osservazione.
	var living: int = living_systems()
	if living == 0:
		raider_last_action = RaiderAction.OBSERVE
		raider_excess = 0.0
		raider_thought = "Galassia silenziosa: osserva."
		return
	var biggest: int = -1
	var biggest_size: int = 0
	for sp: SpeciesState in species:
		if sp.alive:
			var size: int = region_size(sp.id)
			if size > biggest_size:
				biggest_size = size
				biggest = sp.id
	# 2. Domanda e soglia di tolleranza.
	raider_excess = maxf(living / memory.tolerance_systems, biggest_size / memory.tolerance_region)
	# Nei cicli avanzati, ciò che ha imparato dalle specie: ibridi di studio.
	if memory.hybrid_knowledge >= 1.0 and raider_excess >= 0.6:
		var host: StarSystemState = _richest_system(biggest, true)
		if host != null:
			host.infiltrated = true
			raider_hybrids += 1
			raider_last_action = RaiderAction.HYBRID
			raider_thought = "Ha imparato dagli ibridi: ne pianta uno su %s." % host.display_name
			raider_acted.emit(RaiderAction.HYBRID, host.index, 0.0)
			if raider_excess < 1.0:
				return
	if raider_excess < 1.0:
		raider_last_action = RaiderAction.TOLERATE
		raider_thought = "Tollera: %d sistemi vivi su %d, regione più grande %d su %d." % [
			living, int(memory.tolerance_systems), biggest_size, int(memory.tolerance_region)]
		return
	# 3. Risposta e 4. Azione.
	var reap: bool = raider_excess >= 1.6
	raider_last_action = RaiderAction.REAP if reap else RaiderAction.CONTAIN
	for k: int in (2 if reap else 1):
		var target: StarSystemState = _richest_system(biggest, false)
		if target == null:
			break
		var force: float = memory.aggression * (2.0 if target.infiltrated else 1.0) * (1.6 if reap else 1.0)
		target.corruption = minf(1.0, target.corruption + force)
		if target.index != focus:
			target.population = maxf(0.0, target.population - force * 0.6)
		raider_strikes += 1
		raider_acted.emit(raider_last_action, target.index, force)
	raider_thought = "%s: la vita supera la tolleranza di %.1f volte." % [RAIDER_ACTION_NAMES[raider_last_action], raider_excess]


func _richest_system(species_id: int, only_clean: bool) -> StarSystemState:
	var best: StarSystemState = null
	var best_value: float = -1.0
	for s: StarSystemState in systems:
		if not s.has_life() or s.species_id != species_id:
			continue
		if only_clean and s.infiltrated:
			continue
		# Chi è appena stato colpito conta meno: il colpo successivo va altrove.
		var value: float = s.population * (1.0 - s.corruption)
		if value > best_value:
			best_value = value
			best = s
	return best


## Fine ciclo: cosa ricorda il Razziatore della galassia. Regole fisse, parametri con limiti.
func learn() -> void:
	if not RaiderAISystem.enabled:
		return
	if hybrids_by_species > 0:
		# Ha visto le specie creare ibridi: impara la pratica.
		memory.hybrid_knowledge += 0.5
	if raider_extinctions >= 4:
		# Ha spento troppi mondi: lascia crescere un po' di più prima di colpire.
		memory.tolerance_systems *= 1.1
		memory.tolerance_region *= 1.05
	elif peak_region > memory.tolerance_region:
		# Una specie si è allargata oltre la soglia: tollera meno.
		memory.tolerance_region *= 0.85
		memory.tolerance_systems *= 0.92
	elif peak_living > memory.tolerance_systems:
		memory.tolerance_systems *= 0.9
	memory.clamp_all()


# ---------------- Sistema osservato ----------------

## La simulazione di dettaglio comanda i numeri del sistema osservato.
## Restituisce la specie del sistema dopo l'aggiornamento (-1 = sterile).
func focus_report(life: bool, biomass: float, genome: Genome) -> int:
	if focus < 0:
		return -1
	var s: StarSystemState = systems[focus]
	if s.collapsed:
		return -1
	if life:
		if s.species_id < 0:
			# Nata sotto gli occhi del giocatore: da ora è vincolato a questo sistema.
			_birth(s, genome, true)
			bound = true
			bound_system = s.index
			bound_changed.emit(true, s.index)
		s.population = clampf(biomass / 8.0, 0.03, 1.0)
	elif s.species_id >= 0:
		_remove_life(s)
	return s.species_id


func _score_and_stats() -> void:
	var living: int = 0
	var sizes: Dictionary[int, int] = {}
	for s: StarSystemState in systems:
		if not s.has_life():
			continue
		living += 1
		sizes[s.species_id] = sizes.get(s.species_id, 0) + 1
		# Eredità: la vita delle specie nate sotto gli occhi del giocatore, ovunque arrivino.
		if species[s.species_id].witnessed and s.index != focus:
			score += s.population * SimClock.STEP_YEARS / 1000.0
	peak_living = maxi(peak_living, living)
	for size: int in sizes.values():
		peak_region = maxi(peak_region, size)


func summary() -> Dictionary:
	return {
		"cycle": cycle_index,
		"species_born": species_born,
		"peak_living": peak_living,
		"peak_region": peak_region,
		"wars": wars_started,
		"trades": trades_started,
		"conquests": conquests,
		"hybrids": hybrids_by_species,
		"raider_strikes": raider_strikes,
		"raider_hybrids": raider_hybrids,
		"raider_extinctions": raider_extinctions,
		"living_at_end": living_systems(),
		"score": roundi(score),
	}
