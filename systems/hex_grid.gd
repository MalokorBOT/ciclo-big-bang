class_name HexGrid
extends RefCounted
## La plancia a esagoni della galassia, alla Catan: ogni sistema sta in una casella, e ogni casella dà una risorsa.
## Coordinate assiali (q, r), esagoni con la punta in alto. Solo matematica: stessi sistemi, stessa plancia.
## Le posizioni vere (anni luce, tempi di viaggio) restano quelle del Big Bang: la plancia è il tavolo da gioco.

const SQRT3: float = 1.7320508
const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
## Quanti anelli attorno al centro.
const RINGS: int = 4

## Lato dell'esagono, in unità di mappa.
var hex_size: float = 1.0
## La casella di ogni sistema, per indice.
var hex_of: Array[Vector2i] = []
## Il sistema di una casella (assente = casella vuota).
var system_at: Dictionary[Vector2i, int] = {}
## La risorsa di ogni sistema (CardData.Res).
var resource_of: PackedInt32Array = []
## Tutte le caselle del tavolo.
var cells: Array[Vector2i] = []


static func distance(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return (absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2


static func neighbors(hex: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in DIRECTIONS:
		out.append(hex + d)
	return out


## Il centro della casella, in unità di mappa.
static func to_point(hex: Vector2i, size: float) -> Vector2:
	return Vector2(size * SQRT3 * (hex.x + hex.y * 0.5), size * 1.5 * hex.y)


## La casella che contiene un punto.
static func from_point(p: Vector2, size: float) -> Vector2i:
	var q: float = (p.x * SQRT3 / 3.0 - p.y / 3.0) / size
	var r: float = p.y * 2.0 / 3.0 / size
	var s: float = -q - r
	var rq: int = roundi(q)
	var rr: int = roundi(r)
	var rs: int = roundi(s)
	var dq: float = absf(rq - q)
	var dr: float = absf(rr - r)
	var ds: float = absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(rq, rr)


## Tutte le caselle entro un certo numero di anelli dal centro.
static func disk(rings: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for q: int in range(-rings, rings + 1):
		for r: int in range(maxi(-rings, -q - rings), mini(rings, -q + rings) + 1):
			out.append(Vector2i(q, r))
	return out


## I sei vertici di una casella attorno al suo centro.
static func corners(center: Vector2, size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in 6:
		out.append(center + Vector2.from_angle(deg_to_rad(60.0 * k - 30.0)) * size)
	return out


## Che cosa dà un sistema: i resti stellari Dati, le stelle grandi Energia, le nane Biomassa o Materia
## secondo la polvere raccolta nel Big Bang (ghiaccio e carbonio contro silicio e metallo).
static func resource_for(s: StarSystemState) -> int:
	match s.star_kind:
		StarCatalog.Kind.WHITE_DWARF, StarCatalog.Kind.NEUTRON_STAR, StarCatalog.Kind.BLACK_HOLE:
			return CardData.Res.DATA
		StarCatalog.Kind.WHITE_STAR, StarCatalog.Kind.BLUE_GIANT, StarCatalog.Kind.RED_GIANT:
			return CardData.Res.ENERGY
	return CardData.Res.BIOMASS if softness(s) >= 0.0 else CardData.Res.MATTER


## Quanto ghiaccio e carbonio ha un sistema in più di silicio e metallo.
static func softness(s: StarSystemState) -> float:
	return s.matter[BigBangSim.Element.ICE] + s.matter[BigBangSim.Element.CARBON] - s.matter[BigBangSim.Element.SILICON] - s.matter[BigBangSim.Element.METAL]


func _init(systems: Array[StarSystemState]) -> void:
	var reach: float = 1.0
	for s: StarSystemState in systems:
		reach = maxf(reach, s.position.length())
	hex_size = reach / (RINGS * SQRT3) * 1.02
	hex_of.resize(systems.size())
	resource_of.resize(systems.size())
	for s: StarSystemState in systems:
		var hex: Vector2i = _free_near(s.position)
		hex_of[s.index] = hex
		system_at[hex] = s.index
		resource_of[s.index] = resource_for(s)
	# Tra le nane, metà del tavolo dà Biomassa e metà Materia: decide chi ha più ghiaccio e carbonio delle altre,
	# non un numero fisso, così in ogni galassia ci sono tutte e due.
	var dwarfs: Array[StarSystemState] = []
	for s: StarSystemState in systems:
		if resource_of[s.index] == CardData.Res.BIOMASS or resource_of[s.index] == CardData.Res.MATTER:
			dwarfs.append(s)
	dwarfs.sort_custom(func(a: StarSystemState, b: StarSystemState) -> bool:
		return softness(a) > softness(b) if softness(a) != softness(b) else a.index < b.index)
	for k: int in dwarfs.size():
		resource_of[dwarfs[k].index] = CardData.Res.BIOMASS if k < (dwarfs.size() + 1) / 2 else CardData.Res.MATTER
	cells = disk(RINGS)
	for hex: Vector2i in hex_of:
		if not cells.has(hex):
			cells.append(hex)


## La casella libera più vicina a un punto: prima la sua, poi quelle attorno, sempre nello stesso ordine.
func _free_near(p: Vector2) -> Vector2i:
	var start: Vector2i = from_point(p, hex_size)
	if not system_at.has(start):
		return start
	for ring: int in range(1, RINGS * 2 + 2):
		var best: Vector2i = start
		var best_d: float = INF
		for hex: Vector2i in disk(ring):
			var c: Vector2i = start + hex
			if distance(start, c) != ring or system_at.has(c):
				continue
			var d: float = to_point(c, hex_size).distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = c
		if best_d < INF:
			return best
	return start


## Il centro della casella di un sistema, in unità di mappa.
func point_of(system: int) -> Vector2:
	return to_point(hex_of[system], hex_size)


## I sistemi entro un certo numero di caselle da quella di un sistema (lui escluso), in ordine di indice.
func systems_within(system: int, steps: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for other: int in hex_of.size():
		if other != system and distance(hex_of[system], hex_of[other]) <= steps:
			out.append(other)
	return out


## I sistemi nelle sei caselle attorno a quella di un sistema.
func adjacent_systems(system: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for hex: Vector2i in neighbors(hex_of[system]):
		if system_at.has(hex):
			out.append(system_at[hex])
	return out
