class_name OrbitMath
extends RefCounted
## Orbite kepleriane "su binario": la posizione si calcola dal tempo, senza integrare forze.
## Unità: UA, anni, masse solari. Con queste unità la terza legge di Keplero è T² = a³ / M.


## Periodo orbitale in anni.
static func period_years(semi_major_axis_au: float, star_mass_solar: float) -> float:
	return sqrt(pow(semi_major_axis_au, 3.0) / star_mass_solar)


## Anomalia media (radianti) al tempo dato.
static func mean_anomaly(time_years: float, period: float, phase_at_epoch: float) -> float:
	return fposmod(phase_at_epoch + TAU * time_years / period, TAU)


## Risolve l'equazione di Keplero M = E - e·sin(E) con il metodo di Newton.
static func eccentric_anomaly(mean_anom: float, eccentricity: float) -> float:
	var e_anom: float = mean_anom if eccentricity < 0.8 else PI
	for i: int in 6:
		var f: float = e_anom - eccentricity * sin(e_anom) - mean_anom
		e_anom -= f / (1.0 - eccentricity * cos(e_anom))
	return e_anom


## Posizione nel piano orbitale (UA), con la stella nel fuoco all'origine.
static func position_au(semi_major_axis_au: float, eccentricity: float, mean_anom: float) -> Vector2:
	var e_anom: float = eccentric_anomaly(mean_anom, eccentricity)
	return Vector2(
		semi_major_axis_au * (cos(e_anom) - eccentricity),
		semi_major_axis_au * sqrt(1.0 - eccentricity * eccentricity) * sin(e_anom))


static func periapsis_au(semi_major_axis_au: float, eccentricity: float) -> float:
	return semi_major_axis_au * (1.0 - eccentricity)


static func apoapsis_au(semi_major_axis_au: float, eccentricity: float) -> float:
	return semi_major_axis_au * (1.0 + eccentricity)
