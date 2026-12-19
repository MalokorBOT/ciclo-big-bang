class_name TableBot
extends RefCounted
## Un rivale che sa giocare al gioco da tavolo: sceglie un comando alla volta, con le stesse regole di una persona.
## Non usa il caso: stesso stato, stessa scelta.


static func next_command(g: TableGame, p: int) -> Dictionary:
	# Città e Cavalieri ha il suo modo di giocare (TableKnightsBot); il gioco base e i Navigatori restano qui.
	if g.expansion == TableKnights.ID:
		return TableKnightsBot.next_command(g, p)
	if g.expansion == TableExplorers.ID:
		return TableExplorersBot.next_command(g, p)
	if g.gold_due[p] > 0:
		return {"p": p, "verb": "gold", "res": _gold_pick(g, p)}
	if not g.offer.is_empty():
		var give: Array = g.offer["give"]
		var take: Array = g.offer["get"]
		return {"p": p, "verb": "answer", "yes": accepts(g, p, int(g.offer["from"]), give, take)}
	match g.phase:
		TableGame.Phase.ORDER:
			return {"p": p, "verb": "start_roll"}
		TableGame.Phase.SYSTEM:
			return {"p": p, "verb": "system", "at": (g.seed_used + p) % g.offers.size()}
		TableGame.Phase.SPOT:
			return {"p": p, "verb": "spot", "at": _best_vertex(g, p, g.free_spots())}
		TableGame.Phase.TRAIL:
			return {"p": p, "verb": "trail", "at": _best_edge(g, p, g.setup_edges())}
		TableGame.Phase.ROLL:
			if g.devs[p][TableGame.Dev.GUARD] > 0 and not g.dev_played and _raided(g, p):
				return {"p": p, "verb": "dev", "kind": TableGame.Dev.GUARD}
			return {"p": p, "verb": "roll"}
		TableGame.Phase.DISCARD:
			return {"p": p, "verb": "discard", "cards": _discard(g, p)}
		TableGame.Phase.RAIDER:
			return _raid(g, p)
		TableGame.Phase.MAIN:
			return _main(g, p)
		TableGame.Phase.EXTRA:
			return _extra(g, p)
	return {}


## Costruzione straordinaria (5 e 6 giocatori): costruisce la cosa più importante che può pagare, altrimenti passa.
static func _extra(g: TableGame, p: int) -> Dictionary:
	for t: Array in _targets(g, p):
		var cost: Array[int] = t[1]
		if g.can_pay(p, cost):
			return _do(g, p, t[0])
	# Troppe risorse in mano sono un rischio con il 7: meglio una rotta.
	if g.hand_total(p) > TableGame.HAND_LIMIT and g.can_pay(p, g.trail_cost(p)) and g.trails_left[p] > 0:
		var edge: int = _best_edge(g, p, g.trail_edges(p))
		if edge >= 0:
			return {"p": p, "verb": "build_trail", "at": edge}
	return {"p": p, "verb": "pass"}


## Vero se il rivale `q` accetta lo scambio proposto da `proposer`: riceve `give` e cede `take`.
static func accepts(g: TableGame, q: int, proposer: int, give: Array, take: Array) -> bool:
	if g.public_points(proposer) >= g.goal - 2:
		return false
	var cost: Array[int] = _target_cost(g, q)
	var useful: int = 0
	var in_total: int = 0
	var out_total: int = 0
	for r: int in TableBoard.RES_COUNT:
		var spare: int = maxi(0, g.hand[q][r] - cost[r])
		if int(take[r]) > spare:
			return false
		useful += mini(int(give[r]), maxi(0, cost[r] - g.hand[q][r]))
		in_total += int(give[r])
		out_total += int(take[r])
	return useful > 0 and in_total >= out_total


