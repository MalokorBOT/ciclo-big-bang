class_name SpeciesState
extends RefCounted
## Una specie nata nella galassia. Nessun archetipo: nome a parte, tutto deriva dal genoma.

var id: int = 0
var display_name: String = ""
var origin_system: int = -1
var genome: Genome
var color: Color = Color.WHITE
## 0..1, dal genoma: quanto tende al conflitto nei contatti.
var aggression: float = 0.5
## 0..1, dal genoma: quanto tende a studiare gli altri (sonde, rapimenti).
var curiosity: float = 0.5
var alive: bool = true
## Nata mentre il giocatore osservava il suo sistema.
var witnessed: bool = false
var abductions: int = 0
## Il giardiniere che la guida (indice in GalaxySim.gardeners), -1 se fa da sé.
var gardener: int = -1
## Memoria degli incontri passati: id specie -> rancore (negativo) o fiducia (positivo).
var encounter_memory: Dictionary[int, float] = {}


func _init(p_id: int, p_name: String, p_origin: int, p_genome: Genome) -> void:
	id = p_id
	display_name = p_name
	origin_system = p_origin
	genome = p_genome
	color = genome.color()
	var bias: int = Genome.SENSOR_COUNT * Genome.RESPONSE_COUNT
	aggression = (genome.genes[bias + Genome.Response.SPREAD] + 1.0) * 0.5
	curiosity = (genome.genes[bias + Genome.Response.EMIT] + 1.0) * 0.5
