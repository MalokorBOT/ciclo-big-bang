class_name TableKnights
extends RefCounted
## Espansione 2 «Città e Cavalieri» del gioco da tavolo: Merci, Sviluppi della città, Metropoli, tre dadi, Carte
## progresso, Sentinelle, Flotta degli invasori, Mura. Solo matematica: lo stato sta in TableGame (così entra
## nell'impronta e chi disegna lo legge), qui stanno le tabelle e le regole. Ogni azione passa da TableGame.command().
##
## Indice di carta: 0..4 sono le risorse (TableBoard.RES_NAMES), 5..7 le Merci (GOOD_NAMES). I comandi che parlano di
## «una risorsa o una merce» usano questo indice.

const ID: int = 2
## I punti per vincere quando si accende l'espansione (se erano ancora quelli del gioco base).
const GOAL: int = 13
const GOOD_NAMES: Array[String] = ["Carta dati", "Tessuto tecnico", "Lega"]
## Il terreno che dà ogni merce alle città: Selva, Prateria, Vette.
const GOOD_TERRAIN: Array[int] = [0, 1, 4]
const GOODS: int = 3
const GOOD_BASE: int = 5
const CARD_KINDS: int = 8
const GOODS_EACH: int = 12

## Gli Sviluppi: il ramo i si paga con la merce i e ha il mazzo di carte progresso i.
const TRACK_NAMES: Array[String] = ["Scienza", "Commercio", "Difesa"]
const TRACK_POWER: Array[String] = [
	"Livello 3: quando i dadi non ti danno niente (e non è un 7) prendi una risorsa a scelta.",
	"Livello 3: scambi ogni merce 2 a 1 con la riserva.",
	"Livello 3: puoi promuovere le Sentinelle al grado 3.",
]
const LEVELS: int = 5
const POWER_LEVEL: int = 3
const METRO_LEVEL: int = 4
const METRO_POINTS: int = 2

## Il dado degli eventi: 0..2 = il ramo uscito, 3 = Flotta (tre facce su sei), -1 = non ancora tirato.
const EVENT_FLEET: int = 3
const EVENT_NAMES: Array[String] = ["Scienza", "Commercio", "Difesa", "Flotta"]
const FLEET_STEPS: int = 7

const COST_KNIGHT: Array[int] = [0, 1, 0, 0, 1]
const COST_ACTIVATE: Array[int] = [0, 0, 1, 0, 0]
const COST_WALL: Array[int] = [0, 0, 0, 2, 0]
## Il costo della città con la carta «Biostampa».
const COST_CITY_CARD: Array[int] = [0, 0, 1, 0, 2]
const RANKS: int = 3
const KNIGHTS_PER_RANK: int = 2
const RANK_NAMES: Array[String] = ["", "Sentinella", "Sentinella veterana", "Sentinella d'élite"]
const WALLS_MAX: int = 3
const WALL_BONUS: int = 2
const PROGRESS_LIMIT: int = 4

enum Card {
	DICE, CRANE, WALL, SWAP, GRAIN, CITY, ORE, POINT_S, TRAILS, PROMOTE,
	FORCE, TAKE2, EMPORIUM, CONVOY, RES_MONO, GOODS_MONO,
	RAID_ALL, POINT_D, DEFECT, UNTRAIL, DISPLACE, HALVE, PEEK, MUSTER, TRIBUTE,
}

const PROGRESS_NAMES: Array[String] = [
	"Trasmutatore", "Gru orbitale", "Genio civile", "Riallineamento", "Serre idroponiche", "Biostampa",
	"Trivelle profonde", "Archivio stellare", "Tracciatori", "Armaiolo",
	"Scalo franco", "Mediatore", "Emporio", "Convoglio", "Requisizione", "Esclusiva",
	"Emissario", "Carta dei coloni", "Diserzione", "Negoziatore", "Sotterfugio", "Guasto indotto",
	"Intercettazione", "Adunata", "Patto di alleanza",
]
const PROGRESS_TEXT: Array[String] = [
	"Prima di tirare: decidi tu il valore dei due dadi di produzione. Il dado degli eventi si tira lo stesso.",
	"Compra subito uno Sviluppo della città pagando 1 merce in meno.",
	"Costruisci subito le Mura su una tua città senza pagare.",
	"Scambia i numeri di due caselle (non il 2, il 6, l'8 e il 12).",
	"Prendi 2 Nutrienti per ogni Bassopiano accanto a un tuo avamposto o città.",
	"Trasforma un avamposto in città pagando solo 2 Metalli e 1 Nutrienti.",
	"Prendi 2 Metalli per ogni casella Vette accanto a un tuo avamposto o città.",
	"Vale 1 punto: si rivela appena pescata.",
	"Stendi subito due rotte senza pagare.",
	"Promuovi fino a due tue Sentinelle senza pagare.",
	"Dai una risorsa a ogni rivale che ha merci: in cambio ti dà una merce.",
	"Guardi la mano di un rivale con più punti di te e gli prendi due carte a scelta.",
	"Metti l'Emporio su una casella accanto a te: scambi quella risorsa 2 a 1 e vale 1 punto finché resta tuo.",
	"Per questo turno scambi 2 a 1 con la riserva una risorsa o una merce a scelta.",
	"Scegli una risorsa: ogni rivale te ne dà 2.",
	"Scegli una merce: ogni rivale te ne dà 1.",
	"Sposti il Razziatore e rubi una carta a ogni rivale che ha costruito su quella casella.",
	"Vale 1 punto: si rivela appena pescata.",
	"Togli una Sentinella a un rivale e ne metti una tua dello stesso grado, senza pagare.",
	"Togli una rotta aperta (un capo libero). Se è tua, la rimetti dove vuoi senza pagare.",
	"Scacci una Sentinella rivale che sta su un angolo toccato da una tua rotta.",
	"Chi ha almeno i tuoi punti scarta metà delle carte che ha in mano.",
	"Guardi le carte progresso di un rivale e gliene prendi una.",
	"Attivi tutte le tue Sentinelle senza pagare.",
	"Ogni rivale con più punti di te ti dà 2 carte a sua scelta.",
]
const PROGRESS_TRACK: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2]
## Quante copie di ogni carta: 18 per mazzo.
const PROGRESS_MIX: Array[int] = [2, 2, 1, 2, 2, 2, 2, 1, 2, 2, 2, 2, 6, 2, 4, 2, 2, 1, 2, 2, 2, 2, 3, 2, 2]
## Che cosa serve al comando "progress" oltre a "kind" (vedi progress_why): lo legge chi disegna.
##   dice = a, b (1..6: dado bianco e dado rosso) · track = a (ramo 0..2) · at:* = at (angolo, casella o lato)
##   swap = a, b (due caselle) · knights = a, b (angoli; b può essere -1) · res = a (0..4) · good = a (5..7)
##   card = a (0..7) · take2 = victim, a, b (indici di carta; b = -1 se il rivale ha una carta sola)
##   defect = at (Sentinella rivale), b (angolo dove mettere la tua, -1 = nessuna)
##   untrail = at (lato), b (se la rotta è tua: il lato nuovo, -1 = non la rimetti) · peek = victim, a (tipo di carta)
const PROGRESS_INPUT: Array[String] = [
	"dice", "track", "at:wall", "swap", "", "at:outpost", "", "", "", "knights",
	"res", "take2", "at:hex", "card", "res", "good",
	"at:raider", "", "defect", "untrail", "at:knight", "", "peek", "", "",
]
## Che cosa aspetta ogni scelta in sospeso (TableGame.pending): il verbo è uguale al tipo.
const PENDING_TEXT: Dictionary[String, String] = {
	"sack": "quale città cede agli invasori",
	"draw": "da quale mazzo pescare una carta progresso",
	"metropolis": "su quale città mettere la Metropoli",
	"pick": "quale risorsa prendere (Scienza 3)",
	"progress_discard": "quale carta progresso scartare",
	"relocate": "dove spostare la Sentinella scacciata",
}
## Risposta di apply() quando il comando non è di questa espansione: lo guardano le regole di base.
const PASS: String = "\t"


