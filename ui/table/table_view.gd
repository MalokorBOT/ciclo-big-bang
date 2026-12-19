class_name TableView
extends Control
## Lo schermo del gioco da tavolo sul pianeta: plancia, risorse, rivali e pulsanti, tutto disegnato qui.
## Solo grafica e comandi: legge TableGame e gioca con game.command(). I rivali li muove TableBot, un passo alla volta.
## I pulsanti sono rettangoli registrati mentre si disegna (_hits): un tocco cerca dall'ultimo al primo.

signal menu_requested

## I sei colori tra cui scegliere in sala d'attesa: Ambra, Cremisi, Ciano, Viola, Smeraldo, Titanio.
const PALETTE: Array[Color] = [Color("ffd98a"), Color("ff7b6b"), Color("6bc5ff"), Color("c58bff"), Color("5fe0a0"), Color("c9d2e0")]
const PALETTE_NAMES: Array[String] = ["Ambra", "Cremisi", "Ciano", "Viola", "Smeraldo", "Titanio"]
const RES_COLORS: Array[Color] = [Color("5fd08a"), Color("e9e2b8"), Color("ffc94d"), Color("e08a5c"), Color("a9bde0")]
const TERRAIN_COLORS: Array[Color] = [Color("1c5236"), Color("5d6a33"), Color("7d611c"), Color("6f3a27"), Color("46516b"), Color("26262e")]
const INK: Color = Color("e9edf7")
const DIM: Color = Color("93a0bd")
const GOLD: Color = Color("ffd98a")
const GREEN: Color = Color(0.4, 1.0, 0.72)
const RED: Color = Color("ff6b6b")
const BACK: Color = Color("070a14")
const BOX: Color = Color("141a2e")
const CYAN: Color = Color("5ad6ff")
const GLASS: Color = Color(0.06, 0.1, 0.18, 0.82)
const HELP: Array[String] = [
	"Vince chi arriva per primo a 10 punti.",
	"Avamposto 1 punto, città 2 punti.",
	"Sentiero più lungo (almeno 5 lati): 2 punti.",
	"Guardia più grande (almeno 3 Guardiani): 2 punti.",
	"Ogni Scoperta: 1 punto.",
	"A ogni tiro, le caselle con quel numero danno una risorsa per avamposto vicino, due per città.",
	"Con il 7 non produce nessuno: chi ha più di 7 risorse ne scarta metà e il Razziatore blocca una casella.",
	"Gli avamposti stanno ad almeno due lati uno dall'altro.",
]

var game: TableGame
## Il posto della persona (-1 = giocano solo i bot, per le prove).
var human: int = 0
var bot_delay: float = 0.5
## Lo stile delle caselle: 1 = pianeti dipinti (predefinito), 0 = terreni sul pianeta. Si sceglie nelle opzioni.
static var tile_style: int = 1
const PLANETS: Array[Texture2D] = [preload("res://assets/table/planet0.png"), preload("res://assets/table/planet1.png"), preload("res://assets/table/planet2.png"),
	preload("res://assets/table/planet3.png"), preload("res://assets/table/planet4.png"), preload("res://assets/table/planet5.png")]
const ART_OUTPOST: Texture2D = preload("res://assets/table/outpost.png")
const ART_CITY: Texture2D = preload("res://assets/table/city.png")
const ART_RAIDER: Texture2D = preload("res://assets/table/raider.png")
## Il colore di ogni posto.
var colors: Array[Color] = [PALETTE[0], PALETTE[1], PALETTE[2], PALETTE[3]]
## Partita in rete: i comandi passano dal server e si applicano quando tornano, uguali per tutti.
## `bot_seats` dice quali posti gioca un bot; li muove solo chi guida la stanza (`net.host`).
var net: TableNet
var online: bool = false
var bot_seats: Array = []
## Comandi miei spediti e non ancora tornati dal server.
var net_pending: int = 0
var _offer_left: Array[int] = []
var _offer_hand := PackedInt32Array()

var _font: Font
var _bold: Font
var _time: float = 0.0
var _wait: float = 0.0
var _side: float = 30.0
var _origin := Vector2.ZERO
var _mode: StringName = &""
var _note: String = ""
var _hits: Array[Dictionary] = []
var _res_pos: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _chip_pos: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _fly: Array[Dictionary] = []
var _seen_roll: int = 0
var _roll_time: float = -10.0
var _raid_hex: int = -1
var _picks: Array[int] = []
var _pick_kind: int = -1
var _discard: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var _panel: StringName = &""
var _give: Array = [0, 0, 0, 0, 0]
var _take: Array = [0, 0, 0, 0, 0]
var _trade_note: String = ""
var _text_top: float = 0.0
## Il pianeta sotto la plancia (shader), e gli effetti in corso: costruzioni appena nate, Razziatore che arriva.
var _ground: ColorRect
var _pops: Array[Dictionary] = []
var _seen_levels := PackedInt32Array()
var _seen_edges := PackedInt32Array()
var _seen_raider: int = -1
var _shown_board: TableBoard
var _shown_early: bool = false
## Quando è nato ogni sentiero e ogni costruzione (per farli comparire con un movimento).
var _born_edge: Dictionary[int, float] = {}
var _born_vertex: Dictionary[int, float] = {}
## Quando è cominciata la partita: per qualche secondo si vede il Big Bang.
var _bang_time: float = -10.0
const BANG_SECS: float = 2.6


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var saved := ConfigFile.new()
	if saved.load("user://opzioni.cfg") == OK:
		tile_style = int(saved.get_value("grafica", "caselle2", 1))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = get_theme_default_font()
	_bold = _font
	var look: Theme = UiTheme.make()
	if look.default_font != null:
		_font = look.default_font
		_bold = _font
	if look.has_font(&"font", UiTheme.TITLE):
		_bold = look.get_font(&"font", UiTheme.TITLE)
	_ground = ColorRect.new()
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.show_behind_parent = true
	var material_ground := ShaderMaterial.new()
	material_ground.shader = load("res://shaders/table_board.gdshader") as Shader
	_ground.material = material_ground
	add_child(_ground)


## Partita in rete: stesso seme e stessi nomi per tutti, ognuno al suo posto.
func start_online(game_seed: int, names: PackedStringArray, seat: int, bots: Array, tones: Array = []) -> void:
	start(game_seed, names, seat)
	for p: int in mini(tones.size(), colors.size()):
		colors[p] = PALETTE[clampi(int(tones[p]), 0, PALETTE.size() - 1)]
	online = true
	bot_seats = bots.duplicate()


## Il collegamento è caduto: la partita continua qui, con i bot al posto degli altri.
func go_offline(why: String) -> void:
	if not online:
		return
	online = false
	net_pending = 0
	_offer_left.clear()
	_note = why + " Continui contro i bot."


func seat_left(seat: int) -> void:
	if online and seat >= 0 and seat < bot_seats.size():
		bot_seats[seat] = true
		net_pending = 0


## Un comando arrivato dal server: si applica qui come su ogni altro dispositivo.
func receive(cmd: Dictionary) -> void:
	if not online or game == null:
		return
	var clean: Dictionary = _ints(cmd)
	var p: int = int(clean.get("p", -1))
	var mine: bool = p == human or (_is_bot(p) and net.host)
	if mine:
		net_pending = maxi(net_pending - 1, 0)
	var why: String = game.command(clean)
	if why != "":
		if p == human:
			_note = why
		elif _is_bot(p) and net.host and game.phase == TableGame.Phase.MAIN and game.offer.is_empty():
			_net_send({"p": p, "verb": "end"})
	elif p == human:
		_note = ""
		_mode = &""
	_after_command()
	# La mia proposta gira il tavolo: dopo un no passa al prossimo.
	if not _offer_left.is_empty() and game.offer.is_empty() and str(clean.get("verb", "")) == "answer":
		if game.hand[human] != _offer_hand:
			_offer_left.clear()
			_panel = &""
		else:
			_offer_next()


func _is_bot(p: int) -> bool:
	return p >= 0 and p < bot_seats.size() and bool(bot_seats[p])


func _net_send(cmd: Dictionary) -> void:
	net_pending += 1
	net.send_cmd(cmd)


## Il JSON riporta i numeri interi come decimali: qui tornano interi.
func _ints(value: Variant) -> Variant:
	if value is float and float(value) == floorf(float(value)):
		return int(value)
	if value is Array:
		var list: Array = []
		for item: Variant in (value as Array):
			list.append(_ints(item))
		return list
	if value is Dictionary:
		var out: Dictionary = {}
		for key: Variant in (value as Dictionary):
			out[key] = _ints((value as Dictionary)[key])
		return out
	return value


