class_name PlanetView
extends Node3D
## Aspetto di un pianeta di cubetti (voxel). Legge un PlanetState e aggiorna lo shader.
## Non contiene logica di simulazione.
##
## Albero (costruito in setup):
##   PlanetView (Node3D)
##   ├── Spin (Node3D)                 rotazione del pianeta
##   │   ├── Core (MeshInstance3D)        nucleo incandescente, visibile dove mancano cubetti
##   │   ├── Voxels (MeshInstance3D)      pianeta visto da lontano: solo le facce visibili dei cubetti
##   │   ├── VoxelsFine (MeshInstance3D)  pianeta visto da vicino (costruito a pezzi al primo zoom)
##   │   ├── VoxelsPatch (MeshInstance3D) zona sotto la camera, con cubetti ancora più piccoli
##   │   ├── Sea (MeshInstance3D)         il mare: sfera liscia alla quota del liquido
##   │   └── Creatures (Node3D)           esseri e insediamenti, visibili da vicino
##   ├── Atmosphere (MeshInstance3D)   guscio trasparente, non ruota con il pianeta
##   └── Debris (Node3D)               cubetti che volano via quando una regione si stacca

const VOXEL_SHADER: Shader = preload("res://shaders/voxel.gdshader")
const CORE_SHADER: Shader = preload("res://shaders/core.gdshader")
const ATMOSPHERE_SHADER: Shader = preload("res://shaders/atmosphere.gdshader")
const SEA_SHADER: Shader = preload("res://shaders/planet_sea.gdshader")
const GIANT_SHADER: Shader = preload("res://shaders/gas_giant.gdshader")
const RING_SHADER: Shader = preload("res://shaders/planet_ring.gdshader")
const RING_SEGMENTS: int = 72
const DEBRIS_LIFETIME: float = 5.0
const SPIN_SPEED: float = 0.15
## Raggio in cubetti del pianeta lontano e di quello vicino.
const COARSE_RADIUS: int = 14
const FINE_RADIUS: int = 34
## Zona sotto la camera: cubetti quasi tre volte più piccoli, solo dove si guarda.
const PATCH_RADIUS: int = 96
const PATCH_ANGLE: float = 0.5
const PATCH_DISTANCE: float = 3.0
const PATCH_CELLS_PER_FRAME: int = 9000
## Colori dei mari secondo il liquido: acqua, metano, ammoniaca, acido solforico (fondo e riva).
const LIQUID_COLORS: Array[Array] = [
	[Color(0.03, 0.2, 0.42), Color(0.12, 0.5, 0.6)],
	[Color(0.13, 0.08, 0.04), Color(0.4, 0.27, 0.12)],
	[Color(0.1, 0.3, 0.33), Color(0.45, 0.68, 0.62)],
	[Color(0.33, 0.3, 0.05), Color(0.7, 0.66, 0.2)],
]
const PLATES: int = PlateTopology.PLATE_COUNT
const MAX_CREATURES_PER_PLATE: int = 6
## Distanza della camera (in raggi del pianeta) sotto la quale compaiono gli esseri.
const CREATURE_DISTANCE: float = 3.2
const CREATURE_SIZE: float = 0.085

var state: PlanetState
## Quanto è avanzata la specie del sistema, 0..1: oltre 0,3 compaiono gli insediamenti.
var civilization: float = 0.0

var _spin: Node3D
var _debris_root: Node3D
var _creatures_root: Node3D
var _coarse: MeshInstance3D
var _fine: MeshInstance3D
var _fine_builder: VoxelPlanetBuilder
var _fine_building: bool = false
var _material: ShaderMaterial
var _fine_material: ShaderMaterial
var _sea: MeshInstance3D
var _sea_material: ShaderMaterial
var _core_material: ShaderMaterial
var _atmosphere: MeshInstance3D
var _atmosphere_material: ShaderMaterial
var _was_detached: PackedByteArray = PackedByteArray()
var _debris: Array[Dictionary] = []
var _creatures: Array[Dictionary] = []
var _creature_material: StandardMaterial3D
var _mesh_cache: Dictionary[int, ArrayMesh] = {}
var _seed: int = 0
## Distanza della camera in raggi del pianeta; grande = lontano.
var _camera_distance: float = 99.0
var _rng := RandomNumberGenerator.new()
var _values: Dictionary[StringName, PackedFloat32Array] = {}
var _life_colors := PackedColorArray()
var _near_shown: bool = false
var _patch_builder: VoxelPlanetBuilder
var _patch: MeshInstance3D
var _patch_material: ShaderMaterial
var _patch_building: bool = false
var _patch_ready: bool = false
var _camera_dir := Vector3.UP
var _patch_shown_dir := Vector3.UP
var _patch_count: int = 0
## Gigante gassoso o di ghiaccio: una sfera di nubi al posto dei cubetti.
var _giant: bool = false
var _giant_material: ShaderMaterial


