class_name Astro
extends RefCounted
## Leggi fisiche reali usate dal gioco. Solo formule e costanti, nessuno stato.
## Unità: masse e raggi solari per le stelle; masse e raggi terrestri per i pianeti; UA; kelvin; anni veri.
## Ogni formula è verificata nei test contro un valore misurato (Sole, Terra, Giove, Luna, Titano, Io).

# ---------------- Stelle (sequenza principale) ----------------

## Durata della sequenza principale del Sole: 10 miliardi di anni.
const SUN_LIFETIME_YEARS: float = 1.0e10
const SUN_TEMPERATURE_K: float = 5772.0
## Sopra questa massa la stella finisce in supernova e lascia una stella di neutroni; oltre la seconda, un buco nero.
const SUPERNOVA_MASS: float = 8.0
const BLACK_HOLE_MASS: float = 20.0
## Sotto questa massa una stella vive più dell'universo.
const ETERNAL_MASS: float = 0.9


## Relazione massa-luminosità (solari), a tratti.
static func luminosity(mass: float) -> float:
	if mass < 0.43:
		return 0.23 * pow(mass, 2.3)
	if mass < 2.0:
		return pow(mass, 4.0)
	if mass < 55.0:
		return 1.4 * pow(mass, 3.5)
	return 32000.0 * mass


## Relazione massa-raggio (solari).
static func star_radius(mass: float) -> float:
	return pow(mass, 0.8) if mass < 1.0 else pow(mass, 0.57)


## Temperatura della superficie dalla legge di Stefan-Boltzmann: L = 4πR²σT⁴.
static func star_temperature_k(luminosity_solar: float, radius_solar: float) -> float:
	return SUN_TEMPERATURE_K * pow(luminosity_solar / (radius_solar * radius_solar), 0.25)


## Durata della sequenza principale in anni: il combustibile cresce con la massa, il consumo con la luminosità.
static func lifetime_years(mass: float) -> float:
	return SUN_LIFETIME_YEARS * mass / luminosity(mass)


## Quanto è luminosa la stella rispetto al valore di riferimento, in base all'età (0 = appena nata, 1 = fine).
## Formula di Gough (1981): il Sole è nato al 71% della luce di oggi (che ha a 4,57 miliardi di anni su 10)
## e finirà la sequenza principale a circa il 190%.
const SUN_AGE_FRACTION: float = 0.457

static func brightening(age_fraction: float) -> float:
	return 1.0 / (1.0 + 0.4 * (1.0 - clampf(age_fraction, 0.0, 1.0) / SUN_AGE_FRACTION))


## Spessore ottico dell'atmosfera (quanto trattiene il calore) dai gas, in bar. Tarato su quattro casi misurati:
## Terra (0,85: soprattutto vapore), Marte (0,13), Venere (150), Titano (1), e sul bordo esterno della zona abitabile
## (8 bar di CO2 tengono l'acqua liquida fino a 1,67 UA dal Sole). Oltre gli 8 bar la pressione allarga le righe
## di assorbimento e l'effetto cresce più in fretta.
const CO2_LIMIT_BAR: float = 8.0

static func optical_depth(hydrogen: float, methane: float, vapor: float, nitrogen: float, co2: float) -> float:
	var carbon: float = 1.51 * pow(co2, 0.48) if co2 <= CO2_LIMIT_BAR else 4.1 * pow(co2 / CO2_LIMIT_BAR, 1.47)
	return 0.6 * hydrogen + 8.0 * methane + 35.0 * vapor + 0.3 * nitrogen + carbon


## Vapore d'acqua nell'aria (bar) sopra un mondo con acqua: cresce in fretta con la temperatura (Clausius-Clapeyron).
static func water_vapor_bar(water: float, surface_k: float) -> float:
	return minf(water * 0.07 * exp((surface_k - 330.0) / 40.0), water * 2.0)


## Colore di un corpo nero alla temperatura data (approssimazione a tratti della curva vera).
static func blackbody_color(temperature_k: float) -> Color:
	var stops: Array = [
		[2400.0, Color(1.0, 0.33, 0.12)], [3300.0, Color(1.0, 0.45, 0.25)], [4600.0, Color(1.0, 0.7, 0.42)],
		[5800.0, Color(1.0, 0.92, 0.7)], [7500.0, Color(0.95, 0.96, 1.0)], [10000.0, Color(0.75, 0.83, 1.0)],
		[25000.0, Color(0.55, 0.68, 1.0)]]
	if temperature_k <= stops[0][0]:
		return stops[0][1]
	for i: int in range(1, stops.size()):
		if temperature_k <= stops[i][0]:
			var t: float = inverse_lerp(stops[i - 1][0], stops[i][0], temperature_k)
			return (stops[i - 1][1] as Color).lerp(stops[i][1], t)
	return stops[stops.size() - 1][1]