## Gioca la partita fino in fondo con soli bot. Restituisce quanti comandi sono serviti (-1 se si è bloccata).
static func play_out(g: TableGame, max_commands: int = 20000) -> int:
	var count: int = 0
	var in_turn: int = 0
	var seen_turn: int = -1
	while g.phase != TableGame.Phase.OVER and count < max_commands:
		if g.turn != seen_turn:
			seen_turn = g.turn
			in_turn = 0
		var p: int = g.actor()
		var cmd: Dictionary = next_command(g, p)
		in_turn += 1
		if in_turn > 80 and g.phase == TableGame.Phase.MAIN and not g.gold_pending() and g.pending.is_empty():
			cmd = {"p": p, "verb": "end"}
		var why: String = g.command(cmd)
		if why != "":
			if g.phase == TableGame.Phase.EXTRA and g.command({"p": p, "verb": "pass"}) == "":
				count += 1
				continue
			if g.phase != TableGame.Phase.MAIN or g.command({"p": p, "verb": "end"}) != "":
				push_error("Bot bloccato: %s (%s)" % [why, cmd])
				return -1
		count += 1
	return count if g.phase == TableGame.Phase.OVER else -1


## Quanto vale fondare in un angolo: numeri frequenti, risorse diverse, risorse che ancora mancano, approdi.
static func value(g: TableGame, v: int, p: int) -> float:
	var b: TableBoard = g.board
	var mine: PackedInt32Array = g.production(p)
	var kinds: Dictionary[int, bool] = {}
	var total: float = 0.0
	for h: int in b.vertex_hexes[v]:
		var t: int = b.terrain[h]
		if t == TableBoard.Terrain.WASTE or t == TableBoard.Terrain.VOID:
			continue
		if t == TableBoard.Terrain.GOLD:
			# Il Giacimento dà la risorsa che serve: vale un po' più di una casella qualunque.
			total += 1.3 * TableBoard.pips(b.token[h])
			continue
		total += TableBoard.pips(b.token[h])
		if mine[t] == 0 and not kinds.has(t):
			total += 1.5
		kinds[t] = true
	total += 0.6 * kinds.size()
	if b.vertex_harbor[v] >= 0:
		total += 0.8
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


## Il lato che porta più vicino a un buon angolo libero.
static func _best_edge(g: TableGame, p: int, list: PackedInt32Array) -> int:
	var best: int = -1
	var best_score: float = -1.0
	for e: int in list:
		var score: float = _edge_score(g, p, e)
		if score > best_score:
			best_score = score
			best = e
	return best


## Quanto vale un lato: 10 e più se porta subito a un angolo libero, meno se ci porta in due passi, 0,1 se non porta a niente.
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


static func _raided(g: TableGame, p: int) -> bool:
	for v: int in g.board.hex_vertices[g.raider_hex]:
		if g.vertex_owner[v] == p:
			return true
	return false


static func _discard(g: TableGame, p: int) -> Array:
	var left: PackedInt32Array = g.hand[p].duplicate()
	var cards: Array = [0, 0, 0, 0, 0]
	for i: int in g.discard_need[p]:
		var top: int = 0
		for r: int in TableBoard.RES_COUNT:
			if left[r] > left[top]:
				top = r
		left[top] -= 1
		cards[top] += 1
	return cards


## Il Razziatore va dove fa più danno a chi è avanti, mai sulle proprie caselle.
static func _raid(g: TableGame, p: int) -> Dictionary:
	var best: int = -1
	# Si parte più in basso di ogni punteggio: se tutte le caselle toccano un proprio pezzo se ne sceglie comunque una.
	var best_score: float = -1.0e9
	for h: int in g.board.hexes.size():
		if not g.raider_allowed(h):
			continue
		var score: float = 0.01
		for v: int in g.board.hex_vertices[h]:
			var o: int = g.vertex_owner[v]
			if o == p:
				score = -1.0
				break
			if o >= 0:
				score += g.vertex_level[v] * TableBoard.pips(g.board.token[h]) * (1.0 + 0.15 * g.public_points(o))
		if score > best_score:
			best_score = score
			best = h
	var victim: int = -1
	if best >= 0:
		for o: int in g.raider_victims(best, p):
			if victim == -1 or g.public_points(o) > g.public_points(victim):
				victim = o
	if g.expansion == 1:
		var sea_raid: Dictionary = _pirate(g, p, best, victim)
		if not sea_raid.is_empty():
			return sea_raid
	return {"p": p, "verb": "raider", "at": best, "victim": victim}


