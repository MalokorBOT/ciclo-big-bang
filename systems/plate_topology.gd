class_name PlateTopology
extends RefCounted
## Geometria comune a simulazione e grafica: ogni pianeta ha 20 placche,
## una per faccia di un icosaedro. Qui: vertici, centri e placche confinanti.

const PLATE_COUNT: int = 20
const FACES: Array[Vector3i] = [
	Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
	Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
	Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
	Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
]

static var _vertices: PackedVector3Array = PackedVector3Array()
static var _centroids: PackedVector3Array = PackedVector3Array()
static var _neighbors: Array[PackedInt32Array] = []


static func vertices() -> PackedVector3Array:
	_ensure()
	return _vertices


## Centro di ogni placca come vettore unitario.
static func centroids() -> PackedVector3Array:
	_ensure()
	return _centroids


## Le 3 placche confinanti con quella data.
static func neighbors(plate: int) -> PackedInt32Array:
	_ensure()
	return _neighbors[plate]


static func latitude(plate: int) -> float:
	_ensure()
	return asin(clampf(_centroids[plate].y, -1.0, 1.0))


static func _ensure() -> void:
	if not _vertices.is_empty():
		return
	var t: float = (1.0 + sqrt(5.0)) / 2.0
	for v: Vector3 in [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]:
		_vertices.append(v.normalized())
	for f: Vector3i in FACES:
		_centroids.append(((_vertices[f.x] + _vertices[f.y] + _vertices[f.z]) / 3.0).normalized())
	for a: int in PLATE_COUNT:
		var list := PackedInt32Array()
		for b: int in PLATE_COUNT:
			if a != b and _shared_vertices(FACES[a], FACES[b]) == 2:
				list.append(b)
		_neighbors.append(list)


static func _shared_vertices(a: Vector3i, b: Vector3i) -> int:
	var count: int = 0
	for i: int in [a.x, a.y, a.z]:
		if i == b.x or i == b.y or i == b.z:
			count += 1
	return count
