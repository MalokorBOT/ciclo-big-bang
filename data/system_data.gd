class_name SystemData
extends Resource
## Un sistema solare: una stella, i suoi pianeti e la configurazione del ciclo.

@export var star: StarData
@export var planets: Array[PlanetData] = []
@export var cycle: CycleConfig
## Fascia di detriti attorno alla stella, in UA (0 = nessuna). Si vede nei sistemi dove i pianeti non sono mai nati.
@export var debris_belt_au: float = 0.0
