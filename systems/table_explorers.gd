class_name TableExplorers
extends RefCounted
## Le regole dell'espansione 3 «Pirati ed Esploratori» del gioco da tavolo: una terra di casa, il Vuoto e i Settori
## inesplorati; Spazioporti al posto delle città, Navette che si muovono e portano un carico (Pionieri, Equipaggi,
## Plasma, Spezie), Crediti, il Corsaro e tre missioni (Covi, Plasma, Spezie). Niente città, carte, rotta più lunga,
## guardia più grande né Razziatore.
## Solo funzioni statiche che lavorano su una TableGame: lo stato sta lì (e nella sua plancia), così registro,
## replay e impronta restano quelli di sempre. TableGame._apply passa di qui prima delle regole di base: apply()
## risponde PASS per i verbi che non sono suoi. Solo matematica: niente nodi, niente grafica.
## In questa espansione non ci sono scelte in sospeso: TableGame.pending resta sempre vuota.

const ID: int = 3
const NAME: String = "Pirati ed Esploratori"
## I punti per vincere secondo le missioni accese (0, 1, 2, 3), se nessuno ha scelto altro con il verbo "goal".
const GOALS: Array[int] = [12, 14, 15, 17]
const MISSIONS: int = 3

enum Mission { LAIRS, PLASMA, SPICE }
const MISSION_NAMES: Array[String] = ["Covi", "Plasma", "Spezie"]
const MISSION_TEXT: Array[String] = [
	"Porta Equipaggi su un Covo scoperto: al terzo il Covo cade, ogni Equipaggio vale 1 punto missione, chi ne ha messi di più prende 2 Crediti e il Covo diventa un Giacimento.",
	"Quando esce il numero di un Banco di plasma lì compare un gettone: caricalo su una Navetta e portalo al Consiglio. Ogni Plasma consegnato vale 1 punto missione.",
	"Lascia un Equipaggio in una Colonia aliena: ricevi una Spezia e il vantaggio di quella Colonia. Ogni Spezia consegnata al Consiglio vale 1 punto missione.",
]
const ENCOMIO_TEXT: String = "Chi è da solo in testa a una missione (con almeno 1 punto) ha il suo Encomio: 1 punto in più."

enum Cargo { SETTLER, CREW, PLASMA, SPICE }
const CARGO_NAMES: Array[String] = ["Pioniere", "Equipaggio", "Plasma", "Spezia"]

enum Perk { SPEED, FIGHT, TRIBUTE }
const PERK_NAMES: Array[String] = ["Vele solari", "Arsenale alieno", "Salvacondotto"]
const PERK_TEXT: Array[String] = [
	"Le tue Navette fanno 5 passi per turno invece di 4 (dal turno dopo).",
	"Contro il Corsaro vinci con 3 o più invece che con 4 o più.",
	"Un tributo al Corsaro per turno è gratis.",
]

## Costi (Biomassa, Fibre, Nutrienti, Argilla, Metalli).
const COST_SPACEPORT: Array[int] = [0, 0, 2, 0, 2]
const COST_SHIP: Array[int] = [1, 1, 0, 0, 0]
const COST_SETTLER: Array[int] = [1, 1, 1, 1, 0]
const COST_CREW: Array[int] = [0, 1, 0, 0, 1]
const SHIPS_MAX: int = 3
const CARGO_MAX: int = 2
const SPEED: int = 4
const SPEED_PERK: int = 5
const SPACEPORTS: int = 4
const OUTPOSTS: int = 8
## Quanti Crediti costa una risorsa a scelta, quanti ne dà un Giacimento scoperto e quanti un Giacimento che produce.
const CREDIT_PRICE: int = 2
const GOLD_FOUND: int = 2
const GOLD_OUTPOST: int = 1
const GOLD_SPACEPORT: int = 2
const LAIR_CREWS: int = 3
const LAIR_PRIZE: int = 2
const FIGHT_MIN: int = 4
const FIGHT_MIN_PERK: int = 3
const FIGHT_PRIZE: int = 1

## Le righe di aiuto per chi gioca.
const HELP: Array[String] = [
	"Spazioporto: un avamposto che tocca il Vuoto, per 2 Nutrienti e 2 Metalli. Vale 2 punti e produce come un avamposto.",
	"Navetta: 1 Biomassa e 1 Fibre, accanto a un tuo Spazioporto. Ne hai al massimo 3; ognuna fa 4 passi per turno e porta 2 carichi.",
	"Un passo accanto a un Settore inesplorato lo scopre: la Navetta si ferma e tu prendi 1 risorsa di quel terreno (2 Crediti se è un Giacimento).",
	"Pioniere: costa come un avamposto, si carica allo Spazioporto e fonda un avamposto dove la Navetta tocca terra.",
	"Equipaggio: 1 Fibre e 1 Metalli. Scaccia il Corsaro (dado: 4 o più), conquista i Covi, commercia con le Colonie.",
	"Crediti: 1 a chi non riceve niente da un tiro; 2 Crediti comprano una risorsa a scelta. Non sono carte.",
	"Con il 7 chi ha più di 7 carte ne scarta metà; poi il Corsaro va su una casella di Vuoto e ruba a chi ha una Navetta lì. Per partire da lì o arrivarci serve 1 Credito di tributo.",
]

## Risposta di apply() quando il comando non è di questa espansione: lo guardano le regole di base.
const PASS: String = "\t"
## I verbi che questa espansione guarda da sé (gli altri vanno alle regole di base).
const VERBS: Array[String] = ["roll", "pirate", "spot", "ship", "end", "build_trail", "build_outpost", "spaceport", "build_ship",
	"sail", "settler", "crew", "land", "fight", "unload_crew", "trade_crew", "load", "deliver", "credit_buy"]


# ---------------- Preparazione ----------------

## Quando nasce la plancia: tabelle per casella, pezzi, niente Razziatore, Corsaro fuori dalla plancia.
static func prepare(g: TableGame) -> void:
	var count: int = g.board.hexes.size()
	g.plasma_at.resize(count)
	g.plasma_at.fill(0)
	g.colony_crew.resize(count)
	g.colony_crew.fill(0)
	g.lair_crews.clear()
	for h: int in count:
		g.lair_crews.append(PackedInt32Array())
	g.xship_owner.clear()
	g.xship_edge.clear()
	g.xship_moves.clear()
	g.xship_cargo.clear()
	g.outposts_left.fill(OUTPOSTS)
	g.cities_left.fill(SPACEPORTS)
	g.raider_hex = -1
	g.pirate_hex = -1


