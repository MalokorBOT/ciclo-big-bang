class_name HexGrid
extends RefCounted
## Geometria delle caselle esagonali: coordinate assiali (q, r), esagoni con la punta in alto.
## Solo funzioni statiche; la usano la plancia del gioco da tavolo (`TableBoard`) e la sua vista.

const SQRT3: float = 1.7320508
const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]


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
