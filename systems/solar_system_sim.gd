class_name SolarSystemSim
extends RefCounted
## Un sistema solare per un ciclo cosmico. Matematica pura: gira in headless.
## Ordine di ogni passo: stella -> clima -> stress placche -> finestra di vita -> genoma -> atmosfera -> AI.

signal phase_changed(phase: Phase)
signal plate_detached(planet: int, plate: int)
signal life_born(planet: int, plate: int)
signal life_extinct(planet: int)
signal raider_struck(planet: int, plate: int)
signal orbit_nudged(planet: int)
signal planet_purified(planet: int)
signal erupted(planet: int, plate: int)
signal mind_awakened(planet: int)
## Pericoli dallo spazio (vedi HazardSystem): annunciato, arrivato (con la biomassa persa), evitato dal giocatore.
signal hazard_warned(event: Dictionary)
signal hazard_struck(event: Dictionary, lost: float)
signal hazard_averted(event: Dictionary)
signal comet_sent(planet: int)
signal cycle_ended(summary: Dictionary)

enum Phase { FORMATION, STABLE, COLLAPSE, ENDED }

const PHASE_NAMES: Array[String] = ["Formazione", "Era stabile", "Collasso", "Fine del ciclo"]
## Spostamento dell'orbita per ogni intervento del giocatore: frazione della distanza di partenza.
const NUDGE_FRACTION: float = 0.03
## L'idoneità alla vita di ogni corpo si ricalcola ogni tanti passi (un passo = un milione di anni).
const ABIOGENESIS_EVERY: int = 5
## Raggio del Sole in UA.
const SUN_RADIUS_AU: float = 0.00465
const GARDENER_ENERGY_MAX: float = 3.0
## Passi per ricaricare un intervento (300 passi = 30.000 anni = 30 s a x1).
const GARDENER_RECHARGE_STEPS: float = 300.0

var data: SystemData
var cycle_index: int = 0
var planets: Array[PlanetState] = []
var raider: RaiderAISystem
var phase: Phase = Phase.FORMATION
var steps_done: int = 0
## Luminosità attuale della stella (solari) e raggio relativo a quello nominale.
var luminosity: float = 1.0
var star_radius_factor: float = 1.0
## Raggio vero della stella adesso (UA): quando si gonfia inghiotte i pianeti più vicini.
var star_radius_au: float = 0.005
var gardener_energy: float = GARDENER_ENERGY_MAX
## Falso mentre si recupera il passato di un sistema appena raggiunto: lì la vita la decide la galassia.
var natural_abiogenesis: bool = true

# --- Statistiche del ciclo ---
var peak_biomass: float = 0.0
var species_born: int = 0
var extinctions: int = 0
var plates_lost: int = 0
var first_life_step: int = -1
## Punteggio del ciclo ("eredità"): vita mantenuta nel tempo, più un premio per ogni pianeta
## ancora vivo quando la stella comincia a collassare.
var score: float = 0.0

## Punti per unità di biomassa mantenuta per 1000 anni.
const SCORE_PER_BIOMASS_KYR: float = 1.0
const SCORE_SURVIVOR_BONUS: float = 150.0
## Purificare lascia questa frazione di corruzione sulle placche del pianeta.
const PURIFY_KEEP: float = 0.0
## Durata della protezione (240 passi = 240 milioni di anni = 24 s a x1): copre brillamenti, supernove e campo spento.
const SHIELD_STEPS: int = 240

## Pericoli annunciati e non ancora arrivati.
var hazards: Array[Dictionary] = []
var hazards_struck: int = 0
var hazards_averted: int = 0
## Registro delle cause: cosa è successo e quando ({"step", "text"}), le ultime LOG_SIZE voci.
var log: Array[Dictionary] = []
const LOG_SIZE: int = 40
## Falso nei test che vogliono un sistema tranquillo.
var hazards_enabled: bool = true

