class_name AbiogenesisSystem
extends RefCounted
## Finestre di probabilità ("caos e caso"): la vita non nasce a comando.
## Ogni placca ha un'idoneità 0..1 data da temperatura, integrità, luce e stagioni.
## Sopra la soglia la finestra è aperta e a ogni passo c'è una piccola probabilità di scintilla.

## Temperatura ideale e ampiezza della campana (K) per la vita ad acqua; gli altri mezzi hanno le loro.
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
	# Non solo acqua: conta il mezzo migliore tra quelli che la placca offre (vedi LifeChemistry),
	# alla sua temperatura giusta, e la migliore fonte di energia disponibile.
	var medium: float = 0.0
	for m: int in LifeChemistry.Medium.size():
		medium = maxf(medium, LifeChemistry.medium_score(planet, plate, m))
	var energy: float = smoothstep(0.05, 0.4, LifeChemistry.best_energy_amount(planet, plate))
	var seasons: float = exp(-pow(planet.seasonal_swing_k / SWING_SCALE_K, 2.0))
	var clean: float = 1.0 - planet.corruption[plate]
	return medium * energy * seasons * planet.integrity[plate] * clean


## Probabilità di scintilla in un passo per un'idoneità data.
static func spark_chance(suitability: float) -> float:
	if suitability <= WINDOW_THRESHOLD:
		return 0.0
	var open: float = (suitability - WINDOW_THRESHOLD) / (1.0 - WINDOW_THRESHOLD)
	return SPARK_CHANCE * open * open


## Aggiorna idoneità e finestra; restituisce la placca dove è nata la vita, o -1.
## refresh = false riusa l'idoneità calcolata prima: il clima cambia in milioni di anni, non serve rifarla a ogni passo.
static func update(planet: PlanetState, rng: RandomNumberGenerator, allow_spark: bool = true, refresh: bool = true) -> int:
	var best: float = -1.0
	var best_plate: int = 0
	var born: int = -1
	for i: int in PlanetState.PLATES:
		var s: float = suitability_of(planet, i) if refresh else planet.suitability[i]
		planet.suitability[i] = s
		if s > best:
			best = s
			best_plate = i
		if allow_spark and planet.colonies[i] == null and born < 0 and rng.randf() < spark_chance(s):
			var genome: Genome = Genome.random(rng)
			LifeChemistry.adapt(genome, planet, i, rng)
			planet.colonies[i] = Colony.new(genome)
			born = i
	if refresh:
		planet.window_medium = LifeChemistry.best_medium(planet, best_plate)
	planet.window_strength = maxf(best, 0.0)
	return born
