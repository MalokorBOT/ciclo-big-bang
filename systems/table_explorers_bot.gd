class_name TableExplorersBot
extends RefCounted
## Come gioca il rivale con l'espansione «Pirati ed Esploratori»: un comando alla volta, senza caso (stesso stato,
## stessa scelta). TableBot.next_command passa di qui quando l'espansione è accesa.
## L'idea: prima le Navette fanno quello che possono (consegnare, sbarcare, caricare, affrontare il Corsaro, un
## passo verso la loro meta), poi si spende: avamposti, Pionieri, Spazioporti, Navette, Equipaggi, rotte.

## Sotto questo valore un angolo non merita un Pioniere.
const LAND_MIN: float = 2.0


static func next_command(g: TableGame, p: int) -> Dictionary:
	if not g.offer.is_empty():
		var give: Array = g.offer["give"]
		var take: Array = g.offer["get"]
		return {"p": p, "verb": "answer", "yes": TableBot.accepts(g, p, int(g.offer["from"]), give, take)}
	match g.phase:
		TableGame.Phase.ORDER:
			return {"p": p, "verb": "start_roll"}
		TableGame.Phase.SYSTEM:
			return {"p": p, "verb": "system", "at": (g.seed_used + p) % g.offers.size()}
		TableGame.Phase.SPOT:
			return {"p": p, "verb": "spot", "at": _best_vertex(g, p, g.free_spots())}
		TableGame.Phase.TRAIL:
			var launch: int = _first_ship_edge(g)
			if launch >= 0:
				return {"p": p, "verb": "ship", "at": launch}
			return {"p": p, "verb": "trail", "at": _best_edge(g, p, g.setup_edges())}
		TableGame.Phase.ROLL:
			return {"p": p, "verb": "roll"}
		TableGame.Phase.DISCARD:
			return {"p": p, "verb": "discard", "cards": TableBot._discard(g, p)}
		TableGame.Phase.RAIDER:
			return _pirate(g, p)
		TableGame.Phase.MAIN:
			return _main(g, p)
	return {}


## Quanto vale fondare in un angolo: numeri frequenti, risorse diverse o che mancano, Giacimenti, approdi, e un po'
## di speranza per i Settori ancora coperti.
static func value(g: TableGame, v: int, p: int) -> float:
	var b: TableBoard = g.board
	var mine: PackedInt32Array = TableExplorers.production(g, p)
	var kinds: Dictionary[int, bool] = {}
	var total: float = 0.0
	for h: int in b.vertex_hexes[v]:
		if b.hidden[h] == 1:
			total += 2.0
			continue
		var t: int = b.terrain[h]
		if t < TableBoard.RES_COUNT:
			total += TableBoard.pips(b.token[h])
			if mine[t] == 0 and not kinds.has(t):
				total += 1.5
			kinds[t] = true
		elif t == TableBoard.Terrain.GOLD:
			total += 0.7 * TableBoard.pips(b.token[h])
		elif t == TableBoard.Terrain.LAIR:
			total += 1.0
	total += 0.6 * kinds.size()
	if b.vertex_harbor[v] >= 0:
		total += 0.8
	if b.vertex_coast(v):
		total += 0.5
	return total


static func _best_vertex(g: TableGame, p: int, list: PackedInt32Array) -> int:
	var best: int = -1
	var best_score: float = -1.0
	for v: int in list:
		var score: float = value(g, v, p)
		if score > best_score:
			best_score = score
			best = v
	return best


static func _edge_score(g: TableGame, p: int, e: int) -> float:
	var score: float = 0.1
	for w: int in [g.board.edge_a[e], g.board.edge_b[e]]:
		if g.spot_free(w):
			score = maxf(score, 10.0 + value(g, w, p))
		elif g.vertex_owner[w] == -1 or g.vertex_owner[w] == p:
			for x: int in g.board.vertex_neighbors[w]:
				if g.spot_free(x):
					score = maxf(score, value(g, x, p))
	return score


