class_name RadiationMath
extends RefCounted
## Irraggiamento stellare e temperatura. Flusso in "costanti solari" (Terra = 1).

## Temperatura di equilibrio di un corpo nero a 1 UA dal Sole, senza albedo (kelvin).
const T_REFERENCE_K: float = 278.5


## Flusso ricevuto a una distanza data.
static func flux(luminosity_solar: float, distance_au: float) -> float:
	return luminosity_solar / (distance_au * distance_au)


## Flusso medio su un'orbita intera: L / (a² · √(1 − e²)).
static func mean_orbital_flux(luminosity_solar: float, semi_major_axis_au: float, eccentricity: float) -> float:
	return luminosity_solar / (semi_major_axis_au * semi_major_axis_au * sqrt(1.0 - eccentricity * eccentricity))


## Temperatura di equilibrio per un flusso e un'albedo dati (senza atmosfera).
static func equilibrium_temperature_k(received_flux: float, albedo: float) -> float:
	return T_REFERENCE_K * pow(maxf(received_flux * (1.0 - albedo), 0.0), 0.25)


## Insolazione media annua relativa a una latitudine, per una data obliquità.
## Obliquità alta = poli più caldi, equatore più freddo. Media sul globo ≈ 1.
static func latitude_factor(latitude_rad: float, obliquity_rad: float) -> float:
	var tilt: float = clampf(sin(obliquity_rad), 0.0, 1.0)
	var equator_term: float = cos(latitude_rad) * (1.0 - 0.45 * tilt)
	var pole_term: float = absf(sin(latitude_rad)) * 0.6 * tilt
	return (equator_term + pole_term) / 0.785