func start(game_seed: int, names: PackedStringArray = PackedStringArray(["Tu", "Vael", "Orin", "Sita"]), seat: int = 0) -> void:
	game = TableGame.new(game_seed, names)
	human = seat
	colors = [PALETTE[0], PALETTE[1], PALETTE[2], PALETTE[3]]
	_born_edge.clear()
	_born_vertex.clear()
	_bang_time = _time
	online = false
	net_pending = 0
	_offer_left.clear()
	_mode = &""
	_note = ""
	_panel = &""
	_fly.clear()
	_seen_roll = 0
	_roll_time = -10.0
	_raid_hex = -1
	_picks.clear()
	_discard.fill(0)
	_wait = 0.0
	_pops.clear()
	_seen_levels = game.vertex_level.duplicate()
	_seen_edges = game.edge_owner.duplicate()
	_seen_raider = game.raider_hex
	_shown_board = null
	_sync_board()


## Finché il sistema non è scelto il pianeta è vuoto; poi compaiono le sue caselle e lo spazio prende il colore del bioma.
func _sync_board() -> void:
	var early: bool = game.phase <= TableGame.Phase.SYSTEM
	if game.board == _shown_board and early == _shown_early:
		return
	_shown_board = game.board
	_shown_early = early
	var cells := PackedInt32Array()
	cells.resize(25)
	cells.fill(-1)
	if not early:
		for h: int in game.board.hexes.size():
			cells[_cell(h)] = game.board.terrain[h]
	var ground: ShaderMaterial = _ground.material as ShaderMaterial
	ground.set_shader_parameter(&"grid", cells)
	var glow: Color = TableSystem.GLOWS[int(game.offers[game.system]["biome"])] if game.system >= 0 else Color(0.25, 0.55, 1.0)
	ground.set_shader_parameter(&"glow", Vector3(glow.r, glow.g, glow.b))
	_seen_raider = game.raider_hex


func _cell(hex: int) -> int:
	var at: Vector2i = game.board.hexes[hex]
	return (at.x + 2) + (at.y + 2) * 5


## Che cosa deve fare adesso la persona.
func need() -> StringName:
	if game == null or game.phase == TableGame.Phase.OVER:
		return &"over"
	if game.actor() != human or (online and net_pending > 0):
		return &"wait"
	if not game.offer.is_empty():
		return &"answer"
	match game.phase:
		TableGame.Phase.ORDER:
			return &"start_roll"
		TableGame.Phase.SYSTEM:
			return &"system"
		TableGame.Phase.SPOT:
			return &"spot"
		TableGame.Phase.TRAIL:
			return &"first_trail"
		TableGame.Phase.ROLL:
			return &"trail" if game.free_trails > 0 else (&"pick" if _mode == &"pick" else &"roll")
		TableGame.Phase.DISCARD:
			return &"discard"
		TableGame.Phase.RAIDER:
			return &"victim" if _raid_hex >= 0 else &"raider"
	if game.free_trails > 0:
		return &"trail"
	return _mode


# ---------------- Azioni (usate anche dalle prove) ----------------

func send(cmd: Dictionary) -> String:
	if online:
		_net_send(cmd)
		return ""
	var why: String = game.command(cmd)
	_note = why
	if why == "":
		_mode = &""
		_after_command()
	return why


func tap_vertex(v: int) -> void:
	match need():
		&"spot":
			send({"p": human, "verb": "spot", "at": v})
		&"outpost":
			send({"p": human, "verb": "build_outpost", "at": v})
		&"city":
			send({"p": human, "verb": "build_city", "at": v})


func tap_edge(e: int) -> void:
	match need():
		&"first_trail":
			send({"p": human, "verb": "trail", "at": e})
		&"trail":
			send({"p": human, "verb": "build_trail", "at": e})


func tap_hex(h: int) -> void:
	if need() != &"raider" or h == game.raider_hex:
		return
	var victims: PackedInt32Array = game.raider_victims(h, human)
	if victims.size() <= 1:
		send({"p": human, "verb": "raider", "at": h, "victim": victims[0] if victims.size() == 1 else -1})
	else:
		_raid_hex = h


func tap_player(p: int) -> void:
	if need() == &"victim" and game.raider_victims(_raid_hex, human).has(p):
		var hex: int = _raid_hex
		_raid_hex = -1
		send({"p": human, "verb": "raider", "at": hex, "victim": p})


func tap_resource(r: int) -> void:
	match need():
		&"discard":
			if _discard[r] < game.hand[human][r]:
				_discard[r] += 1
			var total: int = 0
			for n: int in _discard:
				total += n
			if total >= game.discard_need[human]:
				var cards: Array = Array(_discard)
				_discard.fill(0)
				send({"p": human, "verb": "discard", "cards": cards})
		&"pick":
			_picks.append(r)
			if _pick_kind == TableGame.Dev.MONOPOLY:
				send({"p": human, "verb": "dev", "kind": _pick_kind, "a": r})
				_picks.clear()
			elif _picks.size() == 2:
				send({"p": human, "verb": "dev", "kind": _pick_kind, "a": _picks[0], "b": _picks[1]})
				_picks.clear()


func arm(mode: StringName) -> void:
	_note = ""
	_mode = &"" if _mode == mode else mode


func play_dev(kind: int) -> void:
	_panel = &""
	if kind == TableGame.Dev.PLENTY or kind == TableGame.Dev.MONOPOLY:
		_pick_kind = kind
		_picks.clear()
		_mode = &"pick"
	else:
		send({"p": human, "verb": "dev", "kind": kind})


# ---------------- Tempo ----------------

func _process(delta: float) -> void:
	if not visible or game == null:
		return
	_time += delta
	_layout()
	_sync_board()
	if _time - _bang_time < BANG_SECS and bot_delay >= 0.2:
		queue_redraw()
		return
	var ground: ShaderMaterial = _ground.material as ShaderMaterial
	ground.set_shader_parameter(&"style", 2 if tile_style == 1 else 0)
	ground.set_shader_parameter(&"rect_size", size)
	ground.set_shader_parameter(&"origin", _origin)
	ground.set_shader_parameter(&"side", _side)
	ground.set_shader_parameter(&"raider", _cell(game.raider_hex) if game.raider_hex >= 0 else -1)
	if online:
		# In rete i bot li muove solo chi guida la stanza, un comando alla volta.
		var who: int = game.actor()
		if game.phase != TableGame.Phase.OVER and _is_bot(who) and net.host and net_pending == 0:
			_wait += delta
			if _wait >= bot_delay:
				_wait = 0.0
				_net_send(TableBot.next_command(game, who))
		else:
			_wait = 0.0
	elif game.phase != TableGame.Phase.OVER and game.actor() != human:
		_wait += delta
		if _wait >= bot_delay:
			_wait = 0.0
			var p: int = game.actor()
			var why: String = game.command(TableBot.next_command(game, p))
			if why != "" and game.phase == TableGame.Phase.MAIN:
				game.command({"p": p, "verb": "end"})
			_after_command()
	else:
		_wait = 0.0
	for k: int in range(_fly.size() - 1, -1, -1):
		if _time - float(_fly[k]["t0"]) > 0.9:
			_fly.remove_at(k)
	for k: int in range(_pops.size() - 1, -1, -1):
		if _time - float(_pops[k]["t0"]) > 0.7:
			_pops.remove_at(k)
	queue_redraw()


func _after_command() -> void:
	# Che cosa è appena comparso sulla plancia: lì parte un effetto.
	var b: TableBoard = game.board
	for v: int in b.vertex_pos.size():
		if game.vertex_level[v] != _seen_levels[v]:
			_pops.append({"at": b.vertex_pos[v], "t0": _time, "color": colors[game.vertex_owner[v]], "big": game.vertex_level[v] == 2})
			_born_vertex[v] = _time
	for e: int in b.edge_a.size():
		if game.edge_owner[e] != _seen_edges[e]:
			_pops.append({"at": b.edge_mid(e), "t0": _time, "color": colors[game.edge_owner[e]], "big": false})
			_born_edge[e] = _time
	if game.raider_hex != _seen_raider:
		_pops.append({"at": b.hex_center(game.raider_hex), "t0": _time, "color": RED, "big": true})
	_seen_levels = game.vertex_level.duplicate()
	_seen_edges = game.edge_owner.duplicate()
	_seen_raider = game.raider_hex
	if game.roll_serial == _seen_roll:
		return
	_seen_roll = game.roll_serial
	_roll_time = _time
	for gain: Vector4i in game.last_gains:
		var to: Vector2 = _res_pos[gain.z] if gain.y == human else _chip_pos[gain.y]
		_fly.append({"from": _point(game.board.hex_center(gain.x)), "to": to, "res": gain.z, "t0": _time + 0.25})


func _layout() -> void:
	_text_top = size.y - 182.0
	var area := Rect2(8.0, 170.0, size.x - 16.0, _text_top - 176.0)
	_side = minf(area.size.x / 9.9, area.size.y / 9.3)
	_origin = area.get_center()


func _point(unit: Vector2) -> Vector2:
	return _origin + unit * _side


# ---------------- Tocchi ----------------

