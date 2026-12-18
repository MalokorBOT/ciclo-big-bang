class_name VoxelPlanetBuilder
extends RefCounted
## Costruisce un pianeta di cubetti dal seme: solo dati (un buffer per MultiMesh), niente nodi.
##
## Il rilievo è rumore sulla sfera, da 0 (fondo dei bacini) a 1 (cime). Ogni cubetto ha:
## - livello 0..1 (la sua quota), usato dallo shader per mari, ghiacci e lava;
## - regione 0..19 (la placca della simulazione a cui appartiene);
## - tipo: 0 terreno, 1 acqua (visibile solo quando il mare arriva alla sua quota).
## Lo stato cambia nello shader: il buffer si costruisce una volta sola.

## Metà dell'escursione del rilievo, in frazione del raggio.
const RELIEF: float = 0.11
## Quota massima raggiunta dal mare quando l'acqua della regione vale 1.
const SEA_SCALE: float = 0.62
const FLOATS_PER_VOXEL: int = 20
## Larghezza della fascia in cui due regioni vicine si mescolano (differenza di coseno, sfera unitaria).
const BORDER_BLEND: float = 0.07

var radius_voxels: int = 8
var voxel_size: float = 0.1
## Differenza di livello tra due strati di cubetti.
var level_step: float = 0.2
var count: int = 0
var buffer: PackedFloat32Array = PackedFloat32Array()

var _noise: FastNoiseLite
var _amp: float = 1.0
var _unit: float = 0.1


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


## Quota del terreno in una direzione, 0..1.
func height(dir: Vector3) -> float:
	return clampf(0.5 + _noise.get_noise_3dv(dir) * 0.8, 0.0, 1.0)


## Raggio locale (pianeta di raggio circa 1) di un punto a una certa quota.
func radius_at_level(level: float) -> float:
	return (radius_voxels - _amp + level * 2.0 * _amp) * _unit


func build() -> void:
	var r0: float = radius_voxels
	var half: int = ceili(r0 + _amp) + 1
	var n: int = 2 * half + 1
	var grid := PackedByteArray()
	grid.resize(n * n * n)
	var low: float = r0 - _amp
	var cells := PackedInt32Array()
	var levels := PackedFloat32Array()
	# Primo passaggio: ogni cella è piena (1), acqua possibile (2) o vuota (0).
	for z: int in n:
		var fz: float = z - half
		for y: int in n:
			var fy: float = y - half
			var row: int = (z * n + y) * n
			for x: int in n:
				var fx: float = x - half
				var d: float = sqrt(fx * fx + fy * fy + fz * fz)
				if d < low - 1.0:
					grid[row + x] = 1
					continue
				if d > r0 + _amp + 0.5:
					continue
				var level: float = (d - low) / (2.0 * _amp)
				var h: float = height(Vector3(fx, fy, fz) / maxf(d, 0.001))
				if level <= h:
					grid[row + x] = 1
				elif level <= SEA_SCALE:
					grid[row + x] = 2
				else:
					continue
				cells.append(row + x)
				levels.append(level)
	# Secondo passaggio: restano solo i cubetti che si possono vedere.
	var centroids: PackedVector3Array = PlateTopology.centroids()
	var rng := RandomNumberGenerator.new()
	rng.seed = _noise.seed * 7919 + radius_voxels
	buffer.resize(cells.size() * FLOATS_PER_VOXEL)
	var o: int = 0
	var nn: int = n * n
	for k: int in cells.size():
		var index: int = cells[k]
		var kind: int = grid[index]
		if kind == 1 and grid[index + 1] == 1 and grid[index - 1] == 1 and grid[index + n] == 1 \
				and grid[index - n] == 1 and grid[index + nn] == 1 and grid[index - nn] == 1:
			continue
		var x: int = index % n
		var y: int = (index / n) % n
		var z: int = index / nn
		var p := Vector3(x - half, y - half, z - half)
		var dir: Vector3 = p.normalized()
		var plate: int = 0
		var other: int = 0
		var best: float = -2.0
		var second: float = -2.0
		for c: int in 20:
			var dot: float = dir.dot(centroids[c])
			if dot > best:
				second = best
				other = plate
				best = dot
				plate = c
			elif dot > second:
				second = dot
				other = c
		# Vicino al confine tra due regioni i cubetti si mescolano: il bordo è sfumato, non una linea.
		if rng.randf() < 0.5 * (1.0 - (best - second) / BORDER_BLEND):
			plate = other
		buffer[o] = _unit
		buffer[o + 3] = p.x * _unit
		buffer[o + 5] = _unit
		buffer[o + 7] = p.y * _unit
		buffer[o + 10] = _unit
		buffer[o + 11] = p.z * _unit
		buffer[o + 12] = dir.x * 0.5 + 0.5
		buffer[o + 13] = dir.y * 0.5 + 0.5
		buffer[o + 14] = dir.z * 0.5 + 0.5
		buffer[o + 15] = clampf(levels[k], 0.0, 1.0)
		buffer[o + 16] = plate
		buffer[o + 17] = rng.randf()
		buffer[o + 18] = kind - 1
		buffer[o + 19] = rng.randf()
		o += FLOATS_PER_VOXEL
	buffer.resize(o)
	count = o / FLOATS_PER_VOXEL