static func _best_edge(g: TableGame, p: int, list: PackedInt32Array) -> int:
	var best: int = -1
	var best_score: float = -1.0
	for e: int in list:
		var score: float = _edge_score(g, p, e)
		if score > best_score:
			best_score = score
			best = e
	return best


## Il lato da cui far partire la prima Navetta dallo Spazioporto appena fondato: il più vicino a un Settore
## inesplorato (-1 = niente Navetta: si mette la rotta).
static func _first_ship_edge(g: TableGame) -> int:
	var best: int = -1
	var best_far: int = 9999
	for e: int in g.setup_ship_edges():
		var dist: PackedInt32Array = TableExplorers.sail_map(g, e)[0]
		var far: int = 999
		for n: int in dist.size():
			if dist[n] >= 0 and dist[n] < far and TableExplorers.edge_unknown(g, n):
				far = dist[n]
		if far < best_far:
			best_far = far
			best = e
	return best


## Il Corsaro va sulle Navette di chi è più avanti, mai sulle proprie.
static func _pirate(g: TableGame, p: int) -> Dictionary:
	var leader: int = -1
	for q: int in g.players:
		if q != p and (leader == -1 or g.public_points(q) > g.public_points(leader)):
			leader = q
	var best: int = -1
	var best_score: float = -1000.0
	for h: int in g.pirate_hexes():
		var score: float = 0.0
		for s: int in g.xship_owner.size():
			if not g.board.hex_edges[h].has(g.xship_edge[s]):
				continue
			var o: int = g.xship_owner[s]
			if o == p:
				score -= 10.0
			else:
				score += (1.0 if o == leader else 0.25) + 0.3 * g.xship_cargo[s].size()
		# Vicino ai propri attracchi dà solo fastidio.
		for e: int in TableExplorers.dock_edges(g, p):
			if g.board.hex_edges[h].has(e):
				score -= 2.0
		if score > best_score:
			best_score = score
			best = h
	var victim: int = -1
	for o: int in g.pirate_victims(best, p):
		if victim == -1 or g.public_points(o) > g.public_points(victim):
			victim = o
	return {"p": p, "verb": "pirate", "at": best, "victim": victim}


# ---------------- Il turno ----------------

static func _main(g: TableGame, p: int) -> Dictionary:
	for s: int in TableExplorers.ships_of(g, p):
		var move: Dictionary = _ship_turn(g, p, s)
		if not move.is_empty():
			return move
	var targets: Array = _targets(g, p)
	for t: Array in targets:
		var cost: Array[int] = t[1]
		if g.can_pay(p, cost):
			return _do(g, p, t)
	if not targets.is_empty():
		var first_cost: Array[int] = targets[0][1]
		var buy: Dictionary = _credit_toward(g, p, first_cost)
		if not buy.is_empty():
			return buy
		var ask: Dictionary = TableBot._offer_toward(g, p, first_cost)
		if not ask.is_empty():
			return ask
		var swap: Dictionary = TableBot._bank_toward(g, p, first_cost)
		if not swap.is_empty():
			return swap
	return {"p": p, "verb": "end"}


## Il costo della prossima cosa che il bot vuole costruire (serve anche per rispondere agli scambi).
static func target_cost(g: TableGame, p: int) -> Array[int]:
	var targets: Array = _targets(g, p)
	if targets.is_empty():
		return TableExplorers.COST_SETTLER
	var cost: Array[int] = targets[0][1]
	return cost


