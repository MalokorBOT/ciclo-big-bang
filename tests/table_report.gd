extends SceneTree
## Gioca partite del gioco da tavolo tra soli bot e stampa quanto durano e chi vince.
## Avvio: godot --headless --path . --script res://tests/table_report.gd -- 40 1   (partite, primo seme)
## Dopo i due numeri, in qualunque ordine: "eventi" accende gli eventi cosmici sul 7, "navigatori" l'espansione Navigatori,
## "cavalieri" l'espansione Città e Cavalieri (che esclude le altre due).


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var games: int = int(args[0]) if args.size() > 0 else 20
	var first: int = int(args[1]) if args.size() > 1 else 1
	var with_events: bool = false
	var with_ships: bool = false
	var with_knights: bool = false
	for i: int in range(2, args.size()):
		with_events = with_events or args[i] == "eventi"
		with_ships = with_ships or args[i] == "navigatori"
		with_knights = with_knights or args[i] == "cavalieri"
	var fired: int = 0
	var wins := PackedInt32Array([0, 0, 0, 0])
	var turns: Array[int] = []
	var stuck: int = 0
	var replay_bad: int = 0
	var ships: int = 0
	var bonus_games: int = 0
	var gold: int = 0
	var pirate_moves: int = 0
	var ship_moves: int = 0
	var attacks: int = 0
	var repelled: int = 0
	var sacked: int = 0
	var knights: int = 0
	var improvements: int = 0
	var cards: int = 0
	var metropolises: int = 0
	var left_pending: int = 0
	var started: int = Time.get_ticks_msec()
	for k: int in games:
		var g := TableGame.new(first + k)
		if with_events:
			g.command({"p": 0, "verb": "events", "on": true})
		if with_ships:
			g.command({"p": 0, "verb": "expansion", "id": 1})
		if with_knights:
			g.command({"p": 0, "verb": "expansion", "id": TableKnights.ID})
		if TableBot.play_out(g) < 0:
			stuck += 1
			continue
		wins[g.winner] += 1
		fired += 0 if g.last_event.is_empty() else 1
		turns.append(g.turn)
		if TableGame.replay(first + k, g.record).digest() != g.digest():
			replay_bad += 1
		var someone: bool = false
		for q: int in g.players:
			ships += g.ships_built(q)
			gold += g.gold_taken[q]
			someone = someone or g.island_bonus[q] > 0
		bonus_games += 1 if someone else 0
		for cmd: Dictionary in g.record:
			pirate_moves += 1 if str(cmd["verb"]) == "pirate" else 0
			ship_moves += 1 if str(cmd["verb"]) == "move_ship" else 0
			knights += 1 if str(cmd["verb"]) == "knight" else 0
			cards += 1 if str(cmd["verb"]) == "progress" else 0
			# La Gru orbitale è una carta che compra uno Sviluppo: conta in tutti e due.
			improvements += 1 if str(cmd["verb"]) == "improve" or (str(cmd["verb"]) == "progress" and int(cmd["kind"]) == TableKnights.Card.CRANE) else 0
		attacks += g.attacks
		repelled += g.repelled
		for q: int in g.players:
			sacked += g.sacked[q]
		for t: int in TableKnights.GOODS:
			metropolises += 1 if g.metro_holder[t] >= 0 else 0
		left_pending += 0 if g.pending.is_empty() else 1
	turns.sort()
	print("Partite: %d, bloccate: %d, registro che non torna: %d, tempo %.1f s" % [games, stuck, replay_bad, (Time.get_ticks_msec() - started) / 1000.0])
	if not turns.is_empty():
		print("Turni: minimo %d, mediano %d, massimo %d (un giro = 4 turni)" % [turns[0], turns[turns.size() / 2], turns[turns.size() - 1]])
	print("Vittorie per posto: %s" % [wins])
	if with_events:
		print("Eventi cosmici accesi: partite con almeno un evento %d" % fired)
	if with_ships and not turns.is_empty():
		var played: float = float(turns.size())
		print("Navigatori: Navette per partita %.1f, partite con almeno un Frammento raggiunto %d, risorse dai Giacimenti per partita %.1f" % [ships / played, bonus_games, gold / played])
		print("Navigatori: mosse del Corsaro per partita %.1f, Navette spostate per partita %.1f" % [pirate_moves / played, ship_moves / played])
	if with_knights and not turns.is_empty():
		var games_done: float = float(turns.size())
		print("Città e Cavalieri: attacchi della Flotta per partita %.1f, respinti %.1f, città saccheggiate %.1f" % [attacks / games_done, repelled / games_done, sacked / games_done])
		print("Città e Cavalieri: Sentinelle arruolate per partita %.1f, Sviluppi comprati %.1f, carte progresso giocate %.1f, Metropoli %.1f" % [knights / games_done, improvements / games_done, cards / games_done, metropolises / games_done])
		print("Città e Cavalieri: partite finite con scelte in sospeso %d" % left_pending)
	quit(1 if stuck > 0 or replay_bad > 0 else 0)