## Lo stato dell'espansione che entra nell'impronta della partita (la plancia cambia quando si scopre un settore).
static func digest_state(g: TableGame) -> Array:
	return [g.missions, g.credits, g.credits_earned, g.xship_owner, g.xship_edge, g.xship_moves, g.xship_cargo,
		g.plasma_at, g.lair_crews, g.colony_crew, g.perks, g.mission_points, g.tribute_used, g.last_fight,
		g.last_reveal, g.reveal_serial, g.lairs_conquered, g.plasma_delivered, g.spice_delivered, g.discard_need,
		g.outposts_left, g.cities_left, g.board.terrain, g.board.token, g.board.hidden, g.board.sea, g.board.island,
		g.board.reveal_tokens, g.board.plasma_tokens]


## Le missioni si decidono prima che qualcuno tiri: 0..3 (si accendono le prime N: Covi, Plasma, Spezie).
static func set_missions(g: TableGame, count: int) -> String:
	if g.expansion != ID:
		return "Le missioni ci sono solo con Pirati ed Esploratori."
	if g.phase != TableGame.Phase.ORDER or g._opening_rolled:
		return "Le missioni si decidono prima del primo tiro."
	if count < 0 or count > MISSIONS:
		return "Le missioni vanno da 0 a 3."
	if g.goal == GOALS[g.missions]:
		g.goal = GOALS[count]
	g.missions = count
	g._say("Missioni accese: %d. Si vince a %d punti." % [count, g.goal])
	return ""


# ---------------- Domande: punti ----------------

## Vero se quella missione è accesa in questa partita.
static func mission_on(g: TableGame, m: int) -> bool:
	return g.expansion == ID and m >= 0 and m < g.missions


## Chi ha l'Encomio di una missione: chi è da solo in testa con almeno 1 punto (-1 = nessuno).
static func encomio(g: TableGame, m: int) -> int:
	if not mission_on(g, m):
		return -1
	var top: int = 0
	var holder: int = -1
	for q: int in g.players:
		var n: int = g.mission_points[q][m]
		if n > top:
			top = n
			holder = q
		elif n == top:
			holder = -1
	return holder if top >= 1 else -1


## I punti delle missioni e degli Encomi (si sommano ad avamposti e Spazioporti in TableGame.public_points).
static func extra_points(g: TableGame, p: int) -> int:
	var total: int = 0
	for m: int in MISSIONS:
		total += g.mission_points[p][m]
		total += 1 if encomio(g, m) == p else 0
	return total


static func points_detail(g: TableGame, p: int, outpost_count: int, port_count: int) -> Dictionary:
	var from_missions: int = 0
	var encomi: int = 0
	for m: int in MISSIONS:
		from_missions += g.mission_points[p][m]
		encomi += 1 if encomio(g, m) == p else 0
	return {
		"outposts": outpost_count, "cities": port_count * 2, "cards": 0, "longest": 0, "guard": 0, "islands": 0,
		"metropolis": 0, "defender": 0, "progress": 0, "merchant": 0,
		"spaceports": port_count * 2, "missions": from_missions, "mission_points": g.mission_points[p].duplicate(),
		"encomi": encomi,
		"total": g.points(p), "outpost_count": outpost_count, "city_count": port_count, "spaceport_count": port_count,
	}


