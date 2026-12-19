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


func _initialize() -> void:
	for i: int in 2:
		var net := TableNet.new()
		var view := TableView.new()
		view.net = net
		# Il server accetta 60 messaggi al secondo per collegamento: la prova resta sotto.
		view.bot_delay = 0.03
		root.add_child(net)
		root.add_child(view)
		view.visible = true
		net.command_received.connect(view.receive)
		net.seat_left.connect(view.seat_left)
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
			if OS.get_cmdline_user_args().has("cavalieri"):
				_nets[0].set_options(10, false, 2)
			if OS.get_cmdline_user_args().has("esploratori"):
				_nets[0].set_options(10, false, 3)
			_nets[0].start_game()
	var done: int = 0
	for view: TableView in _views:
		if view.game == null or not view.online:
			continue
		if view.game.phase == TableGame.Phase.OVER:
			done += 1
		elif view.game.actor() == view.human and view.net_pending == 0 and Time.get_ticks_msec() - _last_send >= 30:
			_last_send = Time.get_ticks_msec()
			view.send(TableBot.next_command(view.game, view.human))
	if done == 2:
		var a: TableGame = _views[0].game
		var b: TableGame = _views[1].game
		var same: bool = a.digest() == b.digest() and a.record.size() == b.record.size()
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
