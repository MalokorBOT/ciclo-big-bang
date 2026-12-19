class_name TableBoard
extends RefCounted
## La plancia del gioco da tavolo sulla superficie di un pianeta: 19 caselle a esagono, con angoli (dove si fonda)
## e lati (dove passano i sentieri). Solo matematica: stesso seme, stessa plancia.

## GOLD (Giacimento) e VOID (Vuoto) esistono solo con l'espansione Navigatori.
enum Terrain { WILD, PLAIN, FERTILE, CLAY, PEAK, WASTE, GOLD, VOID }

const RES_COUNT: int = 5
## Le cinque risorse: l'indice è lo stesso del terreno che le dà.
const RES_NAMES: Array[String] = ["Biomassa", "Fibre", "Nutrienti", "Argilla", "Metalli"]
const TERRAIN_NAMES: Array[String] = ["Selva", "Prateria", "Bassopiano", "Calanchi", "Vette", "Desolazione", "Giacimento", "Vuoto"]
const TERRAIN_MIX: Array[int] = [4, 4, 4, 3, 3, 1]
const TOKENS: Array[int] = [2, 3, 3, 4, 4, 5, 5, 6, 6, 8, 8, 9, 9, 10, 10, 11, 11, 12]
const RINGS: int = 2
## Espansione Navigatori: plancia di 37 caselle (tre anelli), una terra principale e da 3 a 4 Frammenti nel Vuoto.
const SEA_RINGS: int = 3
const MAIN_MIN: int = 13
const MAIN_MAX: int = 15
const GOLD_CELLS: int = 2
## Numeri aggiunti, in quest'ordine, quando le caselle che producono sono più dei 18 numeri classici.
const EXTRA_TOKENS: Array[int] = [4, 10, 5, 9, 3, 11, 6, 8, 2, 12]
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
## Le caselle (1 o 2) che toccano ogni lato, i sei lati di ogni casella, le caselle vicine a ogni casella.
var edge_hexes: Array[PackedInt32Array] = []
var hex_edges: Array[PackedInt32Array] = []
var hex_neighbors: Array[PackedInt32Array] = []
## 0 = plancia classica, 1 = Navigatori.
var expansion: int = 0
## 1 = la casella è Vuoto (spazio aperto: niente terreno, niente numero). Nella plancia classica sono tutte 0.
var sea := PackedByteArray()
## -1 = Vuoto, 0 = terra principale, 1.. = Frammento (isola piccola). Nella plancia classica sono tutte 0.
var island := PackedInt32Array()
## Quanti Frammenti ci sono (0 nella plancia classica).
var islands: int = 0
## I lati tra la terra principale e il Vuoto (o il bordo), in giro: gli approdi dei Navigatori stanno qui.
var main_coast := PackedInt32Array()


## `mix` = caselle per terreno, `kinds` = i nove approdi, `drop` = numeri da togliere (uno per ogni Desolazione in più):
## li dà il sistema solare scelto (`TableSystem`); senza, è la plancia classica.
## `expansion_id` = 1 dà la plancia dei Navigatori (37 caselle con Vuoto, Frammenti e Giacimenti).
static func make(board_seed: int, mix: Array = TERRAIN_MIX, kinds: Array = [ANY, ANY, ANY, ANY, 0, 1, 2, 3, 4], drop: Array = [], expansion_id: int = 0) -> TableBoard:
	var b := TableBoard.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = board_seed
	b.expansion = expansion_id
	b.hexes = HexGrid.disk(SEA_RINGS if expansion_id == 1 else RINGS)
	b._build_graph()
	b.sea.resize(b.hexes.size())
	b.island.resize(b.hexes.size())
	if expansion_id == 1:
		b._deal_navigatori(rng, mix, kinds.duplicate(), drop)
	else:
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


## Vero se il lato tocca almeno una casella di terra: lì può passare una rotta.
func edge_land(edge: int) -> bool:
	for h: int in edge_hexes[edge]:
		if sea[h] == 0:
			return true
	return false


## Vero se il lato tocca il Vuoto: una casella di Vuoto, oppure il bordo della plancia (fuori è tutto Vuoto).
## Lì può stare una Navetta.
func edge_sea(edge: int) -> bool:
	if edge_hexes[edge].size() < 2:
		return true
	for h: int in edge_hexes[edge]:
		if sea[h] == 1:
			return true
	return false


## Vero se l'angolo tocca almeno una casella di terra: solo lì si fonda.
func vertex_land(vertex: int) -> bool:
	for h: int in vertex_hexes[vertex]:
		if sea[h] == 0:
			return true
	return false


## La terra che l'angolo tocca: 0 = terra principale, 1.. = Frammento, -1 = solo Vuoto. (Un angolo non tocca mai due terre.)
func vertex_island(vertex: int) -> int:
	for h: int in vertex_hexes[vertex]:
		if sea[h] == 0:
			return island[h]
	return -1


