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
signal cycle_ended(summary: Dictionary)

enum Phase { FORMATION, STABLE, COLLAPSE, ENDED }

const PHASE_NAMES: Array[String] = ["Formazione", "Era stabile", "Collasso", "Fine del ciclo"]
## Spostamento dell'orbita per ogni intervento del giocatore (UA).
const NUDGE_AU: float = 0.03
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
var gardener_energy: float = GARDENER_ENERGY_MAX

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
## Durata della protezione (600 passi = 60.000 anni = 60 s a x1).
const SHIELD_STEPS: int = 600

var _rng_life: RandomNumberGenerator
var _ended: bool = false


func _init(p_data: SystemData, universe_seed: int, p_cycle_index: int, memory: RaiderMemory) -> void:
	data = p_data
	cycle_index = p_cycle_index
	raider = RaiderAISystem.new(memory)
	_rng_life = SimRandom.make(universe_seed, "vita/%d" % cycle_index)
	for pd: PlanetData in data.planets:
		planets.append(PlanetState.new(pd))
	_update_star()
	for p: PlanetState in planets:
		ClimateSystem.update(p, 0.0, luminosity, 1.0)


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
		ClimateSystem.update(p, time_years(), luminosity, formation_left)
		for plate: int in PlateStressSystem.update(p, data.star.mass_solar, forming):
			plates_lost += 1
			plate_detached.emit(pi, plate)
		if not forming:
			var born: int = AbiogenesisSystem.update(p, _rng_life)
			if born >= 0:
				if first_life_step < 0:
					first_life_step = steps_done
				if not p.life_alive:
					p.life_alive = true
					p.life_ever_born = true
					species_born += 1
					life_born.emit(pi, born)
			GenomeSystem.update(p, _rng_life)
			AtmosphereSystem.update(p)
			if p.life_alive and p.colonized_plates() == 0:
				p.life_alive = false
				extinctions += 1
				life_extinct.emit(pi)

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


## Verbo del giocatore: sposta leggermente l'orbita. direction: +1 allontana, -1 avvicina.
func nudge_orbit(planet: int, direction: float) -> bool:
	if _ended or gardener_energy < 1.0 or planet < 0 or planet >= planets.size():
		return false
	var p: PlanetState = planets[planet]
	var wanted: float = clampf(p.axis_offset_au + signf(direction) * NUDGE_AU,
		-ClimateSystem.MAX_AXIS_OFFSET_AU, ClimateSystem.MAX_AXIS_OFFSET_AU)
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
	for i: int in PlanetState.PLATES:
		p.corruption[i] *= PURIFY_KEEP
	gardener_energy -= 1.0
	planet_purified.emit(planet)
	return true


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
		star_radius_factor = 1.0 + 5.0 * v
	else:
		luminosity = base
		star_radius_factor = 1.0


var _collapse_marked: bool = false
