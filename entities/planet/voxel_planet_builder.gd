class_name VoxelPlanetBuilder
extends RefCounted
## Costruisce un pianeta di cubetti dal seme: solo dati (gli elenchi di una mesh), niente nodi.
##
## Il rilievo è rumore sulla sfera, da 0 (fondo dei bacini) a 1 (cime). Dei cubetti si tengono solo le
## facce che danno sul vuoto, unite in una mesh sola: è la stessa forma di prima con un quinto dei triangoli.
## Il mare non è fatto di cubetti: è una sfera liscia a parte (vedi PlanetView), quindi qui c'è solo terreno.
## Ogni vertice porta i dati del suo cubetto:
## - CUSTOM0 = (quota 0..1, regione 0..19, caso, caso 2);
## - CUSTOM1 = centro del cubetto (per sapere la direzione dal centro del pianeta e per sgretolarlo).
## Lo stato (ghiacci, lava, vita, sgretolamento) cambia nello shader: la mesh si costruisce una volta sola.
## Si può costruire tutta la sfera o solo una calotta (la zona fine sotto la camera), a pezzi per fotogramma.

## Metà dell'escursione del rilievo, in frazione del raggio.
const RELIEF: float = 0.11
## Quota massima raggiunta dal mare quando l'acqua vale 1.
const SEA_SCALE: float = 0.62
## Larghezza della fascia in cui due regioni vicine si mescolano (differenza di coseno, sfera unitaria).
const BORDER_BLEND: float = 0.07
const WHOLE_SPHERE: float = 4.0

var radius_voxels: int = 8
var voxel_size: float = 0.1
## Differenza di livello tra due strati di cubetti.
var level_step: float = 0.2
## Cubetti con almeno una faccia visibile, e facce in tutto.
var count: int = 0
var faces: int = 0
var cap_dir: Vector3 = Vector3.UP
var vertices: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
var voxel_data: PackedFloat32Array = PackedFloat32Array()
var centers: PackedFloat32Array = PackedFloat32Array()
var indices: PackedInt32Array = PackedInt32Array()

var _noise: FastNoiseLite
var _amp: float = 1.0
var _unit: float = 0.1
var _min: Vector3i
var _size: Vector3i
var _grid: PackedByteArray = PackedByteArray()
var _cap_cos: float = -2.0
var _phase: int = 2
var _row: int = 0
var _rows: int = 0
var _corners: PackedVector3Array = PackedVector3Array()
var _face_normals: PackedVector3Array = PackedVector3Array()
var _neighbours: PackedInt32Array = PackedInt32Array()


func _init(seed_value: int, p_radius_voxels: int) -> void:
	radius_voxels = p_radius_voxels
	_noise = FastNoiseLite.new()
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 3
	_noise.fractal_lacunarity = 2.2
	_noise.fractal_gain = 0.42
	_noise.frequency = 1.15
	_amp = radius_voxels * RELIEF
	_unit = 1.0 / (radius_voxels + _amp * 0.2)
	voxel_size = _unit
	level_step = 1.0 / (2.0 * _amp)
	# Le sei facce di un cubetto: normale, e i quattro angoli in senso orario visti da fuori.
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for f: int in 6:
		var n: Vector3 = axes[f / 2] * (1.0 if f % 2 == 0 else -1.0)
		var b: Vector3 = axes[(f / 2 + 1) % 3]
		var t: Vector3 = axes[(f / 2 + 2) % 3]
		if f % 2 == 1:
			var swap: Vector3 = b
			b = t
			t = swap
		_face_normals.append(n)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			_corners.append((n + t * corner.x + b * corner.y) * 0.5)


## Quota del terreno in una direzione, 0..1.
func height(dir: Vector3) -> float:
	return clampf(0.5 + _noise.get_noise_3dv(dir) * 0.8, 0.0, 1.0)


## Raggio locale (pianeta di raggio circa 1) di un punto a una certa quota.
func radius_at_level(level: float) -> float:
	return (radius_voxels - _amp + level * 2.0 * _amp) * _unit


## Raggio locale di una quota, uguale per ogni finezza dei cubetti.
static func level_radius(level: float) -> float:
	return (1.0 - RELIEF + level * 2.0 * RELIEF) / (1.0 + 0.2 * RELIEF)


## Prepara la costruzione: tutta la sfera, o la calotta di apertura cap_angle attorno a dir.
func begin(dir: Vector3 = Vector3.UP, cap_angle: float = WHOLE_SPHERE) -> void:
	var outer: float = radius_voxels + _amp
	var whole: bool = cap_angle >= PI
	cap_dir = dir.normalized()
	_cap_cos = -2.0 if whole else cos(cap_angle)
	var lo := Vector3i.ONE * -(ceili(outer) + 2)
	var hi := -lo
	if not whole:
		for axis: int in 3:
			var along: float = absf(cap_dir[axis])
			var extent: float = outer * sin(cap_angle) * sqrt(maxf(0.0, 1.0 - along * along)) \
				+ (_amp + 1.0 + outer * (1.0 - _cap_cos)) * along + 3.0
			lo[axis] = floori(cap_dir[axis] * radius_voxels - extent)
			hi[axis] = ceili(cap_dir[axis] * radius_voxels + extent)
	_min = lo
	_size = hi - lo + Vector3i.ONE
	_grid = PackedByteArray()
	_grid.resize(_size.x * _size.y * _size.z)
	_neighbours = PackedInt32Array([1, -1, _size.x, -_size.x, _size.x * _size.y, -_size.x * _size.y])
	_rows = _size.y * _size.z
	_row = 0
	_phase = 0
	count = 0
	faces = 0
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	voxel_data = PackedFloat32Array()
	centers = PackedFloat32Array()
	indices = PackedInt32Array()