var _rng_life: RandomNumberGenerator
var _rng_hazard: RandomNumberGenerator
var _rng_eco: RandomNumberGenerator
var _rng_surface: RandomNumberGenerator
var _ended: bool = false


func _init(p_data: SystemData, universe_seed: int, p_cycle_index: int, memory: RaiderMemory) -> void:
	data = p_data
	cycle_index = p_cycle_index
	raider = RaiderAISystem.new(memory)
	_rng_life = SimRandom.make(universe_seed, "vita/%d" % cycle_index)
	_rng_eco = SimRandom.make(universe_seed, "ecosistema/%d" % cycle_index)
	_rng_surface = SimRandom.make(universe_seed, "superficie/%d" % cycle_index)
	_rng_hazard = SimRandom.make(universe_seed, "pericoli/%d" % cycle_index)
	for pd: PlanetData in data.planets:
		planets.append(PlanetState.new(pd))
	_update_star()
	for p: PlanetState in planets:
		ClimateSystem.update(p, 0.0, luminosity, 1.0, parent_of(p), data.star.mass_solar)


## Il pianeta attorno a cui gira una luna, o null.
func parent_of(p: PlanetState) -> PlanetState:
	return planets[p.data.parent] if p.data.parent >= 0 and p.data.parent < planets.size() else null


func time_years() -> float:
	return steps_done * SimClock.STEP_YEARS


## Avanzamento del ciclo, 0..1.
func progress() -> float:
	return clampf(time_years() / data.cycle.cycle_years, 0.0, 1.0)


func total_biomass() -> float:
	var total: float = 0.0
	for p: PlanetState in planets:
		total += p.total_biomass()
	return total


func step() -> void:
	if _ended:
		return
	steps_done += 1
	var u: float = progress()
	var cfg: CycleConfig = data.cycle
	var new_phase: Phase = Phase.STABLE
	if u >= 1.0:
		new_phase = Phase.ENDED
	elif u < cfg.formation_fraction:
		new_phase = Phase.FORMATION
	elif u > 1.0 - cfg.collapse_fraction:
		new_phase = Phase.COLLAPSE
	if new_phase != phase:
		phase = new_phase
		phase_changed.emit(phase)

	_update_star()
	var formation_left: float = clampf(1.0 - u / maxf(cfg.formation_fraction, 0.0001), 0.0, 1.0)
	var forming: bool = phase == Phase.FORMATION
	for pi: int in planets.size():
		var p: PlanetState = planets[pi]
		p.shield_steps = maxi(0, p.shield_steps - 1)
		HazardSystem.field_tick(p)
		ClimateSystem.update(p, time_years(), luminosity, formation_left, parent_of(p), data.star.mass_solar)
		p.radiation = clampf(data.star.radiation / (p.semi_major_axis_au * p.semi_major_axis_au), 0.0, 1.0)
		# Energia di marea per la vita: 1 con il calore di Io (2 W/m²).
		p.tide = clampf(sqrt(p.tidal_flux / 2.0), 0.0, 1.0)
		for plate: int in PlateStressSystem.update(p, data.star.mass_solar, forming, star_radius_au):
			plates_lost += 1
			plate_detached.emit(pi, plate)
		for plate: int in SurfaceSystem.update(p, _rng_surface, 1.0 - 0.7 * u):
			if not forming:
				erupted.emit(pi, plate)
		if not forming:
			var born: int = AbiogenesisSystem.update(p, _rng_life, natural_abiogenesis, (steps_done + pi) % ABIOGENESIS_EVERY == 0 or steps_done < 3)
			if born >= 0:
				if first_life_step < 0:
					first_life_step = steps_done
				if not p.life_alive:
					if p.origin.is_empty():
						p.origin = {"years": time_years(), "genome": p.colonies[born].genome, "arrived": false}
					p.life_alive = true
					p.life_ever_born = true
					species_born += 1
					note("Nasce la vita su %s: %s." % [p.data.display_name, LifeChemistry.describe(p.colonies[born].genome)])
					life_born.emit(pi, born)
			GenomeSystem.update(p, _rng_life)
			EcosystemSystem.update(p, _rng_eco)
			var was_mind: bool = p.collective
			GenomeSystem.update_mind(p)
			if p.collective and not was_mind:
				mind_awakened.emit(pi)
			AtmosphereSystem.update(p)
			if p.life_alive and p.colonized_plates() == 0:
				p.life_alive = false
				extinctions += 1
				note("La vita su %s si estingue%s." % [p.data.display_name, _last_cause(pi)])
				life_extinct.emit(pi)

	if hazards_enabled and not forming and phase != Phase.ENDED:
		_step_hazards()

	if phase == Phase.STABLE or phase == Phase.COLLAPSE:
		for hit: Vector2i in raider.step(planets):
			if planets[hit.x].shield_steps == 0:
				AtmosphereSystem.strike(planets[hit.x])
			raider_struck.emit(hit.x, hit.y)

	var biomass_now: float = total_biomass()
	peak_biomass = maxf(peak_biomass, biomass_now)
	if phase == Phase.STABLE:
		score += biomass_now * SimClock.STEP_YEARS / 1000.0 * SCORE_PER_BIOMASS_KYR
	gardener_energy = minf(GARDENER_ENERGY_MAX, gardener_energy + 1.0 / GARDENER_RECHARGE_STEPS)

	if phase == Phase.ENDED:
		_ended = true
		cycle_ended.emit(summary())


