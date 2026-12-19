class_name TableGame
extends RefCounted
## Le regole del gioco da tavolo sul pianeta: si tirano i dadi, le caselle con quel numero danno risorse a chi ha
## fondato sui loro angoli, e con le risorse si costruiscono sentieri, avamposti e città. Vince chi arriva a 10 punti.
## Ogni azione passa da command(): stesso seme + stesso registro = stessa partita (è lo schema per giocare in rete).
## Solo matematica: niente nodi, niente grafica.

## EXTRA (costruzione straordinaria, solo con 5 e 6 giocatori) sta in fondo: i numeri delle altre fasi non cambiano.
enum Phase { ORDER, SYSTEM, SPOT, TRAIL, ROLL, DISCARD, RAIDER, MAIN, OVER, EXTRA }
enum Dev { GUARD, FINDING, TRAILS, PLENTY, MONOPOLY }

const DEV_NAMES: Array[String] = ["Guardiano", "Scoperta", "Due rotte", "Abbondanza", "Monopolio"]
const DEV_TEXT: Array[String] = [
	"Sposti il Razziatore e rubi una risorsa. Tre Guardiani: guardia più grande, 2 punti.",
	"Vale 1 punto. Resta nascosta fino alla fine.",
	"Costruisci subito due rotte senza pagare.",
	"Prendi due risorse a scelta dalla riserva.",
	"Scegli una risorsa: tutti i rivali ti danno quelle che hanno.",
]
const DEV_MIX: Array[int] = [14, 5, 2, 2, 2]
## Con 5 e 6 giocatori (plancia grande): 34 carte di gioco e 24 carte per risorsa nella riserva.
const BIG_DEV_MIX: Array[int] = [20, 5, 3, 3, 3]
const BIG_BANK_EACH: int = 24
## Da quanti giocatori in su si usa la plancia grande e c'è la costruzione straordinaria; e quanti al massimo.
const BIG_FROM: int = 5
const MAX_PLAYERS: int = 6
## Gli eventi cosmici sul 7 (regola a scelta): uno per bioma, nell'ordine di TableSystem.Biome.
const EVENT_NAMES: Array[String] = ["Tempesta di spore", "Brillamento coronale", "Eco dei Razziatori", "Stasi gravitazionale"]
const EVENT_TEXT: Array[String] = [
	"Ogni avamposto accanto a Selva o Bassopiano libera dal Razziatore dà 1 risorsa di quella casella (al massimo 2 a testa).",
	"Chi ha più di 4 tra Metalli e Argilla ne perde 1 e riceve 1 della risorsa che ha di meno tra le altre tre.",
	"Chi è stato derubato paga la prossima rotta una risorsa in meno; l'approdo 2 a 1 più vicino al Razziatore chiude fino al prossimo 7.",
	"Al prossimo 7 il Razziatore non può tornare sulla casella lasciata; un approdo del rivale più avanti chiude fino al prossimo 7.",
]
const COST_TRAIL: Array[int] = [1, 0, 0, 1, 0]
const COST_OUTPOST: Array[int] = [1, 1, 1, 1, 0]
const COST_CITY: Array[int] = [0, 0, 2, 0, 3]
const COST_DEV: Array[int] = [0, 1, 1, 0, 1]
## Espansione Navigatori: la Navetta costa 1 Biomassa e 1 Fibre; ognuno ne ha 15.
const COST_SHIP: Array[int] = [1, 1, 0, 0, 0]
const SHIPS: int = 15
## Punti per il primo avamposto fondato su ogni Frammento (una volta per giocatore e per Frammento).
const ISLAND_POINTS: int = 2
const EXPANSION_NAMES: Array[String] = ["Gioco base", "Navigatori", "Città e Cavalieri", "Pirati ed Esploratori"]
const EXPANSION_TEXT: Array[String] = [
	"La plancia classica di 19 caselle.",
	"Plancia più grande con il Vuoto in mezzo: le Navette lo attraversano, i Frammenti danno 2 punti a chi ci arriva, i Giacimenti danno una risorsa a scelta e il Corsaro ferma le Navette.",
	"Le città producono Merci per gli Sviluppi e le Metropoli, le Sentinelle difendono dalla Flotta degli invasori, e le carte progresso si pescano con il dado degli eventi. Si vince a 13 punti.",
	"Una terra di casa e tanti Settori inesplorati: dagli Spazioporti partono le Navette che scoprono il Vuoto, portano Pionieri, Equipaggi, Plasma e Spezie, e tengono testa al Corsaro. Niente città né carte: si vince a 17 punti con tre missioni.",
]
const BANK_EACH: int = 19
const TRAILS: int = 15
const OUTPOSTS: int = 5
const CITIES: int = 4
const GOAL: int = 10
const HAND_LIMIT: int = 7
const ROUTE_MIN: int = 5
const GUARD_MIN: int = 3

var board: TableBoard
var seed_used: int = 0
var players: int = 4
var names := PackedStringArray()
var phase: Phase = Phase.ORDER
var current: int = 0
var turn: int = 0
var winner: int = -1
var dice := Vector2i.ZERO
## Cresce a ogni tiro: chi disegna capisce che c'è un tiro nuovo.
var roll_serial: int = 0
## Che cosa ha dato l'ultimo tiro: x casella, y giocatore, z risorsa, w quante.
var last_gains: Array[Vector4i] = []
var hand: Array[PackedInt32Array] = []
var bank := PackedInt32Array()
var vertex_owner := PackedInt32Array()
## 0 = vuoto, 1 = avamposto, 2 = città.
var vertex_level := PackedInt32Array()
var edge_owner := PackedInt32Array()
var trails_left := PackedInt32Array()
var outposts_left := PackedInt32Array()
var cities_left := PackedInt32Array()
## Carte che si possono giocare, e carte comprate in questo turno (si giocano dal prossimo).
var devs: Array[PackedInt32Array] = []
var fresh: Array[PackedInt32Array] = []
var guards := PackedInt32Array()
var deck := PackedInt32Array()
var dev_played: bool = false
var free_trails: int = 0
var raider_hex: int = -1
var discard_need := PackedInt32Array()
var route_len := PackedInt32Array()
var route_holder: int = -1
var guard_holder: int = -1
var order := PackedInt32Array()
## Il tiro iniziale di ognuno (0 = non ha ancora tirato) e chi è ancora in gara per cominciare.
var start_roll := PackedInt32Array()
## I tre sistemi solari proposti e quello scelto da chi ha vinto il tiro (-1 = non ancora).
var offers: Array[Dictionary] = []
var system: int = -1
var contenders := PackedInt32Array()
var setup_index: int = 0
var last_spot: int = -1
## La proposta di scambio in attesa di risposta: from, to, give, get (vuoto = nessuna). E quante ne sono partite nel turno.
var offer: Dictionary = {}
var offers_this_turn: int = 0
## Il registro dei comandi accettati, e la cronaca in parole.
var record: Array[Dictionary] = []
var events: Array[String] = []

## Regola a scelta «eventi cosmici sul 7»: si accende con il verbo "events" prima del primo tiro iniziale.
var events_on: bool = false
## I punti che servono per vincere: 10 di regola, si cambiano con il verbo "goal" prima del primo tiro iniziale.
var goal: int = GOAL
## L'approdo chiuso da un evento (indice in board.harbor_edge, -1 = nessuno): riapre al prossimo 7 tirato.
var closed_harbor: int = -1
## La casella dove il Razziatore non può tornare al prossimo 7 tirato (-1 = nessuna).
var banned_hex: int = -1
## 1 = il giocatore ha un contratto di recupero: la sua prossima rotta pagata costa una risorsa in meno.
var contract := PackedInt32Array()
## L'ultimo evento cosmico: turn, biome, name, text (vuoto = nessuno finora).
var last_event: Dictionary = {}
## Quante volte è uscito ogni totale nei tiri di produzione (indice = somma dei dadi, da 2 a 12).
var roll_counts := PackedInt32Array()
## Vero mentre si risolve un 7 tirato (non un Guardiano): solo allora vale la casella vietata e scatta l'evento.
var raider_from_seven: bool = false

## Espansione scelta prima del primo tiro iniziale con il verbo "expansion": 0 = gioco base, 1 = Navigatori,
## 2 = Città e Cavalieri (TableKnights). Se ne gioca una alla volta.
var expansion: int = 0
## 1 = il pezzo su quel lato è una Navetta (il padrone sta in edge_owner); 0 = rotta di terra o lato vuoto.
var edge_ship := PackedByteArray()
## Il turno in cui la Navetta su quel lato è stata costruita o spostata (0 = fondazione, -1 = nessuna Navetta).
var ship_turn := PackedInt32Array()
var ships_left := PackedInt32Array()
## Vero se chi è di turno ha già spostato una Navetta in questo turno.
var ship_moved: bool = false
## La casella di Vuoto dove sta il Corsaro (-1 = fuori dalla plancia, come a inizio partita).
var pirate_hex: int = -1
## Quante risorse a scelta deve ancora prendere ogni giocatore dai Giacimenti (verbo "gold").
var gold_due := PackedInt32Array()
## Che cosa hanno dato i Giacimenti all'ultimo tiro: x casella, y giocatore, z quante risorse a scelta.
var last_gold: Array[Vector3i] = []
## Quante risorse ha preso finora ogni giocatore dai Giacimenti.
var gold_taken := PackedInt32Array()
## I punti dei Frammenti di ogni giocatore, e i Frammenti già raggiunti (bit i = Frammento i).
var island_bonus := PackedInt32Array()
var island_mask := PackedInt32Array()