## Raggio sullo schermo per un raggio vero (in raggi terrestri): i giganti sono compressi, le lune restano visibili.
static func display_radius(radius_earth: float) -> float:
	var r: float = radius_earth if radius_earth <= 1.5 else 1.5 * pow(radius_earth / 1.5, 0.45)
	return maxf(0.55 * r, 0.14)


func setup(p_state: PlanetState, seed_offset: float) -> void:
	state = p_state
	_seed = int(seed_offset * 13.0) + 17
	_rng.seed = _seed
	_spin = Node3D.new()
	_spin.name = "Spin"
	_spin.rotation.z = deg_to_rad(state.data.obliquity_deg)
	add_child(_spin)
	_debris_root = Node3D.new()
	_debris_root.name = "Debris"
	add_child(_debris_root)
	_creatures_root = Node3D.new()
	_creatures_root.name = "Creatures"
	_creatures_root.visible = false
	_spin.add_child(_creatures_root)
	scale = Vector3.ONE * display_radius(state.data.radius_earth)
	if state.data.is_giant():
		_setup_giant(seed_offset)
		return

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

	var builder := VoxelPlanetBuilder.new(_seed, COARSE_RADIUS)
	_fine_builder = VoxelPlanetBuilder.new(_seed, FINE_RADIUS)
	_patch_builder = VoxelPlanetBuilder.new(_seed, PATCH_RADIUS)
	_material = _voxel_material(builder)
	_fine_material = _voxel_material(_fine_builder)
	_patch_material = _voxel_material(_patch_builder)
	_coarse = MeshInstance3D.new()
	_coarse.name = "Voxels"
	_coarse.mesh = builder.mesh()
	_coarse.material_override = _material
	_spin.add_child(_coarse)
	_fine = MeshInstance3D.new()
	_fine.name = "VoxelsFine"
	_fine.material_override = _fine_material
	_fine.visible = false
	_spin.add_child(_fine)
	_patch = MeshInstance3D.new()
	_patch.name = "VoxelsPatch"
	_patch.material_override = _patch_material
	_patch.visible = false
	_spin.add_child(_patch)

	_sea = MeshInstance3D.new()
	_sea.name = "Sea"
	var sea_mesh := SphereMesh.new()
	sea_mesh.radius = 1.0
	sea_mesh.height = 2.0
	sea_mesh.radial_segments = 96
	sea_mesh.rings = 48
	_sea.mesh = sea_mesh
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea_material = ShaderMaterial.new()
	_sea_material.shader = SEA_SHADER
	_sea_material.set_shader_parameter("centroids", PlateTopology.centroids())
	_sea_material.set_shader_parameter("seed", fmod(seed_offset, 40.0))
	_sea.material_override = _sea_material
	_spin.add_child(_sea)

	_creature_material = CreatureBuilder.material()

	_atmosphere = MeshInstance3D.new()
	_atmosphere.name = "Atmosphere"
	var shell := SphereMesh.new()
	shell.radius = 1.17
	shell.height = 2.34
	shell.radial_segments = 32
	shell.rings = 16
	_atmosphere.mesh = shell
	_atmosphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_atmosphere_material = ShaderMaterial.new()
	_atmosphere_material.shader = ATMOSPHERE_SHADER
	_atmosphere_material.set_shader_parameter("seed", seed_offset)
	_atmosphere_material.render_priority = 1  # dopo il mare, che è trasparente anche lui
	_atmosphere.material_override = _atmosphere_material
	add_child(_atmosphere)

	for key: StringName in [&"p_integrity", &"p_water", &"p_ice", &"p_lava", &"p_heat", &"p_corruption", &"p_window", &"p_life", &"p_link"]:
		var values := PackedFloat32Array()
		values.resize(PLATES)
		_values[key] = values
	_life_colors.resize(PLATES)
	_was_detached.resize(PLATES)
	for i: int in PLATES:
		_was_detached[i] = state.detached[i]
	refresh()