func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or game == null:
		return
	accept_event()
	for k: int in range(_hits.size() - 1, -1, -1):
		var rect: Rect2 = _hits[k]["rect"]
		if rect.has_point(click.position):
			var action: Callable = _hits[k]["action"]
			action.call()
			return
	var b: TableBoard = game.board
	var best_v: int = -1
	var best_e: int = -1
	var dv: float = _side * 0.5
	var de: float = _side * 0.5
	for v: int in b.vertex_pos.size():
		var d: float = click.position.distance_to(_point(b.vertex_pos[v]))
		if d < dv:
			dv = d
			best_v = v
	for e: int in b.edge_a.size():
		var d2: float = click.position.distance_to(_point(b.edge_mid(e)))
		if d2 < de:
			de = d2
			best_e = e
	match need():
		&"spot", &"outpost", &"city":
			if best_v >= 0:
				tap_vertex(best_v)
		&"first_trail", &"trail":
			if best_e >= 0:
				tap_edge(best_e)
		&"raider":
			var hex: Vector2i = HexGrid.from_point(click.position - _origin, _side)
			var h: int = b.hexes.find(hex)
			if h >= 0:
				tap_hex(h)


# ---------------- Disegno ----------------

func _say(pos: Vector2, text: String, font_size: int, color: Color, bold: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(_bold if bold else _font, pos, text, align, width, font_size, color)


func _box(rect: Rect2, fill: Color, border: Color = Color(0, 0, 0, 0), radius: int = 8) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(2)
	draw_style_box(style, rect)


func _hit(rect: Rect2, action: Callable) -> void:
	_hits.append({"rect": rect, "action": action})


## Un pulsante disegnato: titolo, eventuale costo in risorse, e il suo rettangolo da toccare.
func _button(rect: Rect2, title: String, enabled: bool, action: Callable, primary: bool = false, cost: Array[int] = [], lit: bool = false, icon: StringName = &"") -> void:
	var live: bool = enabled or lit
	var gold: bool = primary and enabled
	var edge: Color = GOLD if gold else (CYAN if lit else Color(0.45, 0.68, 0.95, 0.42 if enabled else 0.16))
	var fill: Color = Color(0.22, 0.16, 0.04, 0.9) if gold else (Color(0.07, 0.24, 0.34, 0.9) if lit else Color(0.07, 0.11, 0.19, 0.86 if enabled else 0.6))
	_glass(rect, fill, edge, gold or lit, int(minf(13.0, rect.size.y * 0.5)))
	var ink: Color = GOLD if gold else (INK if live else Color("5a6480"))
	var has_cost: bool = not cost.is_empty()
	var label: String = title.to_upper()
	if icon != &"":
		_draw_icon(Vector2(rect.get_center().x, rect.position.y + 14.0), icon, CYAN if lit else ink)
		_say(Vector2(rect.position.x, rect.position.y + 35.0), label, 11, ink, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	else:
		_say(Vector2(rect.position.x, rect.get_center().y + (-2.0 if has_cost else 5.0)), label, 15 if rect.size.y > 80.0 else 13, ink, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	if has_cost:
		var parts: Array[Vector2i] = []
		for r: int in cost.size():
			if cost[r] > 0:
				parts.append(Vector2i(r, cost[r]))
		var step: float = 22.0
		var x: float = rect.get_center().x - step * (parts.size() - 1) * 0.5
		for part: Vector2i in parts:
			var lacking: bool = game.hand[maxi(human, 0)][part.x] < part.y
			draw_res(Vector2(x - 4.0, rect.end.y - 10.0), part.x, 4.5, RES_COLORS[part.x] if enabled or not lacking else Color(RES_COLORS[part.x], 0.35))
			_say(Vector2(x + 3.0, rect.end.y - 6.0), str(part.y), 10, RED if lacking else ink)
			x += step
	if not live and (has_cost or icon != &""):
		# Un lucchetto: non te lo puoi permettere, o non è il momento.
		var at: Vector2 = Vector2(rect.end.x - 12.0, rect.position.y + 12.0)
		draw_arc(at + Vector2(0, -2.0), 3.0, PI, TAU, 8, Color("5a6480"), 1.5, true)
		draw_rect(Rect2(at + Vector2(-4.0, -2.0), Vector2(8.0, 6.0)), Color("5a6480"))
	if live:
		_hit(rect, action)


## Un pannello di vetro: fondo scuro traslucido, bordo sottile luminoso e, se serve, le staffe agli angoli.
func _glass(rect: Rect2, fill: Color, edge: Color, brackets: bool = false, radius: int = 7) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(1)
	style.anti_aliasing = true
	draw_style_box(style, rect)
	draw_line(rect.position + Vector2(radius, 1.5), Vector2(rect.end.x - radius, rect.position.y + 1.5), Color(1, 1, 1, 0.07), 1.0)
	if brackets:
		var k: float = 7.0
		var out: Rect2 = rect.grow(3.0)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var c: Vector2 = out.position + out.size * corner
			var dx: float = k if corner.x == 0.0 else -k
			var dy: float = k if corner.y == 0.0 else -k
			draw_polyline(PackedVector2Array([c + Vector2(dx, 0), c, c + Vector2(0, dy)]), edge, 1.5, true)


## Le figurine dei pulsanti: sentiero, avamposto, città, carta.
func _draw_icon(c: Vector2, kind: StringName, color: Color) -> void:
	match kind:
		&"trail":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 3), c + Vector2(7, -6), c + Vector2(11, -2), c + Vector2(-7, 7)]), color)
		&"outpost":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 7), c + Vector2(-7, -1), c + Vector2(0, -7), c + Vector2(7, -1), c + Vector2(7, 7)]), color)
		&"city":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 7), c + Vector2(-10, 0), c + Vector2(-2, 0), c + Vector2(-2, -4), c + Vector2(4, -8), c + Vector2(10, -4), c + Vector2(10, 7)]), color)
		&"card":
			draw_set_transform(c + Vector2(-3, 0), -0.25)
			draw_rect(Rect2(-5, -7, 10, 14), Color(color, 0.55))
			draw_set_transform(c + Vector2(3, 0), 0.2)
			draw_rect(Rect2(-5, -7, 10, 14), color)
			draw_set_transform(Vector2.ZERO)


## La forma di ogni risorsa: foglia, filo, chicco, mattone, lingotto.
func draw_res(c: Vector2, r: int, k: float, color: Color) -> void:
	match r:
		0:
			draw_circle(c, k, color)
		1:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k * 1.2), c + Vector2(k * 1.2, 0), c + Vector2(0, k * 1.2), c + Vector2(-k * 1.2, 0)]), color)
		2:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k * 1.2), c + Vector2(k * 1.1, k), c + Vector2(-k * 1.1, k)]), color)
		3:
			draw_rect(Rect2(c - Vector2(k * 1.2, k * 0.75), Vector2(k * 2.4, k * 1.5)), color)
		_:
			var pts := PackedVector2Array()
			for i: int in 6:
				pts.append(c + Vector2.from_angle(TAU * i / 6.0) * k * 1.15)
			draw_colored_polygon(pts, color)


func _draw() -> void:
	_hits.clear()
	if game == null:
		return
	var pulse: float = 0.5 + 0.5 * sin(_time * 5.0)
	var what: StringName = need()
	_draw_top(what, pulse)
	_draw_board(what, pulse)
	_draw_flights()
	_draw_message(what)
	_draw_buttons(what)
	if _panel == &"trade":
		_draw_trade()
	elif _panel == &"cards":
		_draw_cards()
	elif _panel == &"help":
		_draw_help()
	if what == &"over":
		_draw_over()
	if _time - _bang_time < BANG_SECS:
		_draw_bang((_time - _bang_time) / BANG_SECS)


