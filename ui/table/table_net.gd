class_name TableNet
extends Node
## Il collegamento con il server delle stanze (WebSocket: funziona anche nella build Web, senza thread).
## Non conosce le regole: crea o raggiunge una stanza, e scambia i comandi della partita nell'ordine deciso dal server.

signal room_changed
signal started(game_seed: int, names: PackedStringArray, seat: int, bots: Array, colors: Array, options: Dictionary)
signal command_received(cmd: Dictionary)
signal seat_left(seat: int)
signal failed(text: String)
signal chat_received(who: String, tone: int, text: String)

## L'indirizzo del server delle stanze. Si cambia con l'argomento "server=ws://..." o in user://opzioni.cfg (rete/server).
const DEFAULT_URL: String = "wss://big-katan-bang-stanze.onrender.com"

var code: String = ""
var players := PackedStringArray()
## Il colore scelto da ognuno in sala d'attesa (indice in TableView.PALETTE).
var colors: Array = []
var you: int = -1
var host: bool = false
var playing: bool = false
## Le regole scelte da chi guida la stanza: points, events, expansion.
var options: Dictionary = {}
## Il server è ancora quello vecchio (non conosce regole della stanza né chat): le regole le manda chi guida come
## primo comando della partita e la chat viaggia insieme ai comandi. Non entrano nel registro della partita.
var legacy: bool = false

var _wanted: Dictionary = {"points": 0, "events": false, "expansion": 0}
var _held: Array = []
var _names := PackedStringArray()
var _tones: Array = []
var _seat: int = -1
## Con il server vecchio: i posti lasciati mentre si aspettavano le regole (li giocherà un bot).
var _gone: Array[int] = []
var _ws: WebSocketPeer
var _outbox: Array[String] = []
var _was_open: bool = false


static func server_url() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("server="):
			return arg.trim_prefix("server=")
	if OS.has_feature("web"):
		# Nel browser: ...?server=wss://indirizzo nella barra degli indirizzi.
		var asked: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('server') || ''")
		if asked is String and str(asked).begins_with("ws"):
			return str(asked)
	var file := ConfigFile.new()
	if file.load("user://opzioni.cfg") == OK and file.has_section_key("rete", "server"):
		return str(file.get_value("rete", "server"))
	return DEFAULT_URL


func active() -> bool:
	return _ws != null


func create_room(player_name: String) -> void:
	_open()
	_send({"t": "create", "name": player_name})


func join_room(room_code: String, player_name: String) -> void:
	_open()
	_send({"t": "join", "code": room_code, "name": player_name})


func set_color(index: int) -> void:
	_send({"t": "color", "color": index})


func set_options(points: int, events: bool, expansion: int = 0) -> void:
	_wanted = {"points": points, "events": events, "expansion": expansion}
	_send({"t": "options", "points": points, "events": events, "expansion": expansion})
	if legacy:
		options = _wanted.duplicate()
		room_changed.emit()


func start_game() -> void:
	_send({"t": "start"})


## Finita la partita, chi guida riporta tutti nella sala d'attesa (rivincita con gli stessi amici).
func back_to_room() -> void:
	_send({"t": "lobby"})


func send_cmd(cmd: Dictionary) -> void:
	_send({"t": "cmd", "cmd": cmd})


func send_chat(text: String) -> void:
	if legacy and playing and _seat >= 0:
		_send({"t": "cmd", "cmd": {"p": _seat, "verb": "net_chat", "text": text.left(120)}})
	else:
		_send({"t": "chat", "text": text})


func leave() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	_outbox.clear()
	_was_open = false
	code = ""
	players = PackedStringArray()
	colors = []
	you = -1
	host = false
	playing = false
	legacy = false
	_held.clear()
	_gone.clear()
	_seat = -1
	_wanted = {"points": 0, "events": false, "expansion": 0}


func _open() -> void:
	if _ws != null:
		return
	_ws = WebSocketPeer.new()
	if _ws.connect_to_url(server_url()) != OK:
		_ws = null
		failed.emit("Non riesco a raggiungere il server delle stanze.")


func _send(message: Dictionary) -> void:
	if _ws != null:
		_outbox.append(JSON.stringify(message))


