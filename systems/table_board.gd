class_name TableBoard
extends RefCounted
## La plancia del gioco da tavolo sulla superficie di un pianeta: 19 caselle a esagono, con angoli (dove si fonda)
## e lati (dove passano i sentieri). Solo matematica: stesso seme, stessa plancia.

enum Terrain { WILD, PLAIN, FERTILE, CLAY, PEAK, WASTE }

const RES_COUNT: int = 5
## Le cinque risorse: l'indice è lo stesso del terreno che le dà.
const RES_NAMES: Array[String] = ["Biomassa", "Fibre", "Nutrienti", "Argilla", "Metalli"]
const TERRAIN_NAMES: Array[String] = ["Selva", "Prateria", "Bassopiano", "Calanchi", "Vette", "Desolazione"]
const TERRAIN_MIX: Array[int] = [4, 4, 4, 3, 3, 1]
const TOKENS: Array[int] = [2, 3, 3, 4, 4, 5, 5, 6, 6, 8, 8, 9, 9, 10, 10, 11, 11, 12]
const RINGS: int = 2
const HARBORS: int = 9
## Approdo generico (3 uguali per 1); gli altri valori sono la risorsa (2 per 1).
const ANY: int = 5

var hexes: Array[Vector2i] = []
var terrain := PackedInt32Array()
## Il numero della casella (0 = nessuno: la Desolazione).
var token := PackedInt32Array()
var waste: int = -1
## Posizione di ogni angolo, con il lato dell'esagono lungo 1.
var vertex_pos := PackedVector2Array()
var hex_vertices: Array[PackedInt32Array] = []
var vertex_hexes: Array[PackedInt32Array] = []
var vertex_neighbors: Array[PackedInt32Array] = []
var vertex_edges: Array[PackedInt32Array] = []
var edge_a := PackedInt32Array()
var edge_b := PackedInt32Array()
## I lati sulla costa, in giro attorno alla plancia.
var coast := PackedInt32Array()
var harbor_edge := PackedInt32Array()
var harbor_kind := PackedInt32Array()
## L'approdo di ogni angolo (-1 = nessuno).
var vertex_harbor := PackedInt32Array()


## `mix` = caselle per terreno, `kinds` = i nove approdi, `drop` = numeri da togliere (uno per ogni Desolazione in più):
## li dà il sistema solare scelto (`TableSystem`); senza, è la plancia classica.
static func make(board_seed: int, mix: Array = TERRAIN_MIX, kinds: Array = [ANY, ANY, ANY, ANY, 0, 1, 2, 3, 4], drop: Array = []) -> TableBoard:
	var b := TableBoard.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = board_seed
	b.hexes = HexGrid.disk(RINGS)
	b._build_graph()
	b._deal(rng, mix, kinds.duplicate(), drop)
	return b


## Quante combinazioni di due dadi danno quel numero (5 per il 6 e l'8, 1 per il 2 e il 12).
static func pips(number: int) -> int:
	return 0 if number <= 0 else 6 - absi(7 - number)


static func shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var keep: Variant = list[i]
		list[i] = list[j]
		list[j] = keep


func edge_other(edge: int, vertex: int) -> int:
	return edge_b[edge] if edge_a[edge] == vertex else edge_a[edge]


func edge_mid(edge: int) -> Vector2:
	return (vertex_pos[edge_a[edge]] + vertex_pos[edge_b[edge]]) * 0.5


func hex_center(hex: int) -> Vector2:
	return HexGrid.to_point(hexes[hex], 1.0)


func _build_graph() -> void:
	var seen: Dictionary[Vector2i, int] = {}
	var edges: Dictionary[Vector2i, int] = {}
	var uses := PackedInt32Array()
	for h: int in hexes.size():
		var ring := PackedInt32Array()
		for p: Vector2 in HexGrid.corners(HexGrid.to_point(hexes[h], 1.0), 1.0):
			var key := Vector2i(roundi(p.x * 100.0), roundi(p.y * 100.0))
			if not seen.has(key):
				seen[key] = vertex_pos.size()
				vertex_pos.append(p)
				vertex_hexes.append(PackedInt32Array())
				vertex_neighbors.append(PackedInt32Array())
				vertex_edges.append(PackedInt32Array())
			var v: int = seen[key]
			ring.append(v)
			vertex_hexes[v].append(h)
		hex_vertices.append(ring)
		for k: int in 6:
			var a: int = ring[k]
			var c: int = ring[(k + 1) % 6]
			var ek := Vector2i(mini(a, c), maxi(a, c))
			if not edges.has(ek):
				var e: int = edge_a.size()
				edges[ek] = e
				edge_a.append(ek.x)
				edge_b.append(ek.y)
				uses.append(0)
				vertex_neighbors[a].append(c)
				vertex_neighbors[c].append(a)
				vertex_edges[a].append(e)
				vertex_edges[c].append(e)
			var at: int = edges[ek]
			uses[at] += 1
	# La costa: i lati che toccano una sola casella, messi in giro per angolo.
	var ring_edges: Array[Vector2] = []
	for e: int in edge_a.size():
		if uses[e] == 1:
			ring_edges.append(Vector2(edge_mid(e).angle(), e))
	ring_edges.sort_custom(func(a: Vector2, c: Vector2) -> bool: return a.x < c.x)
	for item: Vector2 in ring_edges:
		coast.append(int(item.y))


func _deal(rng: RandomNumberGenerator, mix: Array, kinds: Array, drop: Array) -> void:
	var lands: Array = []
	for t: int in mix.size():
		for i: int in int(mix[t]):
			lands.append(t)
	shuffle(lands, rng)
	terrain.resize(hexes.size())
	token.resize(hexes.size())
	for h: int in hexes.size():
		terrain[h] = lands[h]
		if terrain[h] == Terrain.WASTE and waste < 0:
			waste = h
	# I numeri: si rimescola finché 6 e 8 (i più frequenti) non sono vicini tra loro.
	var numbers: Array = TOKENS.duplicate()
	for gone: Variant in drop:
		numbers.erase(int(gone))
	for attempt: int in 200:
		shuffle(numbers, rng)
		var k: int = 0
		for h: int in hexes.size():
			var empty: bool = terrain[h] == Terrain.WASTE
			token[h] = 0 if empty else int(numbers[k])
			if not empty:
				k += 1
		if not _hot_neighbors():
			break
	# Gli approdi: nove sulla costa, a distanza regolare.
	shuffle(kinds, rng)
	vertex_harbor.resize(vertex_pos.size())
	vertex_harbor.fill(-1)
	for i: int in HARBORS:
		var e: int = coast[(i * coast.size()) / HARBORS]
		harbor_edge.append(e)
		harbor_kind.append(int(kinds[i]))
		vertex_harbor[edge_a[e]] = int(kinds[i])
		vertex_harbor[edge_b[e]] = int(kinds[i])


func _hot_neighbors() -> bool:
	for a: int in hexes.size():
		if token[a] != 6 and token[a] != 8:
			continue
		for c: int in range(a + 1, hexes.size()):
			if (token[c] == 6 or token[c] == 8) and HexGrid.distance(hexes[a], hexes[c]) == 1:
				return true
	return false