# ---------------- Preparazione ----------------

## I tre mazzi si mescolano quando nasce la plancia, con i numeri a caso della partita.
static func prepare(g: TableGame) -> void:
	g.progress_decks.clear()
	for t: int in GOODS:
		var cards: Array = []
		for kind: int in PROGRESS_MIX.size():
			if PROGRESS_TRACK[kind] == t:
				for i: int in PROGRESS_MIX[kind]:
					cards.append(kind)
		TableBoard.shuffle(cards, g._rng)
		var pile := PackedInt32Array()
		for c: int in cards:
			pile.append(c)
		g.progress_decks.append(pile)


## Lo stato dell'espansione che entra nell'impronta della partita.
static func digest_state(g: TableGame) -> Array:
	return [g.goods, g.goods_bank, g.improve, g.metro_holder, g.metro_vertex, g.red_die, g.event_die, g.fleet,
		g.first_attack, g.attacks, g.repelled, g.sacked, g.knight_owner, g.knight_rank, g.knight_active, g.knight_turn,
		g.knight_up, g.walls, g.progress, g.progress_decks, g.point_cards, g.defender, g.merchant_hex, g.merchant_owner,
		g.convoy, g.pending, g.roll_stage, g.discard_to, g._discard_card, g.board.token, g.discard_need, g.free_trails]


# ---------------- Domande: carte in mano ----------------

static func is_point(kind: int) -> bool:
	return kind == Card.POINT_S or kind == Card.POINT_D


static func card_name(i: int) -> String:
	return TableBoard.RES_NAMES[i] if i < GOOD_BASE else GOOD_NAMES[i - GOOD_BASE]


static func is_card(i: int) -> bool:
	return i >= 0 and i < CARD_KINDS


## Quante carte di quell'indice (risorsa o merce) ha il giocatore.
static func held(g: TableGame, p: int, i: int) -> int:
	return g.hand[p][i] if i < GOOD_BASE else g.goods[p][i - GOOD_BASE]


static func bank_of(g: TableGame, i: int) -> int:
	return g.bank[i] if i < GOOD_BASE else g.goods_bank[i - GOOD_BASE]


static func _give(g: TableGame, p: int, i: int, n: int) -> void:
	if i < GOOD_BASE:
		g.hand[p][i] += n
	else:
		g.goods[p][i - GOOD_BASE] += n


static func _bank_add(g: TableGame, i: int, n: int) -> void:
	if i < GOOD_BASE:
		g.bank[i] += n
	else:
		g.goods_bank[i - GOOD_BASE] += n


static func goods_total(g: TableGame, p: int) -> int:
	return g.goods[p][0] + g.goods[p][1] + g.goods[p][2]


## Quante carte uguali servono per averne una dalla riserva. Le merci: 4, oppure 2 con Commercio 3 o il Convoglio.
static func card_ratio(g: TableGame, p: int, i: int) -> int:
	if i < GOOD_BASE:
		return g.ratio(p, i)
	if g.improve[p][1] >= POWER_LEVEL or (p == g.current and g.convoy.has(i)):
		return 2
	# Le merci usano anche gli approdi generici 3:1 (non quelli di una risorsa).
	for v: int in g.vertex_owner.size():
		if g.vertex_owner[v] == p and g.board.vertex_harbor[v] == TableBoard.ANY:
			return 3
	return 4


## Vero se la risorsa si scambia 2 a 1 grazie all'Emporio o al Convoglio (lo usa TableGame.ratio).
static func boosted(g: TableGame, p: int, res: int) -> bool:
	if g.merchant_owner == p and g.merchant_hex >= 0 and g.board.terrain[g.merchant_hex] == res:
		return true
	return p == g.current and g.convoy.has(res)


## Quante Mura ha il giocatore, e fino a quante carte tiene in mano senza scartare con il 7.
static func walls_of(g: TableGame, p: int) -> int:
	var n: int = 0
	for v: int in g.vertex_owner.size():
		n += 1 if g.vertex_owner[v] == p and g.walls[v] == 1 else 0
	return n


static func hand_limit(g: TableGame, p: int) -> int:
	return TableGame.HAND_LIMIT + WALL_BONUS * walls_of(g, p)


