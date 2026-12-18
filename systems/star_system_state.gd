class_name StarSystemState
extends RefCounted
## Un sistema stellare visto dalla galassia (livello di dettaglio basso).
## Il sistema osservato dal giocatore ha in più una SolarSystemSim completa, che comanda questi valori.

var index: int = 0
var display_name: String = ""
var position: Vector2 = Vector2.ZERO
var seed_value: int = 0
## Massa e luminosità della stella (solari) e quanto le orbite si adattano alla vita (0..1).
var star_mass: float = 1.0
## Tipo di stella (StarCatalog.Kind).
var star_kind: int = 2
## Materia raccolta dal Big Bang, rispetto alla media (1 = nella media): gas, ghiaccio, carbonio, silicio, metallo.
var matter: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
var orbit_fit: float = 1.0
## Pianeti e lune attorno alla stella. Zero: qui non è mai nato niente (o non è rimasto niente).
var planet_count: int = 0
var moon_count: int = 0
## Finestra orbitale astratta: periodo (passi) e fase.
var window_period: float = 2000.0
var window_phase: float = 0.0
## Passo in cui la stella collassa.
var collapse_step: int = 0
var collapsed: bool = false

var species_id: int = -1
## Vita presente, 0..1.
var population: float = 0.0
## Sviluppo tecnologico, 0..1. Sopra 0,5 la specie viaggia tra le stelle.
var tech: float = 0.0
var corruption: float = 0.0
## Specie che ha piantato un ibrido qui (-1 = nessuna).
var hybrid_of: int = -1
## Ibrido di studio del Razziatore presente.
var infiltrated: bool = false
var visited: bool = false
## Dopo una conquista il sistema non può essere attaccato fino a questo passo.
var truce_until: int = 0
## Spostamenti d'orbita lasciati dal giocatore (UA), uno per pianeta.
var axis_offsets: PackedFloat32Array = PackedFloat32Array()


func has_life() -> bool:
	return species_id >= 0 and not collapsed


func strength() -> float:
	return population * (0.3 + tech)