## Navigatori: il Corsaro va sulle Navette di chi è più avanti, quando il Razziatore non riesce a colpirlo
## (o non ha dove andare). Vuoto = meglio il Razziatore.
static func _pirate(g: TableGame, p: int, raid_hex: int, raid_victim: int) -> Dictionary:
	var leader: int = -1
	for q: int in g.players:
		if q != p and (leader == -1 or g.public_points(q) > g.public_points(leader)):
			leader = q
	var best: int = -1
	var best_score: float = 0.0
	for h: int in g.pirate_hexes():
		var score: float = 0.0
		for e: int in g.board.hex_edges[h]:
			if g.edge_ship[e] != 1:
				continue
			if g.edge_owner[e] == p:
				score -= 10.0
			elif g.edge_owner[e] == leader:
				score += 1.0
			else:
				score += 0.25
		if score > best_score:
			best_score = score
			best = h
	if raid_hex < 0 and best < 0:
		best = g.pirate_hexes()[0]
	if best < 0 or (raid_hex >= 0 and (raid_victim == leader or best_score < 1.0)):
		return {}
	var victim: int = -1
	for o: int in g.pirate_victims(best, p):
		if victim == -1 or g.public_points(o) > g.public_points(victim):
			victim = o
	return {"p": p, "verb": "pirate", "at": best, "victim": victim}


## La risorsa da prendere da un Giacimento: quella che manca di più per la prossima costruzione, se no la più scarsa in mano.
static func _gold_pick(g: TableGame, p: int) -> int:
	var cost: Array[int] = _target_cost(g, p)
	var best: int = -1
	var best_lack: int = 0
	for r: int in TableBoard.RES_COUNT:
		var lack: int = cost[r] - g.hand[p][r]
		if g.bank[r] > 0 and lack > best_lack:
			best_lack = lack
			best = r
	if best >= 0:
		return best
	for r: int in TableBoard.RES_COUNT:
		if g.bank[r] > 0 and (best == -1 or g.hand[p][r] < g.hand[p][best]):
			best = r
	return best


## Navigatori: la prossima Navetta da lanciare e quante ne servono per arrivare a un buon angolo libero oltre il
## Vuoto (x = lato, y = Navette; x = -1 se non c'è dove andare). Preferisce i Frammenti non ancora raggiunti.
static func _ship_plan(g: TableGame, p: int) -> Vector2i:
	if g.expansion != 1 or g.ships_left[p] <= 0:
		return Vector2i(-1, 0)
	var b: TableBoard = g.board
	var count: int = b.vertex_pos.size()
	var dist := PackedInt32Array()
	dist.resize(count)
	dist.fill(-1)
	var first := PackedInt32Array()
	first.resize(count)
	first.fill(-1)
	var queue := PackedInt32Array()
	for v: int in count:
		if g.vertex_owner[v] == p or (g.vertex_owner[v] == -1 and g._touches(p, v, -1, 1)):
			dist[v] = 0
			queue.append(v)
	var head: int = 0
	while head < queue.size():
		var v: int = queue[head]
		head += 1
		for e: int in b.vertex_edges[v]:
			if g.edge_owner[e] != -1 or not b.edge_sea(e) or g.pirate_near(e):
				continue
			var w: int = b.edge_other(e, v)
			if dist[w] != -1 or g.vertex_owner[w] != -1:
				continue
			dist[w] = dist[v] + 1
			first[w] = e if dist[v] == 0 else first[v]
			queue.append(w)
	var best: int = -1
	var best_score: float = -1000.0
	for w: int in count:
		if dist[w] <= 0 or dist[w] > g.ships_left[p] or not g.spot_free(w):
			continue
		var land: int = b.vertex_island(w)
		var score: float = value(g, w, p) - 1.5 * dist[w]
		if land > 0:
			score += 1.0 if g.island_found(p, land) else 5.0
		if score > best_score:
			best_score = score
			best = w
	if best < 0:
		return Vector2i(-1, 0)
	return Vector2i(first[best], dist[best])


## Navigatori: dove fondare tra gli angoli possibili; un Frammento non ancora raggiunto vale di più (dà 2 punti).
static func _best_outpost(g: TableGame, p: int) -> int:
	var best: int = -1
	var best_score: float = -1.0
	for v: int in g.outpost_spots(p):
		var land: int = g.board.vertex_island(v)
		var score: float = value(g, v, p) + (5.0 if land > 0 and not g.island_found(p, land) else 0.0)
		if score > best_score:
			best_score = score
			best = v
	return best


