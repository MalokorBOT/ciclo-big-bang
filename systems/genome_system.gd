class_name GenomeSystem
extends RefCounted
## Vita emergente: ogni colonia legge 5 sensori, il genoma decide 5 risposte,
## l'energia fa da selezione naturale. Chi non regge si estingue, chi regge si diffonde mutando.

const INTAKE: float = 0.09
const BASE_UPKEEP: float = 0.012
const GROWTH_COST: float = 0.02
const SPREAD_COST: float = 0.015
const ABSORB_COST: float = 0.012
const EMIT_COST: float = 0.008
const DORMANT_UPKEEP: float = 0.003
const GROWTH_RATE: float = 0.03
const STARVATION: float = 0.02
const CORRUPTION_DAMAGE: float = 0.08
const UNFIT_DAMAGE: float = 0.012
const SPREAD_THRESHOLD: float = 0.6
const SPREAD_ENERGY: float = 0.3
const MUTATION_RATE: float = 0.08
const EMIT_HEAT_K: float = 6.0
const DEATH_BIOMASS: float = 0.01


## Aggiorna tutte le colonie di un pianeta.
static func update(planet: PlanetState, rng: RandomNumberGenerator) -> void:
	var sensors := PackedFloat32Array()
	sensors.resize(Genome.SENSOR_COUNT)
	for i: int in PlanetState.PLATES:
		var colony: Colony = planet.colonies[i]
		if colony == null:
			planet.life_heat_k[i] *= 0.98
			continue
		if planet.detached[i] != 0:
			planet.colonies[i] = null
			continue
		var g: Genome = colony.genome
		# La temperatura che conta è quella del posto in cui questa vita sta davvero (oceano nascosto, lava, strato tiepido).
		var home: int = LifeChemistry.medium_of(g)
		var temp: float = LifeChemistry.habitat_temperature(planet, i, home)
		sensors[Genome.Sensor.HEAT] = clampf((temp - LifeChemistry.MEDIUM_TEMP[home]) / 50.0, -1.0, 1.0)
		sensors[Genome.Sensor.LIGHT] = clampf(planet.mean_flux, 0.0, 2.0) - 1.0
		sensors[Genome.Sensor.PLATE] = planet.integrity[i] * 2.0 - 1.0
		sensors[Genome.Sensor.NEIGHBORS] = _neighbor_density(planet, i) * 2.0 - 1.0
		sensors[Genome.Sensor.CORRUPTION] = planet.corruption[i] * 2.0 - 1.0
		var r: PackedFloat32Array = g.respond(sensors)
		colony.responses = r
		var growth: float = r[Genome.Response.GROWTH]
		var spread: float = r[Genome.Response.SPREAD]
		var absorb: float = r[Genome.Response.ABSORB]
		var emit: float = r[Genome.Response.EMIT]
		var active: float = 1.0 - r[Genome.Response.DORMANCY]

		var dt: float = (temp - g.preferred_temperature_k()) / g.tolerance_k()
		var fitness: float = exp(-dt * dt)
		# Ogni vita mangia la sua energia e ha bisogno del suo mezzo: senza, si spegne.
		var food: float = LifeChemistry.energy_available(planet, i, LifeChemistry.energy_of(g)) * 1.2
		var medium: float = 0.15 + 0.85 * LifeChemistry.medium_available(planet, i, LifeChemistry.medium_of(g))
		var material: int = LifeChemistry.material_of(g)
		var intake: float = absorb * food * medium * fitness * active * INTAKE
		var upkeep: float = (BASE_UPKEEP + GROWTH_COST * growth + SPREAD_COST * spread
			+ ABSORB_COST * absorb + EMIT_COST * emit) * active + DORMANT_UPKEEP * (1.0 - active)
		colony.energy = clampf(colony.energy + intake - upkeep * (0.5 + colony.biomass), 0.0, 2.0)

		if colony.energy > 0.2:
			colony.biomass += (growth * active * GROWTH_RATE * minf(colony.energy, 1.0) * (1.0 - colony.biomass)
				* LifeChemistry.MATERIAL_GROWTH[material])
		elif colony.energy <= 0.0:
			colony.biomass -= STARVATION
		colony.biomass -= ((planet.corruption[i] * CORRUPTION_DAMAGE + (1.0 - fitness) * UNFIT_DAMAGE * active)
			* LifeChemistry.MATERIAL_DAMAGE[material])
		colony.biomass = minf(colony.biomass, 1.0)
		colony.age_steps += 1

		planet.life_heat_k[i] = lerpf(planet.life_heat_k[i], emit * colony.biomass * EMIT_HEAT_K * active, 0.05)

		if colony.biomass <= DEATH_BIOMASS:
			planet.colonies[i] = null
			continue
		if spread * active > SPREAD_THRESHOLD and colony.biomass > 0.5 and colony.energy > SPREAD_ENERGY + 0.2:
			var target: int = _free_neighbor(planet, i, rng)
			if target >= 0:
				colony.energy -= SPREAD_ENERGY
				planet.colonies[target] = Colony.new(g.mutated(rng, MUTATION_RATE), 0.1, SPREAD_ENERGY)


## Mente collettiva. Le colonie con il gene di connessione alto si collegano a quelle vicine dello stesso
## tipo; le placche in rete mettono l'energia in comune. Oltre MIND_THRESHOLD placche il pianeta è una mente sola.
const MIND_CONNECTION: float = 0.15
const MIND_BIOMASS: float = 0.35
const MIND_THRESHOLD: int = 7
const MIND_SHARING: float = 0.08


static func update_mind(planet: PlanetState) -> void:
	var ready := PackedByteArray()
	ready.resize(PlanetState.PLATES)
	for i: int in PlanetState.PLATES:
		var c: Colony = planet.colonies[i]
		ready[i] = 1 if (c != null and c.biomass >= MIND_BIOMASS
			and c.genome.trait_value(Genome.Trait.CONNECTION) >= MIND_CONNECTION) else 0
	var count: int = 0
	var energy: float = 0.0
	for i: int in PlanetState.PLATES:
		planet.linked[i] = 0
		if ready[i] == 0:
			continue
		for n: int in PlateTopology.neighbors(i):
			if ready[n] == 1:
				planet.linked[i] = 1
				count += 1
				energy += planet.colonies[i].energy
				break
	planet.mind_links = count
	planet.collective = count >= MIND_THRESHOLD
	if count >= 2:
		var mean: float = energy / count
		for i: int in PlanetState.PLATES:
			if planet.linked[i] == 1:
				planet.colonies[i].energy = lerpf(planet.colonies[i].energy, mean, MIND_SHARING)


static func _neighbor_density(planet: PlanetState, plate: int) -> float:
	var total: float = 0.0
	for n: int in PlateTopology.neighbors(plate):
		if planet.colonies[n] != null:
			total += planet.colonies[n].biomass
	return total / 3.0


static func _free_neighbor(planet: PlanetState, plate: int, rng: RandomNumberGenerator) -> int:
	var options := PackedInt32Array()
	for n: int in PlateTopology.neighbors(plate):
		if planet.colonies[n] == null and planet.detached[n] == 0:
			options.append(n)
	if options.is_empty():
		return -1
	return options[rng.randi_range(0, options.size() - 1)]
