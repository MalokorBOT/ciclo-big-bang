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
## Durata vera della sequenza principale della stella, in anni del gioco (0 = usa luminosity_start/end sul ciclo).
@export var star_life_years: float = 0.0
## Raggio (UA) a cui si gonfia la stella morente: i pianeti più vicini vengono inghiottiti. 0 = non si gonfia.
@export var giant_radius_au: float = 0.0
## Moltiplicatore di luminosità al culmine del collasso.
@export var collapse_luminosity_boost: float = 30.0