func _draw_top(what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var setup: bool = g.phase == TableGame.Phase.SPOT or g.phase == TableGame.Phase.TRAIL
	var title: String = "CHI COMINCIA?" if g.phase == TableGame.Phase.ORDER else "SISTEMA SOLARE" if g.phase == TableGame.Phase.SYSTEM else ("FONDAZIONE" if setup else "TURNO %d" % g.turn)
	_say(Vector2(14, 32), title, 22, INK, true)
	var who: int = g.actor()
	var mine: bool = who == human
	var dot: Vector2 = Vector2(24.0 + _bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, 24.0)
	draw_circle(dot, 5.0 + 1.5 * pulse, Color(CYAN, 0.25))
	draw_circle(dot, 3.0, CYAN if mine else colors[who])
	_say(Vector2(14, 51), "Tocca a te" if mine else "Gioca %s" % g.names[who], 13, CYAN if mine else colors[who])
	# La scala a cui si gioca: ORIGIN finché il sistema non è scelto, poi SYS (le espansioni ne aggiungeranno altre).
	var scale_tag: String = "ORIGIN" if g.phase <= TableGame.Phase.SYSTEM else "SYS"
	var tag := Rect2(dot.x + 14.0, 13.0, 30.0 + scale_tag.length() * 7.0, 22.0)
	_glass(tag, Color(0.2, 0.16, 0.05, 0.85), Color(GOLD, 0.6), false, 11)
	draw_arc(tag.position + Vector2(13, 11), 5.0, 0.0, TAU, 16, GOLD, 1.2, true)
	draw_circle(tag.position + Vector2(13, 11), 2.0, GOLD)
	_say(tag.position + Vector2(23, 15), scale_tag, 10, GOLD, true)
	_button(Rect2(size.x - 80.0, 10.0, 68.0, 34.0), "Menu", true, func() -> void: menu_requested.emit(), false, [], true)
	_button(Rect2(size.x - 126.0, 10.0, 36.0, 34.0), "?", true, func() -> void: _panel = &"" if _panel == &"help" else &"help", false, [], true)
	draw_line(Vector2(0, 58.5), Vector2(size.x, 58.5), Color(CYAN, 0.14), 1.0)
	# I quattro giocatori: punti, risorse in mano, primati; sotto, la riga del loro colore.
	var chip_w: float = (size.x - 16.0 - 18.0) / 4.0
	for p: int in g.players:
		var rect := Rect2(8.0 + p * (chip_w + 6.0), 64.0, chip_w, 46.0)
		_chip_pos[p] = rect.get_center()
		var target: bool = what == &"victim" and g.raider_victims(_raid_hex, human).has(p)
		var turn: bool = p == who
		_glass(rect, Color(0.07, 0.2, 0.3, 0.88) if turn else GLASS, Color(GREEN, 0.5 + 0.5 * pulse) if target else (Color(CYAN, 0.95) if turn else Color(0.45, 0.68, 0.95, 0.28)), false, 14)
		draw_circle(rect.position + Vector2(12, 14), 4.0, colors[p])
		_say(rect.position + Vector2(21, 18), g.names[p].substr(0, 7).to_upper(), 12, colors[p], true)
		_say(rect.position + Vector2(0, 23), str(g.points(p) if p == human else g.public_points(p)), 21, INK, true, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 8.0)
		var marks: String = "%d ris." % g.hand_total(p)
		if g.phase == TableGame.Phase.ORDER:
			marks = "tiro: %s" % (str(g.start_roll[p]) if g.start_roll[p] > 0 else ("—" if g.contenders.has(p) else "fuori"))
		if g.route_holder == p:
			marks += " · S"
		if g.guard_holder == p:
			marks += " · G"
		_say(rect.position + Vector2(8, 35), marks, 10, DIM)
		draw_rect(Rect2(rect.get_center().x - 16.0, rect.end.y - 3.0, 32.0, 3.0), colors[p])
		if target:
			_hit(rect, tap_player.bind(p))
	# Le risorse della persona: ogni riquadro ha il bordo del suo colore.
	var me: int = maxi(human, 0)
	var cell: float = (size.x - 16.0 - 96.0 + 4.0) / 5.0
	for r: int in TableBoard.RES_COUNT:
		var rect2 := Rect2(8.0 + r * cell, 116.0, cell - 4.0, 48.0)
		_res_pos[r] = rect2.position + Vector2(14.0, 20.0)
		var active: bool = what == &"discard" or what == &"pick"
		var count: int = g.hand[me][r] - (_discard[r] if what == &"discard" else 0)
		var tone: Color = RES_COLORS[r]
		var has: bool = count > 0
		_glass(rect2, Color(tone.r * 0.16, tone.g * 0.16, tone.b * 0.16 + 0.03, 0.88), Color(GREEN, 0.4 + 0.6 * pulse) if active else Color(tone, 0.75 if has else 0.25))
		draw_res(_res_pos[r], r, 8.5, tone if has else Color(tone, 0.4))
		draw_res(_res_pos[r] + Vector2(-2.0, -2.5), r, 3.5, Color(1, 1, 1, 0.35 if has else 0.12))
		_say(rect2.position + Vector2(27, 27), str(count), 20, INK if has else Color(DIM, 0.6), true)
		_say(rect2.position + Vector2(0, 42), TableBoard.RES_NAMES[r], 8, DIM if has else Color(DIM, 0.55), false, HORIZONTAL_ALIGNMENT_CENTER, rect2.size.x)
		if active:
			_hit(rect2, tap_resource.bind(r))


func _draw_board(what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var b: TableBoard = g.board
	var rolled: int = g.dice.x + g.dice.y
	var fresh_roll: bool = _time - _roll_time < 1.6
	if g.phase <= TableGame.Phase.SYSTEM:
		_draw_dice()
		if g.phase == TableGame.Phase.SYSTEM:
			_draw_systems(what, pulse)
		return
	# Gli approdi (mare e terreni li disegna lo shader sotto).
	for i: int in b.harbor_edge.size():
		var e: int = b.harbor_edge[i]
		var mid: Vector2 = b.edge_mid(e)
		var at: Vector2 = _point(mid + mid.normalized() * 0.72)
		draw_line(at, _point(b.vertex_pos[b.edge_a[e]]), Color(DIM, 0.5), 1.5, true)
		draw_line(at, _point(b.vertex_pos[b.edge_b[e]]), Color(DIM, 0.5), 1.5, true)
		draw_circle(at, _side * 0.3, Color("1a2748"))
		var kind: int = b.harbor_kind[i]
		if kind == TableBoard.ANY:
			_say(at + Vector2(-_side * 0.3, 4.0), "3:1", 10, INK, false, HORIZONTAL_ALIGNMENT_CENTER, _side * 0.6)
		else:
			draw_res(at + Vector2(-4.0, 0.0), kind, 4.0, RES_COLORS[kind])
			_say(at + Vector2(2.0, 4.0), "2", 10, INK)
	# Le caselle.
	for h: int in b.hexes.size():
		var center: Vector2 = _point(b.hex_center(h))
		var corners: PackedVector2Array = HexGrid.corners(center, _side * 0.97)
		var t: int = b.terrain[h]
		var hot: bool = fresh_roll and b.token[h] == rolled and h != g.raider_hex
		if tile_style == 1:
			# Il pianeta della casella: gira piano su se stesso; quello del Razziatore si spegne.
			var art: Texture2D = PLANETS[t]
			var wide: float = _side * 1.5
			var planet_size := Vector2(wide, wide * art.get_height() / art.get_width())
			draw_circle(center, wide * 0.56, Color(0.35, 0.75, 1.0, 0.07))
			draw_set_transform(center + Vector2(0, sin(_time * 0.8 + h) * 1.2), sin(_time * 0.25 + h * 1.7) * 0.05)
			draw_texture_rect(art, Rect2(-planet_size * 0.5, planet_size), false, Color(0.45, 0.4, 0.45) if h == g.raider_hex else Color.WHITE)
			draw_set_transform(Vector2.ZERO)
		if hot:
			draw_colored_polygon(corners, Color(1.0, 1.0, 0.85, 0.12 + 0.2 * pulse))
		corners.append(corners[0])
		draw_polyline(corners, Color(GREEN, 0.5 + 0.4 * pulse) if what == &"raider" and h != g.raider_hex else Color(0, 0, 0, 0.0 if tile_style == 1 else 0.45), 2.0, true)
		if t != TableBoard.Terrain.WASTE:
			draw_res(center + Vector2(0, -_side * 0.48), t, _side * 0.13, Color(RES_COLORS[t], 0.85))
			var n: int = b.token[h]
			var strong: bool = n == 6 or n == 8
			draw_circle(center + Vector2(0, _side * 0.14), _side * 0.36, Color(0, 0, 0, 0.35))
			draw_circle(center + Vector2(0, _side * 0.12), _side * 0.34, Color(0.05, 0.06, 0.12, 0.92))
			draw_arc(center + Vector2(0, _side * 0.12), _side * 0.34, 0.0, TAU, 24, Color(GOLD, 0.9 if hot else 0.35), 1.5, true)
			_say(center + Vector2(-_side, _side * 0.22), str(n), 17 if strong else 15, RED if strong else INK, true, HORIZONTAL_ALIGNMENT_CENTER, _side * 2.0)
			var dots: int = TableBoard.pips(n)
			for d: int in dots:
				draw_circle(center + Vector2((d - (dots - 1) * 0.5) * 4.0, _side * 0.34), 1.3, RED if strong else DIM)
		if h == g.raider_hex:
			var beat: float = fposmod(_time * 0.7, 1.0)
			draw_arc(center, _side * (0.5 + 0.4 * beat), 0.0, TAU, 28, Color(1.0, 0.2, 0.25, 0.7 * (1.0 - beat)), 2.5, true)
			# La nave del Razziatore resta sospesa sopra la casella.
			var ship := Vector2(_side * 1.05, _side * 1.05 * ART_RAIDER.get_height() / ART_RAIDER.get_width())
			var hover: Vector2 = center + Vector2(_side * 0.36, -_side * 0.34 + sin(_time * 2.0) * 2.0)
			draw_circle(center + Vector2(_side * 0.36, _side * 0.1), _side * 0.3, Color(0.6, 0.0, 0.05, 0.25))
			draw_texture_rect(ART_RAIDER, Rect2(hover - ship * 0.5, ship), false)
	# I sentieri.
	for e: int in b.edge_a.size():
		var a: Vector2 = _point(b.vertex_pos[b.edge_a[e]])
		var c: Vector2 = _point(b.vertex_pos[b.edge_b[e]])
		if g.edge_owner[e] >= 0:
			# Appena costruito si accende da un capo all'altro in un quarto di secondo.
			var grown: float = clampf((_time - float(_born_edge.get(e, -9.0))) / 0.28, 0.0, 1.0)
			var from: Vector2 = a.lerp(c, 0.16)
			var to: Vector2 = from.lerp(c.lerp(a, 0.16), grown)
			var tone: Color = colors[g.edge_owner[e]]
			draw_line(from, to, Color(tone, 0.28), 11.0, true)
			draw_line(from, to, Color(0, 0, 0, 0.8), 7.0, true)
			draw_line(from, to, tone, 4.5, true)
			draw_line(from, to, Color(1, 1, 1, 0.55), 1.2, true)
			if grown < 1.0:
				draw_circle(to, 5.0, Color(1, 1, 1, 0.9))
	if what == &"first_trail" or what == &"trail":
		var open: PackedInt32Array = g.setup_edges() if what == &"first_trail" else g.trail_edges(human)
		for e: int in open:
			var a2: Vector2 = _point(b.vertex_pos[b.edge_a[e]])
			var c2: Vector2 = _point(b.vertex_pos[b.edge_b[e]])
			draw_line(a2.lerp(c2, 0.18), c2.lerp(a2, 0.18), Color(GREEN, 0.45 + 0.5 * pulse), 6.0, true)
	# Avamposti e città.
	for v: int in b.vertex_pos.size():
		var o: int = g.vertex_owner[v]
		if o < 0:
			continue
		var p: Vector2 = _point(b.vertex_pos[v])
		var k: float = _side * 0.2
		# Appena costruito scende dall'alto con un piccolo rimbalzo.
		var landed: float = clampf((_time - float(_born_vertex.get(v, -9.0))) / 0.4, 0.0, 1.0)
		var drop: float = -_side * 1.3 * (1.0 - landed) * (1.0 - landed) - _side * 0.12 * sin(landed * PI) * (1.0 if landed > 0.6 else 0.0)
		draw_circle(p + Vector2(0, k * 0.9), k * (0.6 + 0.5 * landed), Color(0, 0, 0, 0.35 * landed))
		# La pedina: il modello chiaro prende il colore del giocatore, con un alone sotto.
		var city: bool = g.vertex_level[v] == 2
		var art2: Texture2D = ART_CITY if city else ART_OUTPOST
		var piece_w: float = _side * (0.92 if city else 0.72)
		var piece := Vector2(piece_w, piece_w * art2.get_height() / art2.get_width())
		var tone2: Color = Color.from_hsv(colors[o].h, minf(1.0, colors[o].s * 1.7 + 0.1), colors[o].v)
		draw_set_transform(Vector2(0, drop))
		var at2 := Rect2(p - Vector2(piece.x * 0.5, piece.y * 0.68), piece)
		# Un bordo scuro tutto attorno, poi il modello nel colore del giocatore.
		for off: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
			draw_texture_rect(art2, Rect2(at2.position + off, at2.size), false, Color(0, 0, 0, 0.85))
		draw_texture_rect(art2, at2, false, tone2)
		draw_set_transform(Vector2.ZERO)
	var spots := PackedInt32Array()
	match what:
		&"spot":
			spots = g.free_spots()
		&"outpost":
			spots = g.outpost_spots(human)
		&"city":
			spots = g.city_spots(human)
	for v: int in spots:
		draw_arc(_point(b.vertex_pos[v]), 6.0 + 2.5 * pulse, 0.0, TAU, 16, Color(GREEN, 0.5 + 0.5 * pulse), 2.5, true)
	# Costruzioni appena nate e Razziatore in arrivo: un anello che si allarga e qualche scintilla.
	for pop: Dictionary in _pops:
		var t: float = clampf((_time - float(pop["t0"])) / 0.7, 0.0, 1.0)
		var where: Vector2 = _point(pop["at"])
		var tone: Color = pop["color"]
		var reach: float = _side * (1.1 if bool(pop["big"]) else 0.7)
		draw_arc(where, reach * (0.2 + 0.8 * t), 0.0, TAU, 28, Color(tone, 1.0 - t), 3.0 * (1.0 - t) + 1.0, true)
		for k: int in 8:
			var dir := Vector2.from_angle(TAU * k / 8.0 + float(pop["t0"]))
			draw_circle(where + dir * reach * (0.3 + 0.9 * t), 2.2 * (1.0 - t), Color(1, 1, 1, 1.0 - t))
	_draw_dice()


func _draw_dice() -> void:
	var g: TableGame = game
	var rolled: int = g.dice.x + g.dice.y
	# I dadi dell'ultimo tiro: rotolano mezzo secondo, poi si fermano.
	if g.dice != Vector2i.ZERO:
		var rolling: bool = _time - _roll_time < 0.5
		var base := Vector2(size.x - 91.0, 123.0)
		_glass(Rect2(size.x - 98.0, 116.0, 90.0, 48.0), GLASS, Color(CYAN, 0.5), true)
		for i: int in 2:
			var shake := Vector2(sin(_time * 47.0 + i * 3.0), cos(_time * 39.0 + i * 5.0)) * (4.0 if rolling else 0.0)
			var face := Rect2(base + Vector2(i * 40.0, 0.0) + shake, Vector2(34.0, 34.0))
			_box(Rect2(face.position + Vector2(0, 3), face.size), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 7)
			_box(face, Color("f4f1e6"), Color(0, 0, 0, 0), 7)
			var value: int = (int(_time * 24.0) * (3 + i * 2) + i) % 6 + 1 if rolling else (g.dice.x if i == 0 else g.dice.y)
			_draw_pips(face, value)
		if not rolling:
			_glass(Rect2(size.x - 83.0, 160.0, 60.0, 17.0), Color(0.05, 0.09, 0.16, 0.95), Color(CYAN, 0.5), false, 8)
			_say(Vector2(size.x - 83.0, 173.0), "TIRO: %d" % rolled, 10, RED if rolled == 7 else INK, true, HORIZONTAL_ALIGNMENT_CENTER, 60.0)


## Le tre proposte di sistema solare: chi ha vinto il tiro ne tocca una.
func _draw_systems(what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var mine: bool = what == &"system"
	var top: float = 190.0
	var gap: float = 10.0
	var h: float = minf((_text_top - 8.0 - top - gap * 2.0) / 3.0, 140.0)
	for k: int in g.offers.size():
		var offer: Dictionary = g.offers[k]
		var biome: int = int(offer["biome"])
		var glow: Color = TableSystem.GLOWS[biome]
		var rect := Rect2(12.0, top + k * (h + gap), size.x - 24.0, h)
		_glass(rect, Color(glow.r * 0.1, glow.g * 0.1, glow.b * 0.1 + 0.03, 0.9), Color(GREEN, 0.5 + 0.5 * pulse) if mine else Color(glow, 0.6), mine)
		draw_circle(rect.position + Vector2(20, 22), 9.0, Color(glow, 0.3))
		draw_circle(rect.position + Vector2(20, 22), 5.0, glow)
		_say(rect.position + Vector2(38, 28), str(offer["name"]), 18, INK, true)
		_say(rect.position + Vector2(0, 27), TableSystem.BIOME_NAMES[biome].to_upper(), 10, glow, true, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 12.0)
		draw_multiline_string(_font, rect.position + Vector2(14, 48), TableSystem.BIOME_NOTES[biome], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 28.0, 12, 2, DIM)
		# Quante caselle dà ogni risorsa, e quali hanno il loro approdo 2 a 1.
		var mix: Array = offer["mix"]
		var step: float = (rect.size.x - 28.0) / 5.0
		for r: int in TableBoard.RES_COUNT:
			var at: Vector2 = Vector2(rect.position.x + 24.0 + r * step, rect.end.y - 20.0)
			draw_res(at, r, 7.0, RES_COLORS[r])
			_say(at + Vector2(12, 6), "×%d" % int(mix[r]), 15, INK, true)
			if (offer["harbors"] as Array).count(r) > 1:
				_say(at + Vector2(36, 5), "2 approdi", 8, DIM)
		if mine:
			_hit(rect, func() -> void: send({"p": human, "verb": "system", "at": k}))

## I puntini di una faccia del dado.
func _draw_pips(face: Rect2, value: int) -> void:
	var c: Vector2 = face.get_center()
	var d: float = face.size.x * 0.27
	var spots: Array[Vector2] = []
	if value % 2 == 1:
		spots.append(Vector2.ZERO)
	if value >= 2:
		spots.append(Vector2(-d, -d))
		spots.append(Vector2(d, d))
	if value >= 4:
		spots.append(Vector2(d, -d))
		spots.append(Vector2(-d, d))
	if value == 6:
		spots.append(Vector2(-d, 0))
		spots.append(Vector2(d, 0))
	for spot: Vector2 in spots:
		draw_circle(c + spot, 3.0, Color("1a1d2b"))


func _draw_flights() -> void:
	for f: Dictionary in _fly:
		var t: float = clampf((_time - float(f["t0"])) / 0.6, 0.0, 1.0)
		if t <= 0.0:
			continue
		var from: Vector2 = f["from"]
		var to: Vector2 = f["to"]
		var res: int = f["res"]
		# Una scia: tre copie più indietro e più trasparenti.
		for k: int in range(3, -1, -1):
			var tk: float = clampf(t - k * 0.06, 0.0, 1.0)
			var at: Vector2 = from.lerp(to, tk * tk * (3.0 - 2.0 * tk)) + Vector2(0, -26.0 * sin(tk * PI))
			draw_res(at, res, 7.0 - k * 1.2, Color(RES_COLORS[res], 1.0 - k * 0.28))


func _message(what: StringName) -> String:
	var g: TableGame = game
	match what:
		&"wait":
			return g.events[g.events.size() - 1] if not g.events.is_empty() else ""
		&"spot":
			return "Tocca un cerchio verde: lì nasce il tuo avamposto. Riceverai le risorse delle caselle che tocca; i numeri rossi escono più spesso."
		&"first_trail":
			return "Ora un sentiero: tocca un lato verde accanto all'avamposto."
		&"answer":
			return "%s ti propone uno scambio. Accetti?" % g.names[int(g.offer["from"])]
		&"system":
			return "Hai vinto il tiro: scegli il sistema solare dove si gioca. Decide risorse e approdi."
		&"start_roll":
			return "Ognuno tira i dadi: chi fa il numero più alto comincia. Tocca «Tira i dadi»."
		&"roll":
			return "Tocca «Tira i dadi». Prima puoi giocare una carta."
		&"discard":
			var left: int = g.discard_need[human]
			for n: int in _discard:
				left -= n
			return "È uscito 7 e hai più di 7 risorse: tocca in alto quelle da scartare. Ne mancano %d." % left
		&"raider":
			return "Sposta il Razziatore: tocca una casella. Finché ci resta, quella casella non produce."
		&"victim":
			return "Tocca in alto il rivale a cui rubare una risorsa."
		&"trail":
			return "Tocca un lato verde per stendere il sentiero."
		&"outpost":
			return "Tocca un cerchio verde: serve un tuo sentiero che ci arrivi." if not g.outpost_spots(human).is_empty() else "Nessun angolo libero raggiunto dai tuoi sentieri: stendi prima un sentiero."
		&"city":
			return "Tocca un tuo avamposto: diventa città e rende il doppio."
		&"pick":
			return "Tocca in alto la risorsa che vuoi." if _pick_kind == TableGame.Dev.MONOPOLY else "Tocca in alto due risorse da prendere."
		&"over":
			return ""
	var got: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	var any: bool = false
	for gain: Vector4i in g.last_gains:
		if gain.y == human:
			got[gain.z] += gain.w
			any = true
	if not any:
		return "Questo tiro non ti ha dato niente. Costruisci, scambia o passa il turno."
	var parts: PackedStringArray = []
	for r: int in TableBoard.RES_COUNT:
		if got[r] > 0:
			parts.append("%d %s" % [got[r], TableBoard.RES_NAMES[r]])
	return "Hai ricevuto %s. Costruisci, scambia o passa il turno." % ", ".join(parts)


func _draw_message(what: StringName) -> void:
	var rect := Rect2(8.0, _text_top, size.x - 16.0, 48.0)
	var alert: bool = _note != ""
	var tone: Color = RED if alert else (CYAN if what != &"wait" else Color(0.45, 0.68, 0.95, 0.5))
	_glass(rect, GLASS, Color(tone, 0.45))
	draw_rect(Rect2(rect.position + Vector2(0, 5), Vector2(3.0, rect.size.y - 10.0)), tone)
	var c: Vector2 = rect.position + Vector2(20.0, rect.size.y * 0.5)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(9, 7), c + Vector2(-9, 7)]), tone)
	_say(c + Vector2(-2.5, 5.0), "!", 11, Color("07101c"), true)
	var text: String = _note if alert else _message(what)
	var one_line: bool = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x <= rect.size.x - 46.0
	draw_multiline_string(_font, rect.position + Vector2(36, 29 if one_line else 20), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 46.0, 13, 2, RED if alert else INK)


