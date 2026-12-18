class_name StarView
extends Node3D
## Aspetto della stella e sua luce. Albero: StarView > Mesh (MeshInstance3D), Light (OmniLight3D).

const STAR_SHADER: Shader = preload("res://shaders/star.gdshader")
const BASE_RADIUS: float = 1.2

var _mesh: MeshInstance3D
var _light: OmniLight3D
var _material: ShaderMaterial


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.name = "Mesh"
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_mesh.mesh = sphere
	_material = ShaderMaterial.new()
	_material.shader = STAR_SHADER
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.omni_range = 60.0
	_light.omni_attenuation = 0.0
	_light.light_energy = 1.6
	add_child(_light)


## luminosity in unità solari, radius_factor rispetto al raggio nominale.
func refresh(luminosity: float, radius_factor: float) -> void:
	var giant: float = clampf((radius_factor - 1.0) / 5.0, 0.0, 1.0)
	_mesh.scale = Vector3.ONE * BASE_RADIUS * radius_factor
	_material.set_shader_parameter("giant", giant)
	_material.set_shader_parameter("brightness", clampf(0.8 + 0.25 * luminosity, 0.6, 1.6))
	_light.light_energy = clampf(1.1 + 0.5 * luminosity, 0.8, 4.0)
	_light.light_color = Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.45, 0.25), giant)
