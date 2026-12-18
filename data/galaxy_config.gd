class_name GalaxyConfig
extends Resource
## Parametri di una galassia per un ciclo cosmico. Distanze in "unità mappa" (raggio galassia = 100).

@export var system_count: int = 14
## Durata del ciclo galattico in anni (960.000 = 16 min a x1, 4 min a x4, 1 min a x16).
@export var cycle_years: float = 960000.0
## Vita delle stelle, come frazione del ciclo (minima e massima).
@export var star_life_min: float = 0.5
@export var star_life_max: float = 0.95
## Distanza massima di un viaggio interstellare con tecnologia piena.
@export var travel_range: float = 55.0
## Distanza entro cui due sistemi abitati entrano in contatto.
@export var contact_range: float = 50.0
## Probabilità per passo di una scintilla di vita in un sistema non osservato con finestra piena.
@export var spark_chance: float = 0.0009
@export var growth_rate: float = 0.002
@export var tech_rate: float = 0.0007
