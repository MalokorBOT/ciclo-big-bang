extends SceneTree
## Prova della rete: due giocatori (in questo stesso processo) entrano in una stanza del server vero,
## giocano una partita intera con due bot e alla fine devono avere la stessa identica partita.
## Prima va avviato il server: node server/server.js
## Avvio: godot --headless --path . --script res://tests/net_test.gd -- server=ws://localhost:8787

var _views: Array[TableView] = []
var _nets: Array[TableNet] = []
var _frames: int = 0
var _joined: bool = false
var _begun: bool = false
var _last_send: int = 0
var _errors: int = 0
var _asked: int = 0
var _want_expansion: int = 0
var _chats: int = 0
var _chat_sent: bool = false
## Con l'argomento «tocchi» le persone giocano dai tocchi: Razziatore e vittima, proposte di scambio, chat.
var _taps: bool = false
var _raids: int = 0
var _victims: int = 0
var _offers: int = 0
var _traded: int = 0
var _refused: int = 0
var _answers: int = 0
var _human_trades: int = 0
var _trade_turn: Array[int] = [-1, -1]
var _open_since: Array[int] = [-1, -1]


func _initialize() -> void:
	_taps = OS.get_cmdline_user_args().has("tocchi")
	for i: int in 2:
		var net := TableNet.new()
		var view := TableView.new()
		view.net = net
		# Il server accetta 60 messaggi al secondo per collegamento: la prova resta sotto.
		view.bot_delay = 0.03
		root.add_child(net)
		root.add_child(view)
		view.visible = true
		view.size = Vector2(390, 844)
		net.command_received.connect(view.receive)
		net.seat_left.connect(view.seat_left)
		net.chat_received.connect(func(who: String, _tone: int, text: String) -> void:
			if who == "Bruno" and text == "ciao a tutti":
				_chats += 1)
		net.failed.connect(func(text: String) -> void:
			_errors += 1
			print("ERRORE rete %d: %s" % [i, text]))
		net.started.connect(func(game_seed: int, names: PackedStringArray, seat: int, bots: Array, tones: Array, rules: Dictionary) -> void:
			print("Giocatore %d: posto %d, nomi %s, bot %s, colori %s" % [i, seat, names, bots, tones])
			view.start_online(game_seed, names, seat, bots, tones, rules))
		_nets.append(net)
		_views.append(view)
	_nets[0].create_room("Anna")
	process_frame.connect(_step)


func _step() -> void:
	_frames += 1
	if not _joined and _nets[0].code != "":
		_joined = true
		print("Stanza ", _nets[0].code)
		_nets[1].join_room(_nets[0].code.to_lower(), "Bruno")
	if _joined and not _begun and _nets[0].players.size() == 2 and _nets[1].you == 1:
		if _asked == 0:
			# Bruno chiede prima il colore di Anna (rifiutato), poi lo Smeraldo.
			_asked = _frames
			_nets[1].set_color(0)
			_nets[1].set_color(4)
		elif _frames - _asked > 30:
			_begun = true
			if _nets[0].colors != [0.0, 4.0]:
				_errors += 1
				print("ERRORE colori: ", _nets[0].colors)
			# Con l'argomento «navigatori» la stanza gioca con l'espansione e la meta a 12.
			if OS.get_cmdline_user_args().has("navigatori"):
				_nets[0].set_options(12, true, 1)
				_want_expansion = 1
			if OS.get_cmdline_user_args().has("cavalieri"):
				_nets[0].set_options(0, false, 2)
				_want_expansion = 2
			if OS.get_cmdline_user_args().has("esploratori"):
				_nets[0].set_options(0, false, 3)
				_want_expansion = 3
			_nets[0].start_game()
	if not _chat_sent and _views[1].game != null and _views[1].online:
		_chat_sent = true
		if _taps:
			# Come dalla casella della chat.
			_views[1]._chat_send("ciao a tutti")
		else:
			_nets[1].send_chat("ciao a tutti")
	var done: int = 0
	for view: TableView in _views:
		if view.game == null or not view.online:
			continue
		if view.game.phase == TableGame.Phase.OVER:
			done += 1
		elif view.game.actor() == view.human and view.net_pending == 0 and Time.get_ticks_msec() - _last_send >= 30:
			_last_send = Time.get_ticks_msec()
			if _taps:
				_play_by_hand(view)
			else:
				view.send(TableBot.next_command(view.game, view.human))
		# Una proposta in giro non deve restare appesa.
		if _taps:
			var k: int = _views.find(view)
			if view._offer_open and view.game.offer.is_empty() and view.net_pending == 0:
				if _open_since[k] < 0:
					_open_since[k] = _frames
				elif _frames - _open_since[k] > 600:
					_errors += 1
					print("ERRORE scambio: proposta appesa sul posto %d, nota «%s»" % [view.human, view._trade_note])
			else:
				_open_since[k] = -1
	if done == 2:
		var a: TableGame = _views[0].game
		var b: TableGame = _views[1].game
		var same: bool = a.digest() == b.digest() and a.record.size() == b.record.size()
		if a.expansion != _want_expansion or b.expansion != _want_expansion:
			_errors += 1
			print("ERRORE regole: espansione %d e %d, voluta %d" % [a.expansion, b.expansion, _want_expansion])
		if _chats != 2:
			_errors += 1
			print("ERRORE chat: arrivata %d volte invece di 2" % _chats)
		if _taps:
			print("Tocchi: Razziatore %d, vittime %d, proposte %d (riuscite %d, rifiutate da tutti %d), risposte %d, accettate tra persone %d" % [_raids, _victims, _offers, _traded, _refused, _answers, _human_trades])
			if _raids == 0 or _offers == 0 or _answers == 0:
				_errors += 1
				print("ERRORE tocchi: qualcosa non è mai stato provato")
		print("Espansione %d su entrambi, chat arrivata %d volte, server vecchio: %s" % [a.expansion, _chats, _nets[0].legacy])
		print("Vince %s in %d turni, %d comandi. Stessa partita sui due dispositivi: %s" % [a.names[a.winner], a.turn, a.record.size(), same])
		print("Results: %d passed, %d failed" % [1 if same and _errors == 0 else 0, 0 if same and _errors == 0 else 1])
		quit(0 if same and _errors == 0 else 1)
	elif _frames > 4000000 or _errors > 0:
		for view: TableView in _views:
			if view.game != null:
				var g: TableGame = view.game
				print("  posto %d: fase %d, turno %d, tocca a %d, in attesa %d, proposta %s, prossimo %s" % [view.human, g.phase, g.turn, g.actor(), view.net_pending, g.offer, TableBot.next_command(g, g.actor())])
		print("Results: 0 passed, 1 failed (bloccata al fotogramma %d)" % _frames)
		quit(1)


