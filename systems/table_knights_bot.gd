class_name TableKnightsBot
extends RefCounted
## Come gioca il rivale con l'espansione «Città e Cavalieri»: un comando alla volta, senza caso (stesso stato,
## stessa scelta). TableBot.next_command passa di qui quando l'espansione è accesa.

## Quanto tiene a ogni carta progresso quando ne deve scartare una (più alto = la tiene).
const KEEP: Array[int] = [
	6, 9, 5, 2, 7, 10, 7, 0, 6, 5,
	3, 6, 8, 3, 6, 5,
	4, 0, 4, 1, 3, 4, 3, 5, 6,
]


static func next_command(g: TableGame, p: int) -> Dictionary:
	if not g.pending.is_empty():
		return _pending(g, p)
	if not g.offer.is_empty():
		return {"p": p, "verb": "answer", "yes": _accepts(g, p)}
	match g.phase:
		TableGame.Phase.ORDER:
			return {"p": p, "verb": "start_roll"}
		TableGame.Phase.SYSTEM:
			return {"p": p, "verb": "system", "at": (g.seed_used + p) % g.offers.size()}
		TableGame.Phase.SPOT:
			return {"p": p, "verb": "spot", "at": TableBot._best_vertex(g, p, g.free_spots())}
		TableGame.Phase.TRAIL:
			return {"p": p, "verb": "trail", "at": TableBot._best_edge(g, p, g.setup_edges())}
		TableGame.Phase.ROLL:
			if g.progress[p].has(TableKnights.Card.DICE):
				return _dice_card(g, p)
			return {"p": p, "verb": "roll"}
		TableGame.Phase.DISCARD:
			return _discard(g, p)
		TableGame.Phase.RAIDER:
			return TableBot._raid(g, p)
		TableGame.Phase.MAIN:
			return _main(g, p)
	return {}


# ---------------- Scelte in sospeso ----------------

static func _pending(g: TableGame, p: int) -> Dictionary:
	var first: Dictionary = g.pending[0]
	var kind: String = str(first["kind"])
	match kind:
		"sack":
			return {"p": p, "verb": kind, "at": _city_by_value(g, p, TableKnights.plain_cities(g, p), false)}
		"metropolis":
			return {"p": p, "verb": kind, "at": _city_by_value(g, p, TableKnights.plain_cities(g, p), true)}
		"draw":
			var best: int = -1
			for t: int in TableKnights.GOODS:
				if not g.progress_decks[t].is_empty() and (best == -1 or g.improve[p][t] > g.improve[p][best]):
					best = t
			return {"p": p, "verb": kind, "track": best}
		"pick":
			return {"p": p, "verb": kind, "res": _wanted(g, p, _target_cost(g, p))}
		"progress_discard":
			var worst: int = g.progress[p][0]
			for card: int in g.progress[p]:
				if KEEP[card] < KEEP[worst]:
					worst = card
			return {"p": p, "verb": kind, "kind": worst}
		"relocate":
			return {"p": p, "verb": kind, "at": TableKnights.pending_spots(g)[0]}
	return {}


## La città che rende di più (`best`) o di meno tra quelle date.
static func _city_by_value(g: TableGame, p: int, list: PackedInt32Array, best: bool) -> int:
	var pick: int = -1
	var pick_score: float = 0.0
	for v: int in list:
		var score: float = 0.0
		for h: int in g.board.vertex_hexes[v]:
			score += TableBoard.pips(g.board.token[h])
		if g.walls[v] == 1:
			score += 3.0
		if pick == -1 or (best and score > pick_score) or (not best and score < pick_score):
			pick = v
			pick_score = score
	return pick


## La risorsa che manca di più per quel costo e che la riserva ha; se non manca niente, quella che ha di meno.
static func _wanted(g: TableGame, p: int, cost: Array[int]) -> int:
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