## Vero se la casella dà risorse quando esce il suo numero (una delle cinque, o a scelta se è un Giacimento).
func yields(hex: int) -> bool:
	return token[hex] > 0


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
		hex_edges.append(PackedInt32Array())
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
				edge_hexes.append(PackedInt32Array())
				vertex_neighbors[a].append(c)
				vertex_neighbors[c].append(a)
				vertex_edges[a].append(e)
				vertex_edges[c].append(e)
			var at: int = edges[ek]
			uses[at] += 1
			edge_hexes[at].append(h)
			hex_edges[h].append(at)
	var where: Dictionary[Vector2i, int] = {}
	for h: int in hexes.size():
		where[hexes[h]] = h
	for h: int in hexes.size():
		var near := PackedInt32Array()
		for d: Vector2i in HexGrid.DIRECTIONS:
			if where.has(hexes[h] + d):
				near.append(where[hexes[h] + d])
		hex_neighbors.append(near)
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


# ---------------- Navigatori ----------------

func _deal_navigatori(rng: RandomNumberGenerator, mix: Array, kinds: Array, drop: Array) -> void:
	var count: int = hexes.size()
	var done: bool = false
	for attempt: int in 400:
		if _layout(rng):
			done = true
			break
	if not done:
		_layout_fixed()
	for h: int in count:
		sea[h] = 1 if island[h] < 0 else 0
	# I terreni: 2 Giacimenti su due Frammenti diversi, 1 Desolazione sulla terra principale, il resto nelle
	# proporzioni del sistema scelto.
	terrain.resize(count)
	terrain.fill(Terrain.VOID)
	token.resize(count)
	token.fill(0)
	var by_island: Array = []
	for i: int in islands + 1:
		by_island.append([])
	for h: int in count:
		if island[h] >= 0:
			(by_island[island[h]] as Array).append(h)
	var small: Array = []
	for i: int in range(1, islands + 1):
		small.append(i)
	shuffle(small, rng)
	for k: int in GOLD_CELLS:
		var cells: Array = by_island[int(small[k % small.size()])]
		var open: Array = []
		for c: int in cells:
			if terrain[c] == Terrain.VOID:
				open.append(c)
		terrain[int(open[rng.randi_range(0, open.size() - 1)])] = Terrain.GOLD
	var main: Array = by_island[0]
	waste = int(main[rng.randi_range(0, main.size() - 1)])
	terrain[waste] = Terrain.WASTE
	var rest: Array = []
	for h: int in count:
		if island[h] >= 0 and terrain[h] == Terrain.VOID:
			rest.append(h)
	var lands: Array = _scaled_mix(mix, rest.size())
	shuffle(lands, rng)
	for i: int in rest.size():
		terrain[int(rest[i])] = int(lands[i])
	# I numeri: quelli classici (meno quelli tolti dal sistema), più gli aggiunti se le caselle sono di più.
	var numbers: Array = TOKENS.duplicate()
	for gone: Variant in drop:
		numbers.erase(int(gone))
	var producing: Array = []
	for h: int in count:
		if island[h] >= 0 and terrain[h] != Terrain.WASTE:
			producing.append(h)
	var extra: int = 0
	while numbers.size() < producing.size():
		numbers.append(EXTRA_TOKENS[extra % EXTRA_TOKENS.size()])
		extra += 1
	numbers.resize(producing.size())
	for attempt: int in 400:
		shuffle(numbers, rng)
		for i: int in producing.size():
			token[int(producing[i])] = int(numbers[i])
		if not _hot_neighbors():
			break
	_cool_down()
	# Gli approdi: nove sulla costa della terra principale, a distanza regolare, mai due sullo stesso angolo.
	var centre := Vector2.ZERO
	for c: int in main:
		centre += hex_center(c)
	centre /= float(main.size())
	var around: Array[Vector2] = []
	for e: int in edge_a.size():
		var on_main: bool = false
		for h: int in edge_hexes[e]:
			on_main = on_main or island[h] == 0
		if on_main and edge_sea(e):
			around.append(Vector2((edge_mid(e) - centre).angle(), e))
	around.sort_custom(func(a: Vector2, c: Vector2) -> bool: return a.x < c.x or (a.x == c.x and a.y < c.y))
	for item: Vector2 in around:
		main_coast.append(int(item.y))
	shuffle(kinds, rng)
	vertex_harbor.resize(vertex_pos.size())
	vertex_harbor.fill(-1)
	for i: int in HARBORS:
		var at: int = (i * main_coast.size()) / HARBORS
		for step: int in main_coast.size():
			var e: int = main_coast[(at + step) % main_coast.size()]
			if vertex_harbor[edge_a[e]] == -1 and vertex_harbor[edge_b[e]] == -1:
				harbor_edge.append(e)
				harbor_kind.append(int(kinds[i]))
				vertex_harbor[edge_a[e]] = int(kinds[i])
				vertex_harbor[edge_b[e]] = int(kinds[i])
				break