## Dove il giocatore può alzare le Mura: sue città che non le hanno (vuoto se ne ha già tre).
static func wall_spots(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if walls_of(g, p) >= WALLS_MAX:
		return out
	for v: int in g.vertex_owner.size():
		if g.vertex_owner[v] == p and g.vertex_level[v] == 2 and g.walls[v] == 0:
			out.append(v)
	return out


# ---------------- Domande: città, sviluppi, Metropoli ----------------

static func is_metropolis(g: TableGame, v: int) -> bool:
	return v >= 0 and g.metro_vertex.has(v)


static func city_count(g: TableGame, p: int) -> int:
	var n: int = 0
	for v: int in g.vertex_owner.size():
		n += 1 if g.vertex_owner[v] == p and g.vertex_level[v] == 2 else 0
	return n


## Le città del giocatore senza Metropoli: lì può andare una Metropoli, e sono quelle che gli invasori saccheggiano.
static func plain_cities(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in g.vertex_owner.size():
		if g.vertex_owner[v] == p and g.vertex_level[v] == 2 and not is_metropolis(g, v):
			out.append(v)
	return out


## Quante merci costa il prossimo livello di quel ramo (0 se è già al massimo).
static func improve_cost(g: TableGame, p: int, track: int) -> int:
	return g.improve[p][track] + 1 if g.improve[p][track] < LEVELS else 0


## Vero se, salendo di un livello, il giocatore prende (o strappa) la Metropoli di quel ramo.
static func _wins_metropolis(g: TableGame, p: int, track: int, level: int) -> bool:
	if level < METRO_LEVEL:
		return false
	var holder: int = g.metro_holder[track]
	if holder == -1:
		return true
	return holder != p and level >= LEVELS and g.improve[holder][track] < LEVELS


## Perché il giocatore non può comprare il prossimo livello ("" = può). `discount` = merci in meno (Gru orbitale).
static func improve_why(g: TableGame, p: int, track: int, discount: int = 0) -> String:
	if track < 0 or track >= GOODS:
		return "Ramo sconosciuto."
	if g.improve[p][track] >= LEVELS:
		return "Quel ramo è già al massimo."
	if city_count(g, p) == 0:
		return "Serve almeno una città."
	if _wins_metropolis(g, p, track, g.improve[p][track] + 1) and plain_cities(g, p).is_empty():
		return "Serve una città senza Metropoli."
	var cost: int = maxi(0, improve_cost(g, p, track) - discount)
	if g.goods[p][track] < cost:
		return "Servono %d %s." % [cost, GOOD_NAMES[track]]
	return ""


## I rami che il giocatore può far salire adesso (guarda anche fase e turno).
static func improvable(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not _my_main(g, p):
		return out
	for t: int in GOODS:
		if improve_why(g, p, t) == "":
			out.append(t)
	return out


# ---------------- Domande: Sentinelle ----------------

static func knights_of(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in g.knight_owner.size():
		if g.knight_owner[v] == p:
			out.append(v)
	return out


static func knight_count(g: TableGame, p: int, rank: int) -> int:
	var n: int = 0
	for v: int in g.knight_owner.size():
		n += 1 if g.knight_owner[v] == p and g.knight_rank[v] == rank else 0
	return n


## La forza del giocatore contro la Flotta: la somma dei gradi delle sue Sentinelle attive.
static func strength(g: TableGame, p: int) -> int:
	var n: int = 0
	for v: int in g.knight_owner.size():
		n += g.knight_rank[v] if g.knight_owner[v] == p and g.knight_active[v] == 1 else 0
	return n


static func defence_total(g: TableGame) -> int:
	var n: int = 0
	for q: int in g.players:
		n += strength(g, q)
	return n


## La forza della Flotta: tutte le città sulla plancia, Metropoli comprese.
static func fleet_strength(g: TableGame) -> int:
	var n: int = 0
	for v: int in g.vertex_level.size():
		n += 1 if g.vertex_level[v] == 2 else 0
	return n


## Dove il giocatore può mettere una Sentinella: angoli senza costruzioni e senza Sentinelle toccati da una sua rotta.
static func knight_spots(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in g.vertex_owner.size():
		if g.vertex_owner[v] == -1 and g.knight_owner[v] == -1 and g._touches(p, v, -1):
			out.append(v)
	return out


## Perché lì non si può arruolare una Sentinella di grado 1 ("" = si può; non guarda il costo).
static func knight_why(g: TableGame, p: int, v: int) -> String:
	if knight_count(g, p, 1) >= KNIGHTS_PER_RANK:
		return "Hai già due Sentinelle di grado 1: promuovine una."
	if v < 0 or v >= g.vertex_owner.size() or not knight_spots(g, p).has(v):
		return "Serve un angolo libero toccato da una tua rotta."
	return ""


## Perché quella Sentinella non si può promuovere ("" = si può; non guarda il costo).
static func promote_why(g: TableGame, p: int, v: int) -> String:
	if v < 0 or v >= g.knight_owner.size() or g.knight_owner[v] != p:
		return "Lì non c'è una tua Sentinella."
	var rank: int = g.knight_rank[v]
	if rank >= RANKS:
		return "È già al grado più alto."
	if g.knight_up[v] == g.turn:
		return "L'hai già promossa in questo turno."
	if rank + 1 == RANKS and g.improve[p][2] < POWER_LEVEL:
		return "Per il grado 3 serve Difesa al livello 3."
	if knight_count(g, p, rank + 1) >= KNIGHTS_PER_RANK:
		return "Hai già due Sentinelle di quel grado."
	return ""


## Le Sentinelle che il giocatore può promuovere (non guarda il costo).
static func promotable(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in knights_of(g, p):
		if promote_why(g, p, v) == "":
			out.append(v)
	return out


## Le Sentinelle spente del giocatore (si accendono con 1 Nutrienti).
static func inactive_knights(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in knights_of(g, p):
		if g.knight_active[v] == 0:
			out.append(v)
	return out


## Vero se quella Sentinella può fare la sua azione adesso: è del giocatore di turno, è attiva e non è stata
## attivata in questo turno.
static func can_act(g: TableGame, p: int, v: int) -> bool:
	return _my_main(g, p) and v >= 0 and v < g.knight_owner.size() and g.knight_owner[v] == p \
		and g.knight_active[v] == 1 and g.knight_turn[v] != g.turn


## Le Sentinelle del giocatore che possono agire adesso.
static func acting_knights(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in knights_of(g, p):
		if can_act(g, p, v):
			out.append(v)
	return out


## Gli angoli che una Sentinella del giocatore raggiunge da `from` lungo le sue rotte. Non si passa attraverso
## costruzioni o Sentinelle rivali; un angolo con una Sentinella rivale si raggiunge ma lì ci si ferma.
static func knight_reach(g: TableGame, p: int, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var seen: Dictionary[int, bool] = {from: true}
	var queue := PackedInt32Array([from])
	var head: int = 0
	while head < queue.size():
		var v: int = queue[head]
		head += 1
		for e: int in g.board.vertex_edges[v]:
			if g.edge_owner[e] != p:
				continue
			var w: int = g.board.edge_other(e, v)
			if seen.has(w):
				continue
			seen[w] = true
			if g.vertex_owner[w] != -1 and g.vertex_owner[w] != p:
				continue
			out.append(w)
			if g.knight_owner[w] == -1 or g.knight_owner[w] == p:
				queue.append(w)
	return out


## Dove può spostarsi quella Sentinella: angoli liberi della stessa rete.
static func knight_moves(g: TableGame, p: int, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for w: int in knight_reach(g, p, from):
		if g.vertex_owner[w] == -1 and g.knight_owner[w] == -1:
			out.append(w)
	return out


## Le Sentinelle rivali più deboli che quella Sentinella può scacciare.
static func knight_displaces(g: TableGame, p: int, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if from < 0 or from >= g.knight_owner.size() or g.knight_owner[from] != p:
		return out
	for w: int in knight_reach(g, p, from):
		if g.knight_owner[w] != -1 and g.knight_owner[w] != p and g.knight_rank[w] < g.knight_rank[from]:
			out.append(w)
	return out


## Vero se quella Sentinella può cacciare il Razziatore: può agire, sta su un angolo della sua casella, e la Flotta
## ha già attaccato almeno una volta.
static func can_chase(g: TableGame, p: int, v: int) -> bool:
	return g.first_attack and can_act(g, p, v) and g.board.hex_vertices[g.raider_hex].has(v)


## Le rotte «aperte»: da un capo non toccano né un'altra rotta né una costruzione né una Sentinella del padrone.
static func open_trails(g: TableGame) -> PackedInt32Array:
	var out := PackedInt32Array()
	for e: int in g.edge_owner.size():
		var o: int = g.edge_owner[e]
		if o >= 0 and (_loose_end(g, o, g.board.edge_a[e], e) or _loose_end(g, o, g.board.edge_b[e], e)):
			out.append(e)
	return out


static func _loose_end(g: TableGame, o: int, v: int, e: int) -> bool:
	return g.vertex_owner[v] != o and g.knight_owner[v] != o and not g._touches(o, v, e)


## Le caselle dove il giocatore può mettere l'Emporio: danno una risorsa e toccano una sua costruzione.
static func emporium_hexes(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for h: int in g.board.hexes.size():
		if g.board.terrain[h] >= TableBoard.RES_COUNT or h == g.merchant_hex:
			continue
		for v: int in g.board.hex_vertices[h]:
			if g.vertex_owner[v] == p:
				out.append(h)
				break
	return out


## Le caselle a cui «Riallineamento» può cambiare numero.
static func swap_hexes(g: TableGame) -> PackedInt32Array:
	var out := PackedInt32Array()
	for h: int in g.board.hexes.size():
		var n: int = g.board.token[h]
		if n > 0 and n != 2 and n != 12 and n != 6 and n != 8:
			out.append(h)
	return out


## Quante caselle di quel terreno toccano una costruzione del giocatore (Serre idroponiche, Trivelle profonde).
static func terrain_touch(g: TableGame, p: int, terrain: int) -> int:
	var n: int = 0
	for h: int in g.board.hexes.size():
		if g.board.terrain[h] != terrain:
			continue
		for v: int in g.board.hex_vertices[h]:
			if g.vertex_owner[v] == p:
				n += 1
				break
	return n


## I punti che l'espansione aggiunge a quelli di avamposti, città e rotta più lunga.
static func extra_points(g: TableGame, p: int) -> int:
	var total: int = g.defender[p] + g.point_cards[p]
	for t: int in GOODS:
		total += METRO_POINTS if g.metro_holder[t] == p else 0
	total += 1 if g.merchant_owner == p else 0
	return total


## La scelta in sospeso da fare per prima ({} = nessuna): kind, p, e secondo il tipo track, from, rank, active.
static func pending_now(g: TableGame) -> Dictionary:
	return {} if g.pending.is_empty() else g.pending[0]


## Gli angoli tra cui sceglie chi ha una scelta in sospeso di tipo sack, metropolis o relocate (vuoto per le altre).
static func pending_spots(g: TableGame) -> PackedInt32Array:
	if g.pending.is_empty():
		return PackedInt32Array()
	var first: Dictionary = g.pending[0]
	var who: int = int(first["p"])
	match str(first["kind"]):
		"sack", "metropolis":
			return plain_cities(g, who)
		"relocate":
			return knight_moves(g, who, int(first["from"]))
	return PackedInt32Array()


static func _my_main(g: TableGame, p: int) -> bool:
	return g.phase == TableGame.Phase.MAIN and p == g.current and g.pending.is_empty() and g.offer.is_empty()


static func _seats(g: TableGame) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i: int in g.players:
		out.append((g.current + i) % g.players)
	return out


# ---------------- Comandi ----------------

## Guarda il comando prima delle regole di base: "" = eseguito, PASS = non è di questa espansione, altro = rifiuto.
static func apply(g: TableGame, p: int, verb: String, cmd: Dictionary) -> String:
	var at: int = int(cmd.get("at", -1))
	if not g.pending.is_empty():
		return _resolve(g, p, verb, cmd)
	if PENDING_TEXT.has(verb):
		return "Non c'è niente da scegliere adesso."
	match verb:
		"discard":
			return _discard(g, p, cmd.get("cards", []), cmd.get("goods", []))
		"answer":
			return _answer(g, p, bool(cmd.get("yes", false)))
		"events", "goal":
			return PASS
	if not ["roll", "bank", "offer", "buy_dev", "dev", "knight", "promote", "activate", "knight_move", "knight_chase", "improve", "wall", "progress"].has(verb):
		return PASS
	if not g.offer.is_empty():
		return "C'è una proposta di scambio in attesa di risposta."
	if p != g.current:
		return "Non è il tuo turno."
	match verb:
		"roll":
			return roll(g, p)
		"bank":
			return _bank(g, p, int(cmd.get("give", -1)), int(cmd.get("get", -1)))
		"offer":
			return _offer(g, p, int(cmd.get("with", -1)), cmd.get("give", []), cmd.get("get", []), cmd.get("give_goods", []), cmd.get("get_goods", []))
		"buy_dev", "dev":
			return "Con Città e Cavalieri le carte si pescano con il dado degli eventi."
		"progress":
			return _play(g, p, cmd)
	if g.phase != TableGame.Phase.MAIN:
		return "Prima tira i dadi."
	match verb:
		"knight":
			return _knight(g, p, at)
		"promote":
			return _promote(g, p, at)
		"activate":
			return _activate(g, p, at)
		"knight_move":
			return _knight_move(g, p, int(cmd.get("from", -1)), at)
		"knight_chase":
			return _knight_chase(g, p, at)
		"improve":
			return _improve(g, p, int(cmd.get("track", -1)), 0)
		"wall":
			return _wall(g, p, at, false)
	return PASS


static func _push(g: TableGame, item: Dictionary, front: bool) -> void:
	if front:
		g.pending.insert(0, item)
	else:
		g.pending.append(item)


## La scelta in sospeso: la fa solo chi deve, con il verbo giusto; poi il tiro riprende da dove si era fermato.
static func _resolve(g: TableGame, p: int, verb: String, cmd: Dictionary) -> String:
	var first: Dictionary = g.pending[0]
	var kind: String = str(first["kind"])
	var who: int = int(first["p"])
	if verb != kind:
		return "Prima %s deve scegliere %s." % [g.names[who], PENDING_TEXT[kind]]
	if p != who:
		return "Non tocca a te scegliere."
	var at: int = int(cmd.get("at", -1))
	match kind:
		"sack":
			if not plain_cities(g, p).has(at):
				return "Scegli una tua città senza Metropoli."
			g.pending.remove_at(0)
			_sack(g, p, at)
		"metropolis":
			if not plain_cities(g, p).has(at):
				return "Scegli una tua città senza Metropoli."
			g.pending.remove_at(0)
			g.metro_vertex[int(first["track"])] = at
			g._say("%s fonda la Metropoli di %s." % [g.names[p], TRACK_NAMES[int(first["track"])]])
		"draw":
			var track: int = int(cmd.get("track", -1))
			if track < 0 or track >= GOODS:
				return "Scegli un mazzo."
			if g.progress_decks[track].is_empty():
				return "Quel mazzo è finito."
			g.pending.remove_at(0)
			_draw(g, p, track, true)
		"pick":
			var res: int = int(cmd.get("res", -1))
			if not g._is_res(res):
				return "Scegli una risorsa."
			if g.bank[res] <= 0:
				return "La riserva non ne ha più."
			g.pending.remove_at(0)
			g.bank[res] -= 1
			g.hand[p][res] += 1
			g._say("%s prende 1 %s (Scienza)." % [g.names[p], TableBoard.RES_NAMES[res]])
		"progress_discard":
			var card: int = int(cmd.get("kind", -1))
			var index: int = g.progress[p].find(card)
			if index < 0:
				return "Non hai quella carta."
			g.pending.remove_at(0)
			g.progress[p].remove_at(index)
			g.progress_decks[PROGRESS_TRACK[card]].insert(0, card)
			g._say("%s scarta una carta progresso." % g.names[p])
		"relocate":
			var from: int = int(first["from"])
			if not knight_moves(g, p, from).has(at):
				return "Scegli un angolo libero della tua rete."
			g.pending.remove_at(0)
			_place(g, p, at, int(first["rank"]), int(first["active"]))
			g._update_routes()
			g._say("%s sposta la Sentinella scacciata." % g.names[p])
	_trim(g)
	advance(g)
	return ""


## Toglie dalla coda le scelte che non si possono più fare (mazzi finiti, riserva vuota).
static func _trim(g: TableGame) -> void:
	while not g.pending.is_empty():
		var first: Dictionary = g.pending[0]
		var kind: String = str(first["kind"])
		var who: int = int(first["p"])
		var dead: bool = false
		match kind:
			"draw":
				dead = g.progress_decks[0].is_empty() and g.progress_decks[1].is_empty() and g.progress_decks[2].is_empty()
			"pick":
				dead = true
				for r: int in TableBoard.RES_COUNT:
					dead = dead and g.bank[r] <= 0
			"progress_discard":
				dead = g.progress[who].size() <= PROGRESS_LIMIT
			"sack":
				dead = plain_cities(g, who).is_empty()
		if not dead:
			return
		g.pending.remove_at(0)


# ---------------- Il tiro ----------------

## Il tiro con tre dadi. `white` e `red` diversi da 0 = valori decisi dal Trasmutatore.
static func roll(g: TableGame, p: int, white: int = 0, red: int = 0) -> String:
	if g.phase != TableGame.Phase.ROLL:
		return "Hai già tirato."
	if white > 0:
		g.dice = Vector2i(white, red)
	else:
		g.dice = Vector2i(g._rng.randi_range(1, 6), g._rng.randi_range(1, 6))
	var face: int = g._rng.randi_range(1, 6)
	g.event_die = EVENT_FLEET if face <= 3 else face - 4
	g.red_die = g.dice.y
	g.roll_serial += 1
	g.last_gains.clear()
	g.last_gold.clear()
	g.roll_counts[g.dice.x + g.dice.y] += 1
	g._say("%s tira %d, dado degli eventi: %s." % [g.names[p], g.dice.x + g.dice.y, EVENT_NAMES[g.event_die]])
	g.roll_stage = 1
	advance(g)
	return ""


## Porta avanti il tiro: 1 la Flotta, 2 le carte progresso, 3 la produzione o il 7. Si ferma a ogni scelta in sospeso.
static func advance(g: TableGame) -> void:
	while g.pending.is_empty() and g.roll_stage > 0:
		match g.roll_stage:
			1:
				g.roll_stage = 2
				if g.event_die == EVENT_FLEET:
					g.fleet += 1
					if g.fleet >= FLEET_STEPS:
						_attack(g)
			2:
				g.roll_stage = 3
				if g.event_die >= 0 and g.event_die < GOODS:
					for q: int in _seats(g):
						var level: int = g.improve[q][g.event_die]
						if level >= 1 and g.red_die <= level + 1:
							_draw(g, q, g.event_die, false)
			_:
				g.roll_stage = 0
				var total: int = g.dice.x + g.dice.y
				if total == 7:
					_seven(g)
				else:
					_produce(g, total)
					g.phase = TableGame.Phase.MAIN
		_trim(g)


static func _seven(g: TableGame) -> void:
	g.raider_from_seven = true
	g._discard_card = false
	g.discard_to = -1
	g._raider_back = TableGame.Phase.MAIN
	var someone: bool = false
	for q: int in g.players:
		var total: int = g.hand_total(q)
		g.discard_need[q] = total / 2 if total > hand_limit(g, q) else 0
		someone = someone or g.discard_need[q] > 0
	if someone:
		g.phase = TableGame.Phase.DISCARD
	else:
		_discards_done(g)


## Scarti finiti: dopo un 7 si muove il Razziatore (solo se la Flotta ha già attaccato), dopo una carta si torna al turno.
static func _discards_done(g: TableGame) -> void:
	if g._discard_card:
		g._discard_card = false
		g.discard_to = -1
		g.phase = TableGame.Phase.MAIN
	elif g.first_attack:
		g.phase = TableGame.Phase.RAIDER
	else:
		g.raider_from_seven = false
		g.phase = TableGame.Phase.MAIN
		g._say("Il Razziatore non si muove finché la Flotta non ha attaccato.")


## La produzione: come nel gioco base, ma una città su Selva, Prateria o Vette dà 1 risorsa e 1 merce.
static func _produce(g: TableGame, total: int) -> void:
	var want: Array[PackedInt32Array] = []
	for q: int in g.players:
		want.append(g._zeros(CARD_KINDS))
	var gains: Array[Vector4i] = []
	for h: int in g.board.hexes.size():
		if g.board.token[h] != total or h == g.raider_hex:
			continue
		var r: int = g.board.terrain[h]
		if r >= TableBoard.RES_COUNT:
			continue
		var good: int = GOOD_TERRAIN.find(r)
		for v: int in g.board.hex_vertices[h]:
			var o: int = g.vertex_owner[v]
			if o < 0:
				continue
			if g.vertex_level[v] == 2 and good >= 0:
				want[o][r] += 1
				want[o][GOOD_BASE + good] += 1
				gains.append(Vector4i(h, o, r, 1))
				gains.append(Vector4i(h, o, GOOD_BASE + good, 1))
			else:
				want[o][r] += g.vertex_level[v]
				gains.append(Vector4i(h, o, r, g.vertex_level[v]))
	for i: int in CARD_KINDS:
		var asked: int = 0
		var takers: int = 0
		for q: int in g.players:
			asked += want[q][i]
			takers += 1 if want[q][i] > 0 else 0
		if asked > bank_of(g, i):
			if takers != 1:
				for q: int in g.players:
					want[q][i] = 0
				continue
			for q: int in g.players:
				want[q][i] = mini(want[q][i], bank_of(g, i))
		for q: int in g.players:
			_give(g, q, i, want[q][i])
			_bank_add(g, i, -want[q][i])
	for gain: Vector4i in gains:
		if want[gain.y][gain.z] > 0:
			g.last_gains.append(gain)
	# Scienza 3: chi non ha ricevuto niente prende una risorsa a scelta.
	for q: int in _seats(g):
		if g.improve[q][0] < POWER_LEVEL:
			continue
		var got: int = 0
		for i: int in CARD_KINDS:
			got += want[q][i]
		if got == 0:
			_push(g, {"kind": "pick", "p": q}, false)


## Pesca una carta progresso: i punti si rivelano subito; oltre le quattro carte in mano se ne scarta una.
static func _draw(g: TableGame, p: int, track: int, front: bool) -> void:
	if g.progress_decks[track].is_empty():
		return
	var last: int = g.progress_decks[track].size() - 1
	var kind: int = g.progress_decks[track][last]
	g.progress_decks[track].remove_at(last)
	if is_point(kind):
		g.point_cards[p] += 1
		g._say("%s rivela %s: 1 punto." % [g.names[p], PROGRESS_NAMES[kind]])
		return
	g.progress[p].append(kind)
	g._say("%s pesca una carta di %s." % [g.names[p], TRACK_NAMES[track]])
	if g.progress[p].size() > PROGRESS_LIMIT:
		_push(g, {"kind": "progress_discard", "p": p}, front)


# ---------------- La Flotta ----------------

static func _attack(g: TableGame) -> void:
	g.attacks += 1
	g.fleet = 0
	var force: int = fleet_strength(g)
	var each := PackedInt32Array()
	var defence: int = 0
	for q: int in g.players:
		each.append(strength(g, q))
		defence += each[q]
	var heroes := PackedInt32Array()
	var losers := PackedInt32Array()
	if defence >= force:
		g.repelled += 1
		var top: int = 0
		for q: int in g.players:
			top = maxi(top, each[q])
		if top > 0:
			for q: int in _seats(g):
				if each[q] == top:
					heroes.append(q)
		if heroes.size() == 1:
			g.defender[heroes[0]] += 1
			g._say("La Flotta è respinta: %s è Difensore (+1 punto)." % g.names[heroes[0]])
		else:
			for q: int in heroes:
				_push(g, {"kind": "draw", "p": q}, false)
			g._say("La Flotta è respinta: i più forti a pari merito pescano una carta progresso.")
	else:
		var low: int = -1
		for q: int in g.players:
			if not plain_cities(g, q).is_empty() and (low == -1 or each[q] < low):
				low = each[q]
		for q: int in _seats(g):
			if each[q] == low and not plain_cities(g, q).is_empty():
				losers.append(q)
		g._say("La Flotta sfonda le difese (%d contro %d)." % [force, defence])
		for q: int in losers:
			var cities: PackedInt32Array = plain_cities(g, q)
			if cities.size() == 1:
				_sack(g, q, cities[0])
			else:
				_push(g, {"kind": "sack", "p": q}, false)
	for v: int in g.knight_owner.size():
		g.knight_active[v] = 0
	g.first_attack = true
	g.last_attack = {"turn": g.turn, "strength": force, "defence": defence, "won": defence >= force, "each": each, "heroes": heroes, "losers": losers}


## La città saccheggiata torna avamposto (se il giocatore non ha più pedine di avamposto, sparisce) e perde le Mura.
static func _sack(g: TableGame, p: int, v: int) -> void:
	g.walls[v] = 0
	g.cities_left[p] += 1
	g.sacked[p] += 1
	if g.outposts_left[p] > 0:
		g.outposts_left[p] -= 1
		g.vertex_level[v] = 1
		g._say("%s perde una città: torna avamposto." % g.names[p])
	else:
		g.vertex_level[v] = 0
		g.vertex_owner[v] = -1
		g._update_routes()
		g._say("%s perde una città: non ha avamposti per sostituirla." % g.names[p])


# ---------------- Sentinelle ----------------

static func _place(g: TableGame, p: int, v: int, rank: int, active: int) -> void:
	g.knight_owner[v] = p
	g.knight_rank[v] = rank
	g.knight_active[v] = active
	g.knight_turn[v] = -1
	g.knight_up[v] = -1


static func _clear(g: TableGame, v: int) -> void:
	g.knight_owner[v] = -1
	g.knight_rank[v] = 0
	g.knight_active[v] = 0
	g.knight_turn[v] = -1
	g.knight_up[v] = -1


static func _knight(g: TableGame, p: int, v: int) -> String:
	var why: String = knight_why(g, p, v)
	if why != "":
		return why
	if not g._pay(p, COST_KNIGHT):
		return "Ti mancano risorse."
	_place(g, p, v, 1, 0)
	g._update_routes()
	g._say("%s arruola una Sentinella." % g.names[p])
	return ""


static func _promote(g: TableGame, p: int, v: int) -> String:
	var why: String = promote_why(g, p, v)
	if why != "":
		return why
	if not g._pay(p, COST_KNIGHT):
		return "Ti mancano risorse."
	g.knight_rank[v] += 1
	g.knight_up[v] = g.turn
	g._say("%s promuove una Sentinella al grado %d." % [g.names[p], g.knight_rank[v]])
	return ""


static func _activate(g: TableGame, p: int, v: int) -> String:
	if v < 0 or v >= g.knight_owner.size() or g.knight_owner[v] != p:
		return "Lì non c'è una tua Sentinella."
	if g.knight_active[v] == 1:
		return "È già attiva."
	if not g._pay(p, COST_ACTIVATE):
		return "Ti mancano risorse."
	g.knight_active[v] = 1
	g.knight_turn[v] = g.turn
	g._say("%s attiva una Sentinella." % g.names[p])
	return ""


static func _act_why(g: TableGame, p: int, v: int) -> String:
	if v < 0 or v >= g.knight_owner.size() or g.knight_owner[v] != p:
		return "Lì non c'è una tua Sentinella."
	if g.knight_active[v] == 0:
		return "La Sentinella va prima attivata."
	if g.knight_turn[v] == g.turn:
		return "Una Sentinella attivata in questo turno agisce dal prossimo."
	return ""


## Sposta la Sentinella su un angolo libero della sua rete, o scaccia una Sentinella rivale più debole. Poi si spegne.
static func _knight_move(g: TableGame, p: int, from: int, to: int) -> String:
	var why: String = _act_why(g, p, from)
	if why != "":
		return why
	var rank: int = g.knight_rank[from]
	var up: int = g.knight_up[from]
	if knight_moves(g, p, from).has(to):
		_clear(g, from)
		_place(g, p, to, rank, 0)
		g.knight_up[to] = up
		g._update_routes()
		g._say("%s sposta una Sentinella." % g.names[p])
		return ""
	if knight_displaces(g, p, from).has(to):
		var other: int = g.knight_owner[to]
		var other_rank: int = g.knight_rank[to]
		var other_active: int = g.knight_active[to]
		_clear(g, from)
		_place(g, p, to, rank, 0)
		g.knight_up[to] = up
		g._say("%s scaccia una Sentinella di %s." % [g.names[p], g.names[other]])
		_evict(g, other, to, other_rank, other_active)
		g._update_routes()
		return ""
	return "Lì quella Sentinella non arriva: serve un angolo libero della stessa rete, o una Sentinella rivale più debole."


## La Sentinella scacciata da `from` va su un angolo libero della rete del suo padrone: se ce n'è uno solo ci va da
## sola, se ce ne sono di più sceglie il padrone (scelta in sospeso), se non ce ne sono è persa.
static func _evict(g: TableGame, owner: int, from: int, rank: int, active: int) -> void:
	var spots: PackedInt32Array = knight_moves(g, owner, from)
	if spots.is_empty():
		g._say("La Sentinella di %s non ha dove andare: è persa." % g.names[owner])
	elif spots.size() == 1:
		_place(g, owner, spots[0], rank, active)
	else:
		_push(g, {"kind": "relocate", "p": owner, "from": from, "rank": rank, "active": active}, true)


static func _knight_chase(g: TableGame, p: int, v: int) -> String:
	var why: String = _act_why(g, p, v)
	if why != "":
		return why
	if not g.first_attack:
		return "Il Razziatore non si muove finché la Flotta non ha attaccato."
	if not g.board.hex_vertices[g.raider_hex].has(v):
		return "La Sentinella deve stare su un angolo della casella del Razziatore."
	g.knight_active[v] = 0
	g.raider_from_seven = false
	g._raider_back = TableGame.Phase.MAIN
	g.phase = TableGame.Phase.RAIDER
	g._say("%s caccia il Razziatore con una Sentinella." % g.names[p])
	return ""


# ---------------- Sviluppi, Metropoli, Mura ----------------

static func _improve(g: TableGame, p: int, track: int, discount: int) -> String:
	var why: String = improve_why(g, p, track, discount)
	if why != "":
		return why
	var cost: int = maxi(0, improve_cost(g, p, track) - discount)
	g.goods[p][track] -= cost
	g.goods_bank[track] += cost
	g.improve[p][track] += 1
	var level: int = g.improve[p][track]
	g._say("%s porta %s al livello %d." % [g.names[p], TRACK_NAMES[track], level])
	if _wins_metropolis(g, p, track, level):
		g.metro_holder[track] = p
		g.metro_vertex[track] = -1
		var cities: PackedInt32Array = plain_cities(g, p)
		if cities.size() == 1:
			g.metro_vertex[track] = cities[0]
			g._say("%s fonda la Metropoli di %s." % [g.names[p], TRACK_NAMES[track]])
		else:
			_push(g, {"kind": "metropolis", "p": p, "track": track}, true)
	return ""


static func _wall(g: TableGame, p: int, v: int, free: bool) -> String:
	if walls_of(g, p) >= WALLS_MAX:
		return "Hai già tre Mura."
	if not wall_spots(g, p).has(v):
		return "Le Mura si alzano su una tua città che non le ha."
	if not free and not g._pay(p, COST_WALL):
		return "Ti mancano risorse."
	g.walls[v] = 1
	g._say("%s alza le Mura." % g.names[p])
	return ""


# ---------------- Scambi e scarti con le merci ----------------

static func _three(list: Array) -> Array:
	return list if list.size() == GOODS else [0, 0, 0]


static func _bank(g: TableGame, p: int, give: int, take: int) -> String:
	if g.phase != TableGame.Phase.MAIN:
		return "Prima tira i dadi."
	if not is_card(give) or not is_card(take) or give == take:
		return "Scambio non valido."
	var need: int = card_ratio(g, p, give)
	if held(g, p, give) < need:
		return "Servono %d %s." % [need, card_name(give)]
	if bank_of(g, take) <= 0:
		return "La riserva non ne ha più."
	_give(g, p, give, -need)
	_bank_add(g, give, need)
	_give(g, p, take, 1)
	_bank_add(g, take, -1)
	g._say("%s scambia con la riserva." % g.names[p])
	return ""


static func _offer(g: TableGame, p: int, other: int, give: Array, take: Array, give_goods: Array, take_goods: Array) -> String:
	if g.phase != TableGame.Phase.MAIN:
		return "Prima tira i dadi."
	if other < 0 or other >= g.players or other == p or give.size() != TableBoard.RES_COUNT or take.size() != TableBoard.RES_COUNT:
		return "Scambio non valido."
	if (not give_goods.is_empty() and give_goods.size() != GOODS) or (not take_goods.is_empty() and take_goods.size() != GOODS):
		return "Scambio non valido."
	var all_give: Array = give.duplicate() + _three(give_goods)
	var all_take: Array = take.duplicate() + _three(take_goods)
	var out_total: int = 0
	var in_total: int = 0
	for i: int in CARD_KINDS:
		if int(all_give[i]) < 0 or int(all_take[i]) < 0 or held(g, p, i) < int(all_give[i]):
			return "Non hai quelle carte."
		if int(all_give[i]) > 0 and int(all_take[i]) > 0:
			return "Non si scambia una carta con la stessa carta."
		out_total += int(all_give[i])
		in_total += int(all_take[i])
	if out_total == 0 or in_total == 0:
		return "Uno scambio dà e riceve."
	g.offer = {"from": p, "to": other, "give": give.duplicate(), "get": take.duplicate(),
		"give_goods": _three(give_goods).duplicate(), "get_goods": _three(take_goods).duplicate()}
	g.offers_this_turn += 1
	g._say("%s propone uno scambio a %s." % [g.names[p], g.names[other]])
	return ""


static func _answer(g: TableGame, p: int, yes: bool) -> String:
	if g.offer.is_empty() or int(g.offer["to"]) != p:
		return "Nessuna proposta per te."
	var from: int = int(g.offer["from"])
	var give: Array = g.offer["give"]
	var take: Array = g.offer["get"]
	var all_give: Array = give + _three(g.offer.get("give_goods", []))
	var all_take: Array = take + _three(g.offer.get("get_goods", []))
	g.offer = {}
	var ok: bool = yes and g.phase == TableGame.Phase.MAIN
	for i: int in CARD_KINDS:
		ok = ok and held(g, from, i) >= int(all_give[i]) and held(g, p, i) >= int(all_take[i])
	if not ok:
		g._say("%s rifiuta." % g.names[p])
		return ""
	for i: int in CARD_KINDS:
		_give(g, from, i, int(all_take[i]) - int(all_give[i]))
		_give(g, p, i, int(all_give[i]) - int(all_take[i]))
	g._say("%s scambia con %s." % [g.names[from], g.names[p]])
	return ""


## Lo scarto conta risorse e merci: `cards` le cinque risorse, `goods` le tre merci (si può omettere).
## Con il «Patto di alleanza» le carte vanno a chi l'ha giocato (discard_to) invece che alla riserva.
static func _discard(g: TableGame, p: int, cards: Array, goods_cards: Array) -> String:
	if g.phase != TableGame.Phase.DISCARD or g.discard_need[p] <= 0:
		return "Non devi scartare."
	if cards.size() != TableBoard.RES_COUNT or (not goods_cards.is_empty() and goods_cards.size() != GOODS):
		return "Scarto non valido."
	var all_cards: Array = cards + _three(goods_cards)
	var total: int = 0
	for i: int in CARD_KINDS:
		var n: int = int(all_cards[i])
		if n < 0 or n > held(g, p, i):
			return "Non hai quelle carte."
		total += n
	if total != g.discard_need[p]:
		return "Devi scartarne %d." % g.discard_need[p]
	for i: int in CARD_KINDS:
		var n: int = int(all_cards[i])
		_give(g, p, i, -n)
		if g.discard_to >= 0:
			_give(g, g.discard_to, i, n)
		else:
			_bank_add(g, i, n)
	g.discard_need[p] = 0
	if g.discard_to >= 0:
		g._say("%s dà %d carte a %s." % [g.names[p], total, g.names[g.discard_to]])
	else:
		g._say("%s scarta %d carte." % [g.names[p], total])
	for q: int in g.players:
		if g.discard_need[q] > 0:
			return ""
	_discards_done(g)
	return ""


# ---------------- Carte progresso ----------------

## Vero se il giocatore ha quella carta e la può giocare adesso (esiste almeno un bersaglio valido).
static func progress_playable(g: TableGame, p: int, kind: int) -> bool:
	if kind < 0 or kind >= PROGRESS_NAMES.size() or not g.progress[p].has(kind) or _phase_why(g, p, kind) != "":
		return false
	match kind:
		Card.DICE, Card.RES_MONO, Card.GOODS_MONO, Card.CONVOY:
			return true
		Card.CRANE:
			for t: int in GOODS:
				if improve_why(g, p, t, 1) == "":
					return true
			return false
		Card.GRAIN, Card.ORE, Card.TRAILS, Card.HALVE, Card.MUSTER, Card.TRIBUTE:
			return progress_why(g, p, {"kind": kind}) == ""
		Card.FORCE:
			for r: int in TableBoard.RES_COUNT:
				if progress_why(g, p, {"kind": kind, "a": r}) == "":
					return true
			return false
	return not progress_targets(g, p, kind).is_empty()


## I bersagli principali della carta: gli "at" validi per le carte "at:*", le Sentinelle per "knights", le caselle
## per "swap", le vittime per "take2" e "peek", le Sentinelle rivali per "defect", i lati per "untrail", i rami per
## "track". Vuoto per le carte senza bersaglio.
static func progress_targets(g: TableGame, p: int, kind: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	match kind:
		Card.CRANE:
			for t: int in GOODS:
				if improve_why(g, p, t, 1) == "":
					out.append(t)
		Card.WALL:
			return wall_spots(g, p)
		Card.SWAP:
			return swap_hexes(g)
		Card.CITY:
			if g.cities_left[p] > 0 and g.can_pay(p, COST_CITY_CARD):
				return g.city_spots(p)
		Card.PROMOTE:
			return promotable(g, p)
		Card.TAKE2:
			for q: int in g.players:
				if q != p and g.public_points(q) > g.public_points(p) and g.hand_total(q) > 0:
					out.append(q)
		Card.EMPORIUM:
			return emporium_hexes(g, p)
		Card.RAID_ALL:
			if g.first_attack:
				return g.raider_hexes()
		Card.DEFECT:
			for v: int in g.knight_owner.size():
				if g.knight_owner[v] != -1 and g.knight_owner[v] != p:
					out.append(v)
		Card.UNTRAIL:
			return open_trails(g)
		Card.DISPLACE:
			for v: int in g.knight_owner.size():
				if g.knight_owner[v] != -1 and g.knight_owner[v] != p and g._touches(p, v, -1):
					out.append(v)
		Card.PEEK:
			for q: int in g.players:
				if q != p and not g.progress[q].is_empty():
					out.append(q)
	return out


static func _phase_why(g: TableGame, p: int, kind: int) -> String:
	if not g.pending.is_empty() or not g.offer.is_empty() or p != g.current:
		return "Non puoi giocare una carta adesso."
	if kind == Card.DICE:
		return "" if g.phase == TableGame.Phase.ROLL else "Il Trasmutatore si gioca prima di tirare i dadi."
	return "" if g.phase == TableGame.Phase.MAIN else "Le carte progresso si giocano dopo aver tirato i dadi."


## Perché quel comando "progress" non si può eseguire ("" = si può). Non cambia niente.
static func progress_why(g: TableGame, p: int, cmd: Dictionary) -> String:
	return _card(g, p, cmd, false)


static func _play(g: TableGame, p: int, cmd: Dictionary) -> String:
	var why: String = _card(g, p, cmd, false)
	if why != "":
		return why
	var kind: int = int(cmd.get("kind", -1))
	g.progress[p].remove_at(g.progress[p].find(kind))
	g.progress_decks[PROGRESS_TRACK[kind]].insert(0, kind)
	g._say("%s gioca %s." % [g.names[p], PROGRESS_NAMES[kind]])
	_card(g, p, cmd, true)
	_trim(g)
	advance(g)
	return ""


## Controlla la carta e, con `run`, la esegue. Ogni ramo controlla tutto prima di toccare lo stato.
static func _card(g: TableGame, p: int, cmd: Dictionary, run: bool) -> String:
	var kind: int = int(cmd.get("kind", -1))
	var at: int = int(cmd.get("at", -1))
	var a: int = int(cmd.get("a", -1))
	var b: int = int(cmd.get("b", -1))
	var victim: int = int(cmd.get("victim", -1))
	if kind < 0 or kind >= PROGRESS_NAMES.size():
		return "Carta sconosciuta."
	if not run:
		if not g.progress[p].has(kind):
			return "Non hai quella carta."
		var when: String = _phase_why(g, p, kind)
		if when != "":
			return when
	match kind:
		Card.DICE:
			if a < 1 or a > 6 or b < 1 or b > 6:
				return "Scegli il valore dei due dadi."
			if run:
				roll(g, p, a, b)
		Card.CRANE:
			var why: String = improve_why(g, p, a, 1)
			if why != "":
				return why
			if run:
				_improve(g, p, a, 1)
		Card.WALL:
			if not wall_spots(g, p).has(at):
				return "Le Mura si alzano su una tua città che non le ha."
			if run:
				_wall(g, p, at, true)
		Card.SWAP:
			var free: PackedInt32Array = swap_hexes(g)
			if a == b or not free.has(a) or not free.has(b):
				return "Scegli due caselle con un numero diverso da 2, 6, 8 e 12."
			if run:
				var keep: int = g.board.token[a]
				g.board.token[a] = g.board.token[b]
				g.board.token[b] = keep
		Card.GRAIN, Card.ORE:
			var res: int = TableBoard.Terrain.FERTILE if kind == Card.GRAIN else TableBoard.Terrain.PEAK
			var cells: int = terrain_touch(g, p, res)
			if cells == 0:
				return "Non tocchi nessuna casella di %s." % TableBoard.TERRAIN_NAMES[res]
			if g.bank[res] <= 0:
				return "La riserva non ne ha più."
			if run:
				var n: int = mini(2 * cells, g.bank[res])
				g.bank[res] -= n
				g.hand[p][res] += n
		Card.CITY:
			if g.cities_left[p] <= 0:
				return "Hai finito le città."
			if not g.city_spots(p).has(at):
				return "La città nasce da un tuo avamposto."
			if not g.can_pay(p, COST_CITY_CARD):
				return "Servono 2 Metalli e 1 Nutrienti."
			if run:
				g._pay(p, COST_CITY_CARD)
				g.vertex_level[at] = 2
				g.cities_left[p] -= 1
				g.outposts_left[p] += 1
		Card.POINT_S, Card.POINT_D:
			return "Questa carta vale già 1 punto: non si gioca."
		Card.TRAILS:
			if g.trails_left[p] <= 0 or g.trail_edges(p).is_empty():
				return "Non hai dove stendere una rotta."
			if run:
				g.free_trails = mini(2, g.trails_left[p])
		Card.PROMOTE:
			var first_why: String = promote_why(g, p, a)
			if first_why != "":
				return first_why
			if b != -1:
				if a == b:
					return "Scegli due Sentinelle diverse."
				g.knight_rank[a] += 1
				var second_why: String = promote_why(g, p, b)
				g.knight_rank[a] -= 1
				if second_why != "":
					return second_why
			if run:
				for v: int in [a, b]:
					if v != -1:
						g.knight_rank[v] += 1
						g.knight_up[v] = g.turn
		Card.FORCE:
			if not g._is_res(a) or g.hand[p][a] <= 0:
				return "Scegli una risorsa che hai in mano."
			var someone: bool = false
			for q: int in g.players:
				someone = someone or (q != p and goods_total(g, q) > 0)
			if not someone:
				return "Nessun rivale ha merci."
			if run:
				for q: int in _seats(g):
					if q == p or goods_total(g, q) == 0 or g.hand[p][a] <= 0:
						continue
					var most: int = 0
					for k: int in GOODS:
						if g.goods[q][k] > g.goods[q][most]:
							most = k
					g.hand[p][a] -= 1
					g.hand[q][a] += 1
					g.goods[q][most] -= 1
					g.goods[p][most] += 1
		Card.TAKE2:
			if victim < 0 or victim >= g.players or victim == p or g.public_points(victim) <= g.public_points(p):
				return "Scegli un rivale con più punti di te."
			var cards: int = g.hand_total(victim)
			if cards == 0:
				return "Quel rivale non ha carte."
			if not is_card(a) or held(g, victim, a) < 1:
				return "Scegli carte che il rivale ha."
			if cards >= 2 and (not is_card(b) or held(g, victim, b) < (2 if a == b else 1)):
				return "Scegli due carte che il rivale ha."
			if run:
				_give(g, victim, a, -1)
				_give(g, p, a, 1)
				if cards >= 2:
					_give(g, victim, b, -1)
					_give(g, p, b, 1)
		Card.EMPORIUM:
			if not emporium_hexes(g, p).has(at):
				return "L'Emporio va su una casella che dà risorse e tocca una tua costruzione."
			if run:
				g.merchant_hex = at
				g.merchant_owner = p
		Card.CONVOY:
			if not is_card(a):
				return "Scegli una risorsa o una merce."
			if run and not g.convoy.has(a):
				g.convoy.append(a)
		Card.RES_MONO:
			if not g._is_res(a):
				return "Scegli una risorsa."
			if run:
				for q: int in g.players:
					if q != p:
						var n: int = mini(2, g.hand[q][a])
						g.hand[q][a] -= n
						g.hand[p][a] += n
		Card.GOODS_MONO:
			if a < GOOD_BASE or a >= CARD_KINDS:
				return "Scegli una merce."
			if run:
				for q: int in g.players:
					if q != p and g.goods[q][a - GOOD_BASE] > 0:
						g.goods[q][a - GOOD_BASE] -= 1
						g.goods[p][a - GOOD_BASE] += 1
		Card.RAID_ALL:
			if not g.first_attack:
				return "Il Razziatore non si muove finché la Flotta non ha attaccato."
			if not g.raider_allowed(at):
				return "Il Razziatore deve cambiare casella."
			if run:
				g.raider_hex = at
				for q: int in g.raider_victims(at, p):
					g._steal(p, q)
		Card.DEFECT:
			if at < 0 or at >= g.knight_owner.size() or g.knight_owner[at] == -1 or g.knight_owner[at] == p:
				return "Scegli una Sentinella rivale."
			var rank: int = _defect_rank(g, p, g.knight_rank[at])
			if b != -1:
				if rank == 0:
					return "Non hai pedine di quel grado o più basse da mettere."
				var spots: PackedInt32Array = knight_spots(g, p)
				if b != at and not spots.has(b):
					return "La tua Sentinella va su un angolo libero toccato da una tua rotta."
				if b == at and not g._touches(p, at, -1):
					return "La tua Sentinella va su un angolo libero toccato da una tua rotta."
			if run:
				var active: int = g.knight_active[at]
				_clear(g, at)
				if b != -1:
					_place(g, p, b, rank, active)
				g._update_routes()
		Card.UNTRAIL:
			if not open_trails(g).has(at):
				return "Scegli una rotta con un capo libero."
			var owner: int = g.edge_owner[at]
			if b != -1:
				if owner != p:
					return "Solo una tua rotta si rimette altrove."
				if b == at:
					return "La rotta deve cambiare lato."
				g.edge_owner[at] = -1
				var fits: bool = g.trail_edges(p).has(b)
				g.edge_owner[at] = owner
				if not fits:
					return "La rotta deve continuare la tua rete."
			if run:
				g.edge_owner[at] = -1
				if b != -1:
					g.edge_owner[b] = p
				else:
					g.trails_left[owner] += 1
				g._update_routes()
		Card.DISPLACE:
			if at < 0 or at >= g.knight_owner.size() or g.knight_owner[at] == -1 or g.knight_owner[at] == p or not g._touches(p, at, -1):
				return "Scegli una Sentinella rivale su un angolo toccato da una tua rotta."
			if run:
				var other: int = g.knight_owner[at]
				var other_rank: int = g.knight_rank[at]
				var other_active: int = g.knight_active[at]
				_clear(g, at)
				_evict(g, other, at, other_rank, other_active)
				g._update_routes()
		Card.HALVE:
			var hit: bool = false
			for q: int in g.players:
				hit = hit or (q != p and g.public_points(q) >= g.public_points(p) and g.hand_total(q) >= 2)
			if not hit:
				return "Nessun rivale ha almeno i tuoi punti e carte da scartare."
			if run:
				for q: int in g.players:
					g.discard_need[q] = g.hand_total(q) / 2 if q != p and g.public_points(q) >= g.public_points(p) else 0
				g._discard_card = true
				g.discard_to = -1
				g.phase = TableGame.Phase.DISCARD
		Card.PEEK:
			if victim < 0 or victim >= g.players or victim == p or g.progress[victim].is_empty():
				return "Scegli un rivale che ha carte progresso."
			if not g.progress[victim].has(a):
				return "Scegli una carta che il rivale ha."
			if run:
				g.progress[victim].remove_at(g.progress[victim].find(a))
				g.progress[p].append(a)
				if g.progress[p].size() > PROGRESS_LIMIT:
					_push(g, {"kind": "progress_discard", "p": p}, true)
		Card.MUSTER:
			if inactive_knights(g, p).is_empty():
				return "Non hai Sentinelle da attivare."
			if run:
				for v: int in inactive_knights(g, p):
					g.knight_active[v] = 1
					g.knight_turn[v] = g.turn
		Card.TRIBUTE:
			var owed: bool = false
			for q: int in g.players:
				owed = owed or (q != p and g.public_points(q) > g.public_points(p) and g.hand_total(q) > 0)
			if not owed:
				return "Nessun rivale con più punti di te ha carte."
			if run:
				for q: int in g.players:
					g.discard_need[q] = mini(2, g.hand_total(q)) if q != p and g.public_points(q) > g.public_points(p) else 0
				g._discard_card = true
				g.discard_to = p
				g.phase = TableGame.Phase.DISCARD
	return ""


## Il grado della Sentinella che il giocatore può mettere con la «Diserzione»: quello tolto, o il più alto sotto di
## lui di cui ha ancora una pedina (0 = nessuna).
static func _defect_rank(g: TableGame, p: int, rank: int) -> int:
	for r: int in range(rank, 0, -1):
		# Una Sentinella d'élite (grado 3) solo con la Fortezza, come per la promozione.
		if r == 3 and g.improve[p][2] < POWER_LEVEL:
			continue
		if knight_count(g, p, r) < KNIGHTS_PER_RANK:
			return r
	return 0