func _draw_buttons(what: StringName) -> void:
	var g: TableGame = game
	var top: float = _text_top + 56.0
	var w: float = size.x - 16.0
	# Il dock: una lastra unica sotto tutti i comandi.
	_glass(Rect2(2.0, top - 5.0, size.x - 4.0, 124.0), Color(0.03, 0.05, 0.1, 0.78), Color(0.45, 0.68, 0.95, 0.22), false, 18)
	if what == &"answer":
		_draw_offer(top, w)
		return
	if what == &"start_roll":
		_button(Rect2(8.0, top, w, 112.0), "Tira i dadi", true, func() -> void: send({"p": human, "verb": "start_roll"}), true)
		return
	if what == &"roll":
		var playable: int = g.dev_total(human) - g.devs[human][TableGame.Dev.FINDING] - g.fresh[human][TableGame.Dev.FINDING]
		var has_card: bool = playable > 0 and not g.dev_played
		_button(Rect2(8.0, top, w if not has_card else w * 0.62, 112.0), "Tira i dadi", true, func() -> void: send({"p": human, "verb": "roll"}), true)
		if has_card:
			_button(Rect2(8.0 + w * 0.64, top, w * 0.36, 112.0), "Le tue carte", true, func() -> void: _panel = &"cards")
		return
	if what == &"wait" or what == &"spot" or what == &"first_trail" or what == &"over" or what == &"system":
		# Mentre giocano gli altri: le ultime mosse.
		var lines: int = mini(5, g.events.size() - 1)
		for i: int in lines:
			_say(Vector2(18.0, top + 18.0 + i * 20.0), g.events[g.events.size() - 2 - i], 12, Color(DIM, 1.0 - i * 0.17))
		return
	var busy: bool = what == &"discard" or what == &"raider" or what == &"victim" or what == &"pick"
	var free: bool = what != &"trail" or g.free_trails == 0
	var bw: float = (w - 18.0) / 4.0
	_button(Rect2(8.0, top, bw, 54.0), "Sentiero", not busy and g.trails_left[human] > 0 and (g.free_trails > 0 or g.can_pay(human, TableGame.COST_TRAIL)),
		arm.bind(&"trail"), false, TableGame.COST_TRAIL, what == &"trail", &"trail")
	_button(Rect2(8.0 + (bw + 6.0), top, bw, 54.0), "Avamposto", not busy and free and g.outposts_left[human] > 0 and g.can_pay(human, TableGame.COST_OUTPOST),
		arm.bind(&"outpost"), false, TableGame.COST_OUTPOST, what == &"outpost", &"outpost")
	_button(Rect2(8.0 + (bw + 6.0) * 2.0, top, bw, 54.0), "Città", not busy and free and g.cities_left[human] > 0 and g.can_pay(human, TableGame.COST_CITY) and not g.city_spots(human).is_empty(),
		arm.bind(&"city"), false, TableGame.COST_CITY, what == &"city", &"city")
	_button(Rect2(8.0 + (bw + 6.0) * 3.0, top, bw, 54.0), "Carta", not busy and free and not g.deck.is_empty() and g.can_pay(human, TableGame.COST_DEV),
		func() -> void: send({"p": human, "verb": "buy_dev"}), false, TableGame.COST_DEV, false, &"card")
	var cw: float = (w - 12.0) / 3.0
	_button(Rect2(8.0, top + 60.0, cw, 52.0), "Scambia", not busy and free, func() -> void:
		_give = [0, 0, 0, 0, 0]
		_take = [0, 0, 0, 0, 0]
		_trade_note = ""
		_panel = &"trade")
	_button(Rect2(8.0 + cw + 6.0, top + 60.0, cw, 52.0), "Le tue carte (%d)" % g.dev_total(human), not busy and free and g.dev_total(human) > 0, func() -> void: _panel = &"cards")
	_button(Rect2(8.0 + (cw + 6.0) * 2.0, top + 60.0, cw, 52.0), "Fine turno", not busy and free, func() -> void: send({"p": human, "verb": "end"}), true)


