class_name GardenerState
extends RefCounted
## Un giardiniere: chi guida una stirpe nella galassia. Può essere una persona o un bot: per la simulazione è lo stesso,
## perché entrambi agiscono solo attraverso i comandi di GalaxySim.

var id: int = 0
var display_name: String = ""
var color: Color = Color.WHITE
var bot: bool = false
## Il sistema che sta curando: se lì nasce una specie, è la sua.
var home: int = -1
## La sua stirpe (id della specie), -1 finché non ne ha una viva.
var species: int = -1
## Eredità: la vita della sua stirpe, sommata passo dopo passo.
var score: float = 0.0
## Direttiva data alla stirpe (GalaxySim.Doctrine) e passo da cui si può cambiare di nuovo.
var doctrine: int = 0
var doctrine_ready_at: int = 0
## Passo da cui la stirpe ha pronta un'altra nave.
var ship_ready_at: int = 0
## Interventi rimasti (come quelli del giocatore nel sistema che osserva).
var energy: float = 3.0
## Quanto cura il suo sistema in questo momento: moltiplica le occasioni che la vita ha di accendersi lì.
var care: float = 1.0
var ships_sent: int = 0
var saves: int = 0


func _init(p_id: int, p_name: String, p_bot: bool, p_color: Color) -> void:
	id = p_id
	display_name = p_name
	bot = p_bot
	color = p_color
