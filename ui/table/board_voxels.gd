class_name BoardVoxels
extends SubViewport
## Le caselle della plancia in cubetti, in 3D: ogni terreno ha il suo rilievo (selve con alberi, vette innevate,
## calanchi a gradoni, dune). Solo grafica: legge la plancia e lo stato che gli passa TableView.
## Una camera ortografica inclinata guarda il piano: così un punto della plancia finisce sullo schermo con una
## trasformazione lineare (TableView._point) e pedine, rotte e tocchi restano disegnati in 2D sopra.

## Inclinazione della camera sul piano (gradi dall'orizzontale).
const TILT_DEG: float = 52.0
## Quota del piano su cui stanno pedine e rotte (in lati di esagono).
const TOP: float = 0.3
## Lato di un cubetto.
const VOXEL: float = 0.115
const SHADER: Shader = preload("res://shaders/board_voxel.gdshader")

var _camera: Camera3D
var _holder: Node3D
var _tiles: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _built_for: TableBoard
var _shown: PackedInt32Array = PackedInt32Array()


static func squash() -> float:
	return sin(deg_to_rad(TILT_DEG))


static func lift() -> float:
	return cos(deg_to_rad(TILT_DEG))


func _init() -> void:
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.rotation_degrees = Vector3(-TILT_DEG, 0, 0)
	_camera.near = 0.1
	_camera.far = 200.0
	add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -50, 0)
	sun.light_energy = 1.5
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.8)
	env.ambient_light_energy = 0.45
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_holder = Node3D.new()
	add_child(_holder)


## Mette la camera in modo che il punto (x, 0, z) del piano finisca dove TableView disegna (x, z).
func align(view_size: Vector2, pixel_scale: float, origin: Vector2, side: float) -> void:
	size = Vector2i(maxi(16, int(view_size.x * pixel_scale)), maxi(16, int(view_size.y * pixel_scale)))
	_camera.size = view_size.y / side
	var centre: Vector2 = view_size * 0.5
	var target := Vector3((centre.x - origin.x) / side, 0.0, (centre.y - origin.y) / (side * squash()))
	# La camera guarda verso -Z inclinata: sta indietro e in alto lungo la sua direzione.
	_camera.position = target + Vector3(0.0, squash(), lift()) * 60.0


## Costruisce (o ricostruisce) le caselle. `terrains` è il terreno mostrato di ogni casella.
func build(board: TableBoard, terrains: PackedInt32Array) -> void:
	if board == _built_for and terrains == _shown:
		return
	var rebuild_all: bool = board != _built_for or _tiles.size() != board.hexes.size()
	if rebuild_all:
		for tile: MeshInstance3D in _tiles:
			tile.queue_free()
		_tiles.clear()
		_materials.clear()
		for h: int in board.hexes.size():
			var tile := MeshInstance3D.new()
			var material := ShaderMaterial.new()
			material.shader = SHADER
			tile.material_override = material
			var c: Vector2 = board.hex_center(h)
			tile.position = Vector3(c.x, 0.0, c.y)
			_holder.add_child(tile)
			_tiles.append(tile)
			_materials.append(material)
	for h: int in board.hexes.size():
		var t: int = terrains[h]
		if rebuild_all or _shown.size() != terrains.size() or _shown[h] != t:
			# Il Vuoto e i Banchi di plasma restano spazio: niente cubetti.
			var empty: bool = t == TableBoard.Terrain.VOID or t == TableBoard.Terrain.PLASMA
			_tiles[h].mesh = null if empty else make_tile(t, h * 7919 + board.hexes[h].x * 131 + board.hexes[h].y * 17)
	_built_for = board
	_shown = terrains.duplicate()


## Ogni fotogramma: entrata delle caselle (grow 0..1), salto delle caselle uscite col dado, casella bloccata.
func animate(time: float, grow: PackedFloat32Array, hot: PackedInt32Array, dark: int, pick: PackedInt32Array) -> void:
	for h: int in _tiles.size():
		var g: float = grow[h] if h < grow.size() else 1.0
		var tile: MeshInstance3D = _tiles[h]
		tile.visible = g > 0.0
		var bounce: float = 0.0
		if hot.has(h):
			bounce = absf(sin(time * 7.0)) * 0.12
		var drop: float = (1.0 - g) * (1.0 - g) * 2.5
		tile.position.y = drop + bounce + sin(time * 0.9 + h * 1.7) * 0.012
		var s: float = 0.6 + 0.4 * g
		tile.scale = Vector3(s, s, s)
		var m: ShaderMaterial = _materials[h]
		m.set_shader_parameter(&"glow", 0.35 if hot.has(h) else (0.18 + 0.12 * sin(time * 5.0) if pick.has(h) else 0.0))
		m.set_shader_parameter(&"dim", 0.45 if h == dark else 0.0)
		m.set_shader_parameter(&"fade", g)


