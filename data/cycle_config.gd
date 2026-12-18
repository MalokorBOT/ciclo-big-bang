class_name CycleConfig
extends Resource
## Durata e fasi di un ciclo cosmico. Le fasi sono frazioni della durata, quindi
## lo stesso ciclo funziona sia breve (single player) sia cosmico (universo condiviso).

## Durata del ciclo in anni simulati. 480.000 anni = 8 minuti a x1, 30 secondi a x16.
@export var cycle_years: float = 480000.0
## Frazione iniziale in cui le placche si formano.
@export_range(0.0, 0.3) var formation_fraction: float = 0.04
## Frazione finale in cui la stella si gonfia e il sistema collassa.
@export_range(0.0, 0.3) var collapse_fraction: float = 0.1
## Luminosità della stella a inizio e fine era stabile, come frazione di quella nominale.
@export var luminosity_start: float = 0.78
@export var luminosity_end: float = 1.22
## Moltiplicatore di luminosità al culmine del collasso.
@export var collapse_luminosity_boost: float = 30.0
