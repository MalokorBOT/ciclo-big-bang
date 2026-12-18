class_name MatchSim
extends RefCounted
## La partita a carte sopra la galassia: 8 Epoche in 4 Atti. Solo matematica, niente nodi.
##
## Ogni Epoca: (1) esce un evento cosmico uguale per tutti e i mondi producono risorse se reggono l'evento;
## (2) ogni giardiniere sceglie una carta dalla mano, tutti insieme; (3) le carte si risolvono in blocco;
## (4) l'orologio cosmico avanza di colpo (tanto all'inizio, poco alla fine: scala a fisarmonica) e l'IA
## Equilibratrice aggiorna il suo conto nascosto. Le carte agiscono sulla galassia attraverso gli stessi comandi
## dei giardinieri (GalaxySim.command): persone e bot giocano con le stesse regole.
## Uso: begin_epoch() → choose()/pass_turn()/purge() → resolve() → [la galassia avanza fino a epoch_end_step()]
## → close_epoch() → eventuale take_loot(). play_headless() fa tutto da solo con i bot.

signal epoch_started(epoch: int, event: StringName)
signal cards_resolved(epoch: int)
signal epoch_closed(epoch: int)
signal act_ended(act: int)
signal alert_changed(level: Alert)
signal pruning(gardener: int)
signal match_ended(summary: Dictionary)

enum Act { BROTH, CLADES, CIVILIZATION, THRESHOLD }
## Le fasi dell'IA Equilibratrice.
enum Alert { HIDDEN, WATCH, ALARM, PRUNE }

const ACT_NAMES: Array[String] = ["I · Brodo e scintilla", "II · Cladi e biomi", "III · Civiltà e rotte", "IV · Soglia e raccolto"]
const ALERT_NAMES: Array[String] = ["Invisibile", "Osservazione", "Allarme", "Potatura"]
## Quanta parte del ciclo copre ogni Epoca: metà del tempo nelle prime due, poi sempre meno.
const EPOCH_SHARE: Array[float] = [0.25, 0.25, 0.125, 0.125, 0.0625, 0.0625, 0.0625, 0.0625]
const EPOCH_ACT: Array[int] = [0, 0, 1, 1, 2, 2, 2, 3]
## Quanto pesa la firma dei giocatori per l'IA in ogni Atto: all'inizio non guarda.
const ACT_WEIGHT: Array[float] = [0.0, 0.5, 1.0, 1.5]
const WATCH_AT: float = 6.0
const ALARM_AT: float = 12.0
const PRUNE_AT: float = 18.0
const HAND_SIZE: int = 3
const HAND_SIZE_LATE: int = 4
const MAX_RESOURCE: int = 9
const PASS: int = -2
## seat.chosen quando si gioca una mossa (seat.move) invece di una carta della mano.
const MOVE: int = -3
## Le mosse che ogni giardiniere ha sempre, senza pescarle: sono carte del catalogo giocate per nome.
const MOVES: Array[StringName] = [&"seme", &"nicchia", &"studio", &"rotta", &"silenzio", &"raccolto"]
## Una nave arriva al massimo a tante caselle da un sistema della propria stirpe.
const ROUTE_RANGE: int = 2
## Un sistema sviluppato rende il doppio, come una città di Catan.
const CITY_TECH: float = 0.6

var galaxy: GalaxySim
var seats: Array[MatchSeat] = []
var epoch: int = -1
var event: StringName = &""
## Il conto nascosto dello squilibrio.
var threat_index: float = 0.0
var alert: Alert = Alert.HIDDEN
var peak_alert: Alert = Alert.HIDDEN
## Di quanto l'IA aspetta in più prima di muoversi (sale con i tratti ereditati).
var patience: float = 0.0
var pruned_gardener: int = -1
var ended: bool = false
var resolved: bool = false
## Registro leggibile di quello che è successo, Epoca per Epoca.
var log: Array[String] = []

## La plancia a esagoni: dove sta ogni sistema e che risorsa dà.
var board: HexGrid

var _rng: RandomNumberGenerator
var _events_seen: Array[StringName] = []


