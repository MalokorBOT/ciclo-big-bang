class_name PlanetData
extends Resource
## Dati di un pianeta a placche. Unità: UA, masse e raggi terrestri, kelvin, anni.

@export var display_name: String = "Pianeta"
@export var base_color: Color = Color("8a7f72")

@export_group("Orbita")
@export var semi_major_axis_au: float = 1.0
@export_range(0.0, 0.9) var eccentricity: float = 0.02
## Anomalia media al tempo zero (radianti).
@export var phase_at_epoch: float = 0.0

@export_group("Corpo")
@export var mass_earth: float = 1.0
@export var radius_earth: float = 1.0
@export_range(0.0, 1.0) var albedo: float = 0.3
## Riscaldamento dovuto all'atmosfera, aggiunto alla temperatura di equilibrio.
@export var greenhouse_k: float = 30.0
@export var obliquity_deg: float = 23.0

@export_group("Variazioni lente (cicli tipo Milankovitch)")
@export var eccentricity_amplitude: float = 0.05
@export var eccentricity_period_years: float = 95000.0
@export var obliquity_amplitude_deg: float = 6.0
@export var obliquity_period_years: float = 41000.0

## Spessore dell'atmosfera all'inizio del ciclo, 0..1. Con 0,5 l'effetto serra vale `greenhouse_k`.
@export_range(0.0, 1.0, 0.01) var atmosphere_start: float = 0.5

@export_group("Superficie")
## Acqua totale all'inizio del ciclo, 0..1 (0,5 = oceani che coprono i bacini).
@export_range(0.0, 1.0, 0.01) var water_start: float = 0.5
## Attività vulcanica, 0..1.
@export_range(0.0, 1.0, 0.01) var volcanism: float = 0.4
## Idrocarburi (metano, etano): liquidi solo al freddo. 0..1.
@export_range(0.0, 1.0, 0.01) var hydrocarbons: float = 0.1
## Minerali e cristalli nella crosta. 0..1.
@export_range(0.0, 1.0, 0.01) var minerals: float = 0.3

@export_group("Aspetto dell'orbita (non cambia il clima)")
## Direzione del perielio all'inizio del ciclo (gradi) e durata di un giro completo dell'ellisse.
@export var periapsis_deg: float = 0.0
@export var precession_period_years: float = 250000.0
@export var inclination_deg: float = 0.0
