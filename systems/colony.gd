class_name Colony
extends RefCounted
## Una colonia di vita su una placca: un genoma, una biomassa e una riserva di energia.

var genome: Genome
## Quantità di vita sulla placca, 0..1.
var biomass: float = 0.1
## Riserva di energia, 0..2.
var energy: float = 0.4
var age_steps: int = 0
## Ultime risposte del genoma (crescita, diffusione, assorbimento, emissione, quiescenza).
var responses: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])


func _init(p_genome: Genome, p_biomass: float = 0.1, p_energy: float = 0.4) -> void:
	genome = p_genome
	biomass = p_biomass
	energy = p_energy
