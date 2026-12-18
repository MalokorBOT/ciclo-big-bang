class_name ClimateSystem
extends RefCounted
## Orbita lenta e temperatura di ogni placca.
## Ingressi: tempo del ciclo, luminosità della stella. Uscite: campi "clima" di PlanetState.

const MAX_AXIS_OFFSET_AU: float = 0.3
## Calore residuo della formazione (K) all'inizio del ciclo.
const FORMATION_HEAT_K: float = 500.0


static func update(planet: PlanetState, time_years: float, luminosity: float, formation_left: float) -> void:
	var d: PlanetData = planet.data
	planet.semi_major_axis_au = maxf(0.05, d.semi_major_axis_au + planet.axis_offset_au)
	planet.eccentricity = clampf(
		d.eccentricity + d.eccentricity_amplitude * sin(TAU * time_years / d.eccentricity_period_years + d.phase_at_epoch),
		0.0, 0.9)
	planet.obliquity_rad = deg_to_rad(
		d.obliquity_deg + d.obliquity_amplitude_deg * sin(TAU * time_years / d.obliquity_period_years + d.phase_at_epoch * 1.7))

	var greenhouse: float = planet.greenhouse_now_k()
	var a: float = planet.semi_major_axis_au
	var e: float = planet.eccentricity
	planet.mean_flux = RadiationMath.mean_orbital_flux(luminosity, a, e)
	planet.mean_temperature_k = RadiationMath.equilibrium_temperature_k(planet.mean_flux, d.albedo) + greenhouse
	var t_peri: float = RadiationMath.equilibrium_temperature_k(RadiationMath.flux(luminosity, OrbitMath.periapsis_au(a, e)), d.albedo)
	var t_apo: float = RadiationMath.equilibrium_temperature_k(RadiationMath.flux(luminosity, OrbitMath.apoapsis_au(a, e)), d.albedo)
	planet.seasonal_swing_k = (t_peri - t_apo) * AtmosphereSystem.swing_factor(planet.atmosphere)

	var formation_heat: float = FORMATION_HEAT_K * formation_left * formation_left
	for i: int in PlanetState.PLATES:
		var local_flux: float = planet.mean_flux * RadiationMath.latitude_factor(PlateTopology.latitude(i), planet.obliquity_rad)
		planet.temperature_k[i] = (RadiationMath.equilibrium_temperature_k(local_flux, d.albedo)
			+ greenhouse + formation_heat + planet.life_heat_k[i])