static func _discard(g: TableGame, p: int) -> Dictionary:
	var left: Array[int] = []
	for i: int in TableKnights.CARD_KINDS:
		left.append(TableKnights.held(g, p, i))
	var cards: Array = [0, 0, 0, 0, 0]
	var goods: Array = [0, 0, 0]
	for n: int in g.discard_need[p]:
		# Prima le risorse (quella che ha di più); le merci solo quando le risorse sono finite.
		var top: int = -1
		for r: int in TableBoard.RES_COUNT:
			if left[r] > 0 and (top == -1 or left[r] > left[top]):
				top = r
		if top == -1:
			for i: int in range(TableKnights.GOOD_BASE, TableKnights.CARD_KINDS):
				if left[i] > 0 and (top == -1 or left[i] > left[top]):
					top = i
		left[top] -= 1
		if top < TableKnights.GOOD_BASE:
			cards[top] += 1
		else:
			goods[top - TableKnights.GOOD_BASE] += 1
	return {"p": p, "verb": "discard", "cards": cards, "goods": goods}


## Accetta uno scambio se riceve qualcosa che gli serve, non cede merci e non cede risorse che gli servono.
static func _accepts(g: TableGame, q: int) -> bool:
	var proposer: int = int(g.offer["from"])
	var give: Array = g.offer["give"]
	var take: Array = g.offer["get"]
	var give_goods: Array = g.offer.get("give_goods", [0, 0, 0])
	var take_goods: Array = g.offer.get("get_goods", [0, 0, 0])
	if g.public_points(proposer) >= g.goal - 2:
		return false
	var cost: Array[int] = _target_cost(g, q)
	var useful: int = 0
	var in_total: int = 0
	var out_total: int = 0
	for k: int in TableKnights.GOODS:
		if int(take_goods[k]) > 0:
			return false
		useful += int(give_goods[k])
		in_total += int(give_goods[k])
	for r: int in TableBoard.RES_COUNT:
		var spare: int = maxi(0, g.hand[q][r] - cost[r])
		if int(take[r]) > spare:
			return false
		useful += mini(int(give[r]), maxi(0, cost[r] - g.hand[q][r]))
		in_total += int(give[r])
		out_total += int(take[r])
	return useful > 0 and in_total >= out_total


# ---------------- Il turno ----------------

## Trasmutatore: sceglie il totale che gli rende di più (mai 7), con il dado rosso più basso possibile
## (così le carte progresso arrivano più facilmente).
static func _dice_card(g: TableGame, p: int) -> Dictionary:
	var best: int = 8
	var best_gain: int = -1
	for total: int in [8, 6, 9, 5, 10, 4, 11, 3, 12, 2]:
		var gain: int = 0
		for h: int in g.board.hexes.size():
			if g.board.token[h] != total or h == g.raider_hex:
				continue
			for v: int in g.board.hex_vertices[h]:
				if g.vertex_owner[v] == p:
					gain += g.vertex_level[v]
		if gain > best_gain:
			best_gain = gain
			best = total
	var red: int = maxi(1, best - 6)
	return {"p": p, "verb": "progress", "kind": TableKnights.Card.DICE, "a": best - red, "b": red}


static func _at_risk(g: TableGame, p: int) -> bool:
	return not TableKnights.plain_cities(g, p).is_empty()


## Quante Sentinelle vuole: una per città da difendere, al massimo tre.
static func _knights_wanted(g: TableGame, p: int) -> int:
	return mini(3, TableKnights.plain_cities(g, p).size())


## Le cose che il bot vorrebbe fare, dalla più importante: [verbo, costo].
static func _targets(g: TableGame, p: int) -> Array:
	var out: Array = []
	var risk: bool = _at_risk(g, p)
	var knights: int = TableKnights.knights_of(g, p).size()
	var asleep: bool = not TableKnights.inactive_knights(g, p).is_empty()
	var urgent: bool = risk and g.fleet >= 3
	var can_enlist: bool = risk and knights < _knights_wanted(g, p) and TableKnights.knight_count(g, p, 1) < TableKnights.KNIGHTS_PER_RANK and not TableKnights.knight_spots(g, p).is_empty()
	var enlist_first: bool = can_enlist and (urgent or knights == 0)
	if urgent and asleep:
		out.append(["activate", TableKnights.COST_ACTIVATE])
	if enlist_first:
		out.append(["knight", TableKnights.COST_KNIGHT])
	var has_city: bool = not g.city_spots(p).is_empty() and g.cities_left[p] > 0
	var has_spot: bool = not g.outpost_spots(p).is_empty() and g.outposts_left[p] > 0
	if has_city:
		out.append(["build_city", TableGame.COST_CITY])
	if has_spot:
		out.append(["build_outpost", TableGame.COST_OUTPOST])
	elif g.trails_left[p] > 0 and not g.trail_edges(p).is_empty():
		out.append(["build_trail", g.trail_cost(p)])
	if risk and asleep and not urgent:
		out.append(["activate", TableKnights.COST_ACTIVATE])
	if can_enlist and not enlist_first:
		out.append(["knight", TableKnights.COST_KNIGHT])
	if risk and not TableKnights.promotable(g, p).is_empty() and (urgent or g.hand_total(p) >= 6):
		out.append(["promote", TableKnights.COST_KNIGHT])
	if not TableKnights.wall_spots(g, p).is_empty() and g.hand_total(p) >= 6:
		out.append(["wall", TableKnights.COST_WALL])
	return out


