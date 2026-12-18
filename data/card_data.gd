class_name CardData
extends Resource
## Una carta della partita. Solo dati: che cosa fa lo decide MatchSim leggendo `id`.

enum Deck { TACTICAL, EVENT, THREAT, IMPRINT }
enum Branch { EXPANSION, BIOLOGY, TECHNOLOGY, ANOMALY }
## Le quattro risorse, nell'ordine della barra dei costi.
enum Res { MATTER, BIOMASS, ENERGY, DATA }

const BRANCH_NAMES: Array[String] = ["Espansione", "Biologia", "Tecnologia", "Anomalia"]
const BRANCH_KEYS: Array[String] = ["espansione", "biologia", "tecnologia", "anomalia"]
const DECK_NAMES: Array[String] = ["Tattico", "Evento cosmico", "Minaccia IA", "Imprinting"]
const DECK_KEYS: Array[String] = ["tattico", "evento", "minaccia", "imprinting"]
const RES_NAMES: Array[String] = ["Materia", "Biomassa", "Energia", "Dati"]

@export var id: StringName = &""
@export var title: String = ""
@export var deck: Deck = Deck.TACTICAL
@export var branch: Branch = Branch.BIOLOGY
## Da quale Atto (1..4) si può giocare: prima resta coperta.
@export_range(1, 4) var tier: int = 1
## Costo in Materia, Biomassa, Energia, Dati.
@export var cost: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Di quanto alza (o abbassa) la firma letta dall'IA Equilibratrice.
@export var signature_delta: int = 0
@export var text: String = ""
## Carta debole: si può togliere dal mazzo per sempre.
@export var purge: bool = false
## Ricordo di un ciclo passato: forte, ma l'IA la sente.
@export var scar: bool = false
## Maledetta: bottino ad alto rischio.
@export var cursed: bool = false


## Nome del file dell'illustrazione, come da specifica: card_<ramo>_<id>_front.
func front_asset() -> String:
	return "card_%s_%s_front" % [BRANCH_KEYS[branch], id]


## Nome del file del retro: uno per mazzo.
func back_asset() -> String:
	return "card_%s_back" % DECK_KEYS[deck]


func cost_text() -> String:
	var parts: PackedStringArray = []
	for r: int in 4:
		if cost[r] > 0:
			parts.append("%d %s" % [cost[r], RES_NAMES[r]])
	return ", ".join(parts) if not parts.is_empty() else "gratis"