## Una mossa fatta come la farebbe una persona: tocchi sulla plancia, pannello Scambia, pulsanti della risposta.
func _play_by_hand(view: TableView) -> void:
	var g: TableGame = view.game
	var me: int = view.human
	var what: StringName = view.need()
	var k: int = _views.find(view)
	match what:
		&"raider":
			var cmd: Dictionary = TableBot.next_command(g, me)
			if str(cmd.get("verb", "")) != "raider":
				view.send(cmd)
				return
			var h: int = int(cmd["at"])
			if view._time - view._build_time < TableView.BUILD_SECS or view._time - view._bang_time < TableView.BANG_SECS:
				# Durante il montaggio il primo tocco lo salta: si tocca di nuovo dopo.
				view._tap_at(view._point(g.board.hex_center(h)))
				return
			view._tap_at(view._point(g.board.hex_center(h)))
			_raids += 1
			if view.need() == &"raider" and view.net_pending == 0:
				_errors += 1
				print("ERRORE Razziatore: il tocco sulla casella %d non fa niente (nota «%s»)" % [h, view._note])
				var at: Vector2 = view._point(g.board.hex_center(h))
				print("  punto %s, area %s, lato %.1f, origine %s, tocchi attivi %d" % [at, view._area, view._side, view._origin, view._hits.size()])
				for hit: Dictionary in view._hits:
					if (hit["rect"] as Rect2).has_point(at):
						print("  coperto da ", hit["rect"])
				print("  casella dal punto ", g.board.hexes.find(HexGrid.from_point(at - view._origin, view._side)), " permessa ", g.raider_allowed(h))
			return
		&"victim":
			var prey: PackedInt32Array = view._victims()
			view.tap_player(prey[0])
			_victims += 1
			return
		&"answer":
			# Tra le due persone si accetta quando si può: così si prova lo scambio che va in porto.
			var from: int = int(g.offer["from"])
			if from == 1 - me:
				var can: bool = true
				for r: int in 5:
					if g.hand[me][r] < int(g.offer["get"][r]):
						can = false
				view.send({"p": me, "verb": "answer", "yes": can})
				if can:
					_human_trades += 1
			else:
				view.send(TableBot.next_command(g, me))
			_answers += 1
			return
		&"":
			if g.phase == TableGame.Phase.MAIN and g.current == me and _trade_turn[k] != g.turn and g.expansion != 2:
				_trade_turn[k] = g.turn
				var give: int = -1
				var take: int = -1
				for r: int in 5:
					if g.hand[me][r] > 0 and give < 0:
						give = r
				for r: int in 5:
					if g.hand[me][r] == 0 and r != give and take < 0:
						take = r
				if give >= 0 and take >= 0:
					view._give = [0, 0, 0, 0, 0]
					view._take = [0, 0, 0, 0, 0]
					view._give[give] = 1
					view._take[take] = 1
					view._panel = &"trade"
					view._trade_rivals()
					_offers += 1
					await process_frame
					return
		_:
			pass
	if view._offer_open:
		return
	if view._trade_note.begins_with("Nessuno accetta") and view._panel == &"trade":
		_refused += 1
		view._panel = &""
		view._trade_note = ""
	elif view._panel == &"" and _trade_turn[k] == g.turn and view._trade_note == "Proposta inviata: aspetto le risposte.":
		_traded += 1
		view._trade_note = ""
	view.send(TableBot.next_command(g, me))