## Quanto rende ogni risorsa al giocatore: qui ogni costruzione prende 1, avamposto o Spazioporto che sia.
static func production(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(TableBoard.RES_COUNT)
	for h: int in g.board.hexes.size():
		var t: int = g.board.terrain[h]
		if t >= TableBoard.RES_COUNT:
			continue
		for v: int in g.board.hex_vertices[h]:
			if g.vertex_owner[v] == p:
				out[t] += TableBoard.pips(g.board.token[h])
	return out


# ---------------- Domande: fondazione e Spazioporti ----------------

## Dove si fonda adesso nella fondazione iniziale: sulla terra di casa; il secondo pezzo è uno Spazioporto e deve
## toccare il Vuoto (se non resta nessun angolo così, vale qualunque angolo libero di casa).
static func setup_spots(g: TableGame) -> PackedInt32Array:
	var all := PackedInt32Array()
	var coast := PackedInt32Array()
	for v: int in g.vertex_owner.size():
		if g.spot_free(v) and g.board.vertex_island(v) == 0:
			all.append(v)
			if g.board.vertex_coast(v):
				coast.append(v)
	if g.setup_index >= g.players and not coast.is_empty():
		return coast
	return all


## Vero se il pezzo iniziale che si sta mettendo (o si è appena messo) è lo Spazioporto.
static func setup_is_port(g: TableGame) -> bool:
	return g.setup_index >= g.players


## I lati dove, al posto della rotta, può partire una Navetta dallo Spazioporto appena fondato.
static func setup_ship_edges(g: TableGame) -> PackedInt32Array:
	var out := PackedInt32Array()
	if g.phase != TableGame.Phase.TRAIL or g.last_spot < 0 or g.vertex_level[g.last_spot] != 2:
		return out
	for e: int in g.board.vertex_edges[g.last_spot]:
		if g.board.edge_sea(e):
			out.append(e)
	return out


static func spaceports_of(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in g.vertex_owner.size():
		if g.vertex_owner[v] == p and g.vertex_level[v] == 2:
			out.append(v)
	return out


## Perché quell'avamposto non può diventare Spazioporto ("" = può). Non guarda fase né turno.
static func spaceport_why(g: TableGame, p: int, v: int) -> String:
	if v < 0 or v >= g.vertex_owner.size() or g.vertex_owner[v] != p or g.vertex_level[v] != 1:
		return "Lo Spazioporto nasce da un tuo avamposto."
	if not g.board.vertex_coast(v):
		return "Lo Spazioporto deve toccare il Vuoto."
	if g.cities_left[p] <= 0:
		return "Hai finito gli Spazioporti."
	if not g.can_pay(p, COST_SPACEPORT):
		return "Ti mancano risorse."
	return ""


## Gli avamposti del giocatore che possono diventare Spazioporto (toccano il Vuoto; non guarda il costo).
static func spaceport_spots(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if g.cities_left[p] <= 0:
		return out
	for v: int in g.vertex_owner.size():
		if g.vertex_owner[v] == p and g.vertex_level[v] == 1 and g.board.vertex_coast(v):
			out.append(v)
	return out


## I lati di attracco del giocatore: toccano il Vuoto e partono da un suo Spazioporto. Lì nascono le Navette e lì
## una Navetta carica Pionieri ed Equipaggi.
static func dock_edges(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in spaceports_of(g, p):
		for e: int in g.board.vertex_edges[v]:
			if g.board.edge_sea(e) and not out.has(e):
				out.append(e)
	return out


# ---------------- Domande: Navette ----------------

static func ship_count(g: TableGame, p: int) -> int:
	return g.xship_owner.count(p)


## I numeri delle Navette del giocatore.
static func ships_of(g: TableGame, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for s: int in g.xship_owner.size():
		if g.xship_owner[s] == p:
			out.append(s)
	return out


## Le Navette (di chiunque) che stanno su quel lato.
static func ships_on(g: TableGame, e: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for s: int in g.xship_edge.size():
		if g.xship_edge[s] == e:
			out.append(s)
	return out


## Tutte le Navette, per chi disegna: id, owner, edge, moves (passi rimasti), cargo (elenco di Cargo).
static func ships(g: TableGame) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: int in g.xship_owner.size():
		out.append({"id": s, "owner": g.xship_owner[s], "edge": g.xship_edge[s], "moves": g.xship_moves[s], "cargo": g.xship_cargo[s].duplicate()})
	return out


static func cargo_count(g: TableGame, s: int, kind: int) -> int:
	return g.xship_cargo[s].count(kind)


static func cargo_free(g: TableGame, s: int) -> int:
	return CARGO_MAX - g.xship_cargo[s].size()


static func has_perk(g: TableGame, p: int, perk: int) -> bool:
	return (g.perks[p] & (1 << perk)) != 0


## Quanti passi fa per turno una Navetta del giocatore.
static func speed(g: TableGame, p: int) -> int:
	return SPEED_PERK if has_perk(g, p, Perk.SPEED) else SPEED


## Vero se la Navetta sta su un lato di attracco del suo padrone.
static func docked(g: TableGame, s: int) -> bool:
	var e: int = g.xship_edge[s]
	var p: int = g.xship_owner[s]
	for v: int in [g.board.edge_a[e], g.board.edge_b[e]]:
		if g.vertex_owner[v] == p and g.vertex_level[v] == 2:
			return true
	return false


## Dove il giocatore può costruire una Navetta adesso (vuoto se ne ha già tre; non guarda costo, fase né turno).
static func ship_edges(g: TableGame, p: int) -> PackedInt32Array:
	if g.expansion != ID or ship_count(g, p) >= SHIPS_MAX:
		return PackedInt32Array()
	return dock_edges(g, p)


## Perché lì il giocatore non può costruire una Navetta ("" = può).
static func ship_why(g: TableGame, p: int, e: int) -> String:
	if ship_count(g, p) >= SHIPS_MAX:
		return "Hai già %d Navette." % SHIPS_MAX
	if e < 0 or e >= g.board.edge_a.size() or not dock_edges(g, p).has(e):
		return "La Navetta nasce su un lato che tocca il Vuoto, accanto a un tuo Spazioporto."
	if not g.can_pay(p, COST_SHIP):
		return "Ti mancano risorse."
	return ""


static func _ship_mine(g: TableGame, p: int, s: int) -> String:
	if s < 0 or s >= g.xship_owner.size() or g.xship_owner[s] != p:
		return "Quella non è una tua Navetta."
	return ""


## Perché quella Navetta non può caricare un Pioniere (kind = Cargo.SETTLER) o un Equipaggio (Cargo.CREW) adesso.
static func board_why(g: TableGame, p: int, s: int, kind: int) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if not docked(g, s):
		return "La Navetta deve stare accanto a un tuo Spazioporto."
	if cargo_free(g, s) <= 0:
		return "La Navetta è piena: porta due carichi."
	if kind == Cargo.SETTLER and g.outposts_left[p] <= 0:
		return "Hai finito gli avamposti."
	if not g.can_pay(p, COST_SETTLER if kind == Cargo.SETTLER else COST_CREW):
		return "Ti mancano risorse."
	return ""


## Vero se i due lati hanno un angolo in comune.
static func _adjacent(g: TableGame, a: int, b: int) -> bool:
	if a == b:
		return false
	var b_a: int = g.board.edge_a[b]
	var b_b: int = g.board.edge_b[b]
	return g.board.edge_a[a] == b_a or g.board.edge_a[a] == b_b or g.board.edge_b[a] == b_a or g.board.edge_b[a] == b_b


## Vero se il lato tocca la casella del Corsaro.
static func pirate_edge(g: TableGame, e: int) -> bool:
	return g.pirate_hex >= 0 and g.board.hex_edges[g.pirate_hex].has(e)


## Vero se il passo da `from` a `to` chiede il tributo: si parte da un lato del Corsaro o ci si arriva.
static func step_tribute(g: TableGame, from: int, to: int) -> bool:
	return pirate_edge(g, from) or pirate_edge(g, to)


## Vero se il prossimo passo di quella Navetta verso `to` chiede il tributo.
static func needs_tribute(g: TableGame, s: int, to: int) -> bool:
	return step_tribute(g, g.xship_edge[s], to)


## Vero se il giocatore può pagare un tributo adesso (un Credito, o quello gratis del Salvacondotto).
static func can_tribute(g: TableGame, p: int) -> bool:
	return g.credits[p] >= 1 or (has_perk(g, p, Perk.TRIBUTE) and not g.tribute_used)


## Vero se il lato tocca un Settore inesplorato: arrivarci lo scopre e ferma la Navetta.
static func edge_unknown(g: TableGame, e: int) -> bool:
	for h: int in g.board.edge_hexes[e]:
		if g.board.hidden[h] == 1:
			return true
	return false


## I lati a un passo da quella Navetta (toccano il Vuoto e hanno un angolo in comune con il suo lato). Non guarda
## passi rimasti né tributo.
static func sail_steps(g: TableGame, s: int) -> PackedInt32Array:
	return _steps_from(g, g.xship_edge[s])


static func _steps_from(g: TableGame, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for v: int in [g.board.edge_a[from], g.board.edge_b[from]]:
		for e: int in g.board.vertex_edges[v]:
			if e != from and g.board.edge_sea(e) and not out.has(e):
				out.append(e)
	return out


## Perché quella Navetta non può fare il passo verso `to` ("" = può). `tribute` = il giocatore accetta di pagare.
static func sail_why(g: TableGame, p: int, s: int, to: int, tribute: bool = false) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if g.xship_moves[s] <= 0:
		return "Quella Navetta ha finito i passi per questo turno."
	if to < 0 or to >= g.board.edge_a.size() or not _adjacent(g, g.xship_edge[s], to) or not g.board.edge_sea(to):
		return "La Navetta fa un passo alla volta, su un lato vicino che tocca il Vuoto."
	if needs_tribute(g, s, to):
		if not tribute:
			return "Il Corsaro sbarra la strada: serve 1 Credito di tributo, oppure scaccialo con un Equipaggio."
		if not can_tribute(g, p):
			return "Non hai Crediti per il tributo."
	return ""


## Le distanze in passi da un lato a tutti gli altri lungo i lati che toccano il Vuoto, e da dove si arriva.
## Da un lato che tocca un Settore inesplorato non si prosegue (lì la Navetta si ferma). `tribute` = si contano
## anche i passi che chiedono il tributo. Restituisce [distanze, precedenti] (-1 = non si arriva).
static func sail_map(g: TableGame, from: int, tribute: bool = false) -> Array[PackedInt32Array]:
	var count: int = g.board.edge_a.size()
	var dist := PackedInt32Array()
	dist.resize(count)
	dist.fill(-1)
	var prev := PackedInt32Array()
	prev.resize(count)
	prev.fill(-1)
	var queue := PackedInt32Array([from])
	dist[from] = 0
	var head: int = 0
	while head < queue.size():
		var e: int = queue[head]
		head += 1
		if e != from and edge_unknown(g, e):
			continue
		for n: int in _steps_from(g, e):
			if dist[n] != -1 or (not tribute and step_tribute(g, e, n)):
				continue
			dist[n] = dist[e] + 1
			prev[n] = e
			queue.append(n)
	return [dist, prev]


## I lati dove quella Navetta può arrivare con i passi che le restano in questo turno (senza tributi, o contandoli
## se `tribute` è vero: quanti se ne possono pagare non si guarda).
static func ship_reach(g: TableGame, p: int, s: int, tribute: bool = false) -> PackedInt32Array:
	var out := PackedInt32Array()
	if _ship_mine(g, p, s) != "" or g.xship_moves[s] <= 0:
		return out
	var dist: PackedInt32Array = sail_map(g, g.xship_edge[s], tribute)[0]
	for e: int in dist.size():
		if dist[e] >= 1 and dist[e] <= g.xship_moves[s]:
			out.append(e)
	return out


## I passi, uno dopo l'altro, per portare quella Navetta fino a `to` (vuoto = non ci si arriva). Ogni elemento è il
## `to` di un comando "sail"; la strada può essere più lunga dei passi rimasti.
static func ship_path(g: TableGame, s: int, to: int, tribute: bool = false) -> PackedInt32Array:
	var out := PackedInt32Array()
	if s < 0 or s >= g.xship_edge.size() or to < 0 or to >= g.board.edge_a.size():
		return out
	var maps: Array[PackedInt32Array] = sail_map(g, g.xship_edge[s], tribute)
	if maps[0][to] <= 0:
		return out
	var at: int = to
	while at != g.xship_edge[s]:
		out.append(at)
		at = maps[1][at]
	out.reverse()
	return out


## Gli angoli dove quella Navetta può far scendere il suo Pioniere adesso (i due capi del suo lato, se liberi e su
## terra scoperta, a due lati dagli altri). Vuoto se non porta un Pioniere.
static func land_spots(g: TableGame, s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if s < 0 or s >= g.xship_edge.size() or cargo_count(g, s, Cargo.SETTLER) <= 0:
		return out
	var e: int = g.xship_edge[s]
	for v: int in [g.board.edge_a[e], g.board.edge_b[e]]:
		if g.spot_free(v):
			out.append(v)
	return out


## Vero se la Navetta è accanto al Corsaro: sta su un lato della sua casella, o a un passo da uno di quei lati.
static func pirate_beside(g: TableGame, s: int) -> bool:
	if g.pirate_hex < 0 or s < 0 or s >= g.xship_edge.size():
		return false
	if pirate_edge(g, g.xship_edge[s]):
		return true
	for e: int in g.board.hex_edges[g.pirate_hex]:
		if _adjacent(g, g.xship_edge[s], e):
			return true
	return false


## Vero se quella Navetta può affrontare il Corsaro adesso: porta un Equipaggio, è accanto al Corsaro e ha ancora passi.
static func can_fight(g: TableGame, s: int) -> bool:
	return pirate_beside(g, s) and cargo_count(g, s, Cargo.CREW) > 0 and g.xship_moves[s] > 0


## Con quale risultato del dado il giocatore scaccia il Corsaro (4, o 3 con l'Arsenale alieno).
static func fight_need(g: TableGame, p: int) -> int:
	return FIGHT_MIN_PERK if has_perk(g, p, Perk.FIGHT) else FIGHT_MIN


## Le caselle di un certo terreno scoperto che toccano il lato della Navetta.
static func _hexes_beside(g: TableGame, s: int, terrain: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for h: int in g.board.edge_hexes[g.xship_edge[s]]:
		if g.board.hidden[h] == 0 and g.board.terrain[h] == terrain:
			out.append(h)
	return out


## I Covi dove quella Navetta può sbarcare un Equipaggio adesso.
static func lair_hexes(g: TableGame, s: int) -> PackedInt32Array:
	if s < 0 or s >= g.xship_edge.size() or cargo_count(g, s, Cargo.CREW) <= 0:
		return PackedInt32Array()
	return _hexes_beside(g, s, TableBoard.Terrain.LAIR)


## Le Colonie aliene dove quella Navetta può lasciare un Equipaggio adesso (una volta per giocatore e per Colonia).
static func colony_hexes(g: TableGame, s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if s < 0 or s >= g.xship_edge.size() or cargo_count(g, s, Cargo.CREW) <= 0:
		return out
	for h: int in _hexes_beside(g, s, TableBoard.Terrain.COLONY):
		if (g.colony_crew[h] & (1 << g.xship_owner[s])) == 0:
			out.append(h)
	return out


## I Banchi di plasma con un gettone che quella Navetta può caricare adesso.
static func plasma_hexes(g: TableGame, s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if s < 0 or s >= g.xship_edge.size() or cargo_free(g, s) <= 0:
		return out
	for h: int in _hexes_beside(g, s, TableBoard.Terrain.PLASMA):
		if g.plasma_at[h] == 1:
			out.append(h)
	return out


## I lati del Consiglio dove può stare una Navetta: lì si consegna.
static func council_edges(g: TableGame) -> PackedInt32Array:
	var out := PackedInt32Array()
	if g.board.council_hex < 0:
		return out
	for e: int in g.board.hex_edges[g.board.council_hex]:
		if g.board.edge_sea(e):
			out.append(e)
	return out


## Vero se quella Navetta può consegnare adesso: sta su un lato del Consiglio e porta Plasma o Spezie.
static func can_deliver(g: TableGame, s: int) -> bool:
	if s < 0 or s >= g.xship_edge.size() or g.board.council_hex < 0:
		return false
	if not g.board.hex_edges[g.board.council_hex].has(g.xship_edge[s]):
		return false
	return cargo_count(g, s, Cargo.PLASMA) + cargo_count(g, s, Cargo.SPICE) > 0


## Tutto quello che una Navetta del giocatore può fare adesso, per chi disegna: moves (passi rimasti), steps (lati a
## un passo, senza tributo), tribute_steps (lati a un passo che chiedono il tributo), reach (dove arriva nel turno),
## land (angoli dove scende il Pioniere), unload (Covi), trade (Colonie), load (Banchi di plasma), deliver, fight,
## settler e crew (può caricarli adesso, costo compreso), cargo. Tutto vuoto o falso se non è il suo momento.
static func ship_actions(g: TableGame, p: int, s: int) -> Dictionary:
	var out: Dictionary = {
		"moves": 0, "steps": PackedInt32Array(), "tribute_steps": PackedInt32Array(), "reach": PackedInt32Array(),
		"land": PackedInt32Array(), "unload": PackedInt32Array(), "trade": PackedInt32Array(), "load": PackedInt32Array(),
		"deliver": false, "fight": false, "settler": false, "crew": false, "cargo": PackedInt32Array(),
	}
	if _ship_mine(g, p, s) != "":
		return out
	out["cargo"] = g.xship_cargo[s].duplicate()
	if not my_main(g, p):
		return out
	out["moves"] = g.xship_moves[s]
	if g.xship_moves[s] > 0:
		var plain := PackedInt32Array()
		var paid := PackedInt32Array()
		for e: int in sail_steps(g, s):
			if needs_tribute(g, s, e):
				paid.append(e)
			else:
				plain.append(e)
		out["steps"] = plain
		out["tribute_steps"] = paid
		out["reach"] = ship_reach(g, p, s)
	out["land"] = land_spots(g, s)
	out["unload"] = lair_hexes(g, s)
	out["trade"] = colony_hexes(g, s)
	out["load"] = plasma_hexes(g, s)
	out["deliver"] = can_deliver(g, s)
	out["fight"] = can_fight(g, s)
	out["settler"] = board_why(g, p, s, Cargo.SETTLER) == ""
	out["crew"] = board_why(g, p, s, Cargo.CREW) == ""
	return out


## Vero se il giocatore è di turno, ha tirato e niente è in sospeso: può costruire e muovere.
static func my_main(g: TableGame, p: int) -> bool:
	return g.expansion == ID and g.phase == TableGame.Phase.MAIN and p == g.current and g.offer.is_empty()


## Chi si può derubare mettendo il Corsaro su una casella: chi ha una Navetta su un suo lato e ha risorse in mano.
static func pirate_victims(g: TableGame, hex: int, p: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if hex < 0 or hex >= g.board.hexes.size():
		return out
	for s: int in g.xship_owner.size():
		var o: int = g.xship_owner[s]
		if o != p and g.board.hex_edges[hex].has(g.xship_edge[s]) and g.hand_total(o) > 0 and not out.has(o):
			out.append(o)
	out.sort()
	return out


## Quante caselle sono ancora Settori inesplorati.
static func hidden_left(g: TableGame) -> int:
	return g.board.hidden.count(1)


# ---------------- Comandi ----------------

## Guarda il comando prima delle regole di base: "" = eseguito, PASS = non è di questa espansione, altro = rifiuto.
static func apply(g: TableGame, p: int, verb: String, cmd: Dictionary) -> String:
	match verb:
		"buy_dev", "dev":
			return "Con Pirati ed Esploratori non ci sono carte."
		"build_city":
			return "Con Pirati ed Esploratori non ci sono città: l'avamposto che tocca il Vuoto diventa Spazioporto."
		"raider":
			return "Qui il Razziatore non c'è: con il 7 si muove il Corsaro."
		"gold":
			return "Qui i Giacimenti danno Crediti: non c'è niente da scegliere."
		"move_ship":
			return "Qui le Navette si muovono un passo alla volta con il verbo sail."
	if not VERBS.has(verb):
		return PASS
	if not g.offer.is_empty():
		return "C'è una proposta di scambio in attesa di risposta."
	if p != g.current:
		return "Non è il tuo turno."
	var at: int = int(cmd.get("at", -1))
	var ship: int = int(cmd.get("ship", -1))
	var hex: int = int(cmd.get("hex", -1))
	match verb:
		"roll":
			return _roll(g, p)
		"pirate":
			return _pirate(g, p, at, int(cmd.get("victim", -1)))
		"spot":
			return _setup_spot(g, p, at)
		"ship":
			return _setup_ship(g, p, at)
		"end":
			var ended: String = g._end(p)
			if ended == "":
				_turn_start(g)
			return ended
	if g.phase != TableGame.Phase.MAIN:
		return "Prima tira i dadi."
	match verb:
		"build_trail":
			return _build_trail(g, p, at)
		"build_outpost":
			return _build_outpost(g, p, at)
		"spaceport":
			return _spaceport(g, p, at)
		"build_ship":
			return _build_ship(g, p, at)
		"sail":
			return _sail(g, p, ship, int(cmd.get("to", -1)), bool(cmd.get("tribute", false)))
		"settler":
			return _board(g, p, ship, Cargo.SETTLER)
		"crew":
			return _board(g, p, ship, Cargo.CREW)
		"land":
			return _land(g, p, ship, at)
		"fight":
			return _fight(g, p, ship)
		"unload_crew":
			return _unload_crew(g, p, ship, hex)
		"trade_crew":
			return _trade_crew(g, p, ship, hex)
		"load":
			return _load(g, p, ship, hex)
		"deliver":
			return _deliver(g, p, ship)
		"credit_buy":
			return _credit_buy(g, p, int(cmd.get("res", -1)))
	return PASS


## Inizio del turno di chi è di turno: le sue Navette riprendono i passi, il tributo gratis torna disponibile.
static func _turn_start(g: TableGame) -> void:
	g.tribute_used = false
	for s: int in g.xship_owner.size():
		if g.xship_owner[s] == g.current:
			g.xship_moves[s] = speed(g, g.current)


static func _earn(g: TableGame, p: int, n: int) -> void:
	g.credits[p] += n
	g.credits_earned[p] += n


static func _unship(g: TableGame, s: int, kind: int) -> void:
	g.xship_cargo[s].remove_at(g.xship_cargo[s].find(kind))


static func _new_ship(g: TableGame, p: int, e: int) -> void:
	g.xship_owner.append(p)
	g.xship_edge.append(e)
	# Una Navetta nuova parte con i passi normali: le Vele solari valgono dal turno dopo.
	g.xship_moves.append(SPEED)
	g.xship_cargo.append(PackedInt32Array())


# ---------------- Fondazione ----------------

static func _setup_spot(g: TableGame, p: int, v: int) -> String:
	if g.phase != TableGame.Phase.SPOT:
		return "Non è il momento di fondare."
	if not g.spot_free(v):
		return "Lì non si può: è occupato o troppo vicino a un altro avamposto."
	if g.board.vertex_island(v) != 0:
		return "I primi pezzi si fondano sulla terra di casa."
	var port: bool = setup_is_port(g)
	if port and not setup_spots(g).has(v):
		return "Lo Spazioporto deve toccare il Vuoto."
	g.vertex_owner[v] = p
	g.last_spot = v
	g.phase = TableGame.Phase.TRAIL
	if port:
		g.vertex_level[v] = 2
		g.cities_left[p] -= 1
		g._say("%s fonda uno Spazioporto." % g.names[p])
	else:
		g.vertex_level[v] = 1
		g.outposts_left[p] -= 1
		g._say("%s fonda un avamposto." % g.names[p])
	return ""


## Al posto della rotta, dallo Spazioporto appena fondato può partire una Navetta.
static func _setup_ship(g: TableGame, p: int, e: int) -> String:
	if g.phase != TableGame.Phase.TRAIL:
		return "Non è il momento della Navetta."
	if g.last_spot < 0 or g.vertex_level[g.last_spot] != 2:
		return "La Navetta parte solo dallo Spazioporto: con l'avamposto si mette una rotta."
	if not setup_ship_edges(g).has(e):
		return "La Navetta deve partire dallo Spazioporto appena fondato, su un lato che tocca il Vuoto."
	_new_ship(g, p, e)
	g._setup_done(p)
	return ""


# ---------------- Il tiro e il Corsaro ----------------

static func _roll(g: TableGame, p: int) -> String:
	if g.phase != TableGame.Phase.ROLL:
		return "Hai già tirato."
	g.dice = Vector2i(g._rng.randi_range(1, 6), g._rng.randi_range(1, 6))
	g.roll_serial += 1
	g.last_gains.clear()
	g.last_gold.clear()
	g.last_credits.fill(0)
	var total: int = g.dice.x + g.dice.y
	g.roll_counts[total] += 1
	if total == 7:
		var someone: bool = false
		for q: int in g.players:
			g.discard_need[q] = g.hand_total(q) / 2 if g.hand_total(q) > TableGame.HAND_LIMIT else 0
			someone = someone or g.discard_need[q] > 0
		g._raider_back = TableGame.Phase.MAIN
		g.phase = TableGame.Phase.DISCARD if someone else TableGame.Phase.RAIDER
		g._say("%s tira 7: si muove il Corsaro." % g.names[p])
	else:
		_produce(g, total)
		g.phase = TableGame.Phase.MAIN
		g._say("%s tira %d." % [g.names[p], total])
	return ""


## Ogni costruzione prende 1 risorsa dalla casella uscita (avamposto o Spazioporto); i Giacimenti danno Crediti;
## sui Banchi di plasma compare un gettone; chi non riceve niente prende 1 Credito.
static func _produce(g: TableGame, total: int) -> void:
	var b: TableBoard = g.board
	g.last_credits.fill(0)
	var want: Array[PackedInt32Array] = []
	for q: int in g.players:
		want.append(g._zeros(TableBoard.RES_COUNT))
	var gains: Array[Vector4i] = []
	for h: int in b.hexes.size():
		if b.token[h] != total or b.hidden[h] == 1:
			continue
		var r: int = b.terrain[h]
		if r == TableBoard.Terrain.PLASMA:
			if mission_on(g, Mission.PLASMA):
				g.plasma_at[h] = 1
			continue
		if r == TableBoard.Terrain.GOLD:
			for v: int in b.hex_vertices[h]:
				var digger: int = g.vertex_owner[v]
				if digger >= 0:
					var n: int = GOLD_SPACEPORT if g.vertex_level[v] == 2 else GOLD_OUTPOST
					_earn(g, digger, n)
					g.last_credits[digger] += n
					g.last_gold.append(Vector3i(h, digger, n))
			continue
		if r >= TableBoard.RES_COUNT:
			continue
		for v: int in b.hex_vertices[h]:
			var o: int = g.vertex_owner[v]
			if o >= 0:
				want[o][r] += 1
				gains.append(Vector4i(h, o, r, 1))
	for r: int in TableBoard.RES_COUNT:
		var asked: int = 0
		var takers: int = 0
		for q: int in g.players:
			asked += want[q][r]
			takers += 1 if want[q][r] > 0 else 0
		# Se la riserva non basta per tutti, nessuno riceve quella risorsa (se è uno solo, prende quel che c'è).
		if asked > g.bank[r]:
			if takers != 1:
				for q: int in g.players:
					want[q][r] = 0
				continue
			for q: int in g.players:
				want[q][r] = mini(want[q][r], g.bank[r])
		for q: int in g.players:
			g.hand[q][r] += want[q][r]
			g.bank[r] -= want[q][r]
	for gain: Vector4i in gains:
		if want[gain.y][gain.z] > 0:
			g.last_gains.append(gain)
	for q: int in g.players:
		var got: int = g.last_credits[q]
		for r: int in TableBoard.RES_COUNT:
			got += want[q][r]
		if got == 0:
			_earn(g, q, 1)
			g.last_credits[q] = 1


## Dopo il 7 (e gli scarti) chi ha tirato mette il Corsaro su una casella di Vuoto e ruba una risorsa a chi ha una
## Navetta su un suo lato.
static func _pirate(g: TableGame, p: int, hex: int, victim: int) -> String:
	if g.phase != TableGame.Phase.RAIDER:
		return "Il Corsaro non si muove adesso."
	if hex < 0 or hex >= g.board.hexes.size() or g.board.sea[hex] == 0:
		return "Il Corsaro si muove solo nel Vuoto scoperto."
	if hex == g.pirate_hex:
		return "Il Corsaro deve cambiare casella."
	var victims: PackedInt32Array = pirate_victims(g, hex, p)
	if not victims.is_empty() and not victims.has(victim):
		return "Scegli chi derubare."
	g.pirate_hex = hex
	if victims.is_empty():
		g._say("%s sposta il Corsaro." % g.names[p])
	else:
		g._steal(p, victim)
		g._say("%s sposta il Corsaro e ruba a %s." % [g.names[p], g.names[victim]])
	g.phase = g._raider_back
	return ""


## Una Navetta con un Equipaggio, accanto al Corsaro, lo affronta: un dado; con 4 o più (3 con l'Arsenale) il
## Corsaro lascia la plancia fino al prossimo 7 e si incassa 1 Credito; se no la Navetta ha finito i passi.
static func _fight(g: TableGame, p: int, s: int) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if not pirate_beside(g, s):
		return "La Navetta deve stare accanto al Corsaro: su un lato della sua casella o a un passo da lì."
	if cargo_count(g, s, Cargo.CREW) <= 0:
		return "Serve un Equipaggio a bordo."
	if g.xship_moves[s] <= 0:
		return "Quella Navetta ha finito i passi per questo turno."
	var die: int = g._rng.randi_range(1, 6)
	var need: int = fight_need(g, p)
	var won: bool = die >= need
	g.last_fight = {"turn": g.turn, "p": p, "ship": s, "die": die, "need": need, "won": won}
	if won:
		g.pirate_hex = -1
		_earn(g, p, FIGHT_PRIZE)
		g._say("%s affronta il Corsaro: %d, lo scaccia e incassa %d Credito." % [g.names[p], die, FIGHT_PRIZE])
	else:
		g.xship_moves[s] = 0
		g._say("%s affronta il Corsaro: %d, respinto." % [g.names[p], die])
	return ""


# ---------------- Costruire ----------------

## Scopre un settore: chi lo scopre prende 1 risorsa di quel terreno, o 2 Crediti se è un Giacimento.
static func _reveal(g: TableGame, p: int, hex: int) -> void:
	var b: TableBoard = g.board
	if b.hidden[hex] == 0:
		return
	var t: int = b.reveal(hex)
	g.last_reveal = Vector3i(hex, p, t)
	g.reveal_serial += 1
	var prize: String = ""
	if t < TableBoard.RES_COUNT:
		if g.bank[t] > 0:
			g.bank[t] -= 1
			g.hand[p][t] += 1
			prize = ": +1 %s" % TableBoard.RES_NAMES[t]
	elif t == TableBoard.Terrain.GOLD:
		_earn(g, p, GOLD_FOUND)
		prize = ": +%d Crediti" % GOLD_FOUND
	g._say("%s scopre un settore: %s%s." % [g.names[p], TableBoard.TERRAIN_NAMES[t], prize])


static func _reveal_list(g: TableGame, p: int, hexes: PackedInt32Array) -> bool:
	var found: bool = false
	for h: int in hexes:
		if g.board.hidden[h] == 1:
			_reveal(g, p, h)
			found = true
	return found


## La rotta di terra come sempre; se tocca un Settore inesplorato lo scopre.
static func _build_trail(g: TableGame, p: int, e: int) -> String:
	var why: String = g._build_trail(p, e)
	if why == "":
		_reveal_list(g, p, g.board.edge_hexes[e])
	return why


## L'avamposto in fondo a una rotta, come sempre; se tocca un Settore inesplorato lo scopre.
static func _build_outpost(g: TableGame, p: int, v: int) -> String:
	if g.outposts_left[p] <= 0:
		return "Hai finito gli avamposti."
	var why: String = g._build_outpost(p, v)
	if why == "":
		_reveal_list(g, p, g.board.vertex_hexes[v])
	return why


static func _spaceport(g: TableGame, p: int, v: int) -> String:
	var why: String = spaceport_why(g, p, v)
	if why != "":
		return why
	g._pay(p, COST_SPACEPORT)
	g.vertex_level[v] = 2
	g.cities_left[p] -= 1
	g.outposts_left[p] += 1
	g._say("%s apre uno Spazioporto." % g.names[p])
	return ""


static func _build_ship(g: TableGame, p: int, e: int) -> String:
	var why: String = ship_why(g, p, e)
	if why != "":
		return why
	g._pay(p, COST_SHIP)
	_new_ship(g, p, e)
	g._say("%s lancia una Navetta." % g.names[p])
	return ""


## Carica un Pioniere o un Equipaggio su una Navetta attraccata a un proprio Spazioporto.
static func _board(g: TableGame, p: int, s: int, kind: int) -> String:
	var why: String = board_why(g, p, s, kind)
	if why != "":
		return why
	g._pay(p, COST_SETTLER if kind == Cargo.SETTLER else COST_CREW)
	if kind == Cargo.SETTLER:
		g.outposts_left[p] -= 1
	g.xship_cargo[s].append(kind)
	g._say("%s imbarca un %s." % [g.names[p], CARGO_NAMES[kind]])
	return ""


# ---------------- Navigare ----------------

## Un passo: la Navetta va su un lato vicino. Se quel lato tocca un Settore inesplorato lo scopre e si ferma.
static func _sail(g: TableGame, p: int, s: int, to: int, tribute: bool) -> String:
	var why: String = sail_why(g, p, s, to, tribute)
	if why != "":
		return why
	if needs_tribute(g, s, to):
		if has_perk(g, p, Perk.TRIBUTE) and not g.tribute_used:
			g.tribute_used = true
		else:
			g.credits[p] -= 1
		g._say("%s paga il tributo al Corsaro." % g.names[p])
	g.xship_edge[s] = to
	g.xship_moves[s] -= 1
	if _reveal_list(g, p, g.board.edge_hexes[to]):
		g.xship_moves[s] = 0
	return ""


## Il Pioniere scende a un capo del lato della Navetta e fonda un avamposto (già pagato all'imbarco).
static func _land(g: TableGame, p: int, s: int, v: int) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if cargo_count(g, s, Cargo.SETTLER) <= 0:
		return "Quella Navetta non porta un Pioniere."
	var e: int = g.xship_edge[s]
	if v != g.board.edge_a[e] and v != g.board.edge_b[e]:
		return "Il Pioniere scende a un capo del lato dove sta la Navetta."
	if not g.spot_free(v):
		return "Lì non si può: serve un angolo libero su terra scoperta, a due lati dagli altri."
	_unship(g, s, Cargo.SETTLER)
	g.vertex_owner[v] = p
	g.vertex_level[v] = 1
	g._say("%s fa scendere un Pioniere: nasce un avamposto." % g.names[p])
	_reveal_list(g, p, g.board.vertex_hexes[v])
	return ""


# ---------------- Missioni ----------------

static func _beside(g: TableGame, s: int, hex: int, terrain: int) -> bool:
	return hex >= 0 and hex < g.board.hexes.size() and g.board.hidden[hex] == 0 and g.board.terrain[hex] == terrain and g.board.hex_edges[hex].has(g.xship_edge[s])


## Sbarca un Equipaggio su un Covo: al terzo il Covo cade.
static func _unload_crew(g: TableGame, p: int, s: int, hex: int) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if not _beside(g, s, hex, TableBoard.Terrain.LAIR):
		return "La Navetta deve stare su un lato di un Covo scoperto."
	if cargo_count(g, s, Cargo.CREW) <= 0:
		return "Serve un Equipaggio a bordo."
	_unship(g, s, Cargo.CREW)
	g.lair_crews[hex].append(p)
	g._say("%s sbarca un Equipaggio sul Covo (%d su %d)." % [g.names[p], g.lair_crews[hex].size(), LAIR_CREWS])
	if g.lair_crews[hex].size() < LAIR_CREWS:
		return ""
	# Il Covo cade: 1 punto missione per Equipaggio, 2 Crediti a chi ne ha messi di più (a pari merito a chi ha
	# messo il terzo), e la casella diventa un Giacimento con il suo numero.
	var top: int = 0
	for q: int in g.players:
		var n: int = g.lair_crews[hex].count(q)
		g.mission_points[q][Mission.LAIRS] += n
		top = maxi(top, n)
	var hero: int = p
	if g.lair_crews[hex].count(p) != top:
		for q: int in g.players:
			if g.lair_crews[hex].count(q) == top:
				hero = q
				break
	_earn(g, hero, LAIR_PRIZE)
	g.lair_crews[hex] = PackedInt32Array()
	g.board.terrain[hex] = TableBoard.Terrain.GOLD
	g.board.token[hex] = g.board.draw_token(hex)
	g.lairs_conquered += 1
	g._say("Il Covo cade: %s incassa %d Crediti e lì si apre un Giacimento." % [g.names[hero], LAIR_PRIZE])
	return ""


## Lascia un Equipaggio in una Colonia aliena: in cambio una Spezia a bordo e il vantaggio della Colonia.
static func _trade_crew(g: TableGame, p: int, s: int, hex: int) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if not _beside(g, s, hex, TableBoard.Terrain.COLONY):
		return "La Navetta deve stare su un lato di una Colonia aliena scoperta."
	if cargo_count(g, s, Cargo.CREW) <= 0:
		return "Serve un Equipaggio a bordo."
	if (g.colony_crew[hex] & (1 << p)) != 0:
		return "In quella Colonia hai già un Equipaggio."
	_unship(g, s, Cargo.CREW)
	g.xship_cargo[s].append(Cargo.SPICE)
	g.colony_crew[hex] |= 1 << p
	var perk: int = g.board.perk[hex]
	g.perks[p] |= 1 << perk
	g._say("%s commercia con la Colonia: una Spezia e %s." % [g.names[p], PERK_NAMES[perk]])
	return ""


## Carica il gettone di un Banco di plasma.
static func _load(g: TableGame, p: int, s: int, hex: int) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if not _beside(g, s, hex, TableBoard.Terrain.PLASMA):
		return "La Navetta deve stare su un lato di un Banco di plasma."
	if g.plasma_at[hex] == 0:
		return "Su quel Banco non c'è Plasma adesso."
	if cargo_free(g, s) <= 0:
		return "La Navetta è piena: porta due carichi."
	g.plasma_at[hex] = 0
	g.xship_cargo[s].append(Cargo.PLASMA)
	g._say("%s carica il Plasma." % g.names[p])
	return ""


## Consegna al Consiglio tutto il Plasma e tutte le Spezie a bordo: 1 punto missione l'uno.
static func _deliver(g: TableGame, p: int, s: int) -> String:
	var mine: String = _ship_mine(g, p, s)
	if mine != "":
		return mine
	if g.board.council_hex < 0 or not g.board.hex_edges[g.board.council_hex].has(g.xship_edge[s]):
		return "La Navetta deve stare su un lato del Consiglio."
	var plasma: int = cargo_count(g, s, Cargo.PLASMA)
	var spice: int = cargo_count(g, s, Cargo.SPICE)
	if plasma + spice == 0:
		return "A bordo non c'è né Plasma né Spezie."
	for i: int in plasma:
		_unship(g, s, Cargo.PLASMA)
	for i: int in spice:
		_unship(g, s, Cargo.SPICE)
	g.mission_points[p][Mission.PLASMA] += plasma
	g.mission_points[p][Mission.SPICE] += spice
	g.plasma_delivered[p] += plasma
	g.spice_delivered[p] += spice
	g._say("%s consegna al Consiglio: %d Plasma, %d Spezie." % [g.names[p], plasma, spice])
	return ""


## Due Crediti comprano una risorsa a scelta dalla riserva, quante volte si vuole.
static func _credit_buy(g: TableGame, p: int, res: int) -> String:
	if not g._is_res(res):
		return "Scegli una risorsa."
	if g.credits[p] < CREDIT_PRICE:
		return "Servono %d Crediti." % CREDIT_PRICE
	if g.bank[res] <= 0:
		return "La riserva non ne ha più."
	g.credits[p] -= CREDIT_PRICE
	g.bank[res] -= 1
	g.hand[p][res] += 1
	g._say("%s compra 1 %s con %d Crediti." % [g.names[p], TableBoard.RES_NAMES[res], CREDIT_PRICE])
	return ""