## Le cose che il bot vorrebbe fare, dalla più importante: [verbo, costo].
static func _targets(g: TableGame, p: int) -> Array:
	var out: Array = []
	var has_city: bool = not g.city_spots(p).is_empty() and g.cities_left[p] > 0
	var has_spot: bool = not g.outpost_spots(p).is_empty() and g.outposts_left[p] > 0
	if has_city:
		out.append(["build_city", TableGame.COST_CITY])
	if has_spot:
		out.append(["build_outpost", TableGame.COST_OUTPOST])
	if g.expansion == 1:
		# Navigatori: senza angoli dove fondare si sceglie tra rotta di terra e Navetta. La Navetta passa davanti
		# se la meta è vicina o se le rotte di terra non portano più a niente.
		if not has_spot:
			var open: PackedInt32Array = g.trail_edges(p) if g.trails_left[p] > 0 else PackedInt32Array()
			var plan: Vector2i = _ship_plan(g, p)
			var trail_score: float = 0.0
			for e: int in open:
				trail_score = maxf(trail_score, _edge_score(g, p, e))
			var ship_first: bool = plan.x >= 0 and (plan.y <= 3 or trail_score < 1.0)
			if ship_first:
				out.append(["build_ship", TableGame.COST_SHIP])
			if not open.is_empty():
				out.append(["build_trail", g.trail_cost(p)])
			if plan.x >= 0 and not ship_first:
				out.append(["build_ship", TableGame.COST_SHIP])
	elif not has_spot and g.trails_left[p] > 0 and not g.trail_edges(p).is_empty():
		out.append(["build_trail", g.trail_cost(p)])
	if not g.deck.is_empty() and (not has_city or g.hand_total(p) >= 6):
		out.append(["buy_dev", TableGame.COST_DEV])
	return out


static func _target_cost(g: TableGame, p: int) -> Array[int]:
	if g.expansion == TableExplorers.ID:
		return TableExplorersBot.target_cost(g, p)
	var targets: Array = _targets(g, p)
	if targets.is_empty():
		return TableGame.COST_CITY
	var cost: Array[int] = targets[0][1]
	return cost


static func _main(g: TableGame, p: int) -> Dictionary:
	if g.free_trails > 0:
		var free_edge: int = _best_edge(g, p, g.trail_edges(p))
		if g.expansion == 1:
			# Navigatori: i pezzi gratis possono essere Navette, se portano più lontano delle rotte di terra.
			var free_plan: Vector2i = _ship_plan(g, p)
			var by_land: bool = free_edge >= 0 and g.trails_left[p] > 0
			if free_plan.x >= 0 and (not by_land or _edge_score(g, p, free_edge) < 1.0):
				return {"p": p, "verb": "build_ship", "at": free_plan.x}
			if by_land:
				return {"p": p, "verb": "build_trail", "at": free_edge}
			var any_ship: PackedInt32Array = g.ship_edges(p)
			if g.ships_left[p] > 0 and not any_ship.is_empty():
				return {"p": p, "verb": "build_ship", "at": any_ship[0]}
		elif free_edge >= 0:
			return {"p": p, "verb": "build_trail", "at": free_edge}
	if not g.dev_played:
		var card: Dictionary = _dev_to_play(g, p)
		if not card.is_empty():
			return card
	var targets: Array = _targets(g, p)
	for t: Array in targets:
		var cost: Array[int] = t[1]
		if g.can_pay(p, cost):
			return _do(g, p, t[0])
	if not targets.is_empty():
		var first_cost: Array[int] = targets[0][1]
		var ask: Dictionary = _offer_toward(g, p, first_cost)
		if not ask.is_empty():
			return ask
		var swap: Dictionary = _bank_toward(g, p, first_cost)
		if not swap.is_empty():
			return swap
	# Troppe risorse in mano sono un rischio con il 7: meglio una rotta.
	if g.hand_total(p) > TableGame.HAND_LIMIT and g.can_pay(p, g.trail_cost(p)) and g.trails_left[p] > 0:
		var edge: int = _best_edge(g, p, g.trail_edges(p))
		if edge >= 0:
			return {"p": p, "verb": "build_trail", "at": edge}
	if g.expansion == 1 and g.hand_total(p) > TableGame.HAND_LIMIT and g.can_pay(p, TableGame.COST_SHIP):
		var spare: Vector2i = _ship_plan(g, p)
		if spare.x >= 0:
			return {"p": p, "verb": "build_ship", "at": spare.x}
	return {"p": p, "verb": "end"}