## Le cose che il bot vorrebbe fare, dalla più importante: [verbo, costo, dove].
static func _targets(g: TableGame, p: int) -> Array:
	var out: Array = []
	var fleet: PackedInt32Array = TableExplorers.ships_of(g, p)
	var docks: PackedInt32Array = TableExplorers.ship_edges(g, p)
	# Senza Navette non si va da nessuna parte: la prima viene prima di tutto.
	if fleet.is_empty() and not docks.is_empty():
		out.append(["build_ship", TableExplorers.COST_SHIP, _launch_edge(g, docks)])
	var spots: PackedInt32Array = g.outpost_spots(p)
	if not spots.is_empty() and g.outposts_left[p] > 0:
		out.append(["build_outpost", TableGame.COST_OUTPOST, _best_vertex(g, p, spots)])
	# Una Navetta attraccata con posto libero: Equipaggio se c'è una meta, altrimenti Pioniere.
	var berth: int = -1
	for s: int in fleet:
		if TableExplorers.docked(g, s) and TableExplorers.cargo_free(g, s) > 0:
			berth = s
			break
	if berth >= 0:
		var crew_first: bool = _crew_wanted(g, p) > _crews_aboard(g, p)
		if crew_first:
			out.append(["crew", TableExplorers.COST_CREW, berth])
		if g.outposts_left[p] > 0 and TableExplorers.cargo_count(g, berth, TableExplorers.Cargo.SETTLER) == 0 and _somewhere_to_land(g):
			out.append(["settler", TableExplorers.COST_SETTLER, berth])
	var ports: PackedInt32Array = TableExplorers.spaceport_spots(g, p)
	if not ports.is_empty():
		out.append(["spaceport", TableExplorers.COST_SPACEPORT, _best_vertex(g, p, ports)])
	if not fleet.is_empty() and not docks.is_empty() and fleet.size() < (3 if TableExplorers.spaceports_of(g, p).size() >= 2 else 2):
		out.append(["build_ship", TableExplorers.COST_SHIP, _launch_edge(g, docks)])
	if spots.is_empty() and g.trails_left[p] > 0:
		var edge: int = _best_edge(g, p, g.trail_edges(p))
		if edge >= 0 and _edge_score(g, p, edge) >= 1.0:
			out.append(["build_trail", g.trail_cost(p), edge])
	return out


static func _do(g: TableGame, p: int, t: Array) -> Dictionary:
	var verb: String = t[0]
	var where: int = t[2]
	if verb == "crew" or verb == "settler":
		return {"p": p, "verb": verb, "ship": where}
	return {"p": p, "verb": verb, "at": where}


## Il lato di attracco più vicino a qualcosa da scoprire (il primo, se non resta niente).
static func _launch_edge(g: TableGame, docks: PackedInt32Array) -> int:
	var best: int = docks[0]
	var best_far: int = 9999
	for e: int in docks:
		var dist: PackedInt32Array = TableExplorers.sail_map(g, e)[0]
		for n: int in dist.size():
			if dist[n] >= 0 and dist[n] < best_far and TableExplorers.edge_unknown(g, n):
				best_far = dist[n]
				best = e
	return best


## Vero se c'è (o può ancora saltar fuori) un angolo dove far scendere un Pioniere.
static func _somewhere_to_land(g: TableGame) -> bool:
	if TableExplorers.hidden_left(g) > 0:
		return true
	for v: int in g.vertex_owner.size():
		if g.spot_free(v) and g.board.vertex_coast(v):
			return true
	return false


static func _crews_aboard(g: TableGame, p: int) -> int:
	var n: int = 0
	for s: int in TableExplorers.ships_of(g, p):
		n += TableExplorers.cargo_count(g, s, TableExplorers.Cargo.CREW)
	return n


## Quanti Equipaggi servirebbero adesso al giocatore: per i Covi scoperti, le Colonie dove non ha ancora
## commerciato, e uno se il Corsaro gli sta addosso.
static func _crew_wanted(g: TableGame, p: int) -> int:
	var n: int = 0
	var b: TableBoard = g.board
	for h: int in b.hexes.size():
		if b.hidden[h] == 1:
			continue
		if b.terrain[h] == TableBoard.Terrain.LAIR and TableExplorers.mission_on(g, TableExplorers.Mission.LAIRS):
			n += mini(2, TableExplorers.LAIR_CREWS - g.lair_crews[h].size())
		elif b.terrain[h] == TableBoard.Terrain.COLONY and (g.colony_crew[h] & (1 << p)) == 0:
			n += 1
	if n == 0 and g.pirate_hex >= 0:
		for s: int in TableExplorers.ships_of(g, p):
			if TableExplorers.pirate_beside(g, s):
				return 1
	return mini(n, 2)


