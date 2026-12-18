class_name PlateStressSystem
extends RefCounted
## Stress meccanico sulle placche: calore, maree della stella, corruzione dell'AI.
## Quando l'integrità arriva a zero la placca si stacca.

## Sopra questa temperatura la roccia comincia a cedere (K).
## Prima la roccia fonde in lava (vedi SurfaceSystem), poi la placca si spezza.
const HEAT_LIMIT_K: float = 480.0
const HEAT_RANGE_K: float = 100.0
## Stress mareale = TIDAL_K · massa stella / perielio³.
const TIDAL_K: float = 0.02
const CORRUPTION_STRESS: float = 1.2
## Sotto questa soglia la placca regge e si ripara lentamente.
const STRENGTH: float = 0.5
const DAMAGE_RATE: float = 0.01
const HEAL_RATE: float = 0.001
const FORMATION_RATE: float = 0.02
## La corruzione oltre questa soglia si propaga alle placche vicine.
const CORRUPTION_SPREAD_FROM: float = 0.4
const CORRUPTION_SPREAD_RATE: float = 0.004
const CORRUPTION_DECAY: float = 0.0003


static func stress_of(planet: PlanetState, plate: int, star_mass: float) -> float:
	var heat: float = maxf(0.0, planet.temperature_k[plate] - HEAT_LIMIT_K) / HEAT_RANGE_K
	var peri: float = OrbitMath.periapsis_au(planet.semi_major_axis_au, planet.eccentricity)
	return heat + tidal_stress(star_mass, peri) + planet.corruption[plate] * CORRUPTION_STRESS


## Stress delle maree. Oltre MAX_TIDAL_MASS la massa non conta di più: attorno a giganti e buchi neri
## i pianeti vicini vengono fatti a pezzi, quelli lontani reggono.
const MAX_TIDAL_MASS: float = 3.0


static func tidal_stress(star_mass: float, periapsis_au: float) -> float:
	return TIDAL_K * minf(star_mass, MAX_TIDAL_MASS) / pow(maxf(periapsis_au, 0.02), 3.0)


## Aggiorna un pianeta. Restituisce le placche che si sono staccate in questo passo.
static func update(planet: PlanetState, star_mass: float, forming: bool) -> PackedInt32Array:
	var broken := PackedInt32Array()
	var spread := PackedFloat32Array()
	spread.resize(PlanetState.PLATES)
	for i: int in PlanetState.PLATES:
		if planet.detached[i] != 0:
			continue
		if forming:
			planet.integrity[i] = minf(1.0, planet.integrity[i] + FORMATION_RATE)
			continue
		var stress: float = stress_of(planet, i, star_mass)
		if stress > STRENGTH:
			planet.integrity[i] -= (stress - STRENGTH) * DAMAGE_RATE
		else:
			planet.integrity[i] = minf(1.0, planet.integrity[i] + HEAL_RATE)
		if planet.integrity[i] <= 0.0:
			planet.integrity[i] = 0.0
			planet.detached[i] = 1
			planet.corruption[i] = 0.0
			broken.append(i)
			continue
		var c: float = planet.corruption[i]
		if c > CORRUPTION_SPREAD_FROM:
			for n: int in PlateTopology.neighbors(i):
				spread[n] += c * CORRUPTION_SPREAD_RATE
		planet.corruption[i] = maxf(0.0, c - CORRUPTION_DECAY)
	for i: int in PlanetState.PLATES:
		if planet.detached[i] == 0 and spread[i] > 0.0:
			planet.corruption[i] = minf(1.0, planet.corruption[i] + spread[i])
	return broken
