class_name EcosystemSystem
extends RefCounted
## Ecosistema di ogni regione viva. Solo matematica.
##
## Tre livelli, come in ogni catena alimentare:
## - produttori: la vita di base della colonia (`Colony.biomass`), che prende energia dal pianeta;
## - pascolatori: mangiano i produttori;
## - predatori: mangiano i pascolatori.
## I livelli alti non ci sono dall'inizio: compaiono per evoluzione quando c'è abbastanza da mangiare da abbastanza tempo.
## Le quantità seguono il modello preda-predatore di Rosenzweig e MacArthur (Lotka-Volterra con sazietà e
## con un tetto dato dal cibo): troppi pascolatori consumano i produttori, i predatori li tengono a bada,
## e se il cibo cala la catena crolla dall'alto.
## Scala dei tempi: un passo vale un milione di anni, quindi qui si seguono le abbondanze medie, non le stagioni.

const DT: float = 0.12
## Pascolatori: quanto mangiano, sazietà, resa, mortalità, quanti ne regge il cibo.
const GRAZE_RATE: float = 1.0
const GRAZE_HALF: float = 0.3
const GRAZE_YIELD: float = 0.6
const GRAZER_DEATH: float = 0.22
const GRAZER_ROOM: float = 0.7
## Predatori.
const HUNT_RATE: float = 0.9
const HUNT_HALF: float = 0.2
const HUNT_YIELD: float = 0.5
const HUNTER_DEATH: float = 0.16
## Quanto il pascolo pesa sui produttori.
const GRAZING_PRESSURE: float = 0.012
## Comparsa per evoluzione: cibo minimo, età minima della colonia (passi) e probabilità per passo.
const GRAZER_FOOD: float = 0.3
const GRAZER_AGE: int = 250
const HUNTER_FOOD: float = 0.12
const HUNTER_AGE: int = 600
const APPEAR_CHANCE: float = 0.01
const START_AMOUNT: float = 0.02
const GONE: float = 0.004

enum Stage { NONE, PRODUCERS, GRAZERS, PREDATORS }
const STAGE_NAMES: Array[String] = ["nessuna vita", "solo produttori", "produttori e pascolatori", "catena completa: produttori, pascolatori, predatori"]


static func update(planet: PlanetState, rng: RandomNumberGenerator) -> void:
	for i: int in PlanetState.PLATES:
		var c: Colony = planet.colonies[i]
		if c == null:
			continue
		var food: float = c.biomass
		if c.grazers <= 0.0:
			if food > GRAZER_FOOD and c.age_steps > GRAZER_AGE and rng.randf() < APPEAR_CHANCE:
				c.grazers = START_AMOUNT
				c.grazer_genome = c.genome.mutated(rng, 0.5)
			continue
		var eaten: float = GRAZE_RATE * food / (food + GRAZE_HALF)
		var hunted: float = HUNT_RATE * c.grazers / (c.grazers + HUNT_HALF)
		var grazers: float = c.grazers + DT * (c.grazers * (GRAZE_YIELD * eaten - GRAZER_DEATH - 0.3 * c.grazers / maxf(GRAZER_ROOM * food, 0.01)) - hunted * c.hunters)
		var hunters: float = c.hunters
		if hunters > 0.0:
			hunters += DT * hunters * (HUNT_YIELD * hunted - HUNTER_DEATH - hunters / maxf(c.grazers, 0.01) * 0.35)
		elif c.grazers > HUNTER_FOOD and c.age_steps > HUNTER_AGE and rng.randf() < APPEAR_CHANCE:
			hunters = START_AMOUNT
			c.hunter_genome = c.grazer_genome.mutated(rng, 0.5)
		c.biomass = maxf(c.biomass - GRAZING_PRESSURE * eaten * c.grazers, 0.0)
		c.grazers = clampf(grazers, 0.0, 1.0) if grazers > GONE else 0.0
		c.hunters = clampf(hunters, 0.0, 1.0) if hunters > GONE and c.grazers > 0.0 else 0.0


static func stage_of(c: Colony) -> int:
	if c == null:
		return Stage.NONE
	if c.hunters > 0.0:
		return Stage.PREDATORS
	return Stage.GRAZERS if c.grazers > 0.0 else Stage.PRODUCERS


## Il livello più alto raggiunto sul pianeta e le quantità totali: [stadio, produttori, pascolatori, predatori].
static func summary(planet: PlanetState) -> Array:
	var stage: int = Stage.NONE
	var totals: Array[float] = [0.0, 0.0, 0.0]
	for c: Colony in planet.colonies:
		if c == null:
			continue
		stage = maxi(stage, stage_of(c))
		totals[0] += c.biomass
		totals[1] += c.grazers
		totals[2] += c.hunters
	return [stage, totals[0], totals[1], totals[2]]