## Con i Crediti si compra la risorsa che manca, se bastano a chiudere il conto.
static func _credit_toward(g: TableGame, p: int, cost: Array[int]) -> Dictionary:
	var missing: int = 0
	var want: int = -1
	for r: int in TableBoard.RES_COUNT:
		var lack: int = cost[r] - g.hand[p][r]
		if lack > 0:
			missing += lack
			if want == -1 and g.bank[r] > 0:
				want = r
	if want == -1 or g.credits[p] < TableExplorers.CREDIT_PRICE * missing:
		return {}
	return {"p": p, "verb": "credit_buy", "res": want}


# ---------------- Le Navette ----------------

## La prossima mossa di una Navetta ({} = per ora niente).
static func _ship_turn(g: TableGame, p: int, s: int) -> Dictionary:
	if TableExplorers.can_deliver(g, s):
		return {"p": p, "verb": "deliver", "ship": s}
	var lairs: PackedInt32Array = TableExplorers.lair_hexes(g, s)
	if not lairs.is_empty():
		return {"p": p, "verb": "unload_crew", "ship": s, "hex": lairs[0]}
	var colonies: PackedInt32Array = TableExplorers.colony_hexes(g, s)
	if not colonies.is_empty():
		return {"p": p, "verb": "trade_crew", "ship": s, "hex": colonies[0]}
	var banks: PackedInt32Array = TableExplorers.plasma_hexes(g, s)
	if not banks.is_empty():
		return {"p": p, "verb": "load", "ship": s, "hex": banks[0]}
	var here: int = g.xship_edge[s]
	var settler: bool = TableExplorers.cargo_count(g, s, TableExplorers.Cargo.SETTLER) > 0
	var maps: Array[PackedInt32Array] = TableExplorers.sail_map(g, here)
	var goal: int = _ship_goal(g, p, s, maps[0])
	var paid: bool = false
	if goal < 0 and g.pirate_hex >= 0 and TableExplorers.can_tribute(g, p):
		# Il Corsaro chiude la strada: si rifà il conto pagando il tributo.
		maps = TableExplorers.sail_map(g, here, true)
		goal = _ship_goal(g, p, s, maps[0])
		paid = true
	if settler and goal == here:
		var spot: int = _best_vertex(g, p, TableExplorers.land_spots(g, s))
		if spot >= 0:
			return {"p": p, "verb": "land", "ship": s, "at": spot}
	if g.xship_moves[s] <= 0:
		return {}
	if goal < 0 or goal == here:
		# Bloccata dal Corsaro e senza Crediti: con un Equipaggio lo si affronta.
		if TableExplorers.can_fight(g, s) and (goal < 0 or TableExplorers.pirate_edge(g, here)):
			return {"p": p, "verb": "fight", "ship": s}
		return {}
	var step: int = goal
	while maps[1][step] != here:
		step = maps[1][step]
	if TableExplorers.needs_tribute(g, s, step):
		if TableExplorers.can_fight(g, s):
			return {"p": p, "verb": "fight", "ship": s}
		if not paid or not TableExplorers.can_tribute(g, p):
			return {}
		return {"p": p, "verb": "sail", "ship": s, "to": step, "tribute": true}
	return {"p": p, "verb": "sail", "ship": s, "to": step}


