class_name TableBoard
extends RefCounted
## La plancia del gioco da tavolo sulla superficie di un pianeta: 19 caselle a esagono, con angoli (dove si fonda)
## e lati (dove passano i sentieri). Solo matematica: stesso seme, stessa plancia.

## GOLD (Giacimento) e VOID (Vuoto) esistono solo con le espansioni Navigatori e Pirati ed Esploratori.
## UNKNOWN (Settore inesplorato), LAIR (Covo), COLONY (Colonia aliena) e PLASMA (Banco di plasma: è Vuoto con un
## numero) esistono solo con Pirati ed Esploratori.
enum Terrain { WILD, PLAIN, FERTILE, CLAY, PEAK, WASTE, GOLD, VOID, UNKNOWN, LAIR, COLONY, PLASMA }

const RES_COUNT: int = 5
## Le cinque risorse: l'indice è lo stesso del terreno che le dà.
const RES_NAMES: Array[String] = ["Biomassa", "Fibre", "Nutrienti", "Argilla", "Metalli"]
const TERRAIN_NAMES: Array[String] = ["Selva", "Prateria", "Bassopiano", "Calanchi", "Vette", "Desolazione", "Giacimento", "Vuoto", "Settore inesplorato", "Covo", "Colonia aliena", "Banco di plasma"]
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
## Plancia grande per 5 e 6 giocatori (solo gioco base): 30 caselle in righe da 3, 4, 5, 6, 5, 4, 3, due Desolazioni,
## 28 numeri (2 e 12 due volte, gli altri tre volte), 11 approdi (5 generici e 6 di risorsa).
const BIG_CELLS: int = 30
const BIG_TERRAIN_MIX: Array[int] = [6, 6, 6, 5, 5, 2]
const BIG_TOKENS: Array[int] = [2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 6, 8, 8, 8, 9, 9, 9, 10, 10, 10, 11, 11, 11, 12, 12]
const BIG_HARBORS: int = 11
const BIG_KINDS: Array[int] = [ANY, ANY, ANY, ANY, ANY, 0, 1, 2, 3, 4, 0]
## Espansione Pirati ed Esploratori: la terra di casa cresce attorno a questa casella (centro-ovest) e ha da 9 a 11
## caselle; i suoi numeri, quelli dei settori scoperti (si pescano dal fondo) e quelli dei Banchi di plasma.
const HOME_CENTRE := Vector2i(-1, 0)
const HOME_TOKENS: Array[int] = [6, 8, 5, 9, 4, 10, 3, 11, 5, 9, 6]
const REVEAL_TOKENS: Array[int] = [2, 3, 3, 4, 4, 5, 5, 6, 8, 9, 9, 10, 10, 11, 11, 12, 4, 10]
const PLASMA_TOKENS: Array[int] = [4, 10, 3, 11, 5, 9]
## Banchi di plasma accanto alla terra di casa e nei settori inesplorati; Giacimenti, Covi e Colonie nascosti.
const HOME_BANKS: int = 2
const FAR_BANKS: int = 1
const FAR_GOLD: int = 2
const FAR_LAIRS: int = 2
const FAR_COLONIES: int = 3
const FAR_LAND_MIN: int = 5
const FAR_VOID_MAX: int = 2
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
## 0 = plancia classica, 1 = Navigatori, 3 = Pirati ed Esploratori.
var expansion: int = 0
## Vero se è la plancia grande da 30 caselle per 5 e 6 giocatori. Non è centrata sull'origine: chi disegna usa
## bounds() e centre().
var big: bool = false
## 1 = la casella è Vuoto (spazio aperto: niente terreno, niente numero). Nella plancia classica sono tutte 0.
var sea := PackedByteArray()
## -1 = Vuoto, 0 = terra principale, 1.. = Frammento (isola piccola). Nella plancia classica sono tutte 0.
var island := PackedInt32Array()
## Quanti Frammenti ci sono (0 nella plancia classica).
var islands: int = 0
## I lati tra la terra principale e il Vuoto (o il bordo), in giro: gli approdi dei Navigatori stanno qui.
var main_coast := PackedInt32Array()