func _step_hazards() -> void:
	for event: Dictionary in HazardSystem.schedule(self, _rng_hazard):
		hazards.append(event)
		hazard_warned.emit(event)
	for i: int in range(hazards.size() - 1, -1, -1):
		var event: Dictionary = hazards[i]
		if steps_done < (event["at"] as int):
			continue
		hazards.remove_at(i)
		if event["averted"]:
			continue
		var lost: float = HazardSystem.strike(self, event, _rng_hazard)
		hazards_struck += 1
		_recent_hazard = event
		_recent_hazard_step = steps_done
		if lost > 0.05 or (event["kind"] as int) == HazardSystem.Kind.FIELD_COLLAPSE:
			note("%s: persa biomassa %.1f." % [HazardSystem.describe(self, event), lost])
		hazard_struck.emit(event, lost)


var _recent_hazard: Dictionary = {}
var _recent_hazard_step: int = -100000


## Se un pericolo ha colpito da poco, è la causa più probabile di un'estinzione.
func _last_cause(planet: int) -> String:
	if _recent_hazard.is_empty() or steps_done - _recent_hazard_step > 60:
		return ""
	var target: int = _recent_hazard["planet"]
	if target >= 0 and target != planet:
		return ""
	return " dopo: %s" % HazardSystem.describe_inline(self, _recent_hazard)


## Scrive una riga nel registro delle cause.
func note(text: String) -> void:
	log.append({"step": steps_done, "text": text})
	if log.size() > LOG_SIZE:
		log.remove_at(0)


## Il prossimo pericolo annunciato che riguarda questo pianeta (o tutto il sistema), o un dizionario vuoto.
func next_hazard(planet: int = -1) -> Dictionary:
	var best: Dictionary = {}
	for event: Dictionary in hazards:
		if event["averted"] or ((event["planet"] as int) >= 0 and planet >= 0 and event["planet"] != planet):
			continue
		if best.is_empty() or (event["at"] as int) < (best["at"] as int):
			best = event
	return best


## Verbo del giocatore: devia l'asteroide o la cometa in arrivo (il più vicino nel tempo).
func deflect() -> bool:
	if _ended or gardener_energy < 1.0:
		return false
	var target: Dictionary = {}
	for event: Dictionary in hazards:
		if (event["kind"] as int) == HazardSystem.Kind.IMPACT and not event["averted"]:
			if target.is_empty() or (event["at"] as int) < (target["at"] as int):
				target = event
	if target.is_empty():
		return false
	target["averted"] = true
	gardener_energy -= 1.0
	hazards_averted += 1
	note("Deviato: %s." % HazardSystem.describe_inline(self, target))
	hazard_averted.emit(target)
	return true