## Dove vuole andare quella Navetta (-1 = da nessuna parte; il suo lato = è arrivata). `dist` = i passi da dove sta.
static func _ship_goal(g: TableGame, p: int, s: int, dist: PackedInt32Array) -> int:
	var b: TableBoard = g.board
	var here: int = g.xship_edge[s]
	var cargo: PackedInt32Array = g.xship_cargo[s]
	# Con un Pioniere: il miglior angolo libero, contando la strada.
	if cargo.has(TableExplorers.Cargo.SETTLER):
		var best: int = -1
		var best_score: float = -1000.0
		for e: int in dist.size():
			if dist[e] < 0:
				continue
			for v: int in [b.edge_a[e], b.edge_b[e]]:
				if not g.spot_free(v):
					continue
				var score: float = value(g, v, p) - 0.7 * dist[e]
				if score > best_score:
					best_score = score
					best = e
		if best >= 0 and best_score + 0.7 * dist[best] >= LAND_MIN:
			return best
		var look: int = _nearest(g, dist, here, 0)
		return look if look >= 0 else best
	# Con Plasma o Spezie: al Consiglio.
	if cargo.has(TableExplorers.Cargo.PLASMA) or cargo.has(TableExplorers.Cargo.SPICE):
		var home: int = -1
		for e: int in TableExplorers.council_edges(g):
			if dist[e] >= 0 and (home == -1 or dist[e] < dist[home]):
				home = e
		if home >= 0:
			return home
	# Con un Equipaggio: al Covo o alla Colonia più vicini.
	if cargo.has(TableExplorers.Cargo.CREW):
		var crew_goal: int = _nearest(g, dist, here, 1, p)
		if crew_goal >= 0:
			return crew_goal
	# Vuota (o senza meta): Plasma da prendere, poi l'attracco se c'è da caricare, poi esplorare.
	if TableExplorers.cargo_free(g, s) > 0:
		var bank: int = _nearest(g, dist, here, 2)
		if bank >= 0:
			return bank
		if _load_ready(g, p):
			var dock: int = _nearest_dock(g, p, dist)
			if dock >= 0:
				return dock
	var unknown: int = _nearest(g, dist, here, 0)
	if unknown >= 0:
		return unknown
	if TableExplorers.cargo_free(g, s) > 0:
		return _nearest_dock(g, p, dist)
	return -1


## Il lato più vicino di un certo tipo: 0 = tocca un Settore inesplorato, 1 = Covo o Colonia utile al giocatore,
## 2 = Banco di plasma con il gettone. -1 = non ce n'è.
static func _nearest(g: TableGame, dist: PackedInt32Array, here: int, kind: int, p: int = -1) -> int:
	var b: TableBoard = g.board
	var best: int = -1
	for e: int in dist.size():
		if dist[e] < 0 or (best != -1 and dist[e] >= dist[best]):
			continue
		var good: bool = false
		for h: int in b.edge_hexes[e]:
			match kind:
				0:
					good = good or b.hidden[h] == 1
				1:
					if b.hidden[h] == 0 and b.terrain[h] == TableBoard.Terrain.LAIR and TableExplorers.mission_on(g, TableExplorers.Mission.LAIRS):
						good = true
					elif b.hidden[h] == 0 and b.terrain[h] == TableBoard.Terrain.COLONY and (g.colony_crew[h] & (1 << p)) == 0:
						good = true
				2:
					good = good or (b.terrain[h] == TableBoard.Terrain.PLASMA and g.plasma_at[h] == 1 and h != g.pirate_hex)
		if good and (kind != 0 or e != here):
			best = e
	return best


static func _nearest_dock(g: TableGame, p: int, dist: PackedInt32Array) -> int:
	var best: int = -1
	for e: int in TableExplorers.dock_edges(g, p):
		if dist[e] >= 0 and (best == -1 or dist[e] < dist[best]):
			best = e
	return best


## Vero se conviene tornare all'attracco: il giocatore può pagare adesso un Pioniere o un Equipaggio che gli serve.
static func _load_ready(g: TableGame, p: int) -> bool:
	if g.outposts_left[p] > 0 and g.can_pay(p, TableExplorers.COST_SETTLER) and _somewhere_to_land(g):
		return true
	return _crew_wanted(g, p) > _crews_aboard(g, p) and g.can_pay(p, TableExplorers.COST_CREW)