## Massa del resto che la stella lascia (solari): nana bianca, stella di neutroni o buco nero.
static func remnant_mass(mass: float) -> float:
	if mass < SUPERNOVA_MASS:
		return 0.109 * mass + 0.394
	if mass < BLACK_HOLE_MASS:
		return 1.4 + 0.05 * (mass - SUPERNOVA_MASS)
	return 0.3 * mass


## Radiazione dura (ultravioletti, raggi X) a 1 UA, 0..1: alta per le stelle caldissime e per le nane rosse, che hanno brillamenti.
static func hard_radiation(mass: float, temperature_k: float) -> float:
	var hot: float = smoothstep(7000.0, 25000.0, temperature_k)
	var flares: float = 0.3 * (1.0 - smoothstep(0.3, 0.7, mass))
	return clampf(0.08 + 0.8 * hot + flares, 0.0, 1.0)


# ---------------- Dischi e zone ----------------

## Linea della neve (UA): oltre, l'acqua è ghiaccio già nel disco e i pianeti crescono molto di più.
static func snow_line_au(luminosity_solar: float) -> float:
	return 2.7 * sqrt(luminosity_solar)


## Fascia in cui l'acqua può restare liquida su un pianeta come la Terra (UA).
static func habitable_inner_au(luminosity_solar: float) -> float:
	return 0.95 * sqrt(luminosity_solar)


static func habitable_outer_au(luminosity_solar: float) -> float:
	return 1.67 * sqrt(luminosity_solar)


# ---------------- Pianeti ----------------

const EARTH_DENSITY: float = 5.51
const EARTH_ESCAPE_KMS: float = 11.186
## Masse molari (g/mol) dei gas seguiti dal gioco.
const GAS_NAMES: Array[String] = ["idrogeno ed elio", "metano", "vapore d'acqua", "azoto", "anidride carbonica"]
const GAS_MOLAR: Array[float] = [2.3, 16.0, 18.0, 28.0, 44.0]
enum Gas { HYDROGEN, METHANE, WATER, NITROGEN, CO2 }


## Raggio dalla massa (terrestri): legge empirica di Chen e Kipping (2017), tre regimi.
static func planet_radius(mass_earth: float) -> float:
	if mass_earth < 2.04:
		return 1.008 * pow(mass_earth, 0.279)
	if mass_earth < 132.0:
		return 0.808 * pow(mass_earth, 0.589)
	return 17.74 * pow(mass_earth, -0.044)


## Raggio di un corpo piccolo di densità nota (g/cm³): lune di ghiaccio (~1,9) o di roccia (~3,3).
static func radius_from_density(mass_earth: float, density: float) -> float:
	return pow(mass_earth * EARTH_DENSITY / density, 1.0 / 3.0)


static func density(mass_earth: float, radius_earth: float) -> float:
	return EARTH_DENSITY * mass_earth / pow(radius_earth, 3.0)


## Gravità in superficie (Terra = 1).
static func gravity(mass_earth: float, radius_earth: float) -> float:
	return mass_earth / (radius_earth * radius_earth)


static func escape_velocity_kms(mass_earth: float, radius_earth: float) -> float:
	return EARTH_ESCAPE_KMS * sqrt(mass_earth / radius_earth)


## Velocità termica media delle molecole di un gas (km/s): √(3RT/μ).
static func thermal_speed_kms(temperature_k: float, molar_mass: float) -> float:
	return 0.15793 * sqrt(temperature_k / molar_mass)


## Quanto un corpo trattiene un gas, 0..1. Criterio di Jeans: il gas resta per miliardi di anni
## se la velocità di fuga è almeno 6 volte la velocità termica delle sue molecole.
static func gas_retention(mass_earth: float, radius_earth: float, temperature_k: float, molar_mass: float) -> float:
	var ratio: float = escape_velocity_kms(mass_earth, radius_earth) / (6.0 * thermal_speed_kms(temperature_k, molar_mass))
	return smoothstep(0.85, 1.25, ratio)


## Temperatura di equilibrio (K): l'energia assorbita dalla stella è uguale a quella irradiata.
static func equilibrium_temperature_k(luminosity_solar: float, distance_au: float, albedo: float) -> float:
	return 278.5 * pow(maxf(luminosity_solar * (1.0 - albedo), 0.0) / (distance_au * distance_au), 0.25)