## ---- Espansione 2 «Città e Cavalieri» (regole in TableKnights; tutto resta a zero con le altre espansioni) ----
## Le Merci in mano a ogni giocatore (Carta dati, Tessuto tecnico, Lega) e quelle della riserva.
var goods: Array[PackedInt32Array] = []
var goods_bank := PackedInt32Array()
## Il livello (0..5) di ogni giocatore nei tre rami: Scienza, Commercio, Difesa.
var improve: Array[PackedInt32Array] = []
## Per ogni ramo: chi ha la Metropoli (-1 = nessuno) e su quale città sta (-1 = non ancora messa).
var metro_holder := PackedInt32Array([-1, -1, -1])
var metro_vertex := PackedInt32Array([-1, -1, -1])
## Il dado rosso (uno dei due di produzione: è dice.y) e il dado degli eventi dell'ultimo tiro:
## -1 = non tirato, 0..2 = ramo uscito (Scienza, Commercio, Difesa), 3 = Flotta.
var red_die: int = 0
var event_die: int = -1
## Quanto è avanzata la Flotta (0..6: al settimo passo attacca e torna a 0), e se ha già attaccato una volta.
var fleet: int = 0
var first_attack: bool = false
## Attacchi della Flotta, attacchi respinti, città perse da ogni giocatore.
var attacks: int = 0
var repelled: int = 0
var sacked := PackedInt32Array()
## L'ultimo attacco: turn, strength, defence, won, each (forza di ognuno), heroes, losers (vuoto = nessuno finora).
var last_attack: Dictionary = {}
## Le Sentinelle, per angolo: padrone (-1 = nessuna), grado 1..3, attiva 0/1, turno in cui è stata attivata e
## turno in cui è stata promossa (-1 = mai).
var knight_owner := PackedInt32Array()
var knight_rank := PackedInt32Array()
var knight_active := PackedInt32Array()
var knight_turn := PackedInt32Array()
var knight_up := PackedInt32Array()
## 1 = la città su quell'angolo ha le Mura.
var walls := PackedInt32Array()
## Le carte progresso in mano a ogni giocatore (tipi TableKnights.Card, nell'ordine di pesca) e i tre mazzi
## (si pesca dal fondo dell'elenco; le carte giocate o scartate tornano in cima all'elenco, cioè sotto il mazzo).
var progress: Array[PackedInt32Array] = []
var progress_decks: Array[PackedInt32Array] = []
## Punti rivelati dalle carte progresso e gettoni Difensore di ogni giocatore.
var point_cards := PackedInt32Array()
var defender := PackedInt32Array()
## L'Emporio: la casella dove sta e chi lo possiede (-1 = non è in gioco).
var merchant_hex: int = -1
var merchant_owner: int = -1
## Gli indici di carta che chi è di turno scambia 2 a 1 fino a fine turno (Convoglio).
var convoy := PackedInt32Array()
## Le scelte in sospeso, in ordine: finché non è vuota vale solo il verbo della prima (TableKnights.PENDING_TEXT).
var pending: Array[Dictionary] = []
## A che punto è il tiro in corso (0 = finito; 1 Flotta, 2 carte, 3 produzione): riprende dopo ogni scelta.
var roll_stage: int = 0
## Durante uno scarto chiesto da una carta: chi riceve le carte (-1 = la riserva).
var discard_to: int = -1
var _discard_card: bool = false

## ---- Espansione 3 «Pirati ed Esploratori» (regole in TableExplorers; tutto resta a zero con le altre espansioni) ----
## Quante missioni sono accese (0..3, nell'ordine Covi, Plasma, Spezie): verbo "missions" prima del primo tiro.
var missions: int = 0
## I Crediti di ogni giocatore (non sono carte: non contano per il 7 e non si rubano) e quanti ne ha incassati in tutto.
var credits := PackedInt32Array()
var credits_earned := PackedInt32Array()
## Le Navette, una riga per Navetta (l'indice è il suo numero e non cambia mai): padrone, lato dove sta, passi che
## le restano in questo turno, carico (fino a due tra TableExplorers.Cargo).
var xship_owner := PackedInt32Array()
var xship_edge := PackedInt32Array()
var xship_moves := PackedInt32Array()
var xship_cargo: Array[PackedInt32Array] = []
## 1 = su quel Banco di plasma c'è un gettone da caricare (per casella).
var plasma_at := PackedByteArray()
## Gli Equipaggi sbarcati su ogni Covo: l'elenco dei padroni, nell'ordine di arrivo (per casella).
var lair_crews: Array[PackedInt32Array] = []
## Chi ha già lasciato un Equipaggio in ogni Colonia aliena (per casella, bit p = giocatore p).
var colony_crew := PackedInt32Array()
## I vantaggi delle Colonie che ogni giocatore ha (bit = TableExplorers.Perk).
var perks := PackedInt32Array()
## I punti di ogni giocatore sulle tre missioni: mission_points[p][m].
var mission_points: Array[PackedInt32Array] = []
## Vero se chi è di turno ha già usato il tributo gratis del Salvacondotto.
var tribute_used: bool = false
## L'ultimo scontro con il Corsaro: turn, p, ship, die, need, won (vuoto = nessuno finora).
var last_fight: Dictionary = {}
## L'ultimo settore scoperto: x casella, y giocatore, z terreno; reveal_serial cresce a ogni scoperta.
var last_reveal := Vector3i(-1, -1, -1)
var reveal_serial: int = 0
## I Crediti che l'ultimo tiro ha dato a ognuno (Giacimenti e consolazione).
var last_credits := PackedInt32Array()
## Conti per il resoconto: Covi conquistati, Plasma e Spezie consegnati da ognuno.
var lairs_conquered: int = 0
var plasma_delivered := PackedInt32Array()
var spice_delivered := PackedInt32Array()

## ---- 5 e 6 giocatori: costruzione straordinaria (fase EXTRA) ----
## Finito il turno di un giocatore gli altri, in ordine di posto, possono costruire o comprare una carta.
## extra_builder = chi può farlo adesso (-1 fuori dalla fase); extra_left = quanti devono ancora essere interpellati.
## `current` resta chi ha appena finito il turno finché la fase non si chiude.
var extra_builder: int = -1
var extra_left: int = 0

var _rng := RandomNumberGenerator.new()
var _raider_back: Phase = Phase.MAIN
var _opening_rolled: bool = false


func _init(game_seed: int = 1, player_names: PackedStringArray = PackedStringArray(["Tu", "Vael", "Orin", "Sita"])) -> void:
	seed_used = game_seed
	names = player_names
	players = names.size()
	# Con 5 e 6 giocatori si gioca sulla plancia grande, con più carte nella riserva e nel mazzo.
	board = TableBoard.make_big(game_seed) if big() else TableBoard.make(game_seed)
	offers = TableSystem.offers(game_seed, big())
	_rng.seed = game_seed * 7919 + 13
	raider_hex = board.waste
	bank.resize(TableBoard.RES_COUNT)
	bank.fill(bank_each())
	roll_counts.resize(13)
	contract.resize(players)
	vertex_owner.resize(board.vertex_pos.size())
	vertex_owner.fill(-1)
	vertex_level.resize(board.vertex_pos.size())
	edge_owner.resize(board.edge_a.size())
	edge_owner.fill(-1)
	edge_ship.resize(board.edge_a.size())
	ship_turn.resize(board.edge_a.size())
	ship_turn.fill(-1)
	gold_due.resize(players)
	gold_taken.resize(players)
	island_bonus.resize(players)
	island_mask.resize(players)
	goods_bank.resize(TableKnights.GOODS)
	goods_bank.fill(TableKnights.GOODS_EACH)
	sacked.resize(players)
	point_cards.resize(players)
	defender.resize(players)
	knight_owner.resize(board.vertex_pos.size())
	knight_owner.fill(-1)
	knight_rank.resize(board.vertex_pos.size())
	knight_active.resize(board.vertex_pos.size())
	knight_turn.resize(board.vertex_pos.size())
	knight_turn.fill(-1)
	knight_up.resize(board.vertex_pos.size())
	knight_up.fill(-1)
	walls.resize(board.vertex_pos.size())
	for p: int in players:
		goods.append(_zeros(TableKnights.GOODS))
		improve.append(_zeros(TableKnights.GOODS))
		progress.append(PackedInt32Array())
	for t: int in TableKnights.GOODS:
		progress_decks.append(PackedInt32Array())
	credits.resize(players)
	credits_earned.resize(players)
	perks.resize(players)
	last_credits.resize(players)
	plasma_delivered.resize(players)
	spice_delivered.resize(players)
	for p: int in players:
		mission_points.append(_zeros(TableExplorers.MISSIONS))
	for p: int in players:
		ships_left.append(SHIPS)
	for p: int in players:
		hand.append(_zeros(TableBoard.RES_COUNT))
		devs.append(_zeros(Dev.size()))
		fresh.append(_zeros(Dev.size()))
		trails_left.append(TRAILS)
		outposts_left.append(OUTPOSTS)
		cities_left.append(CITIES)
		guards.append(0)
		discard_need.append(0)
		route_len.append(0)
	var cards: Array = []
	var dev_mix: Array[int] = BIG_DEV_MIX if big() else DEV_MIX
	for kind: int in dev_mix.size():
		for i: int in dev_mix[kind]:
			cards.append(kind)
	TableBoard.shuffle(cards, _rng)
	for c: int in cards:
		deck.append(c)
	# Chi comincia lo decidono i dadi: tira ognuno, il più alto parte; a pari merito ritirano i pari.
	for p: int in players:
		start_roll.append(0)
		contenders.append(p)
	current = 0
	_say("Ognuno tira i dadi: comincia chi fa di più.")