## Un pannello sopra la parte bassa dello schermo; i tocchi fuori lo chiudono.

func _open_panel(height: float, title: String) -> Rect2:
	_hit(Rect2(Vector2.ZERO, size), func() -> void: _panel = &"")
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.01, 0.04, 0.6))
	var rect := Rect2(8.0, size.y - height - 8.0, size.x - 16.0, height)
	_glass(rect, Color(0.04, 0.07, 0.13, 0.97), Color(CYAN, 0.55), true, 16)
	_hit(rect, func() -> void: pass)
	# La maniglia del foglio e il titolo con la sua riga.
	_box(Rect2(rect.get_center().x - 22.0, rect.position.y + 7.0, 44.0, 4.0), Color(CYAN, 0.35), Color(0, 0, 0, 0), 2)
	_say(rect.position + Vector2(16, 36), title.to_upper(), 17, INK, true)
	draw_line(rect.position + Vector2(16, 46), rect.position + Vector2(rect.size.x - 16.0, 46), Color(CYAN, 0.18), 1.0)
	draw_rect(Rect2(rect.position + Vector2(16, 45), Vector2(34, 2)), CYAN)
	_button(Rect2(rect.end.x - 88.0, rect.position.y + 12.0, 76.0, 30.0), "Chiudi", true, func() -> void: _panel = &"", false, [], true)
	return rect