static func _do(g: TableGame, p: int, verb: String) -> Dictionary:
	match verb:
		"build_city":
			return {"p": p, "verb": verb, "at": _best_vertex(g, p, g.city_spots(p))}
		"build_outpost":
			if g.expansion == 1:
				return {"p": p, "verb": verb, "at": _best_outpost(g, p)}
			return {"p": p, "verb": verb, "at": _best_vertex(g, p, g.outpost_spots(p))}
		"build_ship":
			return {"p": p, "verb": verb, "at": _ship_plan(g, p).x}
		"build_trail":
			return {"p": p, "verb": verb, "at": _best_edge(g, p, g.trail_edges(p))}
	return {"p": p, "verb": verb}


## Quando manca poco per costruire, il bot chiede la risorsa che gli manca a un rivale alla volta, una per una.
static func _offer_toward(g: TableGame, p: int, cost: Array[int]) -> Dictionary:
	if g.offers_this_turn >= g.players - 1:
		return {}
	var missing: int = 0
	var want: int = -1
	var give: int = -1
	for r: int in TableBoard.RES_COUNT:
		var lack: int = cost[r] - g.hand[p][r]
		if lack > 0:
			missing += lack
			if want == -1:
				want = r
		elif lack < 0 and (give == -1 or g.hand[p][r] - cost[r] > g.hand[p][give] - cost[give]):
			give = r
	if want == -1 or give == -1 or missing > 2:
		return {}
	var giving: Array = [0, 0, 0, 0, 0]
	var asking: Array = [0, 0, 0, 0, 0]
	giving[give] = 1
	asking[want] = 1
	return {"p": p, "verb": "offer", "with": (p + 1 + g.offers_this_turn) % g.players, "give": giving, "get": asking}


static func _bank_toward(g: TableGame, p: int, cost: Array[int]) -> Dictionary:
	var missing: int = 0
	var want: int = -1
	var possible: int = 0
	var give: int = -1
	for r: int in TableBoard.RES_COUNT:
		var lack: int = cost[r] - g.hand[p][r]
		if lack > 0:
			missing += lack
			if g.bank[r] > 0 and (want == -1 or lack > cost[want] - g.hand[p][want]):
				want = r
		else:
			var trades: int = (-lack) / g.ratio(p, r)
			possible += trades
			if trades > 0 and give == -1:
				give = r
	if want == -1 or give == -1 or possible < missing:
		return {}
	return {"p": p, "verb": "bank", "give": give, "get": want}


static func _dev_to_play(g: TableGame, p: int) -> Dictionary:
	var have: PackedInt32Array = g.devs[p]
	if have[TableGame.Dev.GUARD] > 0:
		return {"p": p, "verb": "dev", "kind": TableGame.Dev.GUARD}
	if have[TableGame.Dev.TRAILS] > 0 and g.trails_left[p] > 0 and not g.trail_edges(p).is_empty():
		return {"p": p, "verb": "dev", "kind": TableGame.Dev.TRAILS}
	var cost: Array[int] = _target_cost(g, p)
	if have[TableGame.Dev.PLENTY] > 0:
		var picks: Array[int] = []
		for r: int in TableBoard.RES_COUNT:
			for i: int in maxi(0, cost[r] - g.hand[p][r]):
				if picks.size() < 2 and g.bank[r] > picks.count(r):
					picks.append(r)
		for r: int in TableBoard.RES_COUNT:
			if picks.size() < 2 and g.bank[r] > picks.count(r):
				picks.append(r)
		if picks.size() == 2:
			return {"p": p, "verb": "dev", "kind": TableGame.Dev.PLENTY, "a": picks[0], "b": picks[1]}
	if have[TableGame.Dev.MONOPOLY] > 0:
		var best: int = -1
		var most: int = 3
		for r: int in TableBoard.RES_COUNT:
			var around: int = 0
			for q: int in g.players:
				if q != p:
					around += g.hand[q][r]
			if around > most:
				most = around
				best = r
		if best >= 0:
			return {"p": p, "verb": "dev", "kind": TableGame.Dev.MONOPOLY, "a": best}
	return {}