func _voxel_material(builder: VoxelPlanetBuilder) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = VOXEL_SHADER
	mat.set_shader_parameter("base_color", state.data.base_color)
	mat.set_shader_parameter("level_step", builder.level_step)
	mat.set_shader_parameter("voxel_size", builder.voxel_size)
	return mat


## Il liquido che fa i mari di questo pianeta: 0 acqua, 1 metano, 2 ammoniaca, 3 acido solforico.
func liquid_kind() -> int:
	var t: float = state.mean_temperature_k
	var d: PlanetData = state.data
	if t < 160.0 and d.hydrocarbons > 0.15:
		return 1
	if t < 250.0 and d.ammonia > 0.15:
		return 2
	if t > 330.0 and d.sulfur > 0.15:
		return 3
	return 0


## Sfera di nubi con fasce, tempesta e, se ci sono, anelli.
func _setup_giant(seed_offset: float) -> void:
	_giant = true
	var d: PlanetData = state.data
	var ball := MeshInstance3D.new()
	ball.name = "Clouds"
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0 * (0.93 if d.kind == PlanetData.Kind.GAS_GIANT else 0.97)  # la rotazione veloce li schiaccia ai poli
	sphere.radial_segments = 48
	sphere.rings = 24
	ball.mesh = sphere
	_giant_material = ShaderMaterial.new()
	_giant_material.shader = GIANT_SHADER
	var base: Color = d.base_color
	var gas: bool = d.kind == PlanetData.Kind.GAS_GIANT
	_giant_material.set_shader_parameter("base_color", base)
	_giant_material.set_shader_parameter("band_color", base.darkened(0.3 if gas else 0.12).lerp(Color(0.5, 0.3, 0.2), 0.25 if gas else 0.0))
	_giant_material.set_shader_parameter("storm_color", Color.from_hsv(fposmod(base.h - 0.06, 1.0), minf(base.s + 0.35, 0.9), base.v * 0.9) if gas else base.lightened(0.35))
	_giant_material.set_shader_parameter("bands", _rng.randf_range(7.0, 12.0) if gas else _rng.randf_range(3.0, 5.0))
	_giant_material.set_shader_parameter("turbulence", _rng.randf_range(0.35, 0.8) if gas else _rng.randf_range(0.1, 0.3))
	_giant_material.set_shader_parameter("seed", fmod(seed_offset, 50.0))
	ball.material_override = _giant_material
	_spin.add_child(ball)
	if d.rings:
		var ring := MeshInstance3D.new()
		ring.name = "Rings"
		ring.mesh = _ring_mesh(_rng.randf_range(1.35, 1.6), _rng.randf_range(2.1, 2.6))
		var ring_material := ShaderMaterial.new()
		ring_material.shader = RING_SHADER
		ring_material.set_shader_parameter("tint", base.lerp(Color(0.9, 0.88, 0.82), 0.7))
		ring_material.set_shader_parameter("seed", fmod(seed_offset, 20.0))
		ring.material_override = ring_material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spin.add_child(ring)
	refresh()


