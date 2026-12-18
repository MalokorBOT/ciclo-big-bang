class_name AtmosphereSystem
extends RefCounted
## Atmosfera di un pianeta come un solo numero, 0..1 (0,5 = quella di partenza).
## La alimentano il vulcanismo delle placche integre e le colonie che emettono gas;
## la consumano le placche perse, il calore eccessivo e i colpi del Razziatore.
## Effetti: più atmosfera = più effetto serra e stagioni meno estreme.

## Spessore a cui tende un pianeta intatto e senza vita.
const BASE_LEVEL: float = 0.5
## Velocità con cui il vulcanismo riporta l'atmosfera verso il suo equilibrio (per passo).
const OUTGAS_RATE: float = 0.0005
## Contributo della vita per unità di (emissione × biomassa) media per placca.
const LIFE_RATE: float = 0.002
## Sopra questa temperatura media l'atmosfera sfugge nello spazio (K).
const ESCAPE_FROM_K: float = 330.0
const ESCAPE_RATE: float = 0.002
## Atmosfera strappata da ogni colpo del Razziatore andato a segno.
const STRIKE_LOSS: float = 0.04


## Moltiplicatore dell'effetto serra: 1 con l'atmosfera di partenza, da 0,5 (assente) a 1,5 (densa).
static func greenhouse_factor(atmosphere: float) -> float:
	return 0.5 + atmosphere


## Moltiplicatore dell'escursione stagionale: 1 con l'atmosfera di partenza.
static func swing_factor(atmosphere: float) -> float:
	return 1.3 - 0.6 * atmosphere


static func update(planet: PlanetState) -> void:
	var attached: float = float(planet.attached_plates()) / PlanetState.PLATES
	var breath: float = 0.0
	for c: Colony in planet.colonies:
		if c != null:
			breath += c.responses[Genome.Response.EMIT] * c.biomass
	breath /= PlanetState.PLATES
	var a: float = planet.atmosphere
	a += (BASE_LEVEL * attached - a) * OUTGAS_RATE
	a += breath * LIFE_RATE
	a -= maxf(0.0, planet.mean_temperature_k - ESCAPE_FROM_K) / 100.0 * ESCAPE_RATE
	planet.atmosphere = clampf(a, 0.0, 1.0)


static func strike(planet: PlanetState) -> void:
	planet.atmosphere = maxf(0.0, planet.atmosphere - STRIKE_LOSS)
