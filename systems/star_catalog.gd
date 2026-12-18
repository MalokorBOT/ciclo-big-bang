class_name StarCatalog
extends RefCounted
## Catalogo dei tipi di stella. Solo dati: masse e luminosità in unità solari, kelvin.
## "life" = quando collassa, in frazione del ciclo cosmico; i resti (nana bianca, stella di neutroni,
## buco nero) sono già collassati: restano così fino al prossimo Big Bang.
## "radiation" = radiazione dura a 1 UA, 0..1: un pericolo per l'aria, un cibo per certa vita.

enum Kind { RED_DWARF, ORANGE_DWARF, YELLOW_DWARF, WHITE_STAR, BLUE_GIANT, RED_GIANT, WHITE_DWARF, NEUTRON_STAR, BLACK_HOLE }

const INFO: Array[Dictionary] = [
	{"name": "Nana rossa", "weight": 30.0, "mass": [0.15, 0.5], "lum": [0.02, 0.08], "temp": 3300.0, "size": 0.55, "color": Color(1.0, 0.42, 0.28), "life": [0.9, 0.99], "radiation": 0.25, "remnant": false},
	{"name": "Nana arancione", "weight": 16.0, "mass": [0.55, 0.8], "lum": [0.15, 0.5], "temp": 4600.0, "size": 0.8, "color": Color(1.0, 0.68, 0.4), "life": [0.7, 0.97], "radiation": 0.1, "remnant": false},
	{"name": "Nana gialla", "weight": 16.0, "mass": [0.85, 1.2], "lum": [0.6, 1.9], "temp": 5800.0, "size": 1.0, "color": Color(1.0, 0.9, 0.65), "life": [0.5, 0.95], "radiation": 0.1, "remnant": false},
	{"name": "Stella bianca", "weight": 8.0, "mass": [1.4, 2.4], "lum": [4.0, 14.0], "temp": 8500.0, "size": 1.25, "color": Color(0.92, 0.95, 1.0), "life": [0.35, 0.6], "radiation": 0.3, "remnant": false},
	{"name": "Gigante blu", "weight": 5.0, "mass": [8.0, 20.0], "lum": [25.0, 60.0], "temp": 22000.0, "size": 1.9, "color": Color(0.55, 0.7, 1.0), "life": [0.18, 0.35], "radiation": 0.7, "remnant": false},
	{"name": "Gigante rossa", "weight": 7.0, "mass": [0.9, 3.0], "lum": [20.0, 45.0], "temp": 3800.0, "size": 2.4, "color": Color(1.0, 0.38, 0.2), "life": [0.2, 0.4], "radiation": 0.05, "remnant": false},
	{"name": "Nana bianca", "weight": 7.0, "mass": [0.5, 1.2], "lum": [0.004, 0.02], "temp": 15000.0, "size": 0.3, "color": Color(0.85, 0.92, 1.0), "life": [2.0, 2.0], "radiation": 0.2, "remnant": true},
	{"name": "Stella di neutroni", "weight": 5.0, "mass": [1.3, 2.1], "lum": [0.003, 0.01], "temp": 600000.0, "size": 0.2, "color": Color(0.6, 0.9, 1.0), "life": [2.0, 2.0], "radiation": 1.0, "remnant": true},
	{"name": "Buco nero", "weight": 6.0, "mass": [5.0, 15.0], "lum": [0.02, 0.06], "temp": 0.0, "size": 0.7, "color": Color(1.0, 0.6, 0.25), "life": [2.0, 2.0], "radiation": 0.6, "remnant": true},
]
## Le orbite seguono la luminosità solo entro questi limiti: attorno alle stelle deboli i pianeti restano
## freddi, attorno alle giganti restano caldi. È così che nascono mondi diversi dalla Terra.
const MIN_ORBIT_SCALE: float = 0.6
const MAX_ORBIT_SCALE: float = 4.5


static func pick(rng: RandomNumberGenerator) -> Kind:
	var total: float = 0.0
	for info: Dictionary in INFO:
		total += info["weight"]
	var roll: float = rng.randf() * total
	for k: int in INFO.size():
		roll -= INFO[k]["weight"]
		if roll <= 0.0:
			return k as Kind
	return Kind.YELLOW_DWARF


static func kind_name(kind: int) -> String:
	return INFO[kind]["name"]


static func color(kind: int) -> Color:
	return INFO[kind]["color"]


static func is_remnant(kind: int) -> bool:
	return INFO[kind]["remnant"]


## Luminosità di una stella di questo tipo e massa: cresce con la massa dentro l'intervallo del tipo.
static func luminosity(kind: int, mass: float) -> float:
	var info: Dictionary = INFO[kind]
	var t: float = inverse_lerp(info["mass"][0], info["mass"][1], mass)
	return lerpf(info["lum"][0], info["lum"][1], clampf(t, 0.0, 1.0))


static func orbit_scale(luminosity_solar: float) -> float:
	return clampf(sqrt(luminosity_solar), MIN_ORBIT_SCALE, MAX_ORBIT_SCALE)