## Verbo del giocatore: spinge una cometa di ghiaccio verso un pianeta roccioso. Porta acqua; il colpo è piccolo.
const COMET_WATER: float = 0.08


func send_comet(planet: int) -> bool:
	if _ended or gardener_energy < 1.0 or planet < 0 or planet >= planets.size() or planets[planet].data.is_giant():
		return false
	var p: PlanetState = planets[planet]
	if p.water >= 1.0:
		return false
	p.water = minf(1.0, p.water + COMET_WATER)
	# Cade dove c'è meno vita.
	var plate: int = 0
	var least: float = 1.0e9
	for i: int in PlanetState.PLATES:
		var here: float = p.colonies[i].biomass if p.colonies[i] != null else 0.0
		if p.detached[i] == 0 and here < least:
			least = here
			plate = i
	if p.colonies[plate] != null:
		p.colonies[plate].biomass *= 0.85
	gardener_energy -= 1.0
	note("Una cometa guidata porta acqua su %s." % p.data.display_name)
	comet_sent.emit(planet)
	return true


## Verbo del giocatore: sposta leggermente l'orbita. direction: +1 allontana, -1 avvicina.
func nudge_orbit(planet: int, direction: float) -> bool:
	if _ended or gardener_energy < 1.0 or planet < 0 or planet >= planets.size():
		return false
	# Spostare una luna vuol dire spostare il suo pianeta (e tutte le sue lune con lui).
	if planets[planet].data.parent >= 0:
		planet = planets[planet].data.parent
	var p: PlanetState = planets[planet]
	var limit: float = ClimateSystem.max_offset_au(p.data)
	var wanted: float = clampf(p.axis_offset_au + signf(direction) * NUDGE_FRACTION * p.data.semi_major_axis_au, -limit, limit)
	if is_equal_approx(wanted, p.axis_offset_au):
		return false
	p.axis_offset_au = wanted
	gardener_energy -= 1.0
	orbit_nudged.emit(planet)
	return true


## Secondo verbo del giocatore: ripulisce un pianeta dalla corruzione del Razziatore
## e lo protegge dai prossimi colpi per SHIELD_STEPS passi.
func purify(planet: int) -> bool:
	if _ended or gardener_energy < 1.0 or planet < 0 or planet >= planets.size():
		return false
	var p: PlanetState = planets[planet]
	var clean: bool = max_corruption(planet) < 0.05
	if clean and (not p.life_alive or p.shield_steps > SHIELD_STEPS / 2):
		return false
	p.shield_steps = SHIELD_STEPS
	note("%s protetto." % p.data.display_name)
	for i: int in PlanetState.PLATES:
		p.corruption[i] *= PURIFY_KEEP
	gardener_energy -= 1.0
	planet_purified.emit(planet)
	return true


## Porta nel sistema una specie che esiste già nella galassia (coloni, o vita nata prima dell'arrivo).
func seed_life(genome: Genome, plates: int) -> int:
	var placed: int = 0
	for round: int in plates:
		var best_planet: int = -1
		var best_plate: int = -1
		var best: float = -1.0
		for pi: int in planets.size():
			var p: PlanetState = planets[pi]
			for plate: int in PlanetState.PLATES:
				if p.detached[plate] == 0 and p.colonies[plate] == null and p.suitability[plate] > best:
					best = p.suitability[plate]
					best_planet = pi
					best_plate = plate
		if best_planet < 0:
			break
		var target: PlanetState = planets[best_planet]
		# Chi arriva da fuori si adatta al posto: prende il mezzo e l'energia che trova.
		var settler: Genome = genome.mutated(_rng_life, 0.03)
		LifeChemistry.adapt(settler, target, best_plate, _rng_life)
		target.colonies[best_plate] = Colony.new(settler, 0.5, 1.0)
		if target.origin.is_empty():
			target.origin = {"years": time_years(), "genome": settler, "arrived": true}
		target.life_alive = true
		target.life_ever_born = true
		placed += 1
	return placed


