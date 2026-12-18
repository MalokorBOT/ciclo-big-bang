class_name StarView
extends Node3D
## Aspetto della stella e sua luce. Albero: StarView > Mesh (MeshInstance3D), Light (OmniLight3D).

const STAR_SHADER: Shader = preload("res://shaders/star.gdshader")
const BASE_RADIUS: float = 1.2

var _mesh: MeshInstance3D
var _light: OmniLight3D
var _material: ShaderMaterial
var _disk: MeshInstance3D
var _beams: Node3D
var _color: Color = Color(1.0, 0.9, 0.65)
var _size: float = 1.0
var _kind: int = StarCatalog.Kind.YELLOW_DWARF
## Brillamento in corso, 0..1: la stella si accende per un attimo (solo aspetto, lo decide HazardFx).
var _flare: float = 0.0
var _base_brightness: float = 1.0
var _base_energy: float = 1.6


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
	_light.omni_range = 220.0
	_light.omni_attenuation = 0.0
	_light.light_energy = 1.6
	add_child(_light)


## Imposta l'aspetto per il tipo di stella: colore, taglia, disco del buco nero, fasci della stella di neutroni.
func configure(star: StarData) -> void:
	_kind = star.kind
	_color = star.color
	_size = star.display_size
	if _disk != null:
		_disk.queue_free()
		_disk = null
	if _beams != null:
		_beams.queue_free()
		_beams = null
	var black: bool = _kind == StarCatalog.Kind.BLACK_HOLE
	_material.set_shader_parameter("star_color", Color.BLACK if black else _color)
	if black:
		# Disco di accrescimento: un anello piatto e luminoso attorno alla sfera nera.
		_disk = MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 1.25 * BASE_RADIUS * _size
		ring.outer_radius = 2.6 * BASE_RADIUS * _size
		ring.rings = 48
		ring.ring_segments = 6
		_disk.mesh = ring
		_disk.scale = Vector3(1.0, 0.04, 1.0)
		_disk.rotation.x = 0.25
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.62, 0.25)
		_disk.material_override = mat
		add_child(_disk)
	elif _kind == StarCatalog.Kind.NEUTRON_STAR:
		# Pulsar: due fasci opposti che ruotano.
		_beams = Node3D.new()
		_beams.rotation.z = 0.5
		add_child(_beams)
		for side: float in [-1.0, 1.0]:
			var beam := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.25
			cone.bottom_radius = 0.02
			cone.height = 5.0
			beam.mesh = cone
			beam.position.y = side * 2.6
			beam.rotation.z = 0.0 if side > 0.0 else PI
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0.6, 0.9, 1.0, 0.35)
			beam.material_override = mat
			_beams.add_child(beam)


func _process(delta: float) -> void:
	if _disk != null:
		_disk.rotate_object_local(Vector3.UP, delta * 0.6)
	if _beams != null:
		_beams.rotate(Vector3.UP, delta * 3.0)


## luminosity in unità solari, radius_factor rispetto al raggio nominale.
func refresh(luminosity: float, radius_factor: float) -> void:
	var giant: float = clampf((radius_factor - 1.0) / 5.0, 0.0, 1.0)
	_mesh.scale = Vector3.ONE * BASE_RADIUS * _size * radius_factor
	_material.set_shader_parameter("giant", giant)
	_base_brightness = clampf(0.8 + 0.25 * luminosity, 0.6, 1.6)
	# Anche attorno a un buco nero i pianeti devono vedersi: la luce non scende sotto un minimo.
	_base_energy = clampf(1.1 + 0.5 * luminosity, 1.0, 4.0)
	_apply_flare()
	_light.light_color = _color.lerp(Color.WHITE, 0.45).lerp(Color(1.0, 0.45, 0.25), giant)


## Raggio della stella nel mondo, com'è disegnata adesso.
func world_radius() -> float:
	return _mesh.scale.x


## Accende la stella per un brillamento (0 = normale, 1 = al massimo).
func set_flare(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(amount, _flare):
		return
	_flare = amount
	_apply_flare()


func _apply_flare() -> void:
	_material.set_shader_parameter("brightness", _base_brightness * (1.0 + 0.9 * _flare))
	_light.light_energy = _base_energy * (1.0 + 1.2 * _flare)
