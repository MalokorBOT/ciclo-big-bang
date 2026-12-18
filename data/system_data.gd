class_name SystemData
extends Resource
## Un sistema solare: una stella, i suoi pianeti e la configurazione del ciclo.

@export var star: StarData
@export var planets: Array[PlanetData] = []
@export var cycle: CycleConfig
