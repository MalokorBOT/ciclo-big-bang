extends SceneTree
## Gioca partite del gioco da tavolo tra soli bot e stampa quanto durano e chi vince.
## Avvio: godot --headless --path . --script res://tests/table_report.gd -- 40 1   (partite, primo seme)
## Dopo i due numeri, in qualunque ordine: "eventi" accende gli eventi cosmici sul 7, "navigatori" l'espansione Navigatori,
## "cavalieri" l'espansione Città e Cavalieri (che esclude le altre due), "esploratori" l'espansione Pirati ed
## Esploratori (esclude le altre; dopo si può scrivere "missioni0".."missioni3" per accenderne meno di tre).
## "giocatori5" o "giocatori6" gioca il gioco base in 5 o 6 sulla plancia grande (anche con "eventi"; non con le espansioni).

const NAMES: Array[String] = ["Tu", "Vael", "Orin", "Sita", "Nemi", "Kade"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var games: int = int(args[0]) if args.size() > 0 else 20
	var first: int = int(args[1]) if args.size() > 1 else 1
	var with_events: bool = false
	var with_ships: bool = false
	var with_knights: bool = false
	var with_explorers: bool = false
	var mission_count: int = -1
	var seats: int = 4
	for i: int in range(2, args.size()):
		if args[i].begins_with("giocatori"):
			seats = clampi(int(args[i].substr(9)), 2, TableGame.MAX_PLAYERS)
		with_explorers = with_explorers or args[i] == "esploratori"
		if args[i].begins_with("missioni"):
			mission_count = int(args[i].substr(8))
		with_events = with_events or args[i] == "eventi"
		with_ships = with_ships or args[i] == "navigatori"
		with_knights = with_knights or args[i] == "cavalieri"
	if seats >= TableGame.BIG_FROM and (with_ships or with_knights or with_explorers):
		print("Con 5 o 6 giocatori si gioca solo il gioco base: le espansioni sono per 2-4 giocatori.")
		quit(1)
		return
	var seat_names := PackedStringArray(NAMES.slice(0, seats))
	var fired: int = 0
	var wins := PackedInt32Array()
	wins.resize(seats)
	var extra_builds: int = 0
	var extra_passes: int = 0
	var extra_phases: int = 0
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
	# Pirati ed Esploratori: somme su tutte le partite finite.
	var x_ships: int = 0
	var x_revealed: int = 0
	var x_landed: int = 0
	var x_ports: int = 0
	var x_credits: int = 0
	var x_lairs: int = 0
	var x_plasma: int = 0
	var x_spice: int = 0
	var x_fights: int = 0
	var x_fights_won: int = 0
	var x_crews: int = 0
	var x_tributes: int = 0
	var x_bought: int = 0
	var x_goal: int = 0
	var x_win := PackedInt32Array([0, 0, 0, 0])
	var started: int = Time.get_ticks_msec()
	for k: int in games:
		var g := TableGame.new(first + k, seat_names)
		if with_events:
			g.command({"p": 0, "verb": "events", "on": true})
		if with_ships:
			g.command({"p": 0, "verb": "expansion", "id": 1})
		if with_knights:
			g.command({"p": 0, "verb": "expansion", "id": TableKnights.ID})
		if with_explorers:
			g.command({"p": 0, "verb": "expansion", "id": TableExplorers.ID})
			if mission_count >= 0:
				g.command({"p": 0, "verb": "missions", "count": mission_count})
			x_goal = g.goal
		if TableBot.play_out(g) < 0:
			stuck += 1
			continue
		wins[g.winner] += 1
		fired += 0 if g.last_event.is_empty() else 1
		turns.append(g.turn)
		if TableGame.replay(first + k, g.record, seat_names).digest() != g.digest():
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
		if g.big():
			# Si rigioca il registro per contare che cosa succede nella costruzione straordinaria.
			var extra_log: TableGame = TableGame.new(first + k, seat_names)
			for cmd: Dictionary in g.record:
				var was_extra: bool = extra_log.phase == TableGame.Phase.EXTRA
				if was_extra:
					extra_passes += 1 if str(cmd["verb"]) == "pass" else 0
					extra_builds += 1 if str(cmd["verb"]) != "pass" else 0
				extra_log.command(cmd)
				extra_phases += 1 if not was_extra and extra_log.phase == TableGame.Phase.EXTRA else 0
		if with_explorers:
			x_ships += g.xship_owner.size()
			var won: Dictionary = g.points_detail(g.winner)
			x_win[0] += int(won["outposts"])
			x_win[1] += int(won["spaceports"])
			x_win[2] += int(won["missions"])
			x_win[3] += int(won["encomi"])
			x_lairs += g.lairs_conquered
			var hidden_at_start: int = 0
			for h: int in g.board.hexes.size():
				hidden_at_start += 1 if g.board.region[h] > 0 else 0
			x_revealed += hidden_at_start - TableExplorers.hidden_left(g)
			for q: int in g.players:
				x_ports += TableExplorers.spaceports_of(g, q).size()
				x_credits += g.credits_earned[q]
				x_plasma += g.plasma_delivered[q]
				x_spice += g.spice_delivered[q]
			var fight_log: TableGame = TableGame.new(first + k, seat_names)
			for cmd: Dictionary in g.record:
				var verb: String = str(cmd["verb"])
				x_landed += 1 if verb == "land" else 0
				x_crews += 1 if verb == "crew" else 0
				x_bought += 1 if verb == "credit_buy" else 0
				x_tributes += 1 if verb == "sail" and bool(cmd.get("tribute", false)) else 0
				fight_log.command(cmd)
				if verb == "fight":
					x_fights += 1
					x_fights_won += 1 if bool(fight_log.last_fight["won"]) else 0
	turns.sort()
	print("Partite: %d, bloccate: %d, registro che non torna: %d, tempo %.1f s" % [games, stuck, replay_bad, (Time.get_ticks_msec() - started) / 1000.0])
	if not turns.is_empty():
		print("Turni: minimo %d, mediano %d, massimo %d (un giro = %d turni)" % [turns[0], turns[turns.size() / 2], turns[turns.size() - 1], seats])
	print("Vittorie per posto: %s" % [wins])
	if seats >= TableGame.BIG_FROM and not turns.is_empty():
		var big_games: float = float(turns.size())
		print("In %d sulla plancia grande: costruzioni straordinarie per partita %.1f (fasi aperte %.1f, passi %.1f)" % [seats, extra_builds / big_games, extra_phases / big_games, extra_passes / big_games])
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
	if with_explorers and not turns.is_empty():
		var n: float = float(turns.size())
		print("Pirati ed Esploratori: missioni %d, si vince a %d punti" % [mission_count if mission_count >= 0 else TableExplorers.MISSIONS, x_goal])
		print("Pirati ed Esploratori: Navette per partita %.1f, settori scoperti %.1f, avamposti fondati dai Pionieri %.1f, Spazioporti %.1f" % [x_ships / n, x_revealed / n, x_landed / n, x_ports / n])
		print("Pirati ed Esploratori: Crediti incassati per partita %.1f, risorse comprate con i Crediti %.1f, Equipaggi imbarcati %.1f" % [x_credits / n, x_bought / n, x_crews / n])
		print("Pirati ed Esploratori: Covi conquistati per partita %.1f, Plasma consegnato %.1f, Spezie consegnate %.1f" % [x_lairs / n, x_plasma / n, x_spice / n])
		print("Pirati ed Esploratori: scontri con il Corsaro per partita %.1f (vinti %.1f), tributi pagati %.1f" % [x_fights / n, x_fights_won / n, x_tributes / n])
		print("Pirati ed Esploratori: i punti di chi vince, in media: avamposti %.1f, Spazioporti %.1f, missioni %.1f, Encomi %.1f" % [x_win[0] / n, x_win[1] / n, x_win[2] / n, x_win[3] / n])
	quit(1 if stuck > 0 or replay_bad > 0 else 0)