static func _target_cost(g: TableGame, p: int) -> Array[int]:
	var targets: Array = _targets(g, p)
	if targets.is_empty():
		return TableGame.COST_CITY
	var cost: Array[int] = targets[0][1]
	return cost


static func _main(g: TableGame, p: int) -> Dictionary:
	if g.free_trails > 0:
		var free_edge: int = TableBot._best_edge(g, p, g.trail_edges(p))
		if free_edge >= 0 and g.trails_left[p] > 0:
			return {"p": p, "verb": "build_trail", "at": free_edge}
	var card: Dictionary = _card_cmd(g, p)
	if not card.is_empty():
		return card
	var tracks: PackedInt32Array = TableKnights.improvable(g, p)
	if not tracks.is_empty():
		var top: int = tracks[0]
		for t: int in tracks:
			if g.improve[p][t] > g.improve[p][top]:
				top = t
		return {"p": p, "verb": "improve", "track": top}
	if TableBot._raided(g, p):
		for v: int in TableKnights.acting_knights(g, p):
			if TableKnights.can_chase(g, p, v):
				return {"p": p, "verb": "knight_chase", "at": v}
	var targets: Array = _targets(g, p)
	for t: Array in targets:
		var cost: Array[int] = t[1]
		if g.can_pay(p, cost):
			return _do(g, p, t[0])
	if not targets.is_empty():
		var first_cost: Array[int] = targets[0][1]
		var sell: Dictionary = _sell_goods(g, p, first_cost)
		if not sell.is_empty():
			return sell
		var ask: Dictionary = TableBot._offer_toward(g, p, first_cost)
		if not ask.is_empty():
			return ask
		var swap: Dictionary = TableBot._bank_toward(g, p, first_cost)
		if not swap.is_empty():
			return swap
	# Troppe carte in mano sono un rischio con il 7: meglio una rotta.
	if g.hand_total(p) > TableKnights.hand_limit(g, p) and g.can_pay(p, g.trail_cost(p)) and g.trails_left[p] > 0:
		var edge: int = TableBot._best_edge(g, p, g.trail_edges(p))
		if edge >= 0:
			return {"p": p, "verb": "build_trail", "at": edge}
	return {"p": p, "verb": "end"}


static func _do(g: TableGame, p: int, verb: String) -> Dictionary:
	match verb:
		"build_city":
			return {"p": p, "verb": verb, "at": TableBot._best_vertex(g, p, g.city_spots(p))}
		"build_outpost":
			return {"p": p, "verb": verb, "at": TableBot._best_vertex(g, p, g.outpost_spots(p))}
		"build_trail":
			return {"p": p, "verb": verb, "at": TableBot._best_edge(g, p, g.trail_edges(p))}
		"knight":
			return {"p": p, "verb": verb, "at": _knight_spot(g, p)}
		"activate":
			return {"p": p, "verb": verb, "at": TableKnights.inactive_knights(g, p)[0]}
		"promote":
			return {"p": p, "verb": verb, "at": TableKnights.promotable(g, p)[0]}
		"wall":
			return {"p": p, "verb": verb, "at": TableKnights.wall_spots(g, p)[0]}
	return {"p": p, "verb": verb}


## Dove arruolare: meglio un angolo dove non potrebbe comunque fondare, così la Sentinella non gli ruba il posto.
static func _knight_spot(g: TableGame, p: int) -> int:
	var best: int = -1
	var best_score: float = 0.0
	for v: int in TableKnights.knight_spots(g, p):
		var score: float = -TableBot.value(g, v, p) if g.spot_free(v) else 0.0
		if best == -1 or score > best_score:
			best = v
			best_score = score
	return best


