class_name Genome
extends Resource
## Genoma numerico puro: una tabella di pesi tra -1 e +1.
## 5 sensori -> 5 risposte (25 pesi + 5 soglie) + 3 tratti del corpo.
## Nessuna razza pre-scritta: comportamento e aspetto derivano solo da questi numeri.

enum Sensor { HEAT, LIGHT, PLATE, NEIGHBORS, CORRUPTION }
enum Response { GROWTH, SPREAD, ABSORB, EMIT, DORMANCY }
enum Trait { TEMPERATURE_PREFERENCE, TOLERANCE, HUE }

const SENSOR_COUNT: int = 5
const RESPONSE_COUNT: int = 5
const TRAIT_COUNT: int = 3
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
	return genes[SENSOR_COUNT * RESPONSE_COUNT + RESPONSE_COUNT + which]


## Temperatura preferita in kelvin (248..328).
func preferred_temperature_k() -> float:
	return 288.0 + trait_value(Trait.TEMPERATURE_PREFERENCE) * 40.0


## Ampiezza della tolleranza termica in kelvin (12..40).
func tolerance_k() -> float:
	return 26.0 + trait_value(Trait.TOLERANCE) * 14.0


## Aspetto derivato dai numeri: colore e velocità di pulsazione per lo shader.
func color() -> Color:
	var hue: float = fposmod(trait_value(Trait.HUE) * 0.5 + 0.5, 1.0)
	var absorb_bias: float = genes[SENSOR_COUNT * RESPONSE_COUNT + Response.ABSORB]
	return Color.from_hsv(hue, 0.55 + 0.35 * absf(absorb_bias), 0.95)


func pulse_speed() -> float:
	return 1.0 + (genes[SENSOR_COUNT * RESPONSE_COUNT + Response.EMIT] + 1.0) * 1.5
