class_name MatchSeat
extends RefCounted
## Il posto al tavolo di un giardiniere: risorse, mazzo, mano, firma letta dall'IA.

var gardener: int = 0
## Materia, Biomassa, Energia, Dati.
var resources: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var draw: Array[StringName] = []
var hand: Array[StringName] = []
var discard: Array[StringName] = []
## Quanto si fa notare dall'IA Equilibratrice.
var signature: float = 0.0
## Carta scelta per quest'Epoca: indice nella mano, -1 non ancora scelta, -2 passa.
var chosen: int = -1
var purged: bool = false
## Mossa fissa o speciale scelta per quest'Epoca (vale quando chosen == MatchSim.MOVE).
var move: StringName = &""
## Mosse speciali vinte a fine Atto: ognuna si usa una volta.
var specials: Array[StringName] = []
## Dove va la nave della carta scelta (-1 = decide la carta: il sistema più vicino).
var target: int = -1
## Quanto ha prodotto all'inizio di quest'Epoca, per risorsa.
var last_gain: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var shield: bool = false
## Epoche in cui l'evento non danneggia (Adattamento).
var adapted: int = 0
var deflect: bool = false
var ark: bool = false
var quarantined: bool = false
var pruned: bool = false
var knows_threat: bool = false
var imprints: Array[StringName] = []
## Le tre carte tra cui scegliere a fine Atto (vuoto = niente da scegliere).
var loot: Array[StringName] = []
var last_played: StringName = &""
var ships: int = 0
## Quante carte ha giocato per ramo: decide il tratto che lascerà in eredità.
var played_by_branch: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var losses: int = 0


func has_imprint(id: StringName) -> bool:
	return imprints.has(id)


func can_pay(cost: PackedInt32Array) -> bool:
	for r: int in 4:
		if resources[r] < cost[r]:
			return false
	return true


func pay(cost: PackedInt32Array) -> void:
	for r: int in 4:
		resources[r] -= cost[r]


func deck_size() -> int:
	return draw.size() + hand.size() + discard.size()