## Le merci che non servono più agli Sviluppi (ramo al massimo, nessuna città, o più del necessario) si cambiano
## con la riserva nella risorsa che manca.
static func _sell_goods(g: TableGame, p: int, cost: Array[int]) -> Dictionary:
	var want: int = -1
	for r: int in TableBoard.RES_COUNT:
		if cost[r] > g.hand[p][r] and g.bank[r] > 0 and (want == -1 or cost[r] - g.hand[p][r] > cost[want] - g.hand[p][want]):
			want = r
	if want == -1:
		return {}
	for t: int in TableKnights.GOODS:
		var need: int = TableKnights.card_ratio(g, p, TableKnights.GOOD_BASE + t)
		var keep: int = 0 if g.improve[p][t] >= TableKnights.LEVELS or TableKnights.city_count(g, p) == 0 else TableKnights.improve_cost(g, p, t)
		if g.goods[p][t] >= need + keep:
			return {"p": p, "verb": "bank", "give": TableKnights.GOOD_BASE + t, "get": want}
	return {}


# ---------------- Carte progresso ----------------

## La prima carta in mano che conviene giocare adesso, con i suoi bersagli ({} = nessuna).
static func _card_cmd(g: TableGame, p: int) -> Dictionary:
	for kind: int in g.progress[p]:
		var cmd: Dictionary = _card_try(g, p, kind)
		if not cmd.is_empty():
			cmd["p"] = p
			cmd["verb"] = "progress"
			cmd["kind"] = kind
			if TableKnights.progress_why(g, p, cmd) == "":
				return cmd
	return {}


static func _leader_of(g: TableGame, list: PackedInt32Array) -> int:
	var best: int = -1
	for q: int in list:
		if best == -1 or g.public_points(q) > g.public_points(best):
			best = q
	return best