static func _ring_mesh(inner: float, outer: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in RING_SEGMENTS:
		var a0: float = TAU * i / RING_SEGMENTS
		var a1: float = TAU * (i + 1) / RING_SEGMENTS
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		for corner: Array in [[d0, 0.0], [d1, 0.0], [d1, 1.0], [d0, 0.0], [d1, 1.0], [d0, 1.0]]:
			st.set_uv(Vector2(corner[1], 0.0))
			st.add_vertex((corner[0] as Vector3) * lerpf(inner, outer, corner[1]))
	return st.commit()


## Quota del mare, 0..1, uguale su tutto il pianeta: dipende da quanta acqua c'è, liquida o ghiacciata.
func sea_level() -> float:
	return clampf(state.ocean + state.ice_cover * 0.8, 0.0, 1.0) * VoxelPlanetBuilder.SEA_SCALE


## Raggio del pianeta nel mondo (la superficie media).
func world_radius() -> float:
	return scale.x


## Direzione nel mondo (dal centro del pianeta) di una regione, per come il pianeta è girato adesso.
func plate_direction(plate: int) -> Vector3:
	return (_spin.global_basis.orthonormalized() * PlateTopology.centroids()[plate]).normalized()


## La camera dice quanto è vicina (distanza dal centro in unità del mondo). Da vicino il pianeta
## passa ai cubetti fini, rallenta la rotazione, dirada le nubi e mostra gli esseri.
func set_camera_distance(distance: float, camera_position: Vector3 = Vector3.ZERO) -> void:
	_camera_distance = distance / maxf(world_radius(), 0.001)
	if _giant:
		return
	_update_patch(camera_position)
	# Da vicino si passa ai cubetti fini: si costruiscono a pezzi, e finché non sono pronti restano quelli grossi.
	var near: bool = _camera_distance < 8.0
	if near and _fine.mesh == null:
		if not _fine_building:
			_fine_building = true
			_fine_builder.begin()
		if _fine_builder.step(PATCH_CELLS_PER_FRAME):
			_fine_building = false
			_fine.mesh = _fine_builder.mesh()
	near = near and _fine.mesh != null
	if near != _near_shown:
		_near_shown = near
		_fine.visible = near
		_coarse.visible = not near
	var close: bool = _camera_distance < CREATURE_DISTANCE
	if close != _creatures_root.visible:
		_creatures_root.visible = close
		if close:
			_sync_creatures()
	_atmosphere_material.set_shader_parameter("clouds", smoothstep(1.5, 3.0, _camera_distance))


## Tiene la zona fine sotto la camera: la costruisce quando si scende e la rifà quando ci si sposta.
func _update_patch(camera_position: Vector3) -> void:
	var wanted: bool = _camera_distance < PATCH_DISTANCE
	if not wanted:
		if _patch.visible:
			_patch.visible = false
			_fine_material.set_shader_parameter("patch_cos", 2.0)
		return
	var offset: Vector3 = camera_position - global_position
	if offset.length() < 0.001:
		return
	_camera_dir = (_spin.global_basis.orthonormalized().inverse() * offset).normalized()
	if not _near_shown:
		return
	if not _patch_building and (not _patch_ready or _camera_dir.dot(_patch_shown_dir) < cos(0.13)):
		_patch_builder.begin(_camera_dir, PATCH_ANGLE)
		_patch_building = true
	if _patch_building and _patch_builder.step(PATCH_CELLS_PER_FRAME):
		_patch_building = false
		_patch_ready = true
		_patch_shown_dir = _patch_builder.cap_dir
		_patch_count = _patch_builder.count
		_patch.mesh = _patch_builder.mesh()
		_patch.visible = true
		_fine_material.set_shader_parameter("patch_dir", _patch_shown_dir)
		_fine_material.set_shader_parameter("patch_cos", cos(PATCH_ANGLE - 0.04))
	elif _patch_ready and not _patch.visible:
		_patch.visible = true
		_fine_material.set_shader_parameter("patch_cos", cos(PATCH_ANGLE - 0.04))


func patch_voxels() -> int:
	return _patch_count if _patch_ready and not _giant else 0


## Triangoli disegnati adesso per il terreno di questo pianeta.
func triangle_count() -> int:
	if _giant:
		return 0
	var total: int = 0
	for node: MeshInstance3D in [_coarse, _fine, _patch]:
		if node.visible and node.mesh != null and node.mesh.get_surface_count() > 0:
			total += node.mesh.surface_get_array_index_len(0) / 3
	return total


func _process(delta: float) -> void:
	# Da vicino il pianeta gira piano, così la superficie si può guardare.
	_spin.rotate_object_local(Vector3.UP, SPIN_SPEED * delta * lerpf(0.02, 1.0, smoothstep(1.6, 4.0, _camera_distance)))
	for i: int in range(_debris.size() - 1, -1, -1):
		var d: Dictionary = _debris[i]
		var node: MeshInstance3D = d["node"]
		d["age"] += delta
		var age: float = d["age"]
		node.position += (d["velocity"] as Vector3) * delta
		node.rotate_object_local(d["axis"], 2.0 * delta)
		node.scale = Vector3.ONE * (d["size"] as float) * maxf(0.0, 1.0 - pow(age / DEBRIS_LIFETIME, 2.0))
		if age >= DEBRIS_LIFETIME:
			node.queue_free()
			_debris.remove_at(i)
	if _creatures_root.visible and not _giant:
		_move_creatures(delta)


## Copia lo stato della simulazione nello shader. Chiamata qualche volta al secondo.
func refresh() -> void:
	if state == null:
		return
	if _giant:
		_giant_material.set_shader_parameter("heat", smoothstep(700.0, 1500.0, state.mean_temperature_k))
		_giant_material.set_shader_parameter("life", clampf(state.total_biomass() / 8.0, 0.0, 1.0))
		var floating: Genome = state.dominant_genome()
		if floating != null:
			_giant_material.set_shader_parameter("life_color", floating.color())
		if global_position.length() > 0.01:
			_giant_material.set_shader_parameter("star_direction", -global_position.normalized())
		return
	var hottest: float = 0.0
	for i: int in PLATES:
		var detached: bool = state.detached[i] != 0
		if detached and _was_detached[i] == 0:
			_burst(i)
		_was_detached[i] = 1 if detached else 0
		var heat: float = clampf((state.temperature_k[i] - 330.0) / 250.0, 0.0, 1.0)
		if not detached:
			hottest = maxf(hottest, heat)
		_values[&"p_integrity"][i] = -1.0 if detached else state.integrity[i]
		_values[&"p_water"][i] = clampf(state.liquid[i], 0.0, 1.0)
		_values[&"p_ice"][i] = clampf(state.ice[i], 0.0, 1.0)
		_values[&"p_lava"][i] = state.lava[i]
		_values[&"p_heat"][i] = heat
		_values[&"p_corruption"][i] = state.corruption[i]
		_values[&"p_window"][i] = clampf((state.suitability[i] - AbiogenesisSystem.WINDOW_THRESHOLD) / (1.0 - AbiogenesisSystem.WINDOW_THRESHOLD), 0.0, 1.0)
		var colony: Colony = state.colonies[i]
		_values[&"p_life"][i] = clampf(colony.biomass, 0.08, 1.0) if colony != null else 0.0
		_values[&"p_link"][i] = 1.0 if state.linked[i] != 0 else 0.0
		if colony != null:
			_life_colors[i] = colony.genome.color()
	var liquid: Array = LIQUID_COLORS[liquid_kind()]
	var sea: float = sea_level()
	# Poco sopra la quota: copre gli spigoli dei cubetti sommersi.
	var sea_radius: float = VoxelPlanetBuilder.level_radius(sea) + 0.6 * _fine_builder.voxel_size
	for mat: ShaderMaterial in [_material, _fine_material, _patch_material]:
		for key: StringName in _values:
			mat.set_shader_parameter(key, _values[key])
		mat.set_shader_parameter("p_life_color", _life_colors)
		mat.set_shader_parameter("rain", state.rain)
		mat.set_shader_parameter("sea_level", sea_level())
		mat.set_shader_parameter("liquid_color", liquid[0])
		mat.set_shader_parameter("sea_radius", sea_radius)
	# Il mare: una sfera alla quota del liquido, visibile solo nelle regioni bagnate.
	_sea.visible = sea > 0.02
	_sea.scale = Vector3.ONE * sea_radius
	for key: StringName in [&"p_water", &"p_ice", &"p_lava"]:
		_sea_material.set_shader_parameter(key, _values[key])
	_sea_material.set_shader_parameter("liquid_color", liquid[0])
	_sea_material.set_shader_parameter("shallow_color", liquid[1])
	_core_material.set_shader_parameter("heat", clampf(0.6 + hottest, 0.0, 1.0))
	_atmosphere.visible = state.atmosphere > 0.02
	_atmosphere_material.set_shader_parameter("density", state.atmosphere)
	_atmosphere_material.set_shader_parameter("rain", state.rain)
	_atmosphere_material.set_shader_parameter("heat", clampf((state.mean_temperature_k - 310.0) / 80.0, 0.0, 1.0))
	# La vita tinge l'aria: da azzurro pallido verso il verde-acqua.
	var alive: float = clampf(state.total_biomass() / 6.0, 0.0, 1.0)
	_atmosphere_material.set_shader_parameter("tint", Color(0.5, 0.7, 1.0).lerp(Color(0.5, 0.95, 0.88), alive * 0.5))
	if global_position.length() > 0.01:
		_atmosphere_material.set_shader_parameter("star_direction", -global_position.normalized())
	if _creatures_root.visible:
		_sync_creatures()


## Una regione si stacca: i suoi cubetti spariscono nello shader e una manciata vola via.
func _burst(plate: int) -> void:
	var centre: Vector3 = PlateTopology.centroids()[plate].normalized()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = state.data.base_color
	for k: int in 14:
		var dir: Vector3 = (centre + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4))).normalized()
		var flying := MeshInstance3D.new()
		flying.mesh = cube
		flying.material_override = mat
		_debris_root.add_child(flying)
		flying.position = _spin.basis * dir
		var size: float = _rng.randf_range(0.06, 0.16)
		flying.scale = Vector3.ONE * size
		_debris.append({
			"node": flying,
			"age": 0.0,
			"size": size,
			"velocity": (_spin.basis * dir) * _rng.randf_range(0.25, 0.7),
			"axis": Vector3(dir.z, dir.x, dir.y).normalized(),
		})


