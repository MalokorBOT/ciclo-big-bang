class_name AbiogenesisSystem
extends RefCounted
## Finestre di probabilità ("caos e caso"): la vita non nasce a comando.
## Ogni placca ha un'idoneità 0..1 data da temperatura, integrità, luce e stagioni.
## Sopra la soglia la finestra è aperta e a ogni passo c'è una piccola probabilità di scintilla.

## Temperatura ideale e ampiezza della campana (K): acqua liquida.
const IDEAL_TEMPERATURE_K: float = 288.0
const TEMPERATURE_WIDTH_K: float = 22.0
## Escursione stagionale che dimezza circa l'idoneità (K).
const SWING_SCALE_K: float = 45.0
## Idoneità minima perché la finestra sia aperta.
const WINDOW_THRESHOLD: float = 0.6
## Probabilità per passo e per placca con idoneità massima.
const SPARK_CHANCE: float = 0.0005


static func suitability_of(planet: PlanetState, plate: int) -> float:
	if planet.detached[plate] != 0:
		return 0.0
	var dt: float = (planet.temperature_k[plate] - IDEAL_TEMPERATURE_K) / TEMPERATURE_WIDTH_K
	var thermal: float = exp(-dt * dt)
	var light: float = smoothstep(0.2, 0.7, planet.mean_flux)
	var seasons: float = exp(-pow(planet.seasonal_swing_k / SWING_SCALE_K, 2.0))
	var clean: float = 1.0 - planet.corruption[plate]
	return thermal * light * seasons * planet.integrity[plate] * clean * SurfaceSystem.wetness(planet, plate)


## Probabilità di scintilla in un passo per un'idoneità data.
static func spark_chance(suitability: float) -> float:
	if suitability <= WINDOW_THRESHOLD:
		return 0.0
	var open: float = (suitability - WINDOW_THRESHOLD) / (1.0 - WINDOW_THRESHOLD)
	return SPARK_CHANCE * open * open


## Aggiorna idoneità e finestra; restituisce la placca dove è nata la vita, o -1.
static func update(planet: PlanetState, rng: RandomNumberGenerator, allow_spark: bool = true) -> int:
	var best: float = 0.0
	var born: int = -1
	for i: int in PlanetState.PLATES:
		var s: float = suitability_of(planet, i)
		planet.suitability[i] = s
		best = maxf(best, s)
		if allow_spark and planet.colonies[i] == null and born < 0 and rng.randf() < spark_chance(s):
			planet.colonies[i] = Colony.new(Genome.random(rng))
			born = i
	planet.window_strength = best
	return born