func progress() -> float:
	return 1.0 if _phase >= 2 else (_phase + float(_row) / maxi(_rows, 1)) * 0.5


func ready() -> bool:
	return _phase >= 2


## Lavora per un certo numero di celle. Restituisce vero quando la mesh è pronta.
func step(max_cells: int) -> bool:
	if _phase >= 2:
		return true
	var low: float = radius_voxels - _amp
	var high: float = radius_voxels + _amp + 0.5
	var inner2: float = (low - 1.0) * (low - 1.0)
	var outer2: float = high * high
	var sx: int = _size.x
	var x_last: int = sx - 2
	var done: int = 0
	var centroids: PackedVector3Array = PlateTopology.centroids()
	var double_amp: float = 2.0 * _amp
	while _row < _rows and done < max_cells:
		var fy: float = _min.y + _row % _size.y
		var fz: float = _min.z + _row / _size.y
		var base: int = _row * sx
		var yz2: float = fy * fy + fz * fz
		_row += 1
		if yz2 > outer2 or _row % _size.y == 1 or _row % _size.y == 0 or fz == _min.z or fz == _min.z + _size.z - 1:
			continue
		# Su questa riga il guscio del pianeta occupa uno o due tratti: il resto è vuoto o tutto pieno.
		var reach: int = floori(sqrt(outer2 - yz2))
		var hole: int = ceili(sqrt(inner2 - yz2)) if yz2 < inner2 else 0
		for side: int in 2:
			var from: int = -reach if side == 0 else maxi(hole, 0)
			var to: int = -hole if side == 0 else reach
			if hole == 0 and side == 1:
				break
			if hole == 0:
				to = reach
			from = maxi(from, _min.x + 1)
			to = mini(to, _min.x + x_last)
			done += maxi(to - from + 1, 0)
			if _phase == 0:
				for ix: int in range(from, to + 1):
					var fx: float = ix
					var d: float = sqrt(fx * fx + yz2)
					if d < low or (d - low) / double_amp <= height(Vector3(fx, fy, fz) / d):
						_grid[base + ix - _min.x] = 1
			else:
				for ix: int in range(from, to + 1):
					var index: int = base + ix - _min.x
					if _grid[index] == 0:
						continue
					var fx: float = ix
					var d: float = sqrt(fx * fx + yz2)
					var dir := Vector3(fx / d, fy / d, fz / d)
					if dir.dot(cap_dir) < _cap_cos:
						continue
					var first: bool = true
					var level: float = 0.0
					var plate: int = 0
					var r1: float = 0.0
					var r2: float = 0.0
					var centre := Vector3(fx, fy, fz)
					for f: int in 6:
						var near: int = index + _neighbours[f]
						# Sotto la quota più bassa è tutto pieno, anche dove la griglia non è stata riempita.
						if _grid[near] != 0:
							continue
						var other: Vector3 = centre + _face_normals[f]
						if other.length_squared() < inner2:
							continue
						if first:
							first = false
							count += 1
							level = clampf((d - low) / double_amp, 0.0, 1.0)
							var second_plate: int = 0
							var best: float = -2.0
							var second: float = -2.0
							for c: int in 20:
								var dot: float = dir.dot(centroids[c])
								if dot > best:
									second = best
									second_plate = plate
									best = dot
									plate = c
								elif dot > second:
									second = dot
									second_plate = c
							# Numeri "casuali" fissi per cella: la zona si può rifare senza che i cubetti cambino.
							var hash: int = (ix * 73856093) ^ (int(fy) * 19349663) ^ (int(fz) * 83492791) ^ (_noise.seed * 2654435761)
							r1 = float(hash & 0xFFFF) / 65535.0
							r2 = float((hash >> 16) & 0xFFFF) / 65535.0
							# Vicino al confine tra due regioni i cubetti si mescolano: il bordo è sfumato, non una linea.
							if float((hash >> 32) & 0xFF) / 255.0 < 0.5 * (1.0 - (best - second) / BORDER_BLEND):
								plate = second_plate
						var v: int = vertices.size()
						for k: int in 4:
							vertices.append((centre + _corners[f * 4 + k]) * _unit)
							normals.append(_face_normals[f])
							voxel_data.append(level)
							voxel_data.append(plate)
							voxel_data.append(r1)
							voxel_data.append(r2)
							centers.append(fx * _unit)
							centers.append(fy * _unit)
							centers.append(fz * _unit)
						indices.append(v)
						indices.append(v + 1)
						indices.append(v + 2)
						indices.append(v)
						indices.append(v + 2)
						indices.append(v + 3)
						faces += 1
	if _row >= _rows:
		_row = 0
		_phase += 1
		if _phase >= 2:
			_grid = PackedByteArray()
	return _phase >= 2


## Costruisce tutta la sfera in un colpo solo.
func build() -> void:
	begin()
	while not step(1 << 30):
		pass


## La mesh pronta da mostrare (vuota se non c'è niente).
func mesh() -> ArrayMesh:
	if _phase < 2:
		build()
	var result := ArrayMesh.new()
	if faces == 0:
		return result
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_CUSTOM0] = voxel_data
	arrays[Mesh.ARRAY_CUSTOM1] = centers
	arrays[Mesh.ARRAY_INDEX] = indices
	var format: int = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	result.custom_aabb = AABB(Vector3.ONE * -1.4, Vector3.ONE * 2.8)
	return result