static func replay(game_seed: int, commands: Array[Dictionary], player_names: PackedStringArray = PackedStringArray(["Tu", "Vael", "Orin", "Sita"])) -> TableGame:
	var g := TableGame.new(game_seed, player_names)
	for cmd: Dictionary in commands:
		g.command(cmd)
	return g


## L'unica porta: restituisce "" se il comando è stato eseguito, altrimenti il motivo del rifiuto.
func command(cmd: Dictionary) -> String:
	var why: String = _apply(cmd)
	if why == "":
		record.append(cmd.duplicate(true))
		if phase != Phase.ORDER and phase != Phase.SYSTEM and phase != Phase.SPOT and phase != Phase.TRAIL and phase != Phase.OVER and phase != Phase.EXTRA and pending.is_empty() and points(current) >= goal:
			winner = current
			phase = Phase.OVER
			_say("%s arriva a %d punti e vince." % [names[winner], points(winner)])
	return why


## Chi deve agire adesso (dopo un 7 può essere chi deve scartare).
func actor() -> int:
	if not pending.is_empty():
		return int(pending[0]["p"])
	if gold_pending():
		for i: int in players:
			if gold_due[(current + i) % players] > 0:
				return (current + i) % players
	if not offer.is_empty():
		return int(offer["to"])
	if phase == Phase.DISCARD:
		for p: int in players:
			if discard_need[p] > 0:
				return p
	if phase == Phase.EXTRA:
		return extra_builder
	return current


func digest() -> String:
	var state: Array = [phase, current, start_roll, order, system, offer, offers_this_turn, turn, hand, bank, vertex_owner, vertex_level, edge_owner, devs, fresh, guards, deck,
		raider_hex, route_holder, guard_holder, dice, events_on, goal, closed_harbor, banned_hex, contract, roll_counts,
		expansion, edge_ship, ship_turn, ships_left, ship_moved, pirate_hex, gold_due, gold_taken, island_bonus, island_mask]
	# Lo stato di Città e Cavalieri si aggiunge solo con quell'espansione: le altre impronte non cambiano.
	if expansion == TableKnights.ID:
		state.append_array(TableKnights.digest_state(self))
	elif expansion == TableExplorers.ID:
		state.append_array(TableExplorers.digest_state(self))
	# La costruzione straordinaria c'è solo con 5 e 6 giocatori: le impronte delle altre partite non cambiano.
	if big():
		state.append_array([extra_builder, extra_left])
	return str(state).md5_text()


# ---------------- Domande ----------------

## Vero con 5 e 6 giocatori: plancia grande, riserva e mazzo più ricchi, costruzione straordinaria a fine turno.
func big() -> bool:
	return players >= BIG_FROM


## Quante carte di ogni risorsa ha la riserva a inizio partita (19, oppure 24 con 5 e 6 giocatori).
func bank_each() -> int:
	return BIG_BANK_EACH if big() else BANK_EACH


## Che cosa può fare adesso il giocatore nella costruzione straordinaria: i verbi tra "build_trail",
## "build_outpost", "build_city", "buy_dev" per cui ha risorse, pezzi e un posto (vuoto = può solo passare, e in
## quel caso il gioco lo salta da solo). Vale la stessa domanda anche nel proprio turno.
func extra_options(p: int) -> PackedStringArray:
	var out := PackedStringArray()
	if trails_left[p] > 0 and can_pay(p, trail_cost(p)) and not trail_edges(p).is_empty():
		out.append("build_trail")
	if outposts_left[p] > 0 and can_pay(p, COST_OUTPOST) and not outpost_spots(p).is_empty():
		out.append("build_outpost")
	if cities_left[p] > 0 and can_pay(p, COST_CITY) and not city_spots(p).is_empty():
		out.append("build_city")
	if not deck.is_empty() and can_pay(p, COST_DEV):
		out.append("buy_dev")
	return out


func hand_total(p: int) -> int:
	var total: int = 0
	for n: int in hand[p]:
		total += n
	# Con Città e Cavalieri le Merci contano come carte in mano (per il 7 e per i furti).
	for n: int in goods[p]:
		total += n
	return total


func dev_total(p: int) -> int:
	var total: int = 0
	for kind: int in Dev.size():
		total += devs[p][kind] + fresh[p][kind]
	return total


func can_pay(p: int, cost: Array[int]) -> bool:
	for r: int in TableBoard.RES_COUNT:
		if hand[p][r] < cost[r]:
			return false
	return true


## Punti veri, comprese le Scoperte nascoste.
func points(p: int) -> int:
	return public_points(p) + devs[p][Dev.FINDING] + fresh[p][Dev.FINDING]


## Punti che tutti vedono.
func public_points(p: int) -> int:
	var total: int = 0
	for v: int in vertex_owner.size():
		if vertex_owner[v] == p:
			total += vertex_level[v]
	total += island_bonus[p]
	if expansion == TableKnights.ID:
		total += TableKnights.extra_points(self, p)
	elif expansion == TableExplorers.ID:
		total += TableExplorers.extra_points(self, p)
	if route_holder == p:
		total += 2
	if guard_holder == p:
		total += 2
	return total


## Da dove vengono i punti del giocatore: outposts e cities sono punti (1 per avamposto, 2 per città; i pezzi sono in
## outpost_count e city_count), cards le Scoperte, longest e guard 2 oppure 0, islands i punti dei Frammenti
## (Navigatori: 2 per ogni Frammento raggiunto). Città e Cavalieri: metropolis (2 per Metropoli), defender (gettoni
## Difensore), progress (carte progresso da 1 punto), merchant (1 se ha l'Emporio). total è sempre points(p).
## Pirati ed Esploratori: le stesse chiavi più spaceports (2 per Spazioporto, uguale a cities), spaceport_count,
## missions (somma dei punti missione), mission_points (i tre conti), encomi (1 per Encomio).
func points_detail(p: int) -> Dictionary:
	var outpost_count: int = 0
	var city_count: int = 0
	for v: int in vertex_owner.size():
		if vertex_owner[v] == p:
			outpost_count += 1 if vertex_level[v] == 1 else 0
			city_count += 1 if vertex_level[v] == 2 else 0
	var total: int = points(p)
	if expansion == TableExplorers.ID:
		return TableExplorers.points_detail(self, p, outpost_count, city_count)
	return {
		"outposts": outpost_count, "cities": city_count * 2,
		"cards": total - public_points(p),
		"longest": 2 if route_holder == p else 0, "guard": 2 if guard_holder == p else 0,
		"islands": island_bonus[p],
		"metropolis": TableKnights.METRO_POINTS * metro_holder.count(p), "defender": defender[p],
		"progress": point_cards[p], "merchant": 1 if merchant_owner == p else 0,
		"total": total, "outpost_count": outpost_count, "city_count": city_count,
	}


## Vero se il giocatore ha costruito su uno dei due angoli dell'approdo.
func harbor_owned(index: int, p: int) -> bool:
	var e: int = board.harbor_edge[index]
	return vertex_owner[board.edge_a[e]] == p or vertex_owner[board.edge_b[e]] == p


## Quanto costa adesso una rotta al giocatore: con un contratto di recupero una delle due risorse è condonata
## (quella che ha di meno; a pari merito la prima del costo).
func trail_cost(p: int) -> Array[int]:
	var cost: Array[int] = COST_TRAIL.duplicate()
	if contract[p] <= 0:
		return cost
	var waive: int = -1
	for r: int in TableBoard.RES_COUNT:
		if cost[r] > 0 and (waive == -1 or hand[p][r] < hand[p][waive]):
			waive = r
	if waive >= 0:
		cost[waive] -= 1
	return cost


## Vero se il Razziatore può andare su quella casella adesso.
func raider_allowed(hex: int) -> bool:
	if hex < 0 or hex >= board.hexes.size() or hex == raider_hex or board.sea[hex] == 1:
		return false
	return not (raider_from_seven and hex == banned_hex)


func raider_hexes() -> PackedInt32Array:
	var out := PackedInt32Array()
	for h: int in board.hexes.size():
		if raider_allowed(h):
			out.append(h)
	return out


## Quante carte uguali servono per averne una dalla riserva: 4, 3 con un approdo generico, 2 con quello giusto.
## Un approdo chiuso da un evento non conta.
func ratio(p: int, res: int) -> int:
	if expansion == TableKnights.ID and TableKnights.boosted(self, p, res):
		return 2
	var best: int = 4
	var shut_a: int = -1
	var shut_b: int = -1
	if closed_harbor >= 0 and closed_harbor < board.harbor_edge.size():
		shut_a = board.edge_a[board.harbor_edge[closed_harbor]]
		shut_b = board.edge_b[board.harbor_edge[closed_harbor]]
	for v: int in vertex_owner.size():
		if vertex_owner[v] != p or v == shut_a or v == shut_b:
			continue
		var kind: int = board.vertex_harbor[v]
		if kind == res:
			return 2
		if kind == TableBoard.ANY:
			best = 3
	return best


## Vero se nell'angolo si può fondare: è vuoto, tocca terra e nessun angolo vicino è occupato.
func spot_free(v: int) -> bool:
	if v < 0 or v >= vertex_owner.size() or vertex_owner[v] != -1:
		return false
	if expansion == TableKnights.ID:
		# Una Sentinella occupa l'angolo: lì non si fonda (ma non conta per la distanza tra avamposti).
		if knight_owner[v] != -1:
			return false
	elif expansion != 0 and not board.vertex_land(v):
		return false
	for n: int in board.vertex_neighbors[v]:
		if vertex_owner[n] != -1:
			return false
	return true