## legacy: per ogni giardiniere, quello che ha lasciato il ciclo prima (vedi legacy_out), oppure vuoto.
func _init(p_galaxy: GalaxySim, legacy: Array[Dictionary] = []) -> void:
	galaxy = p_galaxy
	board = HexGrid.new(galaxy.systems)
	galaxy.bots_enabled = false
	_rng = SimRandom.make(galaxy.universe_seed + galaxy.cycle_index * 7919, "partita")
	for g: GardenerState in galaxy.gardeners:
		var seat := MatchSeat.new()
		seat.gardener = g.id
		seat.draw.assign(CardCatalog.START_DECK)
		seat.resources = PackedInt32Array([2, 1, 1, 0])
		var past: Dictionary = legacy[g.id] if g.id < legacy.size() else {}
		# Dal file di salvataggio i nomi tornano come testo: si accettano solo quelli che esistono ancora.
		for raw: Variant in past.get("imprints", []) as Array:
			var id := StringName(str(raw))
			if CardCatalog.imprint_title(id) != "":
				seat.imprints.append(id)
				patience += 1.0
		for raw: Variant in past.get("scars", []) as Array:
			var id := StringName(str(raw))
			if CardCatalog.card(id) != null:
				seat.draw.append(id)
		var echo: Array = past.get("echo", [0, 0, 0, 0])
		for r: int in 4:
			seat.resources[r] += int(echo[r])
		seat.losses = int(past.get("losses", 0))
		# Due sconfitte di fila: un mondo-rifugio, cioè una partenza più ricca e un sistema curato meglio.
		if seat.losses >= 2:
			seat.resources[CardData.Res.MATTER] += 3
			seat.resources[CardData.Res.BIOMASS] += 2
			g.care = 2.0
		_shuffle(seat.draw)
		seats.append(seat)


func act() -> int:
	return EPOCH_ACT[clampi(epoch, 0, EPOCH_ACT.size() - 1)]


func epoch_count() -> int:
	return EPOCH_SHARE.size()


## Il passo della galassia a cui finisce un'Epoca.
func epoch_end_step(e: int = -1) -> int:
	var upto: int = epoch if e < 0 else e
	var share: float = 0.0
	for i: int in upto + 1:
		share += EPOCH_SHARE[i]
	return roundi(galaxy.total_steps * minf(share, 1.0))


func hand_size() -> int:
	return HAND_SIZE_LATE if act() >= Act.CIVILIZATION else HAND_SIZE


# ---------------- 1. Evento cosmico e produzione ----------------

func begin_epoch() -> void:
	if ended:
		return
	epoch += 1
	resolved = false
	var options: Array[StringName] = []
	for row: Array in CardCatalog.EVENTS:
		if act() >= (row[2] as int) and act() <= (row[3] as int) and not _events_seen.has(row[0]):
			options.append(row[0])
	if options.is_empty():
		options.append(&"quiete")
	event = options[_rng.randi_range(0, options.size() - 1)]
	_events_seen.append(event)
	log.append("Epoca %d (%s): %s. %s" % [epoch + 1, ACT_NAMES[act()], CardCatalog.event_title(event), CardCatalog.event_text(event)])
	for seat: MatchSeat in seats:
		_rehome(seat.gardener)
		seat.chosen = -1
		seat.move = &""
		seat.target = -1
		seat.purged = false
		seat.shield = false
		seat.deflect = false
		_produce(seat)
		_draw(seat)
	epoch_started.emit(epoch, event)
	for seat: MatchSeat in seats:
		if galaxy.gardeners[seat.gardener].bot:
			_bot_turn(seat)


## Chi è rimasto senza stirpe e senza un sistema vivo da curare ne sceglie un altro (i bot sempre, una persona solo se non ne ha).
func _rehome(gardener: int) -> void:
	var g: GardenerState = galaxy.gardeners[gardener]
	if galaxy.lineage_of(gardener) != null:
		return
	var lost: bool = g.home < 0 or galaxy.systems[g.home].collapsed or galaxy.systems[g.home].species_id >= 0
	if lost and (g.bot or g.home < 0):
		var best: int = galaxy._best_home(gardener)
		if best >= 0:
			galaxy.command({"verb": "home", "g": gardener, "system": best})


## I mondi della stirpe di un giardiniere.
func worlds_of(gardener: int) -> Array[StarSystemState]:
	var found: Array[StarSystemState] = []
	var sp: SpeciesState = galaxy.lineage_of(gardener)
	if sp == null:
		return found
	for s: StarSystemState in galaxy.systems:
		if s.has_life() and s.species_id == sp.id:
			found.append(s)
	return found


## Vero se l'evento di quest'Epoca fa danni a questo giardiniere (se non si protegge).
func event_hits(gardener: int) -> bool:
	return not _event_victims(gardener).is_empty()


func _event_victims(gardener: int) -> Array[StarSystemState]:
	var hit: Array[StarSystemState] = []
	var seat: MatchSeat = seats[gardener]
	match event:
		&"brillamento":
			if seat.has_imprint(&"resistenza_uv"):
				return hit
			for s: StarSystemState in worlds_of(gardener):
				if galaxy.window_of(s) < 0.5:
					hit.append(s)
		&"inversione":
			if seat.has_imprint(&"resistenza_uv"):
				return hit
			for s: StarSystemState in worlds_of(gardener):
				if s.tech > 0.5:
					hit.append(s)
		&"supernova":
			var dying: StarSystemState = null
			for s: StarSystemState in galaxy.systems:
				if not s.collapsed and (dying == null or s.collapse_step < dying.collapse_step):
					dying = s
			if dying != null:
				for s: StarSystemState in worlds_of(gardener):
					if s != dying and s.position.distance_to(dying.position) < 16.0:
						hit.append(s)
	return hit