## ---- Pirati ed Esploratori (tutto vuoto o a zero sulle altre plance) ----
## 1 = Settore inesplorato: la casella è coperta. Finché è coperta terrain è UNKNOWN, il numero è 0, non è né terra
## né Vuoto. Chi disegna usa shown_terrain() e non legge mai `nature`.
var hidden := PackedByteArray()
## Che cosa c'è davvero in ogni casella coperta (deciso alla nascita della plancia). Solo per le regole.
var nature := PackedInt32Array()
## 0 = terra di casa, Vuoto di mezzo o casella nota; 1 e 2 = le due regioni inesplorate (resta anche dopo la scoperta).
var region := PackedInt32Array()
## La casella del Consiglio, sulla terra di casa: lì si consegnano Plasma e Spezie (-1 = non c'è).
var council_hex: int = -1
## Il vantaggio che dà ogni Colonia aliena (-1 = la casella non è una Colonia; si legge solo se è scoperta).
var perk := PackedInt32Array()
## I numeri ancora da dare ai settori scoperti e ai Banchi di plasma scoperti (si pesca dal fondo).
var reveal_tokens := PackedInt32Array()
var plasma_tokens := PackedInt32Array()


## `mix` = caselle per terreno, `kinds` = i nove approdi, `drop` = numeri da togliere (uno per ogni Desolazione in più):
## li dà il sistema solare scelto (`TableSystem`); senza, è la plancia classica.
## `expansion_id` = 1 dà la plancia dei Navigatori (37 caselle con Vuoto, Frammenti e Giacimenti); 3 quella di
## Pirati ed Esploratori (37 caselle: terra di casa, Vuoto e Settori inesplorati), con `missions` missioni accese (0..3).
## `large` = vero dà la plancia grande per 5 e 6 giocatori (solo gioco base: con un'espansione non vale); allora
## `mix` somma a 30 e `kinds` sono undici (vedi make_big).
static func make(board_seed: int, mix: Array = TERRAIN_MIX, kinds: Array = [ANY, ANY, ANY, ANY, 0, 1, 2, 3, 4], drop: Array = [], expansion_id: int = 0, missions: int = 3, large: bool = false) -> TableBoard:
	var b := TableBoard.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = board_seed
	b.expansion = expansion_id
	b.big = large and expansion_id == 0
	if b.big:
		b.hexes = big_hexes()
	else:
		b.hexes = HexGrid.disk(SEA_RINGS if expansion_id == 1 or expansion_id == 3 else RINGS)
	b._build_graph()
	b.sea.resize(b.hexes.size())
	b.island.resize(b.hexes.size())
	b.hidden.resize(b.hexes.size())
	if expansion_id == 1:
		b._deal_navigatori(rng, mix, kinds.duplicate(), drop)
	elif expansion_id == 3:
		b._deal_esploratori(rng, mix, kinds.duplicate(), drop, clampi(missions, 0, 3))
	else:
		b._deal(rng, mix, kinds.duplicate(), drop)
	return b


## La plancia grande per 5 e 6 giocatori, con i valori classici se il sistema solare non ne dà altri.
static func make_big(board_seed: int, mix: Array = BIG_TERRAIN_MIX, kinds: Array = BIG_KINDS, drop: Array = []) -> TableBoard:
	return make(board_seed, mix, kinds, drop, 0, 3, true)


## Le 30 caselle della plancia grande: i tre anelli meno l'ultima casella a destra di ogni riga (3, 4, 5, 6, 5, 4, 3).
static func big_hexes() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for hex: Vector2i in HexGrid.disk(SEA_RINGS):
		if hex.x != mini(SEA_RINGS, SEA_RINGS - hex.y):
			out.append(hex)
	return out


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


## Il rettangolo che contiene tutti gli angoli della plancia, con il lato dell'esagono lungo 1 (serve a impaginare).
func bounds() -> Rect2:
	var box := Rect2(vertex_pos[0], Vector2.ZERO)
	for p: Vector2 in vertex_pos:
		box = box.expand(p)
	return box


## Il centro della plancia: l'origine per le plance classiche, spostato a sinistra per quella grande.
func centre() -> Vector2:
	return bounds().get_center() if big else Vector2.ZERO


## Vero se il lato tocca almeno una casella di terra: lì può passare una rotta.
func edge_land(edge: int) -> bool:
	for h: int in edge_hexes[edge]:
		if sea[h] == 0 and hidden[h] == 0:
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
		if sea[h] == 0 and hidden[h] == 0:
			return true
	return false


## Vero se dall'angolo parte almeno un lato che tocca il Vuoto: lì può nascere uno Spazioporto.
func vertex_coast(vertex: int) -> bool:
	for e: int in vertex_edges[vertex]:
		if edge_sea(e):
			return true
	return false


## Il terreno da disegnare: UNKNOWN per i Settori inesplorati, altrimenti quello vero.
func shown_terrain(hex: int) -> int:
	return Terrain.UNKNOWN if hidden[hex] == 1 else terrain[hex]


## Vero se la casella è terra scoperta dove si può costruire sugli angoli (comprese Covi e Colonie).
func is_land(hex: int) -> bool:
	return sea[hex] == 0 and hidden[hex] == 0