# ---------------- Esseri e insediamenti ----------------

## Direzione nel mondo (dal centro del pianeta) della regione con più vita; zero se non c'è vita.
func life_direction() -> Vector3:
	var best := Vector3.ZERO
	var most: float = 0.0
	var to_star: Vector3 = -global_position.normalized() if global_position.length() > 0.01 else Vector3.UP
	for i: int in PLATES:
		var colony: Colony = state.colonies[i]
		if colony == null:
			continue
		# A parità di vita si preferisce il lato illuminato dalla stella.
		var dir: Vector3 = (_spin.global_basis * PlateTopology.centroids()[i]).normalized()
		var value: float = colony.biomass * (0.25 + maxf(0.0, dir.dot(to_star)))
		if value > most:
			most = value
			best = dir
	return best


## Quanti esseri mostrare su una regione, in base alla sua colonia.
func creatures_wanted(plate: int) -> int:
	var colony: Colony = state.colonies[plate]
	if colony == null or state.detached[plate] != 0:
		return 0
	return clampi(1 + int(colony.biomass * (MAX_CREATURES_PER_PLATE - 1) + 0.5), 1, MAX_CREATURES_PER_PLATE)


func creature_count() -> int:
	return _creatures.size()


## Allinea gli esseri visibili alle colonie: ne aggiunge, ne toglie, e cambia forma se il genoma è mutato.
func _sync_creatures() -> void:
	if _giant:
		return
	var counts := PackedInt32Array()
	counts.resize(PLATES)
	var huts := PackedInt32Array()
	huts.resize(PLATES)
	for i: int in range(_creatures.size() - 1, -1, -1):
		var c: Dictionary = _creatures[i]
		var plate: int = c["plate"]
		var colony: Colony = state.colonies[plate]
		var is_hut: bool = c["hut"]
		var wanted: int = _huts_wanted(plate) if is_hut else creatures_wanted(plate)
		var seen: int = huts[plate] if is_hut else counts[plate]
		if colony == null or seen >= wanted:
			(c["node"] as Node).queue_free()
			_creatures.remove_at(i)
			continue
		if is_hut:
			huts[plate] += 1
			continue
		counts[plate] += 1
		var sig: int = CreatureBuilder.signature(colony.genome)
		if sig != c["sig"]:
			c["sig"] = sig
			c["sessile"] = CreatureBuilder.is_sessile(colony.genome)
			(c["node"] as MeshInstance3D).mesh = _creature_mesh(colony.genome)
		# Gli esseri crescono con l'età della colonia.
		c["size"] = CREATURE_SIZE * lerpf(0.6, 1.15, clampf(colony.age_steps / 600.0, 0.0, 1.0))
	for plate: int in PLATES:
		var colony: Colony = state.colonies[plate]
		if colony == null:
			continue
		for k: int in range(counts[plate], creatures_wanted(plate)):
			_spawn(plate, _creature_mesh(colony.genome), false, CreatureBuilder.signature(colony.genome), CreatureBuilder.is_sessile(colony.genome))
		for k: int in range(huts[plate], _huts_wanted(plate)):
			_spawn(plate, CreatureBuilder.build_settlement(colony.genome.color(), civilization > 0.6), true, 0, true)