## Prova a disporre le terre: prima i Frammenti sul bordo (2 o 3 caselle, mai vicini tra loro), poi la terra
## principale che cresce dal centro senza toccarli. Falso se non ci sta: si riprova.
func _layout(rng: RandomNumberGenerator) -> bool:
	var count: int = hexes.size()
	island.fill(-1)
	islands = 0
	var blocked := PackedByteArray()
	blocked.resize(count)
	var rim: Array = []
	var centre: int = -1
	for h: int in count:
		var d: int = HexGrid.distance(hexes[h], Vector2i.ZERO)
		if d == SEA_RINGS:
			rim.append(h)
		elif d == 0:
			centre = h
	shuffle(rim, rng)
	var wanted: int = rng.randi_range(3, 4)
	for start: int in rim:
		if islands >= wanted:
			break
		if blocked[start] == 1:
			continue
		var size: int = rng.randi_range(2, 3)
		var cells: Array[int] = [start]
		while cells.size() < size:
			var options: Array[int] = []
			for c: int in cells:
				for n: int in hex_neighbors[c]:
					if blocked[n] == 0 and not cells.has(n) and not options.has(n) and HexGrid.distance(hexes[n], Vector2i.ZERO) >= SEA_RINGS - 1:
						options.append(n)
			if options.is_empty():
				break
			cells.append(options[rng.randi_range(0, options.size() - 1)])
		if cells.size() < 2:
			continue
		islands += 1
		for c: int in cells:
			island[c] = islands
		for c: int in cells:
			blocked[c] = 1
			for n: int in hex_neighbors[c]:
				blocked[n] = 1
	if islands < 3 or blocked[centre] == 1:
		return false
	var target: int = rng.randi_range(MAIN_MIN, MAIN_MAX)
	var main: Array[int] = [centre]
	island[centre] = 0
	while main.size() < target:
		var options: Array[int] = []
		var nearest: int = 99
		for c: int in main:
			for n: int in hex_neighbors[c]:
				if blocked[n] == 1 or island[n] == 0:
					continue
				var d: int = HexGrid.distance(hexes[n], Vector2i.ZERO)
				if d < nearest:
					nearest = d
					options.clear()
				if d == nearest and not options.has(n):
					options.append(n)
		if options.is_empty():
			break
		var pick: int = options[rng.randi_range(0, options.size() - 1)]
		main.append(pick)
		island[pick] = 0
	return main.size() >= MAIN_MIN


## Disposizione di riserva (non dovrebbe servire mai): centro e primi due anelli dove non toccano i tre Frammenti agli angoli.
func _layout_fixed() -> void:
	island.fill(-1)
	islands = 3
	var corners: Array[Vector2i] = [Vector2i(3, 0), Vector2i(-3, 3), Vector2i(0, -3)]
	var beside: Array[Vector2i] = [Vector2i(3, -1), Vector2i(-2, 3), Vector2i(-1, -2)]
	for h: int in hexes.size():
		for i: int in 3:
			if hexes[h] == corners[i] or hexes[h] == beside[i]:
				island[h] = i + 1
	for h: int in hexes.size():
		if island[h] != -1 or HexGrid.distance(hexes[h], Vector2i.ZERO) > 2:
			continue
		var free: bool = true
		for n: int in hex_neighbors[h]:
			free = free and island[n] <= 0
		if free:
			island[h] = 0


## Le caselle delle cinque risorse, nelle proporzioni di `mix`, per `total` caselle (resti più grandi per primi).
func _scaled_mix(mix: Array, total: int) -> Array:
	var sum: int = 0
	for t: int in RES_COUNT:
		sum += int(mix[t])
	var share := PackedInt32Array()
	var given: int = 0
	for t: int in RES_COUNT:
		share.append((int(mix[t]) * total) / sum)
		given += share[t]
	while given < total:
		var best: int = 0
		var best_left: int = -1
		for t: int in RES_COUNT:
			var left: int = int(mix[t]) * total - share[t] * sum
			if left > best_left:
				best_left = left
				best = t
		share[best] += 1
		given += 1
	var out: Array = []
	for t: int in RES_COUNT:
		for i: int in share[t]:
			out.append(t)
	return out


## Se dopo i rimescolamenti un 6 e un 8 sono ancora vicini, se ne scambia uno con un numero freddo che lì non dà noia.
func _cool_down() -> void:
	for round_index: int in 40:
		if not _hot_neighbors():
			return
		for a: int in hexes.size():
			if not _is_hot(a) or not _hot_near(a, -1):
				continue
			for c: int in hexes.size():
				if token[c] == 0 or _is_hot(c) or _hot_near(c, a):
					continue
				var keep: int = token[a]
				token[a] = token[c]
				token[c] = keep
				break
			break


func _is_hot(hex: int) -> bool:
	return token[hex] == 6 or token[hex] == 8


func _hot_near(hex: int, skip: int) -> bool:
	for n: int in hex_neighbors[hex]:
		if n != skip and _is_hot(n):
			return true
	return false