## Effetto serra di un'atmosfera "grigia" di spessore ottico tau: T_suolo = T_equilibrio · (1 + ¾·tau)^¼.
## Terra: tau ≈ 0,85 (255 K -> 288 K). Venere: tau ≈ 150. Marte: tau ≈ 0,13.
static func greenhouse_factor(tau: float) -> float:
	return pow(1.0 + 0.75 * maxf(tau, 0.0), 0.25)


# ---------------- Lune, maree, anelli ----------------

const EARTH_MASS_IN_SUNS: float = 3.003e-6
const EARTH_RADIUS_AU: float = 4.2635e-5
const EARTH_RADIUS_KM: float = 6371.0


## Raggio di Hill (UA): fin dove la gravità del pianeta vince su quella della stella. Le lune stabili stanno entro circa metà.
static func hill_radius_au(orbit_au: float, mass_earth: float, star_mass_solar: float) -> float:
	return orbit_au * pow(mass_earth * EARTH_MASS_IN_SUNS / (3.0 * star_mass_solar), 1.0 / 3.0)


## Limite di Roche in raggi del corpo grande: più vicino di così, un corpo tenuto insieme solo dalla gravità si spezza (e nasce un anello).
static func roche_limit_radii(density_primary: float, density_satellite: float) -> float:
	return 2.44 * pow(density_primary / density_satellite, 1.0 / 3.0)


## Limite di Roche di un pianeta attorno a una stella o a un buco nero (UA): dipende solo dalle masse e dal raggio del pianeta.
static func roche_limit_au(star_mass_solar: float, mass_earth: float, radius_earth: float) -> float:
	return 1.26 * radius_earth * EARTH_RADIUS_AU * pow(2.0 * star_mass_solar / (mass_earth * EARTH_MASS_IN_SUNS), 1.0 / 3.0)


## Periodo di una luna in giorni (terza legge di Keplero; la Luna: 384.400 km attorno a 1 Terra = 27,3 giorni).
static func moon_period_days(distance_km: float, planet_mass_earth: float) -> float:
	return 27.32 * sqrt(pow(distance_km / 384400.0, 3.0) / planet_mass_earth)


## Calore di marea in superficie (W/m²) per una luna su orbita eccentrica: cresce con M_pianeta^2,5 · R³ · e² / a^7,5.
## Tarato su Io (circa 2,2 W/m²); per Europa dà circa 0,2 W/m², come le stime.
static func tidal_heat_wm2(planet_mass_earth: float, moon_radius_earth: float, distance_km: float, eccentricity: float) -> float:
	var io: float = pow(317.8, 2.5) * pow(0.286, 3.0) * pow(0.0041, 2.0) / pow(421700.0, 7.5)
	var here: float = pow(planet_mass_earth, 2.5) * pow(moon_radius_earth, 3.0) * pow(eccentricity, 2.0) / pow(distance_km, 7.5)
	return 2.2 * here / io


## Temperatura (K) che un flusso di calore interno manterrebbe da solo in superficie (corpo nero).
static func heat_flux_temperature_k(flux_wm2: float) -> float:
	return pow(maxf(flux_wm2, 0.0) / 5.670e-8, 0.25)


# ---------------- Distanze tra le stelle ----------------

## Un'unità della mappa galattica in anni luce. Il disco ha raggio 96 unità: 48.000 anni luce, come la Via Lattea.
const LIGHT_YEARS_PER_MAP_UNIT: float = 500.0
## Velocità delle navi, in frazioni della velocità della luce: da 90 km/s (una specie che ha appena imparato a
## partire) a 900 km/s (tecnologia piena). Niente va più veloce della luce, e una nave con dentro esseri vivi molto meno.
const SHIP_SPEED_MIN_C: float = 0.0003
const SHIP_SPEED_MAX_C: float = 0.003


static func light_years(map_distance: float) -> float:
	return map_distance * LIGHT_YEARS_PER_MAP_UNIT


## Velocità di una nave (frazione di c) per una specie con tecnologia da 0 a 1.
static func ship_speed_c(tech: float) -> float:
	return lerpf(SHIP_SPEED_MIN_C, SHIP_SPEED_MAX_C, clampf((tech - 0.5) / 0.5, 0.0, 1.0))


## Anni veri di viaggio: distanza in anni luce diviso velocità in frazioni di c.
static func travel_years(light_years_distance: float, speed_c: float) -> float:
	return light_years_distance / maxf(speed_c, 0.000001)