## La terra che l'angolo tocca: 0 = terra principale, 1.. = Frammento, -1 = solo Vuoto. (Un angolo non tocca mai due terre.)
func vertex_island(vertex: int) -> int:
	for h: int in vertex_hexes[vertex]:
		if sea[h] == 0 and hidden[h] == 0:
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
	var middle: Vector2 = centre()
	for e: int in edge_a.size():
		if uses[e] == 1:
			ring_edges.append(Vector2((edge_mid(e) - middle).angle(), e))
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
	var numbers: Array = BIG_TOKENS.duplicate() if big else TOKENS.duplicate()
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
	# Sulla plancia grande i numeri forti sono sei: se il caso non basta, si sistemano a mano.
	if big:
		_cool_down()
	# Gli approdi: nove sulla costa (undici sulla plancia grande), a distanza regolare.
	shuffle(kinds, rng)
	vertex_harbor.resize(vertex_pos.size())
	vertex_harbor.fill(-1)
	var harbor_count: int = BIG_HARBORS if big else HARBORS
	for i: int in harbor_count:
		var e: int = coast[(i * coast.size()) / harbor_count]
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
	_harbors_on_main(rng, kinds, main)


## Gli approdi: nove sulla costa della terra principale, a distanza regolare, mai due sullo stesso angolo.
func _harbors_on_main(rng: RandomNumberGenerator, kinds: Array, main: Array) -> void:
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


# ---------------- Pirati ed Esploratori ----------------

## La terra di casa a centro-ovest (nota da subito), una fascia di Vuoto attorno, e due regioni di Settori
## inesplorati (a nord-est e a sud-est, divise da un canale di Vuoto). Ogni settore ha già la sua natura.
func _deal_esploratori(rng: RandomNumberGenerator, mix: Array, kinds: Array, drop: Array, missions: int) -> void:
	var count: int = hexes.size()
	terrain.resize(count)
	terrain.fill(Terrain.VOID)
	token.resize(count)
	token.fill(0)
	island.fill(-1)
	nature.resize(count)
	nature.fill(Terrain.VOID)
	region.resize(count)
	perk.resize(count)
	perk.fill(-1)
	# La terra di casa: la casella centrale, le sei attorno e da 2 a 4 caselle più a ovest.
	var home: Array = []
	var more: Array = []
	for h: int in count:
		var d: int = HexGrid.distance(hexes[h], HOME_CENTRE)
		if d <= 1:
			home.append(h)
		elif d == 2 and 2 * hexes[h].x + hexes[h].y <= -3:
			more.append(h)
	shuffle(more, rng)
	var extra: int = rng.randi_range(2, 4)
	for i: int in mini(extra, more.size()):
		home.append(int(more[i]))
	home.sort()
	for h: int in home:
		island[h] = 0
	# I Settori inesplorati: tutto ciò che non tocca la terra di casa e non sta sulla riga centrale.
	var far: Array = [[], []]
	for h: int in count:
		if island[h] == 0 or hexes[h].y == 0:
			continue
		var near_home: bool = false
		for n: int in hex_neighbors[h]:
			near_home = near_home or island[n] == 0
		if near_home:
			continue
		region[h] = 1 if hexes[h].y < 0 else 2
		hidden[h] = 1
		terrain[h] = Terrain.UNKNOWN
		(far[region[h] - 1] as Array).append(h)
	for h: int in count:
		sea[h] = 1 if island[h] < 0 and hidden[h] == 0 else 0
	# I terreni di casa: nelle proporzioni del sistema, ma con tutte e cinque le risorse.
	var lands: Array = _scaled_mix(mix, home.size())
	for t: int in RES_COUNT:
		if lands.has(t):
			continue
		var most: int = 0
		for u: int in RES_COUNT:
			if lands.count(u) > lands.count(most):
				most = u
		lands[lands.find(most)] = t
	shuffle(lands, rng)
	for i: int in home.size():
		terrain[int(home[i])] = int(lands[i])
	var numbers: Array = HOME_TOKENS.slice(0, home.size())
	var spare: int = 0
	for gone: Variant in drop:
		if numbers.has(int(gone)):
			numbers.erase(int(gone))
			numbers.append(EXTRA_TOKENS[spare % EXTRA_TOKENS.size()])
			spare += 1
	for attempt: int in 200:
		shuffle(numbers, rng)
		for i: int in home.size():
			token[int(home[i])] = int(numbers[i])
		if not _hot_neighbors():
			break
	_cool_down()
	# Il Consiglio: la casella di casa che tocca più Vuoto (a pari merito la prima).
	var best_void: int = -1
	for h: int in home:
		var around: int = 0
		for n: int in hex_neighbors[h]:
			around += 1 if sea[n] == 1 else 0
		if around > best_void:
			best_void = around
			council_hex = h
	# I Banchi di plasma accanto a casa (solo con la missione Plasma): i più lontani dal Consiglio, mai attaccati a lui.
	var banks: Array = PLASMA_TOKENS.duplicate()
	shuffle(banks, rng)
	for n: Variant in banks:
		plasma_tokens.append(int(n))
	if missions >= 2:
		var spots: Array = []
		for h: int in count:
			if sea[h] == 0 or hex_neighbors[h].has(council_hex):
				continue
			for n: int in hex_neighbors[h]:
				if island[n] == 0:
					spots.append(h)
					break
		shuffle(spots, rng)
		var council: Vector2i = hexes[council_hex]
		spots.sort_custom(func(a: int, c: int) -> bool:
			var da: int = HexGrid.distance(hexes[a], council)
			var dc: int = HexGrid.distance(hexes[c], council)
			return da > dc or (da == dc and a < c))
		for i: int in mini(HOME_BANKS, spots.size()):
			terrain[int(spots[i])] = Terrain.PLASMA
			token[int(spots[i])] = _pop(plasma_tokens, 5)
	# La natura dei settori: si distribuisce a turno tra le due regioni, così ognuna ha la sua parte.
	for k: int in 2:
		shuffle(far[k], rng)
	var cells: Array = []
	for i: int in maxi((far[0] as Array).size(), (far[1] as Array).size()):
		for k: int in 2:
			if i < (far[k] as Array).size():
				cells.append((far[k] as Array)[i])
	var special: Array = []
	for i: int in FAR_GOLD:
		special.append(Terrain.GOLD)
	if missions >= 1:
		for i: int in FAR_LAIRS:
			special.append(Terrain.LAIR)
	if missions >= 3:
		for i: int in FAR_COLONIES:
			special.append(Terrain.COLONY)
	if missions >= 2:
		for i: int in FAR_BANKS:
			special.append(Terrain.PLASMA)
	var kinds_of_land: Array = [0, 1, 2, 3, 4]
	shuffle(kinds_of_land, rng)
	var perks: Array = [0, 1, 2]
	shuffle(perks, rng)
	var voids: int = clampi(cells.size() - special.size() - FAR_LAND_MIN, 0, FAR_VOID_MAX)
	var land_index: int = 0
	var colony_index: int = 0
	for i: int in cells.size():
		var h: int = int(cells[i])
		if i < special.size():
			nature[h] = int(special[i])
			if nature[h] == Terrain.COLONY:
				perk[h] = int(perks[colony_index % 3])
				colony_index += 1
		elif i < special.size() + voids:
			nature[h] = Terrain.VOID
		else:
			nature[h] = int(kinds_of_land[land_index % RES_COUNT])
			land_index += 1
	var stack: Array = REVEAL_TOKENS.duplicate()
	shuffle(stack, rng)
	for n: Variant in stack:
		reveal_tokens.append(int(n))
	_harbors_on_main(rng, kinds, home)