func _produce(seat: MatchSeat) -> void:
	var worlds: Array[StarSystemState] = worlds_of(seat.gardener)
	var population: float = 0.0
	var tech: float = 0.0
	var remnant: bool = false
	for s: StarSystemState in worlds:
		population += s.population
		tech = maxf(tech, s.tech)
		remnant = remnant or s.star_kind >= StarCatalog.Kind.WHITE_DWARF
	# Alla Catan: si produce quello che danno le caselle. Dal cielo cade sempre 1 Materia, e una stirpe sviluppata
	# si fa da sé 1 Energia (senza, chi non ha caselle di Energia non potrebbe mai far partire una nave).
	var gain := PackedInt32Array([1, 0, 1 if tech > 0.3 else 0, 0])
	for r: int in 4:
		gain[r] += yield_of(seat.gardener)[r]
	# Nel brodo non c'è ancora chi produce: arriva solo quello che cade dal cielo.
	if worlds.is_empty():
		gain[CardData.Res.BIOMASS] = 1 if act() == Act.BROTH else 0
	if seat.has_imprint(&"metabolismo_frugale"):
		gain[CardData.Res.BIOMASS] += 1
	var home: int = galaxy.gardeners[seat.gardener].home
	match event:
		&"quiete":
			for r: int in 4:
				gain[r] += 1
		&"comete":
			if home >= 0 and galaxy.window_of(galaxy.systems[home]) > 0.4:
				gain[CardData.Res.BIOMASS] += 2
			else:
				gain[CardData.Res.MATTER] += 1
		&"nube":
			gain[CardData.Res.ENERGY] = maxi(gain[CardData.Res.ENERGY] - 1, 0)
		&"maree":
			if remnant or (home >= 0 and galaxy.systems[home].star_kind >= StarCatalog.Kind.WHITE_DWARF):
				gain[CardData.Res.ENERGY] += 2
		&"brillamento":
			if event_hits(seat.gardener) and seat.adapted <= 0:
				gain[CardData.Res.BIOMASS] = 0
			else:
				gain[CardData.Res.ENERGY] += 1
		&"supernova":
			gain[CardData.Res.MATTER] += 2
		&"inversione":
			if event_hits(seat.gardener) and seat.adapted <= 0:
				gain[CardData.Res.DATA] = maxi(gain[CardData.Res.DATA] - 1, 0)
		&"congiunzione":
			gain[CardData.Res.MATTER] += 1
	seat.last_gain = gain
	for r: int in 4:
		seat.resources[r] = mini(seat.resources[r] + gain[r], MAX_RESOURCE)


## Che cosa rendono le caselle di un giardiniere in un'Epoca: 1 il sistema che cura finché è sterile, 1 ogni sistema
## abitato dalla sua stirpe (2 se è sviluppato). In quarantena le caselle non rendono: è il brigante di Catan.
func yield_of(gardener: int) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0, 0])
	for t: Vector3i in tile_yields(gardener):
		out[t.y] += t.z
	return out


