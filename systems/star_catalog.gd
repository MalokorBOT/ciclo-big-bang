class_name StarCatalog
extends RefCounted
## Tipi di stella. Il tipo non si sceglie: viene dalla massa (vedi Astro).
## Sequenza principale: nana rossa (meno di 0,5 masse solari), arancione, gialla, stella bianca, gigante blu.
## Gigante rossa = una stella tra 0,9 e 8 masse solari alla fine della vita.
## Resti: nana bianca (da stelle sotto 8 masse solari), stella di neutroni (8-20), buco nero (oltre 20).

enum Kind { RED_DWARF, ORANGE_DWARF, YELLOW_DWARF, WHITE_STAR, BLUE_GIANT, RED_GIANT, WHITE_DWARF, NEUTRON_STAR, BLACK_HOLE }

## "size" e "color" servono solo a disegnare i resti e i punti sulla mappa; per le stelle vive il colore viene dalla temperatura.
const INFO: Array[Dictionary] = [
	{"name": "Nana rossa", "size": 0.55, "color": Color(1.0, 0.42, 0.28), "remnant": false},
	{"name": "Nana arancione", "size": 0.8, "color": Color(1.0, 0.68, 0.4), "remnant": false},
	{"name": "Nana gialla", "size": 1.0, "color": Color(1.0, 0.9, 0.65), "remnant": false},
	{"name": "Stella bianca", "size": 1.25, "color": Color(0.92, 0.95, 1.0), "remnant": false},
	{"name": "Gigante blu", "size": 1.9, "color": Color(0.55, 0.7, 1.0), "remnant": false},
	{"name": "Gigante rossa", "size": 2.4, "color": Color(1.0, 0.38, 0.2), "remnant": false},
	{"name": "Nana bianca", "size": 0.3, "color": Color(0.85, 0.92, 1.0), "remnant": true, "lum": 0.004, "temp": 15000.0, "radiation": 0.2},
	{"name": "Stella di neutroni", "size": 0.2, "color": Color(0.6, 0.9, 1.0), "remnant": true, "lum": 0.003, "temp": 600000.0, "radiation": 1.0},
	{"name": "Buco nero", "size": 0.7, "color": Color(1.0, 0.6, 0.25), "remnant": true, "lum": 0.03, "temp": 0.0, "radiation": 0.6},
]


## Tipo di una stella viva, dalla massa (classi spettrali M, K, G, F-A, B-O).
static func kind_of_mass(mass: float) -> Kind:
	if mass < 0.5:
		return Kind.RED_DWARF
	if mass < 0.8:
		return Kind.ORANGE_DWARF
	if mass < 1.15:
		return Kind.YELLOW_DWARF
	if mass < 2.6:
		return Kind.WHITE_STAR
	return Kind.BLUE_GIANT


## Che cosa resta di una stella di questa massa quando muore.
static func remnant_kind(mass: float) -> Kind:
	if mass < Astro.SUPERNOVA_MASS:
		return Kind.WHITE_DWARF
	if mass < Astro.BLACK_HOLE_MASS:
		return Kind.NEUTRON_STAR
	return Kind.BLACK_HOLE


static func kind_name(kind: int) -> String:
	return INFO[kind]["name"]


static func color(kind: int) -> Color:
	return INFO[kind]["color"]


static func is_remnant(kind: int) -> bool:
	return INFO[kind]["remnant"]


## Dati completi della stella, calcolati dalla massa.
static func make_star(kind: int, mass: float, display_name: String) -> StarData:
	var star := StarData.new()
	star.display_name = display_name
	star.kind = kind
	star.mass_solar = mass
	var info: Dictionary = INFO[kind]
	star.remnant = info["remnant"]
	if star.remnant:
		star.luminosity_solar = info["lum"]
		star.temperature_k = info["temp"]
		star.radius_solar = 0.01
		star.color = info["color"]
		star.display_size = info["size"]
		star.radiation = info["radiation"]
	else:
		star.luminosity_solar = Astro.luminosity(mass)
		star.radius_solar = Astro.star_radius(mass)
		star.temperature_k = Astro.star_temperature_k(star.luminosity_solar, star.radius_solar)
		star.color = Astro.blackbody_color(star.temperature_k)
		star.display_size = clampf(pow(star.radius_solar, 0.55), 0.45, 2.2)
		star.radiation = Astro.hard_radiation(mass, star.temperature_k)
	return star