func _huts_wanted(plate: int) -> int:
	var colony: Colony = state.colonies[plate]
	if colony == null or civilization < 0.3 or colony.biomass < 0.3:
		return 0
	return 1 if civilization < 0.6 else 2


func _creature_mesh(genome: Genome) -> ArrayMesh:
	var sig: int = CreatureBuilder.signature(genome)
	if not _mesh_cache.has(sig):
		_mesh_cache[sig] = CreatureBuilder.build(genome)
	return _mesh_cache[sig]


func _spawn(plate: int, mesh: ArrayMesh, hut: bool, sig: int, sessile: bool) -> void:
	var centre: Vector3 = PlateTopology.centroids()[plate].normalized()
	var dir: Vector3 = (centre + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3))).normalized()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _creature_material
	_creatures_root.add_child(node)
	var heading: Vector3 = dir.cross(Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5)).normalized()
	var c: Dictionary = {
		"node": node, "plate": plate, "hut": hut, "sig": sig, "sessile": sessile,
		"dir": dir, "heading": heading, "phase": _rng.randf() * TAU,
		"speed": _rng.randf_range(0.03, 0.07), "size": CREATURE_SIZE * (1.3 if hut else 0.8),
		# Chi vive tra le nubi galleggia sopra il suolo.
		"hover": 0.035 if not hut and LifeChemistry.medium_of(state.colonies[plate].genome) == LifeChemistry.Medium.AIR else 0.0,
	}
	_creatures.append(c)
	_place(c, 0.0)


