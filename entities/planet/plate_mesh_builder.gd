class_name PlateMeshBuilder
extends RefCounted
## Fornisce le 20 mesh delle placche, una per faccia dell'icosaedro.
## Quelle definitive vengono da Blender (tools/blender/build_plates.py -> assets/models/planet_plates.glb):
## oggetti "Plate_00" ... "Plate_19", origine al centro del pianeta, raggio esterno circa 1, con rilievo.
## Se il file manca o è incompleto si usano le placche lisce costruite qui (graybox).

const MODEL_PATH: String = "res://assets/models/planet_plates.glb"

const SUBDIVISIONS: int = 4
const INNER_RADIUS: float = 0.84
## Restringe ogni placca verso il suo centro: lascia una fessura visibile tra le placche.
const GAP: float = 0.035

static var _cache: Array[ArrayMesh] = []


static func plate_name(index: int) -> String:
	return "Plate_%02d" % index


static func meshes() -> Array[ArrayMesh]:
	if _cache.is_empty():
		_cache = _load_model()
	if _cache.is_empty():
		for i: int in PlateTopology.PLATE_COUNT:
			_cache.append(_build(i))
	return _cache


## Vero se le placche in uso vengono dal modello di Blender.
static func uses_model() -> bool:
	return not _load_model().is_empty()


static func _load_model() -> Array[ArrayMesh]:
	var found: Array[ArrayMesh] = []
	if not ResourceLoader.exists(MODEL_PATH):
		return found
	var scene: PackedScene = load(MODEL_PATH)
	var root: Node = scene.instantiate()
	for i: int in PlateTopology.PLATE_COUNT:
		var node := root.find_child(plate_name(i), true, false) as MeshInstance3D
		if node == null or not node.mesh is ArrayMesh:
			found.clear()
			break
		found.append(node.mesh as ArrayMesh)
	root.free()
	return found


static func _build(index: int) -> ArrayMesh:
	var verts: PackedVector3Array = PlateTopology.vertices()
	var face: Vector3i = PlateTopology.FACES[index]
	var a: Vector3 = verts[face.x]
	var b: Vector3 = verts[face.y]
	var c: Vector3 = verts[face.z]
	var center: Vector3 = (a + b + c) / 3.0
	a = a.lerp(center, GAP)
	b = b.lerp(center, GAP)
	c = c.lerp(center, GAP)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = SUBDIVISIONS
	# Griglia di punti sulla faccia, proiettati sulla sfera.
	var grid: Array[PackedVector3Array] = []
	for i: int in n + 1:
		var row := PackedVector3Array()
		for j: int in n + 1 - i:
			var p: Vector3 = a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n)
			row.append(p.normalized())
		grid.append(row)
	# Superficie esterna e interna.
	for i: int in n:
		for j: int in n - i:
			_tri(st, grid[i][j], grid[i + 1][j], grid[i][j + 1], true)
			if j < n - i - 1:
				_tri(st, grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1], true)
	for i: int in n:
		for j: int in n - i:
			_tri_flat(st, grid[i][j] * INNER_RADIUS, grid[i][j + 1] * INNER_RADIUS, grid[i + 1][j] * INNER_RADIUS)
			if j < n - i - 1:
				_tri_flat(st, grid[i + 1][j] * INNER_RADIUS, grid[i][j + 1] * INNER_RADIUS, grid[i + 1][j + 1] * INNER_RADIUS)
	# Pareti laterali lungo i tre bordi.
	var edges: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for k: int in n + 1:
		edges[0].append(grid[k][0])          # da a verso b
		edges[1].append(grid[n - k][k])      # da b verso c
		edges[2].append(grid[0][n - k])      # da c verso a
	for edge: PackedVector3Array in edges:
		for k: int in n:
			var o0: Vector3 = edge[k]
			var o1: Vector3 = edge[k + 1]
			_tri_flat(st, o0, o0 * INNER_RADIUS, o1)
			_tri_flat(st, o1, o0 * INNER_RADIUS, o1 * INNER_RADIUS)
	return st.commit()


## Triangolo della superficie esterna: normale liscia (direzione dal centro).
static func _tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, smooth: bool) -> void:
	# Godot considera frontali i triangoli in senso orario: si inverte l'ordine.
	for p: Vector3 in [p0, p2, p1]:
		st.set_normal(p.normalized() if smooth else (p1 - p0).cross(p2 - p0).normalized())
		st.add_vertex(p)


## Triangolo con normale piatta, orientata dal verso dei vertici.
static func _tri_flat(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3) -> void:
	var normal: Vector3 = (p1 - p0).cross(p2 - p0).normalized()
	for p: Vector3 in [p0, p2, p1]:
		st.set_normal(normal)
		st.add_vertex(p)