# ---------------- I cubetti ----------------

## La mesh di una casella: colonne di cubetti nel suo esagono (punta in alto, lato 1), con le facce visibili soltanto.
static func make_tile(terrain: int, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 2.2
	var cols: Dictionary[Vector2i, Array] = {}
	var reach: int = ceili(1.0 / VOXEL)
	for i: int in range(-reach, reach + 1):
		for j: int in range(-reach, reach + 1):
			var p := Vector2(i * VOXEL, j * VOXEL)
			if not _inside(p, 0.9):
				continue
			cols[Vector2i(i, j)] = _column(terrain, p, rng, noise)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for key: Vector2i in cols:
		var col: Array = cols[key]
		var p := Vector2(key.x * VOXEL, key.y * VOXEL)
		var h: float = col[0]
		var top: Color = col[1]
		var side: Color = col[2]
		_box(st, p, 0.0, h, top, side, cols, key)
		# Gli ornamenti sopra la colonna: chiome, cristalli, cupole.
		for extra: Array in col[3]:
			_cube(st, Vector3(p.x, float(extra[0]), p.y), VOXEL * float(extra[2]), extra[1])
	st.generate_normals()
	return st.commit()


static func _inside(p: Vector2, shrink: float) -> bool:
	# Esagono con la punta in alto e lato 1: |x| <= √3/2, e |x|·½ + |y|·√3/2 <= √3/2.
	var r: float = 0.8660254 * shrink
	return absf(p.x) <= r and absf(p.x) * 0.5 + absf(p.y) * 0.8660254 <= r


## [quota, colore sopra, colore dei fianchi, ornamenti [[quota, colore, grandezza]]].
static func _column(terrain: int, p: Vector2, rng: RandomNumberGenerator, noise: FastNoiseLite) -> Array:
	var d: float = clampf(p.length() / 0.9, 0.0, 1.0)
	var n: float = noise.get_noise_2d(p.x, p.y)
	var extras: Array = []
	var h: float = 0.22
	var top := Color("4f8f3a")
	var side := Color("5b3f27")
	match terrain:
		TableBoard.Terrain.WILD:
			h = 0.24 + n * 0.08
			top = Color("2f6b2a").lerp(Color("3f7f33"), rng.randf())
			if rng.randf() < 0.3 and d < 0.92:
				# Un albero: tronco e chioma.
				var trunk: float = h + VOXEL * 0.5
				extras.append([trunk, Color("5a3d22"), 0.5])
				var leaf := Color("2d7a33").lerp(Color("57a13f"), rng.randf())
				leaf.a = 0.5
				extras.append([trunk + VOXEL * 0.55, leaf, 1.0])
				if rng.randf() < 0.5:
					extras.append([trunk + VOXEL * 1.3, leaf, 0.7])
		TableBoard.Terrain.PLAIN:
			h = 0.21 + n * 0.02
			top = Color("c9b24a").lerp(Color("d9c25a"), rng.randf())
			side = Color("8a6a2e")
			if rng.randf() < 0.35:
				var stalk := Color("e8d36a")
				stalk.a = 0.6
				extras.append([h + VOXEL * 0.25, stalk, 0.45])
		TableBoard.Terrain.FERTILE:
			h = 0.22 + (n * 0.5 + 0.5) * 0.14
			top = Color("6fbf4a").lerp(Color("88cf55"), rng.randf() * 0.6)
			if n < -0.45:
				h = 0.19
				top = Color("3f8fd0")
			elif rng.randf() < 0.05:
				extras.append([h + VOXEL * 0.3, Color("f2f2e8"), 0.55])
		TableBoard.Terrain.CLAY:
			h = 0.2 + floorf((1.0 - d) * 3.6 + n * 0.8) * 0.085
			top = Color("c46a3a") if int(h / 0.075) % 2 == 0 else Color("b5552f")
			side = Color("8e3f22")
		TableBoard.Terrain.PEAK:
			h = 0.22 + pow(1.0 - d, 1.3) * 1.05 + n * 0.12
			top = Color("7b8088").lerp(Color("9098a2"), rng.randf())
			side = Color("5c6068")
			if h > 0.85:
				top = Color("ecf2f6")
			elif rng.randf() < 0.08:
				top = Color("9fc3e0")
		TableBoard.Terrain.WASTE:
			h = 0.19 + (sin(p.x * 9.0 + p.y * 4.0 + n * 3.0) * 0.5 + 0.5) * 0.1
			top = Color("d8c08a").lerp(Color("e6d29e"), rng.randf())
			side = Color("a88c5a")
			if rng.randf() < 0.04:
				extras.append([h + VOXEL * 0.3, Color("8a7a66"), 0.6])
		TableBoard.Terrain.GOLD:
			h = 0.24 + (n * 0.5 + 0.5) * 0.12
			top = Color("4a4038")
			side = Color("3a322c")
			if rng.randf() < 0.22:
				var nugget := Color("f2c21a")
				nugget.a = 0.8
				extras.append([h + VOXEL * 0.3, nugget, 0.6])
		TableBoard.Terrain.UNKNOWN:
			h = 0.2 + (n * 0.5 + 0.5) * 0.04
			top = Color("2a3346").lerp(Color("3a4660"), rng.randf())
			side = Color("1c2230")
			if rng.randf() < 0.05:
				var glitch := Color("6bc5ff")
				glitch.a = 0.3
				extras.append([h + VOXEL * (0.6 + rng.randf()), glitch, 0.4])
		TableBoard.Terrain.LAIR:
			h = 0.2 + maxf(0.0, n) * 0.25
			top = Color("3a1f4a")
			side = Color("2a1536")
			if rng.randf() < 0.07:
				extras.append([h + VOXEL * 0.4, Color("ff4a5a"), 0.5])
		TableBoard.Terrain.COLONY:
			h = 0.22
			top = Color("2b8f8a")
			side = Color("1d6460")
			if d < 0.45:
				h += (0.45 - d) * 0.5
				top = Color("dff6f2")
		_:
			h = 0.2
			top = Color("1a2a40")
			side = Color("101a2a")
	h = maxf(VOXEL, snappedf(h, VOXEL * 0.5))
	return [h, top, side, extras]


## Una colonna da y0 a y1: sopra sempre, i fianchi solo dove la colonna vicina è più bassa.
static func _box(st: SurfaceTool, p: Vector2, y0: float, y1: float, top: Color, side: Color, cols: Dictionary, key: Vector2i) -> void:
	var half: float = VOXEL * 0.5
	var x0: float = p.x - half
	var x1: float = p.x + half
	var z0: float = p.y - half
	var z1: float = p.y + half
	_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), top)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for dir: Vector2i in dirs:
		var other: float = y0
		if cols.has(key + dir):
			other = maxf(y0, float(cols[key + dir][0]))
		if other >= y1:
			continue
		var low: float = other
		var shade: Color = side.lerp(top, 0.25)
		match dir:
			Vector2i(1, 0):
				_quad(st, Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, low, z0), Vector3(x1, low, z1), shade)
			Vector2i(-1, 0):
				_quad(st, Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, low, z1), Vector3(x0, low, z0), shade)
			Vector2i(0, 1):
				_quad(st, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, low, z1), Vector3(x0, low, z1), shade)
			Vector2i(0, -1):
				_quad(st, Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, low, z0), Vector3(x1, low, z0), shade)


## Un cubetto intero (gli ornamenti). Il colore con alfa < 1 dice allo shader che oscilla al vento.
static func _cube(st: SurfaceTool, c: Vector3, s: float, color: Color) -> void:
	var h: float = s * 0.5
	var a := Vector3(c.x - h, c.y - h, c.z - h)
	var b := Vector3(c.x + h, c.y + h, c.z + h)
	var top: Color = color
	var flank: Color = Color(color.r * 0.8, color.g * 0.8, color.b * 0.8, color.a)
	_quad(st, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), top)
	_quad(st, Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), flank)
	_quad(st, Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z), flank)
	_quad(st, Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), flank)
	_quad(st, Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), flank)


## Un quadrato con i vertici in senso orario visto da fuori (le facce davanti di Godot).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)