## Dove si può fondare durante la fondazione iniziale. Con i Navigatori solo sulla terra principale.
func free_spots() -> PackedInt32Array:
	if expansion == TableExplorers.ID:
		return TableExplorers.setup_spots(self)
	var out := PackedInt32Array()
	for v: int in vertex_owner.size():
		if spot_free(v) and (expansion == 0 or board.vertex_island(v) == 0):
			out.append(v)
	return out


## Dove il giocatore può fondare un avamposto: angoli liberi raggiunti da una sua rotta o da una sua Navetta.
func outpost_spots(p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in vertex_owner.size():
		if spot_free(v) and _touches(p, v, -1, -1):
			out.append(v)
	return out


func city_spots(p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in vertex_owner.size():
		if vertex_owner[v] == p and vertex_level[v] == 1:
			out.append(v)
	return out


## Dove il giocatore può stendere un sentiero: lati liberi che continuano la sua rete.
func trail_edges(p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for e: int in edge_owner.size():
		if edge_owner[e] == -1 and (expansion == 0 or board.edge_land(e)) and (_reaches(p, board.edge_a[e], e) or _reaches(p, board.edge_b[e], e)):
			out.append(e)
	return out


## I lati dove può andare la rotta di terra dopo l'avamposto appena fondato.
func setup_edges() -> PackedInt32Array:
	var out := PackedInt32Array()
	if last_spot >= 0:
		for e: int in board.vertex_edges[last_spot]:
			if edge_owner[e] == -1 and (expansion == 0 or board.edge_land(e)):
				out.append(e)
	return out


# ---------------- Domande dei Navigatori ----------------

## I lati dove, al posto della rotta, può andare una Navetta dopo l'avamposto appena fondato (vuoto senza espansione).
func setup_ship_edges() -> PackedInt32Array:
	if expansion == TableExplorers.ID:
		return TableExplorers.setup_ship_edges(self)
	var out := PackedInt32Array()
	if expansion == 1 and last_spot >= 0:
		for e: int in board.vertex_edges[last_spot]:
			if edge_owner[e] == -1 and board.edge_sea(e):
				out.append(e)
	return out


## Vero se il Corsaro sta su una casella che tocca quel lato: lì le Navette non si costruiscono e non si muovono.
func pirate_near(e: int) -> bool:
	return pirate_hex >= 0 and board.edge_hexes[e].has(pirate_hex)


## Dove il giocatore può mettere una Navetta adesso: lati liberi che toccano il Vuoto, lontani dal Corsaro, che
## partono da un suo avamposto o città o continuano una sua Navetta. `without` = una Navetta da considerare tolta
## (serve per lo spostamento). Non guarda costo, pezzi rimasti né fase.
func ship_edges(p: int, without: int = -1) -> PackedInt32Array:
	var out := PackedInt32Array()
	if expansion != 1:
		return out
	for e: int in edge_owner.size():
		if ship_why(p, e, without) == "":
			out.append(e)
	return out


## Perché lì il giocatore non può mettere una Navetta ("" = può).
func ship_why(p: int, e: int, without: int = -1) -> String:
	if expansion != 1:
		return "Le Navette ci sono solo con l'espansione Navigatori."
	if e < 0 or e >= edge_owner.size() or e == without or edge_owner[e] != -1:
		return "Quel lato è occupato."
	if not board.edge_sea(e):
		return "La Navetta viaggia nel Vuoto: serve un lato che lo tocca."
	if pirate_near(e):
		return "Il Corsaro blocca quel lato."
	if not _ship_reaches(p, board.edge_a[e], e, without) and not _ship_reaches(p, board.edge_b[e], e, without):
		return "La Navetta deve partire da un tuo avamposto o continuare una tua Navetta."
	return ""


## Vero se quella Navetta si può spostare (a parte il limite di una per turno): è del giocatore, non è stata
## costruita o spostata in questo turno, il Corsaro non la tocca, e ha un capo aperto (un capo che non tocca né
## un suo avamposto o città né un'altra sua Navetta).
func ship_free(p: int, e: int) -> bool:
	return _ship_stuck(p, e) == ""


## Le Navette che chi è di turno può spostare adesso (hanno anche almeno un lato dove andare).
func movable_ships(p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if expansion != 1 or phase != Phase.MAIN or p != current or ship_moved or gold_pending() or not offer.is_empty():
		return out
	for e: int in edge_owner.size():
		if edge_owner[e] == p and edge_ship[e] == 1 and ship_free(p, e) and not ship_edges(p, e).is_empty():
			out.append(e)
	return out


## Dove può andare quella Navetta: i lati dove il giocatore potrebbe costruirne una adesso, con lei tolta.
func ship_moves(p: int, from: int) -> PackedInt32Array:
	if expansion != 1 or not ship_free(p, from):
		return PackedInt32Array()
	return ship_edges(p, from)


## Vero se chi deve muovere il Razziatore può scegliere di muovere invece il Corsaro (verbo "pirate").
func can_pirate() -> bool:
	return (expansion == 1 or expansion == TableExplorers.ID) and phase == Phase.RAIDER


## Vero se il Corsaro può andare su quella casella: è Vuoto e non è dove sta già.
func pirate_allowed(hex: int) -> bool:
	return (expansion == 1 or expansion == TableExplorers.ID) and hex >= 0 and hex < board.hexes.size() and board.sea[hex] == 1 and hex != pirate_hex


func pirate_hexes() -> PackedInt32Array:
	var out := PackedInt32Array()
	for h: int in board.hexes.size():
		if pirate_allowed(h):
			out.append(h)
	return out


## Chi si può derubare mettendo il Corsaro su una casella: chi ha una Navetta su un suo lato e ha risorse in mano.
func pirate_victims(hex: int, p: int) -> PackedInt32Array:
	if expansion == TableExplorers.ID:
		return TableExplorers.pirate_victims(self, hex, p)
	var out := PackedInt32Array()
	if hex < 0 or hex >= board.hexes.size():
		return out
	for e: int in board.hex_edges[hex]:
		var o: int = edge_owner[e]
		if edge_ship[e] == 1 and o >= 0 and o != p and hand_total(o) > 0 and not out.has(o):
			out.append(o)
	return out


## Vero finché qualcuno deve ancora scegliere le risorse dei Giacimenti: fino ad allora vale solo il verbo "gold".
func gold_pending() -> bool:
	for q: int in players:
		if gold_due[q] > 0:
			return true
	return false


## Vero se il giocatore ha già fondato su quel Frammento (e ne ha preso i punti).
func island_found(p: int, island: int) -> bool:
	return island > 0 and (island_mask[p] & (1 << island)) != 0


## Quante Navette ha sulla plancia il giocatore.
func ships_built(p: int) -> int:
	return SHIPS - ships_left[p]


## Quanto rendono al giocatore i Giacimenti (somma delle probabilità dei numeri, come production()).
func gold_production(p: int) -> int:
	var out: int = 0
	for h: int in board.hexes.size():
		if board.terrain[h] != TableBoard.Terrain.GOLD:
			continue
		for v: int in board.hex_vertices[h]:
			if vertex_owner[v] == p:
				out += vertex_level[v] * TableBoard.pips(board.token[h])
	return out


## Chi si può derubare mettendo il Razziatore su una casella.
func raider_victims(hex: int, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in board.hex_vertices[hex]:
		var o: int = vertex_owner[v]
		if o >= 0 and o != p and hand_total(o) > 0 and not out.has(o):
			out.append(o)
	return out


## Quanto rende ogni risorsa al giocatore (somma delle probabilità dei numeri).
func production(p: int) -> PackedInt32Array:
	var out: PackedInt32Array = _zeros(TableBoard.RES_COUNT)
	for h: int in board.hexes.size():
		if board.terrain[h] >= TableBoard.RES_COUNT:
			continue
		for v: int in board.hex_vertices[h]:
			if vertex_owner[v] == p:
				out[board.terrain[h]] += vertex_level[v] * TableBoard.pips(board.token[h])
	return out


# ---------------- Regole ----------------

func _apply(cmd: Dictionary) -> String:
	var p: int = int(cmd.get("p", -1))
	var verb: String = str(cmd.get("verb", ""))
	var at: int = int(cmd.get("at", -1))
	if phase == Phase.OVER:
		return "La partita è finita."
	if p < 0 or p >= players:
		return "Giocatore sconosciuto."
	if verb == "expansion":
		return _set_expansion(int(cmd.get("id", 0)))
	if verb == "missions":
		return TableExplorers.set_missions(self, int(cmd.get("count", TableExplorers.MISSIONS)))
	if expansion == TableKnights.ID:
		var special: String = TableKnights.apply(self, p, verb, cmd)
		if special != TableKnights.PASS:
			return special
	elif expansion == TableExplorers.ID:
		var explorer: String = TableExplorers.apply(self, p, verb, cmd)
		if explorer != TableExplorers.PASS:
			return explorer
	if verb == "gold" or gold_pending():
		return _gold(p, int(cmd.get("res", -1))) if verb == "gold" else "Prima si scelgono le risorse dei Giacimenti."
	if verb == "discard":
		return _discard(p, cmd.get("cards", []))
	if verb == "answer":
		return _answer(p, bool(cmd.get("yes", false)))
	if verb == "events":
		return _set_events(bool(cmd.get("on", false)))
	if verb == "goal":
		return _set_goal(int(cmd.get("points", GOAL)))
	if not offer.is_empty():
		return "C'è una proposta di scambio in attesa di risposta."
	if phase == Phase.EXTRA:
		return _extra(p, verb, at)
	if p != current:
		return "Non è il tuo turno."
	match verb:
		"start_roll":
			return _start_roll(p)
		"system":
			return _choose_system(p, at)
		"spot":
			return _setup_spot(p, at)
		"trail":
			return _setup_piece(p, at, false)
		"ship":
			return _setup_piece(p, at, true)
		"build_ship":
			return _build_ship(p, at)
		"move_ship":
			return _move_ship(p, int(cmd.get("from", -1)), at)
		"pirate":
			return _pirate(p, at, int(cmd.get("victim", -1)))
		"roll":
			return _roll(p)
		"raider":
			return _raid(p, at, int(cmd.get("victim", -1)))
		"build_trail":
			return _build_trail(p, at)
		"build_outpost":
			return _build_outpost(p, at)
		"build_city":
			return _build_city(p, at)
		"buy_dev":
			return _buy_dev(p)
		"dev":
			return _play_dev(p, int(cmd.get("kind", -1)), int(cmd.get("a", -1)), int(cmd.get("b", -1)))
		"bank":
			return _bank(p, int(cmd.get("give", -1)), int(cmd.get("get", -1)))
		"offer":
			return _offer(p, int(cmd.get("with", -1)), cmd.get("give", []), cmd.get("get", []))
		"end":
			return _end(p)
	return "Comando sconosciuto."


## I punti per vincere si decidono prima che qualcuno tiri: da 5 a 20.
func _set_goal(points_wanted: int) -> String:
	if phase != Phase.ORDER or _opening_rolled:
		return "I punti per vincere si decidono prima del primo tiro."
	if points_wanted < 5 or points_wanted > 20:
		return "I punti per vincere vanno da 5 a 20."
	goal = points_wanted
	_say("Si vince a %d punti." % goal)
	return ""


## L'espansione si decide prima che qualcuno tiri: la può dare qualunque posto. 0 = gioco base, 1 = Navigatori.
func _set_expansion(id: int) -> String:
	if phase != Phase.ORDER or _opening_rolled:
		return "L'espansione si decide prima del primo tiro."
	if id < 0 or id >= EXPANSION_NAMES.size():
		return "Questa espansione non c'è ancora."
	if id != 0 and big():
		return "Con 5 o 6 giocatori si gioca solo il gioco base: le espansioni sono per 2-4 giocatori."
	# Pirati ed Esploratori: tre missioni e 17 punti, se nessuno ha già scelto altro; spegnendola si torna a 10.
	if id != TableExplorers.ID and expansion == TableExplorers.ID:
		if goal == TableExplorers.GOALS[missions]:
			goal = GOAL
		missions = 0
	# Città e Cavalieri si vince a 13 punti, se nessuno ha già scelto altro; spegnendola si torna a 10.
	if id == TableKnights.ID and expansion != id and goal == GOAL:
		goal = TableKnights.GOAL
	elif id != TableKnights.ID and expansion == TableKnights.ID and goal == TableKnights.GOAL:
		goal = GOAL
	if id == TableExplorers.ID and expansion != id:
		missions = TableExplorers.MISSIONS
		if goal == GOAL:
			goal = TableExplorers.GOALS[missions]
	expansion = id
	if id == TableKnights.ID or id == TableExplorers.ID:
		events_on = false
	_say("Si gioca con: %s." % EXPANSION_NAMES[id])
	return ""


## La regola degli eventi cosmici si decide prima che qualcuno tiri: la può dare qualunque posto.
func _set_events(on: bool) -> String:
	if phase != Phase.ORDER or _opening_rolled:
		return "Gli eventi cosmici si decidono prima del primo tiro."
	if on and expansion == TableKnights.ID:
		return "Con Città e Cavalieri gli eventi cosmici non si usano."
	if on and expansion == TableExplorers.ID:
		return "Con Pirati ed Esploratori gli eventi cosmici non si usano."
	events_on = on
	_say("Eventi cosmici sul 7: %s." % ("accesi" if on else "spenti"))
	return ""


func _start_roll(p: int) -> String:
	if phase != Phase.ORDER:
		return "L'ordine è già deciso."
	_opening_rolled = true
	dice = Vector2i(_rng.randi_range(1, 6), _rng.randi_range(1, 6))
	start_roll[p] = dice.x + dice.y
	_say("%s tira %d." % [names[p], start_roll[p]])
	for q: int in contenders:
		if start_roll[q] == 0:
			current = q
			return ""
	var top: int = 0
	for q: int in contenders:
		top = maxi(top, start_roll[q])
	var tied := PackedInt32Array()
	for q: int in contenders:
		if start_roll[q] == top:
			tied.append(q)
	if tied.size() > 1:
		contenders = tied
		for q: int in tied:
			start_roll[q] = 0
		current = tied[0]
		_say("Pari merito: ritirano i pari.")
		return ""
	# Si gioca in giro a partire da chi ha vinto; la seconda fondazione si fa in ordine inverso.
	for i: int in players:
		order.append((tied[0] + i) % players)
	for i: int in players:
		order.append(order[players - 1 - i])
	current = order[0]
	phase = Phase.SYSTEM
	dice = Vector2i.ZERO
	_say("%s ha vinto il tiro: sceglie il sistema solare." % names[current])
	return ""


## Chi ha vinto il tiro sceglie dove si gioca: il sistema decide caselle e approdi, e la plancia nasce adesso.
func _choose_system(p: int, index: int) -> String:
	if phase != Phase.SYSTEM:
		return "Il sistema è già scelto."
	if index < 0 or index >= offers.size():
		return "Sistema non valido."
	system = index
	var chosen: Dictionary = offers[index]
	board = TableBoard.make(seed_used, chosen["mix"], chosen["harbors"], chosen["drop"], expansion, missions, big())
	raider_hex = board.waste
	if expansion != 0:
		# La plancia dell'espansione ha più angoli e lati: le tabelle dei pezzi si rifanno sulla sua misura.
		vertex_owner.resize(board.vertex_pos.size())
		vertex_owner.fill(-1)
		vertex_level.resize(board.vertex_pos.size())
		vertex_level.fill(0)
		edge_owner.resize(board.edge_a.size())
		edge_owner.fill(-1)
		edge_ship.resize(board.edge_a.size())
		edge_ship.fill(0)
		ship_turn.resize(board.edge_a.size())
		ship_turn.fill(-1)
	if expansion == TableKnights.ID:
		TableKnights.prepare(self)
	elif expansion == TableExplorers.ID:
		TableExplorers.prepare(self)
	phase = Phase.SPOT
	_say("%s sceglie %s. Comincia la fondazione." % [names[p], chosen["name"]])
	return ""


func _setup_spot(p: int, v: int) -> String:
	if phase != Phase.SPOT:
		return "Non è il momento di fondare."
	if not spot_free(v):
		return "Lì non si può: è occupato o troppo vicino a un altro avamposto."
	if expansion != 0 and board.vertex_island(v) != 0:
		return "I primi avamposti si fondano sulla terra principale."
	vertex_owner[v] = p
	last_spot = v
	phase = Phase.TRAIL
	# Città e Cavalieri: la seconda fondazione è una città.
	if expansion == TableKnights.ID and setup_index >= players:
		vertex_level[v] = 2
		cities_left[p] -= 1
		_say("%s fonda una città." % names[p])
		return ""
	vertex_level[v] = 1
	outposts_left[p] -= 1
	_say("%s fonda un avamposto." % names[p])
	return ""


## Il pezzo che segue ogni avamposto iniziale: una rotta di terra ("trail") o, con i Navigatori, una Navetta ("ship").
func _setup_piece(p: int, e: int, ship: bool) -> String:
	if phase != Phase.TRAIL:
		return "Non è il momento della rotta."
	if ship:
		if expansion != 1:
			return "Le Navette ci sono solo con l'espansione Navigatori."
		if not setup_ship_edges().has(e):
			return "La Navetta deve partire dall'avamposto appena fondato, su un lato che tocca il Vuoto."
		edge_owner[e] = p
		edge_ship[e] = 1
		ship_turn[e] = 0
		ships_left[p] -= 1
	else:
		if not setup_edges().has(e):
			return "La rotta deve partire dall'avamposto appena fondato."
		edge_owner[e] = p
		trails_left[p] -= 1
	_setup_done(p)
	return ""


## Chiude una fondazione iniziale (dopo la rotta o la Navetta): risorse della seconda, poi tocca al prossimo.
func _setup_done(p: int) -> void:
	# La seconda fondazione porta subito una risorsa per ogni casella vicina.
	if setup_index >= players:
		for h: int in board.vertex_hexes[last_spot]:
			var t: int = board.terrain[h]
			if t < TableBoard.RES_COUNT and bank[t] > 0:
				bank[t] -= 1
				hand[p][t] += 1
	setup_index += 1
	last_spot = -1
	if setup_index >= order.size():
		current = order[0]
		phase = Phase.ROLL
		turn = 1
		_update_routes()
		_say("Le fondazioni sono fatte. Tocca a %s." % names[current])
	else:
		current = order[setup_index]
		phase = Phase.SPOT


func _roll(p: int) -> String:
	if expansion == TableKnights.ID:
		return TableKnights.roll(self, p)
	if phase != Phase.ROLL:
		return "Hai già tirato."
	dice = Vector2i(_rng.randi_range(1, 6), _rng.randi_range(1, 6))
	roll_serial += 1
	last_gains.clear()
	last_gold.clear()
	var total: int = dice.x + dice.y
	roll_counts[total] += 1
	if total == 7:
		raider_from_seven = true
		var someone: bool = false
		for q: int in players:
			discard_need[q] = hand_total(q) / 2 if hand_total(q) > HAND_LIMIT else 0
			someone = someone or discard_need[q] > 0
		_raider_back = Phase.MAIN
		phase = Phase.DISCARD if someone else Phase.RAIDER
		_say("%s tira 7: si muove il Razziatore." % names[p])
	else:
		_produce(total)
		phase = Phase.MAIN
		_say("%s tira %d." % [names[p], total])
	return ""


func _produce(total: int) -> void:
	var want: Array[PackedInt32Array] = []
	for q: int in players:
		want.append(_zeros(TableBoard.RES_COUNT))
	var gains: Array[Vector4i] = []
	for h: int in board.hexes.size():
		if board.token[h] != total or h == raider_hex:
			continue
		var r: int = board.terrain[h]
		if r == TableBoard.Terrain.GOLD:
			# Il Giacimento non dà una risorsa sua: ognuno sceglie dopo, una risorsa per avamposto e due per città.
			for v: int in board.hex_vertices[h]:
				var digger: int = vertex_owner[v]
				if digger >= 0:
					gold_due[digger] += vertex_level[v]
					last_gold.append(Vector3i(h, digger, vertex_level[v]))
			continue
		for v: int in board.hex_vertices[h]:
			var o: int = vertex_owner[v]
			if o >= 0:
				want[o][r] += vertex_level[v]
				gains.append(Vector4i(h, o, r, vertex_level[v]))
	for r: int in TableBoard.RES_COUNT:
		var asked: int = 0
		var takers: int = 0
		for q: int in players:
			asked += want[q][r]
			takers += 1 if want[q][r] > 0 else 0
		# Se la riserva non basta per tutti, nessuno riceve quella risorsa (se è uno solo, prende quel che c'è).
		if asked > bank[r]:
			if takers != 1:
				for q: int in players:
					want[q][r] = 0
				continue
			for q: int in players:
				want[q][r] = mini(want[q][r], bank[r])
		for q: int in players:
			hand[q][r] += want[q][r]
			bank[r] -= want[q][r]
	for gain: Vector4i in gains:
		if want[gain.y][gain.z] > 0:
			last_gains.append(gain)
	_gold_trim()


## Una risorsa a scelta dalla riserva per chi ne deve ancora prendere dai Giacimenti. Possono scegliere in
## qualunque ordine quelli che ne devono; actor() dice il primo in giro a partire da chi ha tirato.
func _gold(p: int, res: int) -> String:
	if gold_due[p] <= 0:
		return "Non hai risorse da scegliere dai Giacimenti."
	if not _is_res(res):
		return "Scegli una risorsa."
	if bank[res] <= 0:
		return "La riserva non ne ha più."
	bank[res] -= 1
	hand[p][res] += 1
	gold_due[p] -= 1
	gold_taken[p] += 1
	_say("%s prende 1 %s dal Giacimento." % [names[p], TableBoard.RES_NAMES[res]])
	_gold_trim()
	return ""


## Se la riserva è vuota del tutto non c'è niente da scegliere: i Giacimenti non danno altro.
func _gold_trim() -> void:
	for r: int in TableBoard.RES_COUNT:
		if bank[r] > 0:
			return
	gold_due.fill(0)


func _discard(p: int, cards: Array) -> String:
	if phase != Phase.DISCARD or discard_need[p] <= 0:
		return "Non devi scartare."
	if cards.size() != TableBoard.RES_COUNT:
		return "Scarto non valido."
	var total: int = 0
	for r: int in TableBoard.RES_COUNT:
		var n: int = int(cards[r])
		if n < 0 or n > hand[p][r]:
			return "Non hai quelle risorse."
		total += n
	if total != discard_need[p]:
		return "Devi scartarne %d." % discard_need[p]
	for r: int in TableBoard.RES_COUNT:
		hand[p][r] -= int(cards[r])
		bank[r] += int(cards[r])
	discard_need[p] = 0
	_say("%s scarta %d risorse." % [names[p], total])
	for q: int in players:
		if discard_need[q] > 0:
			return ""
	phase = Phase.RAIDER
	return ""


func _raid(p: int, hex: int, victim: int) -> String:
	if phase != Phase.RAIDER:
		return "Il Razziatore non si muove adesso."
	if hex < 0 or hex >= board.hexes.size() or hex == raider_hex:
		return "Il Razziatore deve cambiare casella."
	if board.sea[hex] == 1:
		return "Il Razziatore si muove solo sulla terra: nel Vuoto va il Corsaro."
	if not raider_allowed(hex):
		return "Stasi gravitazionale: il Razziatore non può tornare su quella casella."
	var victims: PackedInt32Array = raider_victims(hex, p)
	if not victims.is_empty() and not victims.has(victim):
		return "Scegli chi derubare."
	var left: int = raider_hex
	raider_hex = hex
	if victims.is_empty():
		_say("%s sposta il Razziatore." % names[p])
	else:
		_steal(p, victim)
		_say("%s sposta il Razziatore e ruba a %s." % [names[p], names[victim]])
	_seven_done(p, left, -1 if victims.is_empty() else victim)
	return ""


## Al posto del Razziatore, chi ha tirato 7 o giocato un Guardiano può muovere il Corsaro su una casella di Vuoto
## e derubare chi ha una Navetta su un suo lato.
func _pirate(p: int, hex: int, victim: int) -> String:
	if expansion != 1:
		return "Il Corsaro c'è solo con l'espansione Navigatori."
	if phase != Phase.RAIDER:
		return "Il Corsaro non si muove adesso."
	if hex < 0 or hex >= board.hexes.size() or board.sea[hex] == 0:
		return "Il Corsaro si muove solo nel Vuoto."
	if hex == pirate_hex:
		return "Il Corsaro deve cambiare casella."
	var victims: PackedInt32Array = pirate_victims(hex, p)
	if not victims.is_empty() and not victims.has(victim):
		return "Scegli chi derubare."
	pirate_hex = hex
	if victims.is_empty():
		_say("%s sposta il Corsaro." % names[p])
	else:
		_steal(p, victim)
		_say("%s sposta il Corsaro e ruba a %s." % [names[p], names[victim]])
	_seven_done(p, -1, -1 if victims.is_empty() else victim)
	return ""


func _steal(p: int, victim: int) -> void:
	var pick: int = _rng.randi_range(0, hand_total(victim) - 1)
	for r: int in TableBoard.RES_COUNT:
		if pick < hand[victim][r]:
			hand[victim][r] -= 1
			hand[p][r] += 1
			return
		pick -= hand[victim][r]
	for k: int in goods[victim].size():
		if pick < goods[victim][k]:
			goods[victim][k] -= 1
			goods[p][k] += 1
			return
		pick -= goods[victim][k]


## Razziatore o Corsaro mossi: si torna al turno. `left` = la casella lasciata dal Razziatore (-1 se si è mosso il Corsaro).
func _seven_done(p: int, left: int, robbed: int) -> void:
	phase = _raider_back
	# Il 7 tirato è risolto: riapre l'approdo chiuso, cade il divieto, e se la regola è accesa scatta l'evento.
	if raider_from_seven:
		raider_from_seven = false
		closed_harbor = -1
		banned_hex = -1
		if events_on and system >= 0:
			_cosmic_event(p, left, robbed)


func _cosmic_event(p: int, left: int, robbed: int) -> void:
	var biome: int = int(offers[system]["biome"])
	var text: String = ""
	match biome:
		TableSystem.Biome.NEBULA:
			text = _event_spores(p)
		TableSystem.Biome.FORGE:
			text = _event_flare()
		TableSystem.Biome.WRECKS:
			text = _event_echo(robbed)
		TableSystem.Biome.VOID:
			text = _event_stasis(p, left)
	last_event = {"turn": turn, "biome": biome, "name": EVENT_NAMES[biome], "text": "%s: %s" % [EVENT_NAMES[biome], text]}
	_say(str(last_event["text"]))


## Tempesta di spore: +1 per ogni avamposto (non città) accanto a Selva o Bassopiano liberi dal Razziatore, al
## massimo 2 a testa; la risorsa è quella della casella (la più bassa di indice). Si serve per primo chi ha tirato.
func _event_spores(p: int) -> String:
	var got: PackedInt32Array = _zeros(players)
	for i: int in players:
		var q: int = (p + i) % players
		for v: int in vertex_owner.size():
			if got[q] >= 2:
				break
			if vertex_owner[v] != q or vertex_level[v] != 1:
				continue
			for h: int in board.vertex_hexes[v]:
				var t: int = board.terrain[h]
				if h == raider_hex or (t != TableBoard.Terrain.WILD and t != TableBoard.Terrain.FERTILE):
					continue
				if bank[t] > 0:
					bank[t] -= 1
					hand[q][t] += 1
					got[q] += 1
				break
	var parts := PackedStringArray()
	for q: int in players:
		if got[q] > 0:
			parts.append("%s +%d" % [names[q], got[q]])
	return ", ".join(parts) if not parts.is_empty() else "nessuno raccoglie"


## Brillamento coronale: chi ha più di 4 tra Metalli e Argilla ne converte una.
func _event_flare() -> String:
	var parts := PackedStringArray()
	for q: int in players:
		var metal: int = hand[q][TableBoard.Terrain.PEAK]
		var clay: int = hand[q][TableBoard.Terrain.CLAY]
		if metal + clay <= 4:
			continue
		var lose: int = TableBoard.Terrain.PEAK if metal >= clay else TableBoard.Terrain.CLAY
		var gain: int = -1
		for r: int in [TableBoard.Terrain.WILD, TableBoard.Terrain.PLAIN, TableBoard.Terrain.FERTILE]:
			if bank[r] > 0 and (gain == -1 or hand[q][r] < hand[q][gain]):
				gain = r
		if gain == -1:
			continue
		hand[q][lose] -= 1
		bank[lose] += 1
		hand[q][gain] += 1
		bank[gain] -= 1
		parts.append("%s cambia 1 %s in 1 %s" % [names[q], TableBoard.RES_NAMES[lose], TableBoard.RES_NAMES[gain]])
	return ", ".join(parts) if not parts.is_empty() else "nessuno ne risente"


## Eco dei Razziatori: contratto di recupero al derubato, e chiude l'approdo 2 a 1 più vicino al Razziatore.
func _event_echo(robbed: int) -> String:
	var parts := PackedStringArray()
	if robbed >= 0:
		contract[robbed] = 1
		parts.append("%s ha un contratto di recupero (prossima rotta a una risorsa in meno)" % names[robbed])
	var near: int = -1
	var near_d: float = 0.0
	var here: Vector2 = board.hex_center(raider_hex)
	for i: int in board.harbor_edge.size():
		if board.harbor_kind[i] == TableBoard.ANY:
			continue
		var d: float = here.distance_to(board.edge_mid(board.harbor_edge[i]))
		if near == -1 or d < near_d - 0.001:
			near = i
			near_d = d
	if near >= 0:
		closed_harbor = near
		parts.append("chiude l'approdo di %s" % TableBoard.RES_NAMES[board.harbor_kind[near]])
	return ", ".join(parts) if not parts.is_empty() else "niente da recuperare"


## Stasi gravitazionale: il Razziatore non potrà tornare da dove è partito, e chiude un approdo del rivale più
## avanti tra quelli che ne hanno uno (punti visibili; a pari merito il posto più basso; prima i 2 a 1).
func _event_stasis(p: int, left: int) -> String:
	banned_hex = left
	var text: String = "al prossimo 7 il Razziatore non può tornare indietro" if left >= 0 else "il Razziatore resta dov'è"
	var target: int = -1
	var target_harbor: int = -1
	for q: int in players:
		if q == p:
			continue
		var pick: int = -1
		for i: int in board.harbor_edge.size():
			if not harbor_owned(i, q):
				continue
			if pick == -1 or (board.harbor_kind[pick] == TableBoard.ANY and board.harbor_kind[i] != TableBoard.ANY):
				pick = i
		if pick >= 0 and (target == -1 or public_points(q) > public_points(target)):
			target = q
			target_harbor = pick
	if target >= 0:
		closed_harbor = target_harbor
		var kind: int = board.harbor_kind[target_harbor]
		text += ", chiude l'approdo %s di %s" % ["generico" if kind == TableBoard.ANY else "di " + TableBoard.RES_NAMES[kind], names[target]]
	return text


func _build_trail(p: int, e: int) -> String:
	if phase != Phase.MAIN and phase != Phase.EXTRA and not (phase == Phase.ROLL and free_trails > 0):
		return "Prima tira i dadi."
	if trails_left[p] <= 0:
		return "Hai finito le rotte."
	if not trail_edges(p).has(e):
		return "La rotta deve continuare la tua rete."
	if free_trails > 0:
		free_trails -= 1
	elif not _pay(p, trail_cost(p)):
		return "Ti mancano risorse."
	else:
		contract[p] = 0
	edge_owner[e] = p
	trails_left[p] -= 1
	_update_routes()
	free_trails = mini(free_trails, _free_pieces(p))
	_say("%s stende una rotta." % names[p])
	return ""


## Quanti pezzi gratis può ancora mettere chi ha giocato «Due rotte»: rotte di terra e, con i Navigatori, Navette.
func _free_pieces(p: int) -> int:
	var n: int = 0 if trail_edges(p).is_empty() else trails_left[p]
	if expansion == 1 and not ship_edges(p).is_empty():
		n += ships_left[p]
	return mini(2, n)


func _build_ship(p: int, e: int) -> String:
	if expansion != 1:
		return "Le Navette ci sono solo con l'espansione Navigatori."
	if phase != Phase.MAIN and not (phase == Phase.ROLL and free_trails > 0):
		return "Prima tira i dadi."
	if ships_left[p] <= 0:
		return "Hai finito le Navette."
	var why: String = ship_why(p, e)
	if why != "":
		return why
	if free_trails > 0:
		free_trails -= 1
	elif not _pay(p, COST_SHIP):
		return "Ti mancano risorse."
	edge_owner[e] = p
	edge_ship[e] = 1
	ship_turn[e] = turn
	ships_left[p] -= 1
	_update_routes()
	free_trails = mini(free_trails, _free_pieces(p))
	_say("%s lancia una Navetta." % names[p])
	return ""


## Una volta per turno, dopo il tiro, si sposta una Navetta con un capo aperto dove se ne potrebbe costruire una.
func _move_ship(p: int, from: int, to: int) -> String:
	if expansion != 1:
		return "Le Navette ci sono solo con l'espansione Navigatori."
	if phase != Phase.MAIN:
		return "Prima tira i dadi."
	if ship_moved:
		return "Puoi spostare una sola Navetta per turno."
	var stuck: String = _ship_stuck(p, from)
	if stuck != "":
		return stuck
	if to == from:
		return "La Navetta deve cambiare lato."
	var why: String = ship_why(p, to, from)
	if why != "":
		return why
	edge_owner[from] = -1
	edge_ship[from] = 0
	ship_turn[from] = -1
	edge_owner[to] = p
	edge_ship[to] = 1
	ship_turn[to] = turn
	ship_moved = true
	_update_routes()
	_say("%s sposta una Navetta." % names[p])
	return ""


## Perché quella Navetta non si può spostare ("" = si può, a parte il limite di una per turno).
func _ship_stuck(p: int, e: int) -> String:
	if e < 0 or e >= edge_owner.size() or edge_owner[e] != p or edge_ship[e] != 1:
		return "Lì non c'è una tua Navetta."
	if ship_turn[e] == turn:
		return "Una Navetta appena arrivata non si sposta in questo turno."
	if pirate_near(e):
		return "Il Corsaro blocca quella Navetta."
	if not _ship_open(p, board.edge_a[e], e) and not _ship_open(p, board.edge_b[e], e):
		return "Si sposta solo la Navetta in fondo a una rotta aperta."
	return ""


## Vero se da quel capo la Navetta `e` non tocca né un avamposto o città del giocatore né un'altra sua Navetta.
func _ship_open(p: int, v: int, e: int) -> bool:
	return vertex_owner[v] != p and not _touches(p, v, e, 1)


## Vero se da quell'angolo il giocatore può far partire una Navetta: ci ha costruito, o ci arriva un'altra sua
## Navetta (non `skip`, non `without`) e nessun rivale lo blocca.
func _ship_reaches(p: int, v: int, skip: int, without: int) -> bool:
	if vertex_owner[v] == p:
		return true
	if vertex_owner[v] != -1:
		return false
	for e: int in board.vertex_edges[v]:
		if e != skip and e != without and edge_owner[e] == p and edge_ship[e] == 1:
			return true
	return false


func _build_outpost(p: int, v: int) -> String:
	if phase != Phase.MAIN and phase != Phase.EXTRA:
		return "Prima tira i dadi."
	if outposts_left[p] <= 0:
		return "Hai finito gli avamposti: trasformane uno in città."
	if not outpost_spots(p).has(v):
		return "Serve un angolo libero raggiunto da una tua rotta, a due lati dagli altri."
	if not _pay(p, COST_OUTPOST):
		return "Ti mancano risorse."
	vertex_owner[v] = p
	vertex_level[v] = 1
	outposts_left[p] -= 1
	_update_routes()
	_say("%s fonda un avamposto." % names[p])
	# Navigatori: il primo avamposto su un Frammento vale punti in più.
	if expansion == 1:
		var land: int = board.vertex_island(v)
		if land > 0 and not island_found(p, land):
			island_mask[p] |= 1 << land
			island_bonus[p] += ISLAND_POINTS
			_say("%s raggiunge un Frammento: +%d punti." % [names[p], ISLAND_POINTS])
	return ""


func _build_city(p: int, v: int) -> String:
	if phase != Phase.MAIN and phase != Phase.EXTRA:
		return "Prima tira i dadi."
	if cities_left[p] <= 0:
		return "Hai finito le città."
	if not city_spots(p).has(v):
		return "La città nasce da un tuo avamposto."
	if not _pay(p, COST_CITY):
		return "Ti mancano risorse."
	vertex_level[v] = 2
	cities_left[p] -= 1
	outposts_left[p] += 1
	_say("%s fa crescere una città." % names[p])
	return ""


func _buy_dev(p: int) -> String:
	if phase != Phase.MAIN and phase != Phase.EXTRA:
		return "Prima tira i dadi."
	if deck.is_empty():
		return "Le carte sono finite."
	if not _pay(p, COST_DEV):
		return "Ti mancano risorse."
	var kind: int = deck[deck.size() - 1]
	deck.remove_at(deck.size() - 1)
	# Una carta comprata nella costruzione straordinaria non è del proprio turno: si può giocare dal prossimo.
	if phase == Phase.EXTRA:
		devs[p][kind] += 1
	else:
		fresh[p][kind] += 1
	_say("%s compra una carta." % names[p])
	return ""


func _play_dev(p: int, kind: int, a: int, b: int) -> String:
	# Una carta si può giocare anche prima di tirare i dadi.
	if phase != Phase.MAIN and phase != Phase.ROLL:
		return "Non puoi giocare questa carta adesso."
	if kind < 0 or kind >= Dev.size():
		return "Carta sconosciuta."
	if kind == Dev.FINDING:
		return "La Scoperta vale già 1 punto: non si gioca."
	if dev_played:
		return "Una sola carta per turno."
	if devs[p][kind] <= 0:
		return "Non hai quella carta, o l'hai comprata in questo turno."
	match kind:
		Dev.GUARD:
			guards[p] += 1
			if guards[p] >= GUARD_MIN and (guard_holder == -1 or guards[p] > guards[guard_holder]):
				guard_holder = p
			_raider_back = phase
			phase = Phase.RAIDER
		Dev.TRAILS:
			free_trails = _free_pieces(p)
		Dev.PLENTY:
			if not _is_res(a) or not _is_res(b) or bank[a] < (2 if a == b else 1) or bank[b] < 1:
				return "La riserva non ha quelle risorse."
			for r: int in [a, b]:
				bank[r] -= 1
				hand[p][r] += 1
		Dev.MONOPOLY:
			if not _is_res(a):
				return "Scegli una risorsa."
			for q: int in players:
				if q != p:
					hand[p][a] += hand[q][a]
					hand[q][a] = 0
	devs[p][kind] -= 1
	dev_played = true
	_say("%s gioca %s." % [names[p], DEV_NAMES[kind]])
	return ""


func _bank(p: int, give: int, take: int) -> String:
	if phase != Phase.MAIN:
		return "Prima tira i dadi."
	if not _is_res(give) or not _is_res(take) or give == take:
		return "Scambio non valido."
	var need: int = ratio(p, give)
	if hand[p][give] < need:
		return "Servono %d %s." % [need, TableBoard.RES_NAMES[give]]
	if bank[take] <= 0:
		return "La riserva non ne ha più."
	hand[p][give] -= need
	bank[give] += need
	hand[p][take] += 1
	bank[take] -= 1
	_say("%s scambia con la riserva." % names[p])
	return ""


## Chi è di turno propone uno scambio a un altro giocatore: dà `give`, chiede `take`. L'altro risponde con "answer".
func _offer(p: int, other: int, give: Array, take: Array) -> String:
	if phase != Phase.MAIN:
		return "Prima tira i dadi."
	if other < 0 or other >= players or other == p or give.size() != TableBoard.RES_COUNT or take.size() != TableBoard.RES_COUNT:
		return "Scambio non valido."
	var out_total: int = 0
	var in_total: int = 0
	for r: int in TableBoard.RES_COUNT:
		if int(give[r]) < 0 or int(take[r]) < 0 or hand[p][r] < int(give[r]):
			return "Non hai quelle risorse."
		if int(give[r]) > 0 and int(take[r]) > 0:
			return "Non si scambia una risorsa con la stessa risorsa."
		out_total += int(give[r])
		in_total += int(take[r])
	if out_total == 0 or in_total == 0:
		return "Uno scambio dà e riceve."
	offer = {"from": p, "to": other, "give": give.duplicate(), "get": take.duplicate()}
	offers_this_turn += 1
	_say("%s propone uno scambio a %s." % [names[p], names[other]])
	return ""


func _answer(p: int, yes: bool) -> String:
	if offer.is_empty() or int(offer["to"]) != p:
		return "Nessuna proposta per te."
	var from: int = int(offer["from"])
	var give: Array = offer["give"]
	var take: Array = offer["get"]
	offer = {}
	if yes and _trade(from, p, give, take) == "":
		return ""
	_say("%s rifiuta." % names[p])
	return ""


func _trade(p: int, other: int, give: Array, take: Array) -> String:
	if phase != Phase.MAIN:
		return "Prima tira i dadi."
	if other < 0 or other >= players or other == p or give.size() != TableBoard.RES_COUNT or take.size() != TableBoard.RES_COUNT:
		return "Scambio non valido."
	var out_total: int = 0
	var in_total: int = 0
	for r: int in TableBoard.RES_COUNT:
		if int(give[r]) < 0 or int(take[r]) < 0 or hand[p][r] < int(give[r]) or hand[other][r] < int(take[r]):
			return "Qualcuno non ha quelle risorse."
		out_total += int(give[r])
		in_total += int(take[r])
	if out_total == 0 or in_total == 0:
		return "Uno scambio dà e riceve."
	for r: int in TableBoard.RES_COUNT:
		hand[p][r] += int(take[r]) - int(give[r])
		hand[other][r] += int(give[r]) - int(take[r])
	_say("%s scambia con %s." % [names[p], names[other]])
	return ""


func _end(p: int) -> String:
	if phase != Phase.MAIN:
		return "Prima tira i dadi."
	for kind: int in Dev.size():
		devs[p][kind] += fresh[p][kind]
		fresh[p][kind] = 0
	dev_played = false
	ship_moved = false
	free_trails = 0
	convoy = PackedInt32Array()
	offers_this_turn = 0
	if big():
		# 5 e 6 giocatori: prima del prossimo turno gli altri possono costruire, uno alla volta in ordine di posto.
		phase = Phase.EXTRA
		extra_builder = current
		extra_left = players - 1
		_extra_next()
		return ""
	current = (current + 1) % players
	phase = Phase.ROLL
	turn += 1
	return ""


## La costruzione straordinaria: chi è interpellato costruisce o compra carte quante volte vuole, poi passa.
## Niente scambi, niente carte giocate. Chi non può fare niente viene saltato; quando ha finito le possibilità
## si passa da soli al prossimo.
func _extra(p: int, verb: String, at: int) -> String:
	if p != extra_builder:
		return "Costruzione straordinaria: adesso tocca a %s." % names[extra_builder]
	var why: String = ""
	match verb:
		"pass":
			_say("%s passa." % names[p])
			_extra_next()
			return ""
		"build_trail":
			why = _build_trail(p, at)
		"build_outpost":
			why = _build_outpost(p, at)
		"build_city":
			why = _build_city(p, at)
		"buy_dev":
			why = _buy_dev(p)
		_:
			return "Nella costruzione straordinaria si può solo costruire, comprare una carta o passare."
	if why == "" and extra_options(p).is_empty():
		_extra_next()
	return why


## Passa al prossimo che può costruire; finiti tutti, comincia il turno del giocatore seguente.
func _extra_next() -> void:
	while extra_left > 0:
		extra_builder = (extra_builder + 1) % players
		extra_left -= 1
		if not extra_options(extra_builder).is_empty():
			_say("Costruzione straordinaria: tocca a %s." % names[extra_builder])
			return
	extra_builder = -1
	current = (current + 1) % players
	phase = Phase.ROLL
	turn += 1


# ---------------- Aiuti ----------------

func _say(text: String) -> void:
	events.append(text)
	if events.size() > 40:
		events.remove_at(0)


func _zeros(n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(n)
	return out


func _is_res(r: int) -> bool:
	return r >= 0 and r < TableBoard.RES_COUNT


func _pay(p: int, cost: Array[int]) -> bool:
	if not can_pay(p, cost):
		return false
	for r: int in TableBoard.RES_COUNT:
		hand[p][r] -= cost[r]
		bank[r] += cost[r]
	return true


## Vero se all'angolo arriva un pezzo del giocatore (escluso il lato `skip`): `kind` 0 = rotta di terra,
## 1 = Navetta, -1 = l'una o l'altra. Senza espansione ci sono solo rotte di terra.
func _touches(p: int, v: int, skip: int, kind: int = 0) -> bool:
	for e: int in board.vertex_edges[v]:
		if e != skip and edge_owner[e] == p and (kind == -1 or edge_ship[e] == kind):
			return true
	return false


## Vero se da quell'angolo il giocatore può far partire un sentiero: ci ha costruito, o ci arriva e nessun rivale lo blocca.
func _reaches(p: int, v: int, skip: int) -> bool:
	if vertex_owner[v] == p:
		return true
	if expansion == TableKnights.ID and knight_owner[v] != -1 and knight_owner[v] != p:
		return false
	return vertex_owner[v] == -1 and _touches(p, v, skip)


func _update_routes() -> void:
	# Pirati ed Esploratori: la rotta più lunga non esiste.
	if expansion == TableExplorers.ID:
		return
	for p: int in players:
		var best: int = 0
		var used: Dictionary[int, bool] = {}
		for v: int in vertex_owner.size():
			if _touches(p, v, -1, -1):
				best = maxi(best, _walk(p, v, used))
		route_len[p] = best
	var top: int = 0
	for p: int in players:
		top = maxi(top, route_len[p])
	if top < ROUTE_MIN:
		route_holder = -1
		return
	# Chi ce l'ha la tiene anche a pari merito; altrimenti passa a chi è da solo in testa.
	if route_holder >= 0 and route_len[route_holder] == top:
		return
	var leaders: Array[int] = []
	for p: int in players:
		if route_len[p] == top:
			leaders.append(p)
	var before: int = route_holder
	route_holder = leaders[0] if leaders.size() == 1 else -1
	if route_holder >= 0 and route_holder != before:
		_say("%s ha la rotta più lunga." % names[route_holder])


## Il tratto più lungo che parte da un angolo, senza ripassare su un lato e senza attraversare un rivale.
## `kind` = il tipo del pezzo da cui si arriva (-1 = partenza): tra rotta di terra e Navetta si passa solo da un
## proprio avamposto o città.
func _walk(p: int, v: int, used: Dictionary[int, bool], kind: int = -1) -> int:
	var best: int = 0
	for e: int in board.vertex_edges[v]:
		if edge_owner[e] != p or used.has(e):
			continue
		if kind != -1 and edge_ship[e] != kind and vertex_owner[v] != p:
			continue
		var w: int = board.edge_other(e, v)
		used[e] = true
		var blocked: bool = vertex_owner[w] != -1 and vertex_owner[w] != p
		if expansion == TableKnights.ID and knight_owner[w] != -1 and knight_owner[w] != p:
			blocked = true
		best = maxi(best, 1 + (0 if blocked else _walk(p, w, used, edge_ship[e])))
		used.erase(e)
	return best