static func _card_try(g: TableGame, p: int, kind: int) -> Dictionary:
	var targets: PackedInt32Array = TableKnights.progress_targets(g, p, kind)
	var cost: Array[int] = _target_cost(g, p)
	match kind:
		TableKnights.Card.CRANE:
			if targets.is_empty():
				return {}
			var top: int = targets[0]
			for t: int in targets:
				if g.improve[p][t] > g.improve[p][top]:
					top = t
			return {"a": top}
		TableKnights.Card.WALL, TableKnights.Card.DISPLACE:
			return {"at": targets[0]} if not targets.is_empty() else {}
		TableKnights.Card.SWAP:
			return _swap(g, p)
		TableKnights.Card.GRAIN, TableKnights.Card.ORE, TableKnights.Card.TRAILS, TableKnights.Card.TRIBUTE:
			return {"a": -1}
		TableKnights.Card.CITY:
			return {"at": TableBot._best_vertex(g, p, targets)} if not targets.is_empty() else {}
		TableKnights.Card.PROMOTE:
			if targets.is_empty():
				return {}
			var both: Dictionary = {"p": p, "verb": "progress", "kind": kind, "a": targets[0], "b": targets[1] if targets.size() > 1 else -1}
			if TableKnights.progress_why(g, p, both) == "":
				return both
			return {"a": targets[0], "b": -1}
		TableKnights.Card.FORCE:
			var give: int = -1
			for r: int in TableBoard.RES_COUNT:
				if g.hand[p][r] > 0 and (give == -1 or g.hand[p][r] - cost[r] > g.hand[p][give] - cost[give]):
					give = r
			return {"a": give} if give >= 0 else {}
		TableKnights.Card.TAKE2:
			var victim: int = _leader_of(g, targets)
			if victim < 0:
				return {}
			var left: Array[int] = []
			for i: int in TableKnights.CARD_KINDS:
				left.append(TableKnights.held(g, victim, i))
			var picks: Array[int] = []
			for n: int in 2:
				var best: int = -1
				for i: int in [5, 6, 7, 0, 1, 2, 3, 4]:
					if left[i] > 0 and (best == -1 or (best < TableKnights.GOOD_BASE and i < TableKnights.GOOD_BASE and left[i] > left[best])):
						best = i
				if best >= 0:
					left[best] -= 1
				picks.append(best)
			return {"victim": victim, "a": picks[0], "b": picks[1]}
		TableKnights.Card.EMPORIUM:
			if g.merchant_owner == p or targets.is_empty():
				return {}
			var spot: int = targets[0]
			for h: int in targets:
				if g.hand[p][g.board.terrain[h]] > g.hand[p][g.board.terrain[spot]]:
					spot = h
			return {"at": spot}
		TableKnights.Card.CONVOY:
			var lacking: bool = false
			for r: int in TableBoard.RES_COUNT:
				lacking = lacking or cost[r] > g.hand[p][r]
			if not lacking:
				return {}
			for r: int in TableBoard.RES_COUNT:
				if g.hand[p][r] - cost[r] >= 2 and g.ratio(p, r) > 2:
					return {"a": r}
			return {}
		TableKnights.Card.RES_MONO:
			var pick: int = -1
			var pick_gain: int = 1
			for r: int in TableBoard.RES_COUNT:
				var gain: int = 0
				for q: int in g.players:
					gain += mini(2, g.hand[q][r]) if q != p else 0
				if cost[r] > g.hand[p][r]:
					gain *= 2
				if gain > pick_gain:
					pick_gain = gain
					pick = r
			return {"a": pick} if pick >= 0 else {}
		TableKnights.Card.GOODS_MONO:
			var good: int = -1
			var good_gain: int = 0
			for k: int in TableKnights.GOODS:
				var gain: int = 0
				for q: int in g.players:
					gain += 1 if q != p and g.goods[q][k] > 0 else 0
				if gain > good_gain:
					good_gain = gain
					good = k
			return {"a": TableKnights.GOOD_BASE + good} if good >= 0 else {}
		TableKnights.Card.RAID_ALL:
			if targets.is_empty():
				return {}
			var raid: Dictionary = TableBot._raid(g, p)
			return {"at": int(raid.get("at", -1))} if str(raid.get("verb", "")) == "raider" else {}
		TableKnights.Card.DEFECT:
			var prey: int = -1
			for v: int in targets:
				if prey == -1 or g.knight_rank[v] > g.knight_rank[prey]:
					prey = v
			if prey < 0:
				return {}
			var spots: PackedInt32Array = TableKnights.knight_spots(g, p)
			var place: int = _knight_spot(g, p) if not spots.is_empty() and TableKnights._defect_rank(g, p, g.knight_rank[prey]) > 0 else -1
			return {"at": prey, "b": place}
		TableKnights.Card.UNTRAIL:
			var cut: int = -1
			for e: int in targets:
				var o: int = g.edge_owner[e]
				if o != p and (cut == -1 or g.public_points(o) > g.public_points(g.edge_owner[cut])):
					cut = e
			return {"at": cut, "b": -1} if cut >= 0 else {}
		TableKnights.Card.HALVE:
			for q: int in g.players:
				if q != p and g.public_points(q) >= g.public_points(p) and g.hand_total(q) >= 4:
					return {"a": -1}
			return {}
		TableKnights.Card.PEEK:
			var spied: int = _leader_of(g, targets)
			if spied < 0:
				return {}
			var take: int = g.progress[spied][0]
			for c: int in g.progress[spied]:
				if KEEP[c] > KEEP[take]:
					take = c
			return {"victim": spied, "a": take}
		TableKnights.Card.MUSTER:
			return {"a": -1} if _at_risk(g, p) else {}
	return {}


## Riallineamento: porta un numero buono su una sua casella scarsa, togliendolo a una casella dove non ha costruito.
static func _swap(g: TableGame, p: int) -> Dictionary:
	var mine: int = -1
	var far: int = -1
	for h: int in TableKnights.swap_hexes(g):
		if g.board.terrain[h] >= TableBoard.RES_COUNT:
			continue
		var touch: bool = false
		for v: int in g.board.hex_vertices[h]:
			touch = touch or g.vertex_owner[v] == p
		var pips: int = TableBoard.pips(g.board.token[h])
		if touch and (mine == -1 or pips < TableBoard.pips(g.board.token[mine])):
			mine = h
		if not touch and (far == -1 or pips > TableBoard.pips(g.board.token[far])):
			far = h
	if mine == -1 or far == -1 or TableBoard.pips(g.board.token[far]) - TableBoard.pips(g.board.token[mine]) < 2:
		return {}
	return {"a": mine, "b": far}
