class_name LifeChemistry
extends RefCounted
## Di cosa è fatta una forma di vita. Tre scelte, scritte nel genoma e tirate a caso alla nascita:
## - il mezzo in cui avviene la sua chimica;
## - l'energia di cui si nutre;
## - la materia del suo corpo.
## Nessuna combinazione è pre-scritta: nasce solo quella che il pianeta, in quel momento, può sostenere.
## (L'indice 2 di ogni elenco è la vita "terrestre": acqua, luce, carbonio.)

enum Medium { METHANE, CRYSTAL, WATER, AIR, LAVA }
enum Energy { TIDE, HEAT, LIGHT, STORM, RADIATION }
enum Matter { SILICON, METAL, CARBON, DIAMOND }

const MEDIUM_NAMES: Array[String] = ["metano liquido", "cristallo solido", "acqua", "aria densa", "lava"]
const MEDIUM_PLACES: Array[String] = ["nei laghi di metano", "dentro la roccia cristallina", "nell'acqua", "tra le nubi", "nei fiumi di lava"]
const ENERGY_NAMES: Array[String] = ["maree", "calore del sottosuolo", "luce della stella", "fulmini", "radiazioni"]
const MATERIAL_NAMES: Array[String] = ["silicio", "metallo", "carbonio", "diamante"]

## Temperatura ideale (K) del mezzo, quanto il gene la sposta, e larghezza della finestra di nascita.
const MEDIUM_TEMP: Array[float] = [105.0, 230.0, 288.0, 330.0, 450.0]
const MEDIUM_SPAN: Array[float] = [18.0, 110.0, 40.0, 50.0, 40.0]
const MEDIUM_WIDTH: Array[float] = [20.0, 130.0, 22.0, 40.0, 40.0]
const MEDIUM_TOLERANCE: Array[float] = [0.8, 3.0, 1.0, 1.3, 1.3]
## La materia decide quanto il corpo sopporta, quanto in fretta cresce e quanto resiste ai danni.
const MATERIAL_TOLERANCE: Array[float] = [1.4, 1.2, 1.0, 1.8]
const MATERIAL_GROWTH: Array[float] = [0.7, 0.8, 1.0, 0.45]
const MATERIAL_DAMAGE: Array[float] = [0.7, 0.6, 1.0, 0.35]


static func _bucket(value: float, count: int) -> int:
	return clampi(int(floor((value + 1.0) * 0.5 * count)), 0, count - 1)


static func _center(index: int, count: int) -> float:
	return (index + 0.5) / count * 2.0 - 1.0


static func medium_of(g: Genome) -> int:
	return _bucket(g.trait_value(Genome.Trait.MEDIUM), Medium.size())


static func energy_of(g: Genome) -> int:
	return _bucket(g.trait_value(Genome.Trait.ENERGY), Energy.size())


static func material_of(g: Genome) -> int:
	return _bucket(g.trait_value(Genome.Trait.MATERIAL), Matter.size())


## Quanto mezzo c'è su una placca, 0..1.
static func medium_available(planet: PlanetState, plate: int, medium: int) -> float:
	var t: float = planet.temperature_k[plate]
	match medium:
		Medium.WATER:
			return smoothstep(0.02, 0.2, planet.liquid[plate])
		Medium.METHANE:
			return (planet.data.hydrocarbons * smoothstep(70.0, 88.0, t) * (1.0 - smoothstep(125.0, 150.0, t))
				* smoothstep(0.05, 0.2, planet.atmosphere))
		Medium.LAVA:
			return smoothstep(0.12, 0.5, planet.lava[plate])
		Medium.AIR:
			return smoothstep(0.45, 0.8, planet.atmosphere)
		Medium.CRYSTAL:
			return planet.data.minerals * planet.integrity[plate]
	return 0.0


## Quanta energia di un certo tipo arriva su una placca, 0..1.
static func energy_available(planet: PlanetState, plate: int, energy: int) -> float:
	match energy:
		Energy.LIGHT:
			return clampf(planet.mean_flux, 0.0, 1.0)
		Energy.HEAT:
			return clampf(planet.data.volcanism * 0.7 + planet.lava[plate] * 0.6, 0.0, 1.0)
		Energy.STORM:
			return clampf(planet.atmosphere * (0.4 + 0.6 * planet.rain) * 1.3, 0.0, 1.0)
		Energy.RADIATION:
			return clampf(planet.radiation * (1.0 - 0.6 * planet.atmosphere), 0.0, 1.0)
		Energy.TIDE:
			return clampf(planet.tide, 0.0, 1.0)
	return 0.0


## Quanto un mezzo è adatto alla nascita della vita su una placca adesso: quantità × temperatura giusta.
static func medium_score(planet: PlanetState, plate: int, medium: int) -> float:
	var dt: float = (planet.temperature_k[plate] - MEDIUM_TEMP[medium]) / MEDIUM_WIDTH[medium]
	return medium_available(planet, plate, medium) * exp(-dt * dt)


static func best_medium(planet: PlanetState, plate: int) -> int:
	var best: int = Medium.WATER
	var top: float = -1.0
	for m: int in Medium.size():
		var s: float = medium_score(planet, plate, m)
		if s > top:
			top = s
			best = m
	return best


static func best_energy_amount(planet: PlanetState, plate: int) -> float:
	var top: float = 0.0
	for e: int in Energy.size():
		top = maxf(top, energy_available(planet, plate, e))
	return top


## Il caso sceglie mezzo ed energia tra quelli che la placca offre (più ce n'è, più è probabile),
## e regola la temperatura preferita su quella del posto. La materia del corpo resta quella tirata a sorte.
static func adapt(g: Genome, planet: PlanetState, plate: int, rng: RandomNumberGenerator) -> void:
	var first: int = Genome.SENSOR_COUNT * Genome.RESPONSE_COUNT + Genome.RESPONSE_COUNT
	var weights := PackedFloat32Array()
	for m: int in Medium.size():
		weights.append(pow(medium_score(planet, plate, m), 2.0))
	var medium: int = _weighted(weights, rng, best_medium(planet, plate))
	weights.clear()
	for e: int in Energy.size():
		weights.append(pow(energy_available(planet, plate, e), 2.0))
	var energy: int = _weighted(weights, rng, Energy.LIGHT)
	g.genes[first + Genome.Trait.MEDIUM] = _center(medium, Medium.size())
	g.genes[first + Genome.Trait.ENERGY] = _center(energy, Energy.size())
	g.genes[first + Genome.Trait.TEMPERATURE_PREFERENCE] = clampf(
		(planet.temperature_k[plate] - MEDIUM_TEMP[medium]) / MEDIUM_SPAN[medium], -1.0, 1.0)


static func _weighted(weights: PackedFloat32Array, rng: RandomNumberGenerator, fallback: int) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += w
	if total <= 0.000001:
		return fallback
	var roll: float = rng.randf() * total
	for i: int in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return fallback


## Frase breve: "vita di silicio nel metano liquido, si nutre di fulmini".
static func describe(g: Genome) -> String:
	return "di %s, vive %s, si nutre di %s" % [
		MATERIAL_NAMES[material_of(g)], MEDIUM_PLACES[medium_of(g)], ENERGY_NAMES[energy_of(g)]]