## Toglie tutta la vita dal sistema (la specie è sparita a scala galattica).
func clear_life() -> void:
	for p: PlanetState in planets:
		for plate: int in PlanetState.PLATES:
			p.colonies[plate] = null
		p.life_alive = false


## Un colpo arrivato dalla scala galattica (Razziatore o guerra): corrompe le placche più vive.
func galactic_strike(force: float) -> void:
	var already: Array[Vector2i] = []
	for k: int in 3:
		var best := Vector2i(-1, -1)
		var best_biomass: float = 0.0
		for pi: int in planets.size():
			if planets[pi].shield_steps > 0:
				continue
			for plate: int in PlanetState.PLATES:
				var c: Colony = planets[pi].colonies[plate]
				if c != null and c.biomass > best_biomass and not already.has(Vector2i(pi, plate)):
					best_biomass = c.biomass
					best = Vector2i(pi, plate)
		if best.x < 0:
			return
		already.append(best)
		planets[best.x].corruption[best.y] = minf(1.0, planets[best.x].corruption[best.y] + force)
		AtmosphereSystem.strike(planets[best.x])
		raider_struck.emit(best.x, best.y)


## Genoma della colonia più grande del sistema, o null se non c'è vita.
func dominant_genome() -> Genome:
	var best: Colony = null
	for p: PlanetState in planets:
		for c: Colony in p.colonies:
			if c != null and (best == null or c.biomass > best.biomass):
				best = c
	return best.genome if best != null else null


func max_corruption(planet: int) -> float:
	var worst: float = 0.0
	for c: float in planets[planet].corruption:
		worst = maxf(worst, c)
	return worst


func summary() -> Dictionary:
	var alive: bool = false
	for p: PlanetState in planets:
		alive = alive or p.life_alive
	return {
		"cycle": cycle_index,
		"peak_biomass": snappedf(peak_biomass, 0.01),
		"species_born": species_born,
		"extinctions": extinctions,
		"plates_lost": plates_lost,
		"life_at_collapse": _life_reached_collapse,
		"life_at_end": alive,
		"first_life_step": first_life_step,
		"score": roundi(score),
	}


var _life_reached_collapse: bool = false


func _update_star() -> void:
	var cfg: CycleConfig = data.cycle
	var u: float = progress()
	var base: float = data.star.luminosity_solar * lerpf(cfg.luminosity_start, cfg.luminosity_end, u)
	if cfg.star_life_years > 0.0:
		# Stella vera: la luce cresce piano lungo tutta la sua vita, che può essere molto più lunga del ciclo.
		base = data.star.luminosity_solar * (1.0 if data.star.remnant else Astro.brightening(time_years() / cfg.star_life_years))
	var own_radius: float = SUN_RADIUS_AU * data.star.radius_solar
	var collapse_start: float = 1.0 - cfg.collapse_fraction
	if u > collapse_start:
		var v: float = (u - collapse_start) / maxf(cfg.collapse_fraction, 0.0001)
		if not _collapse_marked:
			_collapse_marked = true
			for p: PlanetState in planets:
				_life_reached_collapse = _life_reached_collapse or p.life_alive
				if p.life_alive:
					score += SCORE_SURVIVOR_BONUS
		luminosity = base * (1.0 + (cfg.collapse_luminosity_boost - 1.0) * v * v)
		star_radius_factor = 1.0 if data.star.remnant else 1.0 + 5.0 * v
		star_radius_au = lerpf(own_radius, maxf(cfg.giant_radius_au, own_radius), v * v)
	else:
		luminosity = base
		star_radius_factor = 1.0
		star_radius_au = own_radius


var _collapse_marked: bool = false