## Scopre un Settore inesplorato: la casella prende il suo terreno vero e, se produce, un numero dal mucchio.
## Restituisce il terreno (se era già scoperta, quello che ha).
func reveal(hex: int) -> int:
	if hidden[hex] == 0:
		return terrain[hex]
	hidden[hex] = 0
	var t: int = nature[hex]
	terrain[hex] = t
	if t == Terrain.VOID or t == Terrain.PLASMA:
		sea[hex] = 1
		island[hex] = -1
		if t == Terrain.PLASMA:
			token[hex] = _pop(plasma_tokens, 9)
	else:
		sea[hex] = 0
		island[hex] = region[hex]
		if t < RES_COUNT or t == Terrain.GOLD:
			token[hex] = draw_token(hex)
	return t


## Il prossimo numero del mucchio per una casella appena scoperta: il primo dal fondo che non mette un 6 o un 8
## accanto a un altro (se non ce n'è, il primo e basta).
func draw_token(hex: int) -> int:
	if reveal_tokens.is_empty():
		return EXTRA_TOKENS[hex % EXTRA_TOKENS.size()]
	var pick: int = reveal_tokens.size() - 1
	for i: int in range(reveal_tokens.size() - 1, -1, -1):
		var n: int = reveal_tokens[i]
		if (n != 6 and n != 8) or not _hot_near(hex, -1):
			pick = i
			break
	var out: int = reveal_tokens[pick]
	reveal_tokens.remove_at(pick)
	return out


func _pop(stack: PackedInt32Array, fallback: int) -> int:
	if stack.is_empty():
		return fallback
	var out: int = stack[stack.size() - 1]
	stack.remove_at(stack.size() - 1)
	return out