func _draw_trade() -> void:
	var g: TableGame = game
	var rect: Rect2 = _open_panel(346.0, "Scambia")
	var cell: float = (rect.size.x - 24.0) / 5.0
	var rows: Array = [["Dai", _give, 72.0], ["Vuoi", _take, 152.0]]
	for row: Array in rows:
		var list: Array = row[1]
		var y: float = rect.position.y + float(row[2])
		_say(Vector2(rect.position.x + 16.0, y - 6.0), str(row[0]).to_upper(), 11, CYAN, true)
		for r: int in TableBoard.RES_COUNT:
			var box := Rect2(rect.position.x + 12.0 + r * cell, y, cell - 4.0, 56.0)
			var n: int = int(list[r])
			var tone: Color = RES_COLORS[r]
			_glass(box, Color(tone.r * 0.16, tone.g * 0.16, tone.b * 0.16 + 0.03, 0.9), Color(tone, 0.9 if n > 0 else 0.22), false, 9)
			draw_res(box.position + Vector2(16, 18), r, 7.0, RES_COLORS[r])
			_say(box.position + Vector2(30, 25), str(n), 20, INK if n > 0 else DIM, true)
			var giving: bool = str(row[0]) == "Dai"
			var limit: int = g.hand[human][r] if giving else 4
			_say(box.position + Vector2(0, 48), "hai %d" % g.hand[human][r] if giving else "%d:1" % g.ratio(human, r), 10, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
			_hit(box, func() -> void:
				list[r] = 0 if int(list[r]) >= limit else int(list[r]) + 1
				_trade_note = "")
	_say(Vector2(rect.position.x + 14.0, rect.position.y + 232.0), "Sotto «Vuoi»: quante uguali chiede la riserva per darne una.", 11, DIM)
	var note: String = _trade_note if _trade_note != "" else _bank_hint()
	_say(Vector2(rect.position.x + 14.0, rect.position.y + 254.0), note, 12, INK)
	var bw: float = (rect.size.x - 30.0) / 2.0
	_button(Rect2(rect.position.x + 12.0, rect.end.y - 64.0, bw, 52.0), "Con la riserva", _bank_plan().x >= 0, _trade_bank)
	_button(Rect2(rect.position.x + 18.0 + bw, rect.end.y - 64.0, bw, 52.0), "Proponi ai rivali", _sum(_give) > 0 and _sum(_take) > 0, _trade_rivals, true)


func _sum(list: Array) -> int:
	var total: int = 0
	for n: int in list:
		total += n
	return total


## La risorsa che si darebbe alla riserva e quante ne servono (x < 0 = lo scambio non torna).
func _bank_plan() -> Vector2i:
	var give: int = -1
	for r: int in TableBoard.RES_COUNT:
		if int(_give[r]) > 0:
			if give >= 0:
				return Vector2i(-1, 0)
			give = r
	var wanted: int = _sum(_take)
	if give < 0 or wanted == 0 or int(_take[give]) > 0:
		return Vector2i(-1, 0)
	var needed: int = game.ratio(human, give) * wanted
	return Vector2i(give, needed) if int(_give[give]) == needed else Vector2i(-1, needed)


func _bank_hint() -> String:
	var plan: Vector2i = _bank_plan()
	if plan.x >= 0:
		return "La riserva accetta."
	if plan.y > 0:
		return "Per la riserva servono %d risorse uguali." % plan.y
	return "Scegli che cosa dai e che cosa vuoi."


func _trade_bank() -> void:
	var plan: Vector2i = _bank_plan()
	if plan.x < 0:
		return
	for r: int in TableBoard.RES_COUNT:
		for i: int in int(_take[r]):
			var why: String = send({"p": human, "verb": "bank", "give": plan.x, "get": r}) if online else game.command({"p": human, "verb": "bank", "give": plan.x, "get": r})
			if why != "":
				_trade_note = why
				return
	_panel = &""


## La proposta va a un rivale alla volta, in giro: il primo che accetta chiude lo scambio.
func _trade_rivals() -> void:
	if online:
		_offer_left.clear()
		for step: int in range(1, game.players):
			_offer_left.append((human + step) % game.players)
		_offer_hand = game.hand[human].duplicate()
		_trade_note = "Proposta inviata: aspetto le risposte."
		_offer_next()
		return
	var before: PackedInt32Array = game.hand[human].duplicate()
	for step: int in range(1, game.players):
		var q: int = (human + step) % game.players
		var why: String = game.command({"p": human, "verb": "offer", "with": q, "give": _give.duplicate(), "get": _take.duplicate()})
		if why != "":
			_trade_note = why
			return
		game.command(TableBot.next_command(game, q))
		if game.hand[human] != before:
			_panel = &""
			_note = ""
			return
	_trade_note = "Nessun rivale accetta. Prova a offrire di più o a chiedere altro."


func _offer_next() -> void:
	if _offer_left.is_empty():
		_trade_note = "Nessuno accetta. Prova a offrire di più o a chiedere altro."
		return
	var q: int = _offer_left.pop_front()
	_net_send({"p": human, "verb": "offer", "with": q, "give": _give.duplicate(), "get": _take.duplicate()})


## La proposta ricevuta da un rivale: che cosa ti dà, che cosa vuole, e i due pulsanti.
func _draw_offer(top: float, w: float) -> void:
	var from: int = int(game.offer["from"])
	var sides: Array = [["Ti dà", game.offer["give"]], ["Vuole", game.offer["get"]]]
	for i: int in 2:
		var x: float = 16.0 + i * (w * 0.5 + 3.0)
		_glass(Rect2(8.0 + i * (w * 0.5 + 3.0), top, w * 0.5 - 3.0, 34.0), GLASS, Color(colors[from] if i == 0 else CYAN, 0.6), false, 10)
		_say(Vector2(x, top + 20.0), str(sides[i][0]), 13, colors[from] if i == 0 else DIM, true)
		var list: Array = sides[i][1]
		var dx: float = 52.0
		for r: int in TableBoard.RES_COUNT:
			if int(list[r]) > 0:
				draw_res(Vector2(x + dx, top + 15.0), r, 7.0, RES_COLORS[r])
				_say(Vector2(x + dx + 11.0, top + 21.0), str(int(list[r])), 13, INK, true)
				dx += 30.0
	var bw: float = (w - 6.0) / 2.0
	_button(Rect2(8.0, top + 40.0, bw, 72.0), "Rifiuta", true, func() -> void: send({"p": human, "verb": "answer", "yes": false}))
	_button(Rect2(14.0 + bw, top + 40.0, bw, 72.0), "Accetta", true, func() -> void: send({"p": human, "verb": "answer", "yes": true}), true)



func _draw_cards() -> void:
	var g: TableGame = game
	var kinds: Array[int] = []
	for kind: int in TableGame.Dev.size():
		if g.devs[human][kind] + g.fresh[human][kind] > 0:
			kinds.append(kind)
	var rows: int = maxi(1, ceili(kinds.size() / 3.0))
	var card_h: float = 196.0
	var rect: Rect2 = _open_panel(84.0 + rows * (card_h + 8.0), "Le tue carte")
	var card_w: float = (rect.size.x - 24.0 - 16.0) / 3.0
	for i: int in kinds.size():
		var kind: int = kinds[i]
		var ready: int = g.devs[human][kind]
		var total: int = ready + g.fresh[human][kind]
		# Il colore della cornice dice il tipo: rosso il Guardiano, oro i punti, ciano i progressi.
		var tone: Color = RED if kind == TableGame.Dev.GUARD else (GOLD if kind == TableGame.Dev.FINDING else CYAN)
		@warning_ignore("integer_division")
		var card := Rect2(rect.position.x + 12.0 + (i % 3) * (card_w + 8.0), rect.position.y + 56.0 + (i / 3) * (card_h + 8.0), card_w, card_h)
		_glass(card, Color(0.05, 0.08, 0.15, 0.98), Color(tone, 0.8), false, 10)
		# Fascia del titolo.
		_box(Rect2(card.position + Vector2(1, 1), Vector2(card.size.x - 2.0, 24.0)), Color(tone, 0.2), Color(0, 0, 0, 0), 9)
		_say(card.position + Vector2(8, 17), TableGame.DEV_NAMES[kind].to_upper(), 10, tone, true)
		_say(card.position + Vector2(0, 17), "×%d" % total, 11, INK, true, HORIZONTAL_ALIGNMENT_RIGHT, card.size.x - 7.0)
		# Figura al centro.
		var art := Rect2(card.position + Vector2(6, 30), Vector2(card.size.x - 12.0, 60.0))
		_box(art, Color(tone.r * 0.12, tone.g * 0.12, tone.b * 0.12 + 0.04, 1.0), Color(tone, 0.25), 6)
		_draw_dev_art(art.get_center(), kind, tone)
		# Fascia dell'effetto.
		draw_multiline_string(_font, card.position + Vector2(7, 104), TableGame.DEV_TEXT[kind], HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 14.0, 10, 5, Color(INK, 0.85))
		if kind == TableGame.Dev.FINDING:
			_say(card.position + Vector2(0, card.size.y - 14.0), "1 PUNTO", 11, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, card.size.x)
		else:
			var can: bool = ready > 0 and not g.dev_played
			_button(Rect2(card.position.x + 6.0, card.end.y - 36.0, card.size.x - 12.0, 30.0), "Gioca" if ready > 0 else "Dal prossimo", can, play_dev.bind(kind), can)
	if g.dev_played:
		_say(Vector2(rect.position.x + 16.0, rect.end.y - 12.0), "Hai già giocato una carta in questo turno.", 11, DIM)


## La figura di ogni carta, disegnata a tratti.
func _draw_dev_art(c: Vector2, kind: int, tone: Color) -> void:
	match kind:
		TableGame.Dev.GUARD:
			var shield := PackedVector2Array([c + Vector2(-16, -20), c + Vector2(16, -20), c + Vector2(16, 2), c + Vector2(0, 22), c + Vector2(-16, 2)])
			draw_colored_polygon(shield, Color(tone, 0.25))
			shield.append(shield[0])
			draw_polyline(shield, tone, 2.0, true)
			draw_line(c + Vector2(0, -12), c + Vector2(0, 12), tone, 2.0, true)
			draw_line(c + Vector2(-9, -3), c + Vector2(9, -3), tone, 2.0, true)
		TableGame.Dev.FINDING:
			var star := PackedVector2Array()
			for k: int in 10:
				star.append(c + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * (22.0 if k % 2 == 0 else 9.0))
			draw_colored_polygon(star, Color(tone, 0.85))
			draw_arc(c, 27.0, 0.0, TAU, 28, Color(tone, 0.35), 1.2, true)
		TableGame.Dev.TRAILS:
			for k: int in 2:
				var a: Vector2 = c + Vector2(-24, -8 + k * 16)
				var b: Vector2 = c + Vector2(24, -14 + k * 16)
				draw_line(a, b, Color(tone, 0.3), 9.0, true)
				draw_line(a, b, tone, 3.5, true)
				draw_circle(a, 4.0, INK)
				draw_circle(b, 4.0, INK)
		TableGame.Dev.PLENTY:
			draw_res(c + Vector2(-13, 2), 0, 11.0, RES_COLORS[0])
			draw_res(c + Vector2(13, 2), 4, 11.0, RES_COLORS[4])
			_say(c + Vector2(-5, -14), "+2", 13, tone, true)
		_:
			for k: int in 3:
				draw_arc(c, 8.0 + k * 8.0, 0.0, TAU, 28, Color(tone, 0.9 - k * 0.25), 2.0, true)
			draw_res(c, 2, 5.0, RES_COLORS[2])



func _draw_help() -> void:
	var rect: Rect2 = _open_panel(420.0, "Come si vince")
	var y: float = rect.position.y + 72.0
	for line: String in HELP:
		draw_circle(Vector2(rect.position.x + 20.0, y - 4.0), 2.5, CYAN)
		draw_multiline_string(_font, Vector2(rect.position.x + 32.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, 13, 3, INK)
		y += 22.0 * ceilf(_font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, 13).y / _font.get_height(13)) + 6.0



func _draw_over() -> void:
	var g: TableGame = game
	_hit(Rect2(Vector2.ZERO, size), func() -> void: pass)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.01, 0.04, 0.7))
	var tone: Color = colors[g.winner]
	var rect := Rect2(20.0, size.y * 0.5 - 190.0, size.x - 40.0, 380.0)
	for k: int in 5:
		draw_circle(rect.position + Vector2(rect.size.x * 0.5, 50.0), 150.0 - k * 22.0, Color(tone, 0.025 + 0.012 * k))
	_glass(rect, Color(0.04, 0.07, 0.13, 0.96), Color(tone, 0.8), true, 16)
	_say(rect.position + Vector2(0, 30), "FINE PARTITA", 11, DIM, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	_say(rect.position + Vector2(0, 66), "HAI VINTO!" if g.winner == human else "VINCE %s" % g.names[g.winner].to_upper(), 28, tone, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	_say(rect.position + Vector2(0, 88), "in %d turni" % g.turn, 12, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	# La classifica: una riga a testa, il vincitore in cima.
	var rank: Array = range(g.players)
	rank.sort_custom(func(a: int, b: int) -> bool: return g.points(a) > g.points(b) or (g.points(a) == g.points(b) and a < b))
	for i: int in rank.size():
		var p: int = rank[i]
		var row := Rect2(rect.position.x + 14.0, rect.position.y + 108.0 + i * 46.0, rect.size.x - 28.0, 40.0)
		_glass(row, Color(colors[p].r * 0.14, colors[p].g * 0.14, colors[p].b * 0.14 + 0.03, 0.9), Color(colors[p], 0.85 if p == g.winner else 0.3), false, 12)
		_say(row.position + Vector2(12, 26), str(i + 1), 15, DIM, true)
		draw_circle(row.position + Vector2(38, 20), 5.0, colors[p])
		_say(row.position + Vector2(52, 26), g.names[p], 16, colors[p], true)
		var extra: String = ("  sentiero" if g.route_holder == p else "") + ("  guardia" if g.guard_holder == p else "")
		_say(row.position + Vector2(0, 25), extra, 10, DIM, false, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 86.0)
		_say(row.position + Vector2(0, 27), "%d" % g.points(p), 20, INK, true, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 40.0)
		_say(row.position + Vector2(0, 26), "pt", 10, DIM, false, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 14.0)
	var bw: float = (rect.size.x - 42.0) / 2.0
	_button(Rect2(rect.position.x + 14.0, rect.end.y - 68.0, bw if not online else rect.size.x - 28.0, 52.0), "Menu", true, func() -> void: menu_requested.emit())
	if not online:
		_button(Rect2(rect.position.x + 28.0 + bw, rect.end.y - 68.0, bw, 52.0), "Rivincita", true, func() -> void: start(g.seed_used + 1), true)


## Il Big Bang a inizio partita: un lampo al centro, la materia che vola via, poi resta il pianeta ancora vuoto.
func _draw_bang(u: float) -> void:
	var c: Vector2 = _origin
	var reach: float = size.length() * 0.6
	var fade: float = clampf((1.0 - u) / 0.35, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.01, 0.04, fade))
	# Prima il punto che trema, poi l'onda.
	if u < 0.18:
		var k: float = u / 0.18
		draw_circle(c, 3.0 + 5.0 * k + 2.0 * sin(_time * 60.0), Color(1, 1, 1, 0.9))
		draw_circle(c, 26.0 * k, Color(1.0, 0.9, 0.7, 0.25))
	else:
		var v: float = (u - 0.18) / 0.82
		var wave: float = 1.0 - pow(1.0 - v, 3.0)
		draw_circle(c, reach * wave * 0.55, Color(1.0, 0.92, 0.75, 0.5 * (1.0 - v) * (1.0 - v)))
		draw_arc(c, reach * wave, 0.0, TAU, 64, Color(0.7, 0.9, 1.0, 0.8 * (1.0 - v)), 3.0, true)
		draw_arc(c, reach * wave * 0.72, 0.0, TAU, 64, Color(1.0, 0.7, 0.4, 0.5 * (1.0 - v)), 2.0, true)
		for i: int in 150:
			var angle: float = fposmod(i * 2.39996, TAU)
			var speed: float = 0.25 + 0.75 * fposmod(i * 0.6180339, 1.0)
			var at: Vector2 = c + Vector2.from_angle(angle + wave * 0.6 * speed) * reach * wave * speed
			var tone: Color = PALETTE[i % PALETTE.size()].lerp(Color.WHITE, 0.35)
			var side: float = (2.0 + 4.0 * fposmod(i * 0.37, 1.0)) * (1.0 - 0.5 * v)
			draw_rect(Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), Color(tone, (1.0 - v) * 0.95))
		draw_circle(c, 40.0 * (1.0 - v) + 4.0, Color(1, 1, 1, 0.9 * (1.0 - v)))
	if u < 0.75:
		var show: float = minf(1.0, (0.75 - u) * 5.0)
		_say(Vector2(0, size.y - 150.0), "BIG BANG", 26, Color(GOLD, show), true, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_say(Vector2(0, size.y - 128.0), "nasce un universo", 12, Color(INK, show), false, HORIZONTAL_ALIGNMENT_CENTER, size.x)