func _process(_delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var state: WebSocketPeer.State = _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_was_open = true
		for text: String in _outbox:
			_ws.send_text(text)
		_outbox.clear()
		while _ws != null and _ws.get_available_packet_count() > 0:
			var parsed: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
			if parsed is Dictionary:
				_receive(parsed)
	elif state == WebSocketPeer.STATE_CLOSED:
		var reached: bool = _was_open
		leave()
		failed.emit("Il collegamento si è chiuso." if reached else "Non riesco a raggiungere il server delle stanze.")


func _receive(message: Dictionary) -> void:
	match str(message.get("t", "")):
		"room":
			code = str(message.get("code", ""))
			players = PackedStringArray(message.get("players", []))
			colors = message.get("colors", [])
			you = int(message.get("you", -1))
			host = bool(message.get("host", false))
			playing = bool(message.get("playing", false))
			legacy = not message.has("options")
			options = _wanted.duplicate() if legacy else message.get("options", {})
			room_changed.emit()
		"start":
			# Un secondo «start» per la stessa partita (doppio tocco con il server vecchio) non la ricomincia.
			if playing and _held.is_empty() and _seat >= 0:
				return
			playing = true
			_gone.clear()
			host = bool(message.get("host", false))
			var bots: Array = message.get("bots", [])
			var tones: Array = message.get("colors", [])
			_names = PackedStringArray(message.get("names", []))
			_tones = tones
			_seat = int(message.get("seat", 0))
			if message.has("options"):
				started.emit(int(message.get("seed", 1)), _names, _seat, bots, tones, message.get("options", {}))
			else:
				# Server vecchio: la partita comincia quando arrivano le regole di chi guida la stanza.
				legacy = true
				_held = [int(message.get("seed", 1)), bots]
				if host:
					_send({"t": "cmd", "cmd": {"p": _seat, "verb": "net_rules", "points": int(_wanted["points"]),
						"events": bool(_wanted["events"]), "expansion": int(_wanted["expansion"])}})
		"cmd":
			var cmd: Variant = message.get("cmd")
			if cmd is Dictionary:
				_command(cmd)
		"chat":
			chat_received.emit(str(message.get("name", "")), int(message.get("color", 0)), str(message.get("text", "")))
		"left":
			host = bool(message.get("host", false))
			if not _held.is_empty():
				# Si aspettano ancora le regole: il posto lasciato lo terrà un bot, e se adesso guidi tu le mandi tu.
				_gone.append(int(message.get("seat", -1)))
				if host:
					_send({"t": "cmd", "cmd": {"p": _seat, "verb": "net_rules", "points": int(_wanted["points"]),
						"events": bool(_wanted["events"]), "expansion": int(_wanted["expansion"])}})
			else:
				seat_left.emit(int(message.get("seat", -1)))
		"notice":
			chat_received.emit("Server", 0, str(message.get("text", "")))
		"error":
			failed.emit(str(message.get("text", "Errore.")))


## I comandi che arrivano dal server: quelli di servizio (regole e chat con il server vecchio) si fermano qui.
func _command(cmd: Dictionary) -> void:
	var verb: String = str(cmd.get("verb", ""))
	if verb == "net_rules":
		if not _held.is_empty():
			var asked: int = int(cmd.get("points", 0))
			var rules: Dictionary = {"points": 0 if asked <= 0 else clampi(asked, 5, 20), "events": bool(cmd.get("events", false)),
				"expansion": clampi(int(cmd.get("expansion", 0)), 0, 3)}
			options = rules
			var held: Array = _held
			_held = []
			var bots: Array = (held[1] as Array).duplicate()
			for gone: int in _gone:
				if gone >= 0 and gone < bots.size():
					bots[gone] = true
			_gone.clear()
			started.emit(int(held[0]), _names, _seat, bots, _tones, rules)
	elif verb == "net_chat":
		var p: int = int(cmd.get("p", -1))
		if p >= 0 and p < _names.size():
			chat_received.emit(_names[p], int(_tones[p]) if p < _tones.size() else 0, str(cmd.get("text", "")).left(120))
	elif _held.is_empty():
		command_received.emit(cmd)
