class_name Colony
extends RefCounted
## Una colonia di vita su una placca: un genoma, una biomassa e una riserva di energia.

var genome: Genome
## Quantità di vita sulla placca, 0..1.
var biomass: float = 0.1
## Riserva di energia, 0..2.
var energy: float = 0.4
var age_steps: int = 0
## Ecosistema (vedi EcosystemSystem): chi mangia i produttori e chi mangia loro, 0..1, con il loro aspetto.
var grazers: float = 0.0
var hunters: float = 0.0
var grazer_genome: Genome
var hunter_genome: Genome
## Ultime risposte del genoma (crescita, diffusione, assorbimento, emissione, quiescenza).
var responses: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])


func _init(p_genome: Genome, p_biomass: float = 0.1, p_energy: float = 0.4) -> void:
	genome = p_genome
	biomass = p_biomass
	energy = p_energy
