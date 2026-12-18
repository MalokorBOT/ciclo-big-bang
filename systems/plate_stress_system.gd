class_name PlateStressSystem
extends RefCounted
## Stress meccanico sulle placche: calore, maree della stella, corruzione dell'AI.
## Quando l'integrità arriva a zero la placca si stacca.

## Sopra questa temperatura la roccia, già fusa (vedi SurfaceSystem), comincia a evaporare e il corpo si disfa (K).
const HEAT_LIMIT_K: float = 1700.0
const HEAT_RANGE_K: float = 500.0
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


static func stress_of(planet: PlanetState, plate: int, star_mass: float, star_radius_au: float = 0.0) -> float:
	var heat: float = maxf(0.0, planet.temperature_k[plate] - HEAT_LIMIT_K) / HEAT_RANGE_K
	var peri: float = OrbitMath.periapsis_au(planet.semi_major_axis_au, planet.eccentricity)
	# Dentro la stella che si gonfia il pianeta viene inghiottito.
	var engulfed: float = 3.0 if star_radius_au > peri else 0.0
	return heat + engulfed + tidal_stress(star_mass, peri, planet.data) + planet.corruption[plate] * CORRUPTION_STRESS


## Stress delle maree della stella: vale STRENGTH esattamente al limite di Roche (più vicino, il corpo si spezza)
## e cala con il cubo della distanza. È il motivo per cui attorno a un buco nero i pianeti vicini non reggono.
static func tidal_stress(star_mass: float, periapsis_au: float, d: PlanetData) -> float:
	var roche: float = Astro.roche_limit_au(star_mass, d.mass_earth, d.radius_earth)
	return STRENGTH * pow(roche / maxf(periapsis_au, 0.0001), 3.0)


## Aggiorna un pianeta. Restituisce le placche che si sono staccate in questo passo.
static func update(planet: PlanetState, star_mass: float, forming: bool, star_radius_au: float = 0.0) -> PackedInt32Array:
	var broken := PackedInt32Array()
	if planet.data.is_giant():
		return broken
	var spread := PackedFloat32Array()
	spread.resize(PlanetState.PLATES)
	# Maree e stella gonfia valgono per tutto il corpo: si calcolano una volta sola.
	var peri: float = OrbitMath.periapsis_au(planet.semi_major_axis_au, planet.eccentricity)
	var whole: float = (3.0 if star_radius_au > peri else 0.0) + tidal_stress(star_mass, peri, planet.data)
	for i: int in PlanetState.PLATES:
		if planet.detached[i] != 0:
			continue
		if forming:
			planet.integrity[i] = minf(1.0, planet.integrity[i] + FORMATION_RATE)
			continue
		var stress: float = whole + maxf(0.0, planet.temperature_k[i] - HEAT_LIMIT_K) / HEAT_RANGE_K + planet.corruption[i] * CORRUPTION_STRESS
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