func multimesh() -> MultiMesh:
	if count == 0:
		build()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	mm.mesh = cube
	mm.instance_count = count
	mm.buffer = buffer
	mm.custom_aabb = AABB(Vector3.ONE * -1.4, Vector3.ONE * 2.8)
	return mm


# ---------------- Zona fine sotto la camera ----------------
# Solo la calotta che si sta guardando, con cubetti molto più piccoli. Si costruisce a pezzi,
# un po' per fotogramma, così il gioco non si ferma.

var patch_buffer: PackedFloat32Array = PackedFloat32Array()
var patch_count: int = 0
var patch_dir: Vector3 = Vector3.UP

var _p_min: Vector3i
var _p_size: Vector3i
var _p_index: int = 0
var _p_total: int = 0
var _p_cos: float = 0.9
var _p_out: int = 0
var _p_data: PackedFloat32Array = PackedFloat32Array()


func patch_begin(dir: Vector3, cap_angle: float) -> void:
	patch_dir = dir.normalized()
	_p_cos = cos(cap_angle)
	var outer: float = radius_voxels + _amp
	var lo := Vector3i.ZERO
	var hi := Vector3i.ZERO
	for axis: int in 3:
		var along: float = absf(patch_dir[axis])
		var extent: float = outer * sin(cap_angle) * sqrt(maxf(0.0, 1.0 - along * along)) \
			+ (_amp + 1.0 + outer * (1.0 - _p_cos)) * along + 2.0
		lo[axis] = floori(patch_dir[axis] * radius_voxels - extent)
		hi[axis] = ceili(patch_dir[axis] * radius_voxels + extent)
	_p_min = lo
	_p_size = hi - lo + Vector3i.ONE
	_p_total = _p_size.x * _p_size.y * _p_size.z
	_p_index = 0
	_p_out = 0
	_p_data.resize(0)


func patch_progress() -> float:
	return float(_p_index) / maxi(_p_total, 1)


## Lavora su al massimo max_cells celle. Restituisce vero quando la zona è pronta (patch_buffer, patch_count).
func patch_step(max_cells: int) -> bool:
	var low: float = radius_voxels - _amp
	var d_min: float = (low - 3.0) * (low - 3.0)
	var d_max: float = (radius_voxels + _amp + 0.5) * (radius_voxels + _amp + 0.5)
	var centroids: PackedVector3Array = PlateTopology.centroids()
	var sx: int = _p_size.x
	var sxy: int = _p_size.x * _p_size.y
	var end: int = mini(_p_index + max_cells, _p_total)
	var layers: float = 2.6 * level_step
	var i: int = _p_index
	while i < end:
		var fx: float = _p_min.x + i % sx
		var fy: float = _p_min.y + (i / sx) % _p_size.y
		var fz: float = _p_min.z + i / sxy
		i += 1
		var d2: float = fx * fx + fy * fy + fz * fz
		if d2 < d_min or d2 > d_max:
			continue
		var d: float = sqrt(d2)
		var dir := Vector3(fx / d, fy / d, fz / d)
		if dir.dot(patch_dir) < _p_cos:
			continue
		var level: float = (d - low) / (2.0 * _amp)
		var h: float = height(dir)
		var kind: float = 0.0
		if level <= h:
			if level < h - layers:
				continue
		elif level <= SEA_SCALE:
			kind = 1.0
		else:
			continue
		var plate: int = 0
		var other: int = 0
		var best: float = -2.0
		var second: float = -2.0
		for c: int in 20:
			var dot: float = dir.dot(centroids[c])
			if dot > best:
				second = best
				other = plate
				best = dot
				plate = c
			elif dot > second:
				second = dot
				other = c
		# Numeri "casuali" fissi per cella: la zona si può ricostruire senza che i cubetti cambino.
		var hash: int = (int(fx) * 73856093) ^ (int(fy) * 19349663) ^ (int(fz) * 83492791)
		var r1: float = float(hash & 0xFFFF) / 65535.0
		var r2: float = float((hash >> 16) & 0xFFFF) / 65535.0
		var r3: float = float((hash >> 32) & 0xFF) / 255.0
		if r3 < 0.5 * (1.0 - (best - second) / BORDER_BLEND):
			plate = other
		_p_data.append_array([
			_unit, 0.0, 0.0, fx * _unit, 0.0, _unit, 0.0, fy * _unit, 0.0, 0.0, _unit, fz * _unit,
			dir.x * 0.5 + 0.5, dir.y * 0.5 + 0.5, dir.z * 0.5 + 0.5, clampf(level, 0.0, 1.0),
			plate, r1, kind, r2])
	_p_index = end
	if _p_index < _p_total:
		return false
	patch_buffer = _p_data
	patch_count = _p_data.size() / FLOATS_PER_VOXEL
	return true


func patch_multimesh() -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	mm.mesh = cube
	mm.instance_count = patch_count
	if patch_count > 0:
		mm.buffer = patch_buffer
	mm.custom_aabb = AABB(Vector3.ONE * -1.4, Vector3.ONE * 2.8)
	return mm
