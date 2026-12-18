class_name PlanetView
extends Node3D
## Aspetto di un pianeta a placche. Legge un PlanetState e aggiorna shader e placche.
## Non contiene logica di simulazione.
##
## Albero (costruito in _ready):
##   PlanetView (Node3D)
##   ├── Spin (Node3D)            rotazione del pianeta
##   │   ├── Core (MeshInstance3D)   nucleo incandescente
##   │   └── Plate_00..19 (MeshInstance3D)
##   ├── Atmosphere (MeshInstance3D) guscio trasparente, non ruota con il pianeta
##   └── Debris (Node3D)          placche staccate che si allontanano

const PLATE_SHADER: Shader = preload("res://shaders/plate.gdshader")
const CORE_SHADER: Shader = preload("res://shaders/core.gdshader")
const ATMOSPHERE_SHADER: Shader = preload("res://shaders/atmosphere.gdshader")
const DEBRIS_LIFETIME: float = 7.0
const SPIN_SPEED: float = 0.15

var state: PlanetState

var _spin: Node3D
var _debris_root: Node3D
var _plates: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _core_material: ShaderMaterial
var _atmosphere: MeshInstance3D
var _atmosphere_material: ShaderMaterial
var _was_detached: PackedByteArray = PackedByteArray()
var _debris: Array[Dictionary] = []


func setup(p_state: PlanetState, seed_offset: float) -> void:
	state = p_state
	_spin = Node3D.new()
	_spin.name = "Spin"
	_spin.rotation.z = deg_to_rad(state.data.obliquity_deg)
	add_child(_spin)
	_debris_root = Node3D.new()
	_debris_root.name = "Debris"
	add_child(_debris_root)

	var core := MeshInstance3D.new()
	core.name = "Core"
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.8
	core_mesh.height = 1.6
	core_mesh.radial_segments = 24
	core_mesh.rings = 12
	core.mesh = core_mesh
	_core_material = ShaderMaterial.new()
	_core_material.shader = CORE_SHADER
	core.material_override = _core_material
	_spin.add_child(core)

	_atmosphere = MeshInstance3D.new()
	_atmosphere.name = "Atmosphere"
	var shell := SphereMesh.new()
	shell.radius = 1.07
	shell.height = 2.14
	shell.radial_segments = 32
	shell.rings = 16
	_atmosphere.mesh = shell
	_atmosphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_atmosphere_material = ShaderMaterial.new()
	_atmosphere_material.shader = ATMOSPHERE_SHADER
	_atmosphere_material.set_shader_parameter("seed", seed_offset)
	_atmosphere.material_override = _atmosphere_material
	add_child(_atmosphere)

	var meshes: Array[ArrayMesh] = PlateMeshBuilder.meshes()
	for i: int in PlateTopology.PLATE_COUNT:
		var plate := MeshInstance3D.new()
		plate.name = PlateMeshBuilder.plate_name(i)
		plate.mesh = meshes[i]
		var mat := ShaderMaterial.new()
		mat.shader = PLATE_SHADER
		mat.set_shader_parameter("base_color", state.data.base_color)
		mat.set_shader_parameter("seed", seed_offset + i * 3.7)
		plate.material_override = mat
		_spin.add_child(plate)
		_plates.append(plate)
		_materials.append(mat)
	_was_detached.resize(PlateTopology.PLATE_COUNT)
	scale = Vector3.ONE * 0.55 * state.data.radius_earth
	refresh()


func _process(delta: float) -> void:
	_spin.rotate_object_local(Vector3.UP, SPIN_SPEED * delta)
	for i: int in range(_debris.size() - 1, -1, -1):
		var d: Dictionary = _debris[i]
		var node: MeshInstance3D = d["node"]
		d["age"] += delta
		var age: float = d["age"]
		node.position += (d["velocity"] as Vector3) * delta
		node.rotate_object_local(d["axis"], 1.2 * delta)
		node.scale = Vector3.ONE * maxf(0.0, 1.0 - pow(age / DEBRIS_LIFETIME, 2.0))
		if age >= DEBRIS_LIFETIME:
			node.queue_free()
			_debris.remove_at(i)


## Copia lo stato della simulazione negli shader. Chiamata qualche volta al secondo.
func refresh() -> void:
	if state == null:
		return
	var hottest: float = 0.0
	for i: int in PlateTopology.PLATE_COUNT:
		var detached: bool = state.detached[i] != 0
		if detached and _was_detached[i] == 0:
			_detach(i)
		_was_detached[i] = 1 if detached else 0
		if detached:
			continue
		var mat: ShaderMaterial = _materials[i]
		var heat: float = clampf((state.temperature_k[i] - 330.0) / 250.0, 0.0, 1.0)
		hottest = maxf(hottest, heat)
		mat.set_shader_parameter("integrity", state.integrity[i])
		mat.set_shader_parameter("heat", heat)
		mat.set_shader_parameter("corruption", state.corruption[i])
		mat.set_shader_parameter("water", clampf(state.liquid[i], 0.0, 1.0))
		mat.set_shader_parameter("ice", clampf(state.ice[i], 0.0, 1.0))
		mat.set_shader_parameter("lava", state.lava[i])
		mat.set_shader_parameter("rain", state.rain if state.liquid[i] > 0.02 else 0.0)
		var open: float = clampf((state.suitability[i] - AbiogenesisSystem.WINDOW_THRESHOLD) / (1.0 - AbiogenesisSystem.WINDOW_THRESHOLD), 0.0, 1.0)
		mat.set_shader_parameter("window", open)
		var colony: Colony = state.colonies[i]
		if colony != null:
			mat.set_shader_parameter("life_amount", clampf(colony.biomass, 0.08, 1.0))
			mat.set_shader_parameter("life_color", colony.genome.color())
			mat.set_shader_parameter("life_pulse", colony.genome.pulse_speed())
		else:
			mat.set_shader_parameter("life_amount", 0.0)
	_core_material.set_shader_parameter("heat", clampf(0.35 + hottest, 0.0, 1.0))
	_atmosphere.visible = state.atmosphere > 0.02
	_atmosphere_material.set_shader_parameter("density", state.atmosphere)
	_atmosphere_material.set_shader_parameter("rain", state.rain)
	_atmosphere_material.set_shader_parameter("heat", clampf((state.mean_temperature_k - 310.0) / 80.0, 0.0, 1.0))
	# La vita tinge l'aria: da azzurro pallido verso il verde-acqua.
	var alive: float = clampf(state.total_biomass() / 6.0, 0.0, 1.0)
	_atmosphere_material.set_shader_parameter("tint", Color(0.55, 0.72, 1.0).lerp(Color(0.5, 1.0, 0.85), alive))
	if global_position.length() > 0.01:
		_atmosphere_material.set_shader_parameter("star_direction", -global_position.normalized())


## La placca si stacca: una copia vola via e si rimpicciolisce, l'originale sparisce.
func _detach(index: int) -> void:
	var plate: MeshInstance3D = _plates[index]
	plate.visible = false
	var flying := MeshInstance3D.new()
	flying.mesh = plate.mesh
	flying.material_override = plate.material_override
	_debris_root.add_child(flying)
	flying.global_transform = plate.global_transform
	var outward: Vector3 = (_spin.global_basis * PlateTopology.centroids()[index]).normalized()
	_debris.append({
		"node": flying,
		"age": 0.0,
		"velocity": to_local(global_position + outward).normalized() * 0.55,
		"axis": Vector3(outward.z, outward.x, outward.y).normalized(),
	})