## La stessa resa, casella per casella: x = sistema, y = risorsa, z = quanto.
func tile_yields(gardener: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if seats[gardener].quarantined:
		return out
	var home: int = galaxy.gardeners[gardener].home
	# Il sistema curato rende anche prima che ci nasca la vita; quando è abitato conta come gli altri, una volta sola.
	var lineage: SpeciesState = galaxy.lineage_of(gardener)
	if home >= 0 and not galaxy.systems[home].collapsed and (lineage == null or galaxy.systems[home].species_id != lineage.id):
		out.append(Vector3i(home, board.resource_of[home], 1))
	for s: StarSystemState in worlds_of(gardener):
		out.append(Vector3i(s.index, board.resource_of[s.index], 2 if s.tech > CITY_TECH else 1))
	return out


## I sistemi dove una nave di questo giardiniere può andare adesso: liberi, raggiungibili, ed entro ROUTE_RANGE caselle
## da un sistema della sua stirpe.
func route_targets(gardener: int) -> PackedInt32Array:
	var g: GardenerState = galaxy.gardeners[gardener]
	var ready_at: int = g.ship_ready_at
	g.ship_ready_at = 0
	var reachable: PackedInt32Array = galaxy.ship_targets(gardener)
	g.ship_ready_at = ready_at
	var out := PackedInt32Array()
	for t: int in reachable:
		for s: StarSystemState in worlds_of(gardener):
			if HexGrid.distance(board.hex_of[s.index], board.hex_of[t]) <= ROUTE_RANGE:
				out.append(t)
				break
	return out


func _shuffle(pile: Array[StringName]) -> void:
	for i: int in range(pile.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: StringName = pile[i]
		pile[i] = pile[j]
		pile[j] = swap


func _draw(seat: MatchSeat) -> void:
	while seat.hand.size() < hand_size():
		if seat.draw.is_empty():
			if seat.discard.is_empty():
				return
			seat.draw.assign(seat.discard)
			seat.discard.clear()
			_shuffle(seat.draw)
		seat.hand.append(seat.draw.pop_back())


# ---------------- 2. Mano tattica: scelta simultanea ----------------

## Quanto costa davvero una carta a questo giardiniere in quest'Epoca.
func cost_of(gardener: int, card: CardData) -> PackedInt32Array:
	var cost: PackedInt32Array = card.cost.duplicate()
	if card.id == &"rotta":
		if event == &"congiunzione":
			cost[CardData.Res.MATTER] -= 1
		if seats[gardener].has_imprint(&"spore_viaggianti"):
			cost[CardData.Res.MATTER] -= 1
		cost[CardData.Res.MATTER] = maxi(cost[CardData.Res.MATTER], 0)
	return cost


## Perché questa carta non si può giocare adesso; stringa vuota se si può.
func refusal(gardener: int, hand_index: int) -> String:
	var seat: MatchSeat = seats[gardener]
	if ended or epoch < 0 or resolved:
		return "Non è il momento di giocare una carta."
	if hand_index < 0 or hand_index >= seat.hand.size():
		return "Carta sconosciuta."
	var card: CardData = CardCatalog.card(seat.hand[hand_index])
	if card.tier > act() + 1:
		return "Carta coperta: si rivela nell'Atto %s." % ["I", "II", "III", "IV"][card.tier - 1]
	return _card_refusal(gardener, card)


## Perché questa carta, a parte il momento e l'Atto, non si può giocare; stringa vuota se si può.
func _card_refusal(gardener: int, card: CardData) -> String:
	var seat: MatchSeat = seats[gardener]
	if not seat.can_pay(cost_of(gardener, card)):
		return "Non hai abbastanza risorse (%s)." % card.cost_text()
	match card.id:
		&"rotta", &"cicatrice_fuga":
			if seat.quarantined:
				return "Il tuo settore è in quarantena: niente rotte in quest'Epoca."
			if _ship_target(gardener) < 0:
				return "Nessun sistema libero entro %d caselle dai tuoi, o la tua stirpe non è ancora abbastanza sviluppata e popolosa." % ROUTE_RANGE
		&"porto":
			if seat.quarantined:
				return "Il tuo settore è in quarantena: niente porti in quest'Epoca."
		&"pressione", &"nicchia", &"studio":
			if galaxy.lineage_of(gardener) == null:
				return "Non hai ancora una stirpe."
		&"sabotaggio", &"cicatrice_furia":
			if _sabotage_target(gardener) < 0:
				return "Nessun rivale ha una stirpe da colpire."
	return ""


## target: per le carte che mandano una nave, il sistema scelto (-1 = il più vicino tra quelli possibili).
func choose(gardener: int, hand_index: int, target: int = -1) -> String:
	var why: String = refusal(gardener, hand_index)
	if why == "" and target >= 0 and not route_targets(gardener).has(target):
		why = "Lì la nave non può arrivare."
	if why == "":
		seats[gardener].chosen = hand_index
		seats[gardener].target = target
	return why


## Perché questa mossa (fissa o speciale) non si può fare adesso; stringa vuota se si può.
func move_refusal(gardener: int, id: StringName) -> String:
	if ended or epoch < 0 or resolved:
		return "Non è il momento."
	if not MOVES.has(id) and not seats[gardener].specials.has(id):
		return "Mossa sconosciuta."
	return _card_refusal(gardener, CardCatalog.card(id))


## Sceglie una mossa per quest'Epoca. target: per Espandi, il sistema dove mandare la nave.
func choose_move(gardener: int, id: StringName, target: int = -1) -> String:
	var why: String = move_refusal(gardener, id)
	if why == "" and target >= 0 and not route_targets(gardener).has(target):
		why = "Lì la nave non può arrivare."
	if why == "":
		seats[gardener].chosen = MOVE
		seats[gardener].move = id
		seats[gardener].target = target
	return why


func pass_turn(gardener: int) -> void:
	if not resolved and epoch >= 0:
		seats[gardener].chosen = PASS


## Toglie per sempre una carta debole dal mazzo (una per Epoca).
func purge(gardener: int, hand_index: int) -> String:
	var seat: MatchSeat = seats[gardener]
	if resolved or seat.purged:
		return "Hai già tolto una carta in quest'Epoca."
	if hand_index < 0 or hand_index >= seat.hand.size():
		return "Carta sconosciuta."
	if not CardCatalog.card(seat.hand[hand_index]).purge:
		return "Solo le carte deboli si possono togliere."
	if seat.deck_size() <= 6:
		return "Il mazzo è già al minimo."
	seat.hand.remove_at(hand_index)
	seat.purged = true
	if seat.chosen == hand_index:
		seat.chosen = -1
	elif seat.chosen > hand_index:
		seat.chosen -= 1
	return ""


## Vero quando tutti hanno scelto (o passato): si può risolvere.
func all_chosen() -> bool:
	for seat: MatchSeat in seats:
		if seat.chosen == -1:
			return false
	return epoch >= 0 and not resolved and not ended


func _ship_target(gardener: int) -> int:
	var g: GardenerState = galaxy.gardeners[gardener]
	var ready_at: int = g.ship_ready_at
	var targets: PackedInt32Array = route_targets(gardener)
	if targets.has(seats[gardener].target):
		return seats[gardener].target
	g.ship_ready_at = 0
	var best: int = -1
	var best_steps: int = 1 << 30
	for t: int in targets:
		var n: int = galaxy.travel_steps(galaxy.systems[galaxy.ship_source(gardener, t)], galaxy.systems[t])
		if n < best_steps:
			best_steps = n
			best = t
	g.ship_ready_at = ready_at
	return best


## Il rivale da colpire: quello con più eredità tra chi ha una stirpe.
func _sabotage_target(gardener: int) -> int:
	var best: int = -1
	for g: GardenerState in galaxy.gardeners:
		if g.id != gardener and galaxy.lineage_of(g.id) != null and (best < 0 or g.score > galaxy.gardeners[best].score):
			best = g.id
	return best


# ---------------- 3. Risoluzione in blocco ----------------

## Gioca le carte scelte da tutti. Chi non ha scelto passa. Poi l'evento fa i suoi danni.
func resolve() -> void:
	if ended or resolved or epoch < 0:
		return
	resolved = true
	var plays: Array[CardData] = []
	for seat: MatchSeat in seats:
		var card: CardData = null
		if seat.chosen == MOVE and (MOVES.has(seat.move) or seat.specials.has(seat.move)) and _card_refusal(seat.gardener, CardCatalog.card(seat.move)) == "":
			card = CardCatalog.card(seat.move)
			seat.pay(cost_of(seat.gardener, card))
			if not MOVES.has(seat.move):
				seat.specials.erase(seat.move)
			seat.last_played = card.id
			seat.played_by_branch[card.branch] += 1
			var noise: float = card.signature_delta
			if noise > 0.0 and seat.has_imprint(&"mimetismo"):
				noise *= 0.8
			seat.signature = maxf(seat.signature + noise, 0.0)
		elif seat.chosen >= 0 and refusal_ignoring_phase(seat.gardener, seat.chosen) == "":
			card = CardCatalog.card(seat.hand[seat.chosen])
			seat.pay(cost_of(seat.gardener, card))
			seat.discard.append(seat.hand[seat.chosen])
			seat.hand.remove_at(seat.chosen)
			seat.last_played = card.id
			seat.played_by_branch[card.branch] += 1
			var gain: float = card.signature_delta
			if gain > 0.0 and seat.has_imprint(&"mimetismo"):
				gain *= 0.8
			seat.signature = maxf(seat.signature + gain, 0.0)
		else:
			seat.last_played = &""
		plays.append(card)
	# Prima le difese e le mosse su di sé, poi gli attacchi: così uno Scudo giocato insieme a un Sabotaggio regge.
	for attack: bool in [false, true]:
		for seat: MatchSeat in seats:
			var card: CardData = plays[seat.gardener]
			if card != null and (card.id == &"sabotaggio" or card.id == &"cicatrice_furia") == attack:
				_apply(seat, card)
	for seat: MatchSeat in seats:
		if seat.shield or seat.adapted > 0:
			continue
		for s: StarSystemState in _event_victims(seat.gardener):
			s.population = maxf(s.population - (0.2 if event == &"supernova" else 0.15 if event == &"brillamento" else 0.08), 0.02)
	for seat: MatchSeat in seats:
		var g: GardenerState = galaxy.gardeners[seat.gardener]
		g.care = maxf(g.care, 2.0 if event == &"nube" else 1.0)
	cards_resolved.emit(epoch)


## Come refusal, ma valido anche mentre si risolve.
func refusal_ignoring_phase(gardener: int, hand_index: int) -> String:
	var was: bool = resolved
	resolved = false
	var why: String = refusal(gardener, hand_index)
	resolved = was
	return why


func _apply(seat: MatchSeat, card: CardData) -> void:
	var who: int = seat.gardener
	var g: GardenerState = galaxy.gardeners[who]
	var worlds: Array[StarSystemState] = worlds_of(who)
	match card.id:
		&"raccolto":
			_gain(seat, CardData.Res.MATTER, 1)
			_gain(seat, CardData.Res.BIOMASS, 2)
		&"seme":
			g.care = 4.0
			for s: StarSystemState in worlds:
				s.population = minf(s.population + 0.05, 1.0)
		&"pressione":
			_doctrine(who, GalaxySim.Doctrine.GROWTH)
		&"nicchia":
			_doctrine(who, GalaxySim.Doctrine.BALANCE)
			for s: StarSystemState in worlds:
				s.population = minf(s.population + 0.1, 1.0)
		&"adattamento":
			seat.adapted = 2
		&"scudo":
			seat.shield = true
		&"sonda":
			_gain(seat, CardData.Res.DATA, 3)
			seat.knows_threat = true
		&"studio":
			_doctrine(who, GalaxySim.Doctrine.SCIENCE)
			for s: StarSystemState in worlds:
				s.tech = minf(s.tech + 0.06, 1.0)
		&"silenzio":
			seat.signature = maxf(seat.signature - 4.0, 0.0)
		&"rotta", &"cicatrice_fuga":
			var to: int = _ship_target(who)
			if to >= 0:
				g.ship_ready_at = 0
				if galaxy.command({"verb": "ship", "g": who, "to": to}) == "":
					seat.ships += 1
		&"porto":
			var lowest: int = 0
			for r: int in 4:
				if seat.resources[r] < seat.resources[lowest]:
					lowest = r
			_gain(seat, lowest, 2)
			_gain(seat, CardData.Res.DATA, 1)
			var sp: SpeciesState = galaxy.lineage_of(who)
			if sp != null:
				for other: SpeciesState in galaxy.species:
					if other.alive and other.id != sp.id and galaxy.has_relation(sp.id, other.id):
						galaxy._set_relation(sp.id, other.id, minf(galaxy.relation(sp.id, other.id) + 0.2, 1.0))
		&"sabotaggio", &"cicatrice_furia":
			var target: int = _sabotage_target(who)
			if target >= 0 and not seats[target].shield:
				var richest: StarSystemState = null
				for s: StarSystemState in worlds_of(target):
					if richest == null or s.population > richest.population:
						richest = s
				var hard: bool = card.id == &"cicatrice_furia"
				if richest != null:
					richest.population *= 0.4 if hard else 0.7
				for k: int in (4 if hard else 2):
					var most: int = 0
					for r: int in 4:
						if seats[target].resources[r] > seats[target].resources[most]:
							most = r
					seats[target].resources[most] = maxi(seats[target].resources[most] - 1, 0)
				log.append("  %s sabota %s." % [g.display_name, galaxy.gardeners[target].display_name])
			elif target >= 0:
				log.append("  %s tenta un sabotaggio, ma %s aveva lo scudo." % [g.display_name, galaxy.gardeners[target].display_name])
		&"deviazione":
			seat.deflect = true
		&"arca":
			seat.ark = true
		&"fornace":
			_gain(seat, CardData.Res.ENERGY, 4)
			_gain(seat, CardData.Res.MATTER, 2)
		&"cicatrice_memoria":
			for r: int in 4:
				_gain(seat, r, 2)


func _gain(seat: MatchSeat, resource: int, amount: int) -> void:
	seat.resources[resource] = mini(seat.resources[resource] + amount, MAX_RESOURCE)


func _doctrine(gardener: int, value: int) -> void:
	galaxy.gardeners[gardener].doctrine_ready_at = 0
	galaxy.command({"verb": "doctrine", "g": gardener, "value": value})


# ---------------- 4. Orologio cosmico e IA Equilibratrice ----------------

## Da chiamare quando la galassia è arrivata a epoch_end_step(): conto dell'IA, bottino di fine Atto, fine partita.
func close_epoch() -> void:
	if ended or not resolved:
		return
	var weight: float = ACT_WEIGHT[act()]
	var top: int = 0
	for seat: MatchSeat in seats:
		var g: GardenerState = galaxy.gardeners[seat.gardener]
		g.care = 1.0
		seat.adapted = maxi(seat.adapted - 1, 0)
		seat.quarantined = false
		# Chi si allarga e chi corre con la tecnologia si fa notare; chi sta nel suo mondo no.
		var worlds: Array[StarSystemState] = worlds_of(seat.gardener)
		var tech: float = 0.0
		for s: StarSystemState in worlds:
			tech = maxf(tech, s.tech)
		var passive: float = (0.6 * maxi(worlds.size() - 1, 0) + 0.6 * tech) * minf(weight, 1.0)
		if seat.has_imprint(&"mimetismo"):
			passive *= 0.8
		seat.signature += passive
		if seat.signature > seats[top].signature:
			top = seat.gardener
	threat_index = seats[top].signature * weight
	var level: Alert = Alert.HIDDEN
	if threat_index >= PRUNE_AT + patience:
		level = Alert.PRUNE
	elif threat_index >= ALARM_AT + patience:
		level = Alert.ALARM
	elif threat_index >= WATCH_AT + patience:
		level = Alert.WATCH
	if level != alert:
		alert = level
		peak_alert = maxi(peak_alert, alert) as Alert
		alert_changed.emit(alert)
	match alert:
		Alert.WATCH:
			log.append("  L'IA ascolta: qualcosa nei sensori non torna.")
		Alert.ALARM:
			seats[top].quarantined = true
			log.append("  Allarme: il settore di %s è in quarantena per la prossima Epoca." % galaxy.gardeners[top].display_name)
		Alert.PRUNE:
			if pruned_gardener < 0:
				_prune(top)
	epoch_closed.emit(epoch)
	var last_of_act: bool = epoch == EPOCH_ACT.size() - 1 or EPOCH_ACT[epoch + 1] != act()
	if epoch >= EPOCH_ACT.size() - 1 or galaxy.ended:
		_finish()
		return
	if last_of_act:
		_offer_loot()
		act_ended.emit(act())


## La Potatura: colpisce solo chi ha la firma più alta. Scudo la dimezza, Deviazione la ferma.
func _prune(gardener: int) -> void:
	var seat: MatchSeat = seats[gardener]
	pruning.emit(gardener)
	if seat.deflect:
		seat.signature *= 0.5
		log.append("  Potatura su %s: deviata." % galaxy.gardeners[gardener].display_name)
		return
	pruned_gardener = gardener
	seat.pruned = true
	for s: StarSystemState in worlds_of(gardener):
		s.population *= 0.7 if seat.shield else 0.4
		s.tech *= 0.9 if seat.shield else 0.8
	seat.signature *= 0.5
	log.append("  Potatura: l'IA colpisce i sistemi di %s%s." % [galaxy.gardeners[gardener].display_name, " (lo scudo ne regge metà)" if seat.shield else ""])


## Bottino di fine Atto: una carta su tre, una delle quali può essere maledetta.
func _offer_loot() -> void:
	var pool: Array = CardCatalog.LOOT[mini(act(), CardCatalog.LOOT.size() - 1)]
	for seat: MatchSeat in seats:
		var options: Array[StringName] = []
		while options.size() < 3:
			var pick: StringName = pool[_rng.randi_range(0, pool.size() - 1)]
			if not options.has(pick):
				options.append(pick)
		if _rng.randf() < 0.5:
			options[2] = &"fornace"
		seat.loot = options
		if galaxy.gardeners[seat.gardener].bot:
			# I bot prudenti lasciano stare la carta maledetta; quelli con la firma bassa la prendono.
			take_loot(seat.gardener, 2 if options[2] == &"fornace" and seat.signature < 2.0 else 0)


func take_loot(gardener: int, index: int) -> String:
	var seat: MatchSeat = seats[gardener]
	if seat.loot.is_empty():
		return "Niente bottino da scegliere."
	if index < 0 or index >= seat.loot.size():
		return "Scelta sconosciuta."
	seat.discard.append(seat.loot[index])
	seat.specials.append(seat.loot[index])
	seat.loot = []
	return ""


## Vero se qualcuno deve ancora scegliere il bottino: la prossima Epoca aspetta.
func loot_pending() -> bool:
	for seat: MatchSeat in seats:
		if not seat.loot.is_empty():
			return true
	return false


func score_of(gardener: int) -> float:
	return galaxy.gardeners[gardener].score * (1.2 if seats[gardener].ark else 1.0)


func ranking() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for seat: MatchSeat in seats:
		var g: GardenerState = galaxy.gardeners[seat.gardener]
		rows.append({"id": g.id, "name": g.display_name, "score": score_of(g.id), "signature": seat.signature,
			"pruned": seat.pruned, "ark": seat.ark, "ships": seat.ships})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["score"] > b["score"] if a["score"] != b["score"] else a["id"] < b["id"])
	return rows


func _finish() -> void:
	ended = true
	var rows: Array[Dictionary] = ranking()
	log.append("Fine: vince %s. %s" % [rows[0]["name"], "L'IA ha potato: nuovo Big Bang." if pruned_gardener >= 0 else "Le stelle si spengono: nuovo Big Bang."])
	match_ended.emit(summary())


func summary() -> Dictionary:
	return {"ranking": ranking(), "epochs": epoch + 1, "peak_alert": peak_alert, "pruned": pruned_gardener,
		"threat_index": threat_index, "reset_by_ai": pruned_gardener >= 0}


## Quello che ogni giardiniere porta nel prossimo Big Bang: tratti (al massimo 2), cicatrici (al massimo 3),
## una parte delle risorse avanzate da tutti (echi di materia) e il conto delle sconfitte di fila.
func legacy_out() -> Array[Dictionary]:
	var rows: Array[Dictionary] = ranking()
	var pool := PackedInt32Array([0, 0, 0, 0])
	for seat: MatchSeat in seats:
		for r: int in 4:
			pool[r] += seat.resources[r]
	var out: Array[Dictionary] = []
	for seat: MatchSeat in seats:
		var place: int = 0
		for k: int in rows.size():
			if rows[k]["id"] == seat.gardener:
				place = k
		var best_branch: int = 0
		for b: int in 4:
			if seat.played_by_branch[b] > seat.played_by_branch[best_branch]:
				best_branch = b
		var imprints: Array[StringName] = seat.imprints.duplicate()
		var earned: StringName = CardCatalog.IMPRINTS[best_branch][0]
		for extra: int in (2 if seat.ark else 1):
			if not imprints.has(earned):
				imprints.append(earned)
			earned = CardCatalog.IMPRINTS[(best_branch + 1) % 4][0]
		while imprints.size() > 2:
			imprints.pop_front()
		var scars: Array[StringName] = []
		if seat.pruned:
			scars.append(&"cicatrice_furia")
		if seat.ships >= 3:
			scars.append(&"cicatrice_fuga")
		if place > 0 and scars.size() < 3:
			scars.append(&"cicatrice_memoria")
		# Echi di materia: chi è arrivato più indietro pesca di più dal mucchio comune.
		var echo: Array[int] = [0, 0, 0, 0]
		for r: int in 4:
			echo[r] = mini(pool[r] / (seats.size() * 3) + (1 if place == rows.size() - 1 else 0), 3)
		out.append({"imprints": imprints, "scars": scars, "echo": echo, "losses": 0 if place == 0 else seat.losses + 1})
	return out


# ---------------- Bot ----------------

## Un bot sceglie la carta: prima si protegge, poi fa crescere la stirpe, poi si allarga. Stesse regole di una persona.
func _bot_turn(seat: MatchSeat) -> void:
	var who: int = seat.gardener
	var sp: SpeciesState = galaxy.lineage_of(who)
	var wanted: Array[StringName] = []
	if event_hits(who) and seat.adapted <= 0:
		wanted.append_array([&"scudo", &"adattamento"])
	if alert >= Alert.ALARM and _top_signature() == who:
		wanted.append_array([&"deviazione", &"silenzio", &"scudo"])
	if sp == null:
		wanted.append_array([&"seme", &"cicatrice_memoria", &"raccolto", &"sonda"])
	else:
		if act() == Act.THRESHOLD:
			wanted.append(&"arca")
		wanted.append_array([&"cicatrice_fuga", &"rotta"])
		if sp.aggression > 0.55:
			wanted.append_array([&"cicatrice_furia", &"sabotaggio"])
		wanted.append_array([&"studio", &"nicchia", &"pressione", &"porto", &"fornace", &"cicatrice_memoria", &"sonda", &"seme", &"raccolto", &"silenzio"])
	# Da un certo punto le carte deboli sono zavorra.
	if act() >= Act.CIVILIZATION:
		var weak: int = seat.hand.find(&"raccolto")
		if weak >= 0:
			purge(who, weak)
	for id: StringName in wanted:
		var index: int = seat.hand.find(id)
		if index >= 0 and choose(who, index) == "":
			return
	for index: int in seat.hand.size():
		if choose(who, index) == "":
			return
	pass_turn(who)


func _top_signature() -> int:
	var top: int = 0
	for seat: MatchSeat in seats:
		if seat.signature > seats[top].signature:
			top = seat.gardener
	return top


## Gioca tutta la partita senza nessuno al tavolo: chi non è un bot passa sempre, a meno che decide() scelga per lui.
## decide(partita, giardiniere) viene chiamata per ogni persona a ogni Epoca.
func play_headless(decide: Callable = Callable()) -> void:
	while not ended:
		begin_epoch()
		for seat: MatchSeat in seats:
			if not galaxy.gardeners[seat.gardener].bot:
				if decide.is_valid():
					decide.call(self, seat.gardener)
				if seat.chosen == -1:
					pass_turn(seat.gardener)
		resolve()
		var target: int = epoch_end_step()
		while galaxy.steps_done < target and not galaxy.ended:
			galaxy.step()
		close_epoch()
		for seat: MatchSeat in seats:
			if not seat.loot.is_empty():
				take_loot(seat.gardener, 0)
