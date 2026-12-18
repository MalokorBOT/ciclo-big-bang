class_name Genome
extends Resource
## Genoma numerico puro: una tabella di pesi tra -1 e +1.
## 5 sensori -> 5 risposte (25 pesi + 5 soglie) + 7 tratti del corpo.
## Nessuna razza pre-scritta: comportamento e aspetto derivano solo da questi numeri.

enum Sensor { HEAT, LIGHT, PLATE, NEIGHBORS, CORRUPTION }
enum Response { GROWTH, SPREAD, ABSORB, EMIT, DORMANCY }
## MEDIUM, ENERGY, MATERIAL: di cosa è fatta questa vita (vedi LifeChemistry).
## CONNECTION: quanto le colonie si collegano tra loro; se è alta può nascere una mente collettiva.
enum Trait { TEMPERATURE_PREFERENCE, TOLERANCE, HUE, MEDIUM, ENERGY, MATERIAL, CONNECTION }

const SENSOR_COUNT: int = 5
const RESPONSE_COUNT: int = 5
const TRAIT_COUNT: int = 7
const GENE_COUNT: int = SENSOR_COUNT * RESPONSE_COUNT + RESPONSE_COUNT + TRAIT_COUNT

@export var genes: PackedFloat32Array = PackedFloat32Array()


static func random(rng: RandomNumberGenerator) -> Genome:
	var g := Genome.new()
	g.genes.resize(GENE_COUNT)
	for i: int in GENE_COUNT:
		g.genes[i] = rng.randf_range(-1.0, 1.0)
	return g


func mutated(rng: RandomNumberGenerator, rate: float) -> Genome:
	var g := Genome.new()
	g.genes = genes.duplicate()
	for i: int in GENE_COUNT:
		g.genes[i] = clampf(g.genes[i] + rng.randfn(0.0, rate), -1.0, 1.0)
	return g


## Risposte (0..1) a un vettore di 5 sensori (-1..1).
func respond(sensors: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(RESPONSE_COUNT)
	for r: int in RESPONSE_COUNT:
		var sum: float = genes[SENSOR_COUNT * RESPONSE_COUNT + r]
		for s: int in SENSOR_COUNT:
			sum += genes[r * SENSOR_COUNT + s] * sensors[s]
		out[r] = (tanh(sum) + 1.0) * 0.5
	return out


func trait_value(which: Trait) -> float:
	var index: int = SENSOR_COUNT * RESPONSE_COUNT + RESPONSE_COUNT + which
	# Genomi salvati da versioni vecchie hanno meno tratti: valgono 0 (vita ad acqua, luce, carbonio).
	return genes[index] if index < genes.size() else 0.0


## Temperatura preferita in kelvin: dipende dal mezzo (acqua 248..328, metano 87..123, lava 410..490...).
func preferred_temperature_k() -> float:
	var medium: int = LifeChemistry.medium_of(self)
	return LifeChemistry.MEDIUM_TEMP[medium] + trait_value(Trait.TEMPERATURE_PREFERENCE) * LifeChemistry.MEDIUM_SPAN[medium]


## Ampiezza della tolleranza termica in kelvin (12..40 per la vita ad acqua e carbonio).
func tolerance_k() -> float:
	return ((26.0 + trait_value(Trait.TOLERANCE) * 14.0) * LifeChemistry.MEDIUM_TOLERANCE[LifeChemistry.medium_of(self)]
		* LifeChemistry.MATERIAL_TOLERANCE[LifeChemistry.material_of(self)])


## Aspetto derivato dai numeri: colore e velocità di pulsazione per lo shader.
func color() -> Color:
	var hue: float = fposmod(trait_value(Trait.HUE) * 0.5 + 0.5, 1.0)
	var absorb_bias: float = genes[SENSOR_COUNT * RESPONSE_COUNT + Response.ABSORB]
	return Color.from_hsv(hue, 0.55 + 0.35 * absf(absorb_bias), 0.95)


func pulse_speed() -> float:
	return 1.0 + (genes[SENSOR_COUNT * RESPONSE_COUNT + Response.EMIT] + 1.0) * 1.5
