class_name UfoView
extends Node3D
## Sonda di una specie in visita: un disco luminoso che gira attorno a un pianeta e poi riparte.
## Solo grafica. Albero: UfoView > Disc (MeshInstance3D), Dome (MeshInstance3D).

const LIFETIME: float = 12.0
const ORBIT_RADIUS: float = 1.55

var _age: float = 0.0
var _phase: float = 0.0
var _material: StandardMaterial3D


func setup(color: Color, phase: float) -> void:
	_phase = phase
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = color.lightened(0.35)
	var disc := MeshInstance3D.new()
	disc.name = "Disc"
	var disc_mesh := SphereMesh.new()
	disc_mesh.radius = 0.11
	disc_mesh.height = 0.05
	disc_mesh.radial_segments = 16
	disc_mesh.rings = 6
	disc.mesh = disc_mesh
	disc.material_override = _material
	add_child(disc)
	var dome := MeshInstance3D.new()
	dome.name = "Dome"
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 0.045
	dome_mesh.height = 0.09
	dome_mesh.radial_segments = 12
	dome_mesh.rings = 6
	dome.mesh = dome_mesh
	var dome_material := StandardMaterial3D.new()
	dome_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dome_material.albedo_color = Color.WHITE
	dome.material_override = dome_material
	dome.position.y = 0.02
	add_child(dome)
	_place()


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	_place()


func _place() -> void:
	# Arriva da lontano, gira, riparte.
	var edge: float = minf(_age, LIFETIME - _age)
	var far: float = 1.0 + 4.0 * pow(1.0 - clampf(edge / 2.0, 0.0, 1.0), 2.0)
	var angle: float = _phase + _age * 1.4
	position = Vector3(cos(angle), 0.35 * sin(angle * 0.7), sin(angle)) * ORBIT_RADIUS * far
	scale = Vector3.ONE * clampf(edge / 0.6, 0.05, 1.0)