func _move_creatures(delta: float) -> void:
	for c: Dictionary in _creatures:
		if not c["sessile"]:
			var dir: Vector3 = c["dir"]
			var heading: Vector3 = c["heading"]
			var centre: Vector3 = PlateTopology.centroids()[c["plate"]].normalized()
			# Chi si allontana troppo dalla sua regione torna verso il centro.
			if dir.dot(centre) < 0.93:
				heading = heading.lerp((centre - dir * dir.dot(centre)).normalized(), 0.08)
			heading = (heading + dir.cross(heading) * sin(c["phase"] * 0.37) * delta * 0.8)
			dir = (dir + heading * (c["speed"] as float) * delta).normalized()
			c["dir"] = dir
			c["heading"] = (heading - dir * heading.dot(dir)).normalized()
			c["phase"] += delta * 7.0
		_place(c, absf(sin(c["phase"])) * 0.012 if not c["sessile"] else 0.0)


## Appoggia un essere sulla superficie: sul terreno, o a galla se sotto c'è il mare.
func _place(c: Dictionary, hop: float) -> void:
	var dir: Vector3 = c["dir"]
	var plate: int = c["plate"]
	var sea: float = sea_level() if state.liquid[plate] + state.ice[plate] > 0.02 else 0.0
	var level: float = maxf(_fine_builder.height(dir), sea)
	var radius: float = _fine_builder.radius_at_level(level) + _patch_builder.voxel_size * 0.5 + hop + (c["hover"] as float)
	var node: MeshInstance3D = c["node"]
	var heading: Vector3 = c["heading"]
	var side: Vector3 = dir.cross(heading).normalized()
	var size: float = c["size"]
	node.transform = Transform3D(Basis(side, dir, side.cross(dir)).scaled(Vector3.ONE * size), dir * radius)
