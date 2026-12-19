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
	_send({"t": "options", "points": points, "events": events, "expansion": expansion})


func start_game() -> void:
	_send({"t": "start"})


func send_cmd(cmd: Dictionary) -> void:
	_send({"t": "cmd", "cmd": cmd})


func send_chat(text: String) -> void:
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
			options = message.get("options", {})
			room_changed.emit()
		"start":
			playing = true
			host = bool(message.get("host", false))
			var bots: Array = message.get("bots", [])
			var tones: Array = message.get("colors", [])
			started.emit(int(message.get("seed", 1)), PackedStringArray(message.get("names", [])), int(message.get("seat", 0)), bots, tones, message.get("options", {}))
		"cmd":
			var cmd: Variant = message.get("cmd")
			if cmd is Dictionary:
				command_received.emit(cmd)
		"chat":
			chat_received.emit(str(message.get("name", "")), int(message.get("color", 0)), str(message.get("text", "")))
		"left":
			host = bool(message.get("host", false))
			seat_left.emit(int(message.get("seat", -1)))
		"error":
			failed.emit(str(message.get("text", "Errore.")))
