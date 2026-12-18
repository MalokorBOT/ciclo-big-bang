class_name PlanetData
extends Resource
## Dati di un corpo: pianeta roccioso, gigante gassoso, gigante di ghiaccio o luna.
## Unità: UA, masse e raggi terrestri, kelvin, anni.

enum Kind { ROCKY, GAS_GIANT, ICE_GIANT }

@export var display_name: String = "Pianeta"
@export var base_color: Color = Color("8a7f72")
@export var kind: Kind = Kind.ROCKY
## Luna: indice del pianeta attorno a cui gira (-1 = gira attorno alla stella), distanza e forma dell'orbita.
@export var parent: int = -1
@export var moon_distance_km: float = 0.0
@export var moon_eccentricity: float = 0.0
## Anelli (solo giganti).
@export var rings: bool = false

@export_group("Orbita")
@export var semi_major_axis_au: float = 1.0
@export_range(0.0, 0.9) var eccentricity: float = 0.02
## Anomalia media al tempo zero (radianti).
@export var phase_at_epoch: float = 0.0

@export_group("Corpo")
@export var mass_earth: float = 1.0
@export var radius_earth: float = 1.0
@export_range(0.0, 1.0) var albedo: float = 0.3
## Spessore ottico dell'atmosfera di riferimento (spessore 0,5): T_suolo = T_equilibrio · (1 + ¾·tau)^¼. Terra ≈ 0,85.
@export var greenhouse_tau: float = 0.85
## Termostato del carbonio: lo spessore ottico può muoversi tra questi due valori (uguali = nessun termostato).
@export var greenhouse_tau_min: float = 0.0
@export var greenhouse_tau_max: float = 0.0
## Massimo raggiungibile al freddo (la CO2 oltre 8 bar condensa).
@export var greenhouse_tau_snow: float = 0.0
## Albedo quando il mondo è coperto di ghiaccio (0 = i ghiacci non cambiano l'albedo).
@export var ice_albedo: float = 0.0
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
## Ammoniaca (mondi freddi oltre la linea della neve) e composti dello zolfo (mondi vulcanici), 0..1:
## sono i solventi di una vita che non usa l'acqua.
@export_range(0.0, 1.0, 0.01) var ammonia: float = 0.0
@export_range(0.0, 1.0, 0.01) var sulfur: float = 0.0

@export_group("Interno e aria")
## Calore di marea in superficie (W/m²): Io circa 2, Europa circa 0,2.
@export var tidal_heat_wm2: float = 0.0
## Oceano liquido sotto la crosta di ghiaccio, 0..1.
@export_range(0.0, 1.0, 0.01) var subsurface_ocean: float = 0.0
## Gas trattenuti (vedi Astro.Gas), in bar circa: idrogeno/elio, metano, vapore, azoto, anidride carbonica.
@export var gases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.01, 0.8, 0.0004])

@export_group("Aspetto dell'orbita (non cambia il clima)")
## Direzione del perielio all'inizio del ciclo (gradi) e durata di un giro completo dell'ellisse.
@export var periapsis_deg: float = 0.0
@export var precession_period_years: float = 250000.0
@export var inclination_deg: float = 0.0


func is_giant() -> bool:
	return kind != Kind.ROCKY


func is_moon() -> bool:
	return parent >= 0
