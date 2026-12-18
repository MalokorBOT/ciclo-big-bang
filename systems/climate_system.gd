class_name ClimateSystem
extends RefCounted
## Orbita lenta e temperatura di ogni regione.
## Ingressi: tempo del ciclo, luminosità della stella. Uscite: campi "clima" di PlanetState.
## Temperatura = equilibrio con la stella × effetto serra (atmosfera grigia), più il calore di marea.

## L'orbita si può spostare al massimo di questa frazione della distanza di partenza.
const MAX_OFFSET_FRACTION: float = 0.3
## Calore residuo della formazione (K) all'inizio del ciclo.
const FORMATION_HEAT_K: float = 500.0
## I giganti irradiano più di quanto ricevono (Giove: 1,7 volte): la temperatura sale del 14%.
const GIANT_INTERNAL_FACTOR: float = 1.14


static func max_offset_au(d: PlanetData) -> float:
	return d.semi_major_axis_au * MAX_OFFSET_FRACTION


## parent: il pianeta attorno a cui gira una luna (null per i pianeti).
static func update(planet: PlanetState, time_years: float, luminosity: float, formation_left: float,
		parent: PlanetState = null, star_mass: float = 1.0) -> void:
	var d: PlanetData = planet.data
	if parent != null:
		# Una luna segue il suo pianeta: stessa distanza dalla stella, stessa orbita.
		planet.axis_offset_au = parent.axis_offset_au
		planet.semi_major_axis_au = parent.semi_major_axis_au
		planet.eccentricity = parent.eccentricity
	else:
		planet.semi_major_axis_au = maxf(d.semi_major_axis_au * 0.2, d.semi_major_axis_au + planet.axis_offset_au)
		planet.eccentricity = clampf(
			d.eccentricity + d.eccentricity_amplitude * sin(TAU * time_years / d.eccentricity_period_years + d.phase_at_epoch),
			0.0, 0.9)
	planet.obliquity_rad = deg_to_rad(
		d.obliquity_deg + d.obliquity_amplitude_deg * sin(TAU * time_years / d.obliquity_period_years + d.phase_at_epoch * 1.7))

	var a: float = planet.semi_major_axis_au
	var albedo: float = planet.albedo_now()
	var e: float = planet.eccentricity
	var warming: float = GIANT_INTERNAL_FACTOR if d.is_giant() else Astro.greenhouse_factor(planet.greenhouse_tau_now())
	planet.mean_flux = RadiationMath.mean_orbital_flux(luminosity, a, e)
	# Maree: quelle del pianeta sulla sua luna non cambiano; quelle della stella dipendono dall'orbita di adesso.
	planet.tidal_flux = d.tidal_heat_wm2
	if parent == null and not d.is_giant():
		planet.tidal_flux = Astro.tidal_heat_wm2(star_mass / Astro.EARTH_MASS_IN_SUNS, d.radius_earth,
			a / Astro.EARTH_RADIUS_AU * Astro.EARTH_RADIUS_KM, e)
	var tide_k: float = Astro.heat_flux_temperature_k(planet.tidal_flux)
	var tide_4: float = pow(tide_k, 4.0)
	var formation_heat: float = 0.0 if d.is_giant() else FORMATION_HEAT_K * formation_left * formation_left
	# Appena formato un mondo roccioso è ancora caldo degli impatti che l'hanno costruito.
	planet.mean_temperature_k = pow(pow(RadiationMath.equilibrium_temperature_k(planet.mean_flux, albedo) * warming, 4.0) + tide_4, 0.25) + formation_heat
	var t_peri: float = RadiationMath.equilibrium_temperature_k(RadiationMath.flux(luminosity, OrbitMath.periapsis_au(a, e)), albedo)
	var t_apo: float = RadiationMath.equilibrium_temperature_k(RadiationMath.flux(luminosity, OrbitMath.apoapsis_au(a, e)), albedo)
	planet.seasonal_swing_k = (t_peri - t_apo) * AtmosphereSystem.swing_factor(planet.atmosphere)

	# Un'atmosfera spessa porta il calore dall'equatore ai poli: le differenze tra le regioni si attenuano.
	var mixing: float = smoothstep(0.3, 0.95, planet.atmosphere) * 0.8
	for i: int in PlanetState.PLATES:
		var factor: float = lerpf(RadiationMath.latitude_factor(PlateTopology.latitude(i), planet.obliquity_rad), 1.0, mixing)
		var radiative: float = RadiationMath.equilibrium_temperature_k(planet.mean_flux * factor, albedo) * warming
		planet.temperature_k[i] = pow(pow(radiative, 4.0) + tide_4, 0.25) + formation_heat + planet.life_heat_k[i]
