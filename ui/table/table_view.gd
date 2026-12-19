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
const INK: Color = Color("efe9d8")
const DIM: Color = Color("9aa3ad")
const GOLD: Color = Color("ffc23a")
const GREEN: Color = Color(0.4, 1.0, 0.72)
const RED: Color = Color("ff6b6b")
const BACK: Color = Color("070a14")
const BOX: Color = Color("141a2e")
const LAMP: Color = Color("ff9d2e")
const AMBER: Color = Color("eb9a1e")
const GLASS: Color = Color(0.06, 0.1, 0.18, 0.82)
const HELP: Array[String] = [
	"Vince chi arriva per primo alla meta (10 punti, se non si è scelto altro).",
	"Avamposto 1 punto, città 2 punti.",
	"Rotta più lunga (almeno 5 lati): 2 punti.",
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
## Quanti giocatori nella partita da soli (4, 5 o 6: oltre 4 solo il gioco base). Si sceglie in «Configurazione partita».
static var match_seats: int = 4
const SOLO_NAMES: Array[String] = ["Tu", "Vael", "Orin", "Sita", "Kaan", "Mira"]
## Le regole della prossima partita da soli, scelte nel menu: punti per vincere ed eventi cosmici sul 7.
## La meta scelta dal menu: 0 è la classica della variante.
static var match_points: int = 0
static var match_events: bool = false
## L'espansione della prossima partita da soli: 0 gioco base, 1 Navigatori, 2 Città e Cavalieri, 3 Pirati ed Esploratori.
static var match_expansion: int = 0
const TILES: Array[Texture2D] = [preload("res://assets/table/tile0.webp"), preload("res://assets/table/tile1.webp"), preload("res://assets/table/tile2.webp"),
	preload("res://assets/table/tile3.webp"), preload("res://assets/table/tile4.webp"), preload("res://assets/table/tile5.webp"), preload("res://assets/table/tile6.webp")]
## Le lettere dei segnaposto delle risorse (finché non arrivano le icone nuove).
const RES_LETTERS: PackedStringArray = ["B", "F", "N", "A", "M"]
const ART_ROUTE: Texture2D = preload("res://assets/table/route.png")
const ART_SHIP: Texture2D = preload("res://assets/table/ship.png")
const ART_CORSAIR: Texture2D = preload("res://assets/table/corsair.png")
const ART_KNIGHT: Texture2D = preload("res://assets/table/knight.png")
const ART_METRO: Texture2D = preload("res://assets/table/metropolis.png")
const ART_FLEET: Texture2D = preload("res://assets/table/fleet.png")
const ART_SPACEPORT: Texture2D = preload("res://assets/table/spaceport.png")
const ART_CREDIT: Texture2D = preload("res://assets/table/credit.png")
const CARGO_ART: Array[Texture2D] = [preload("res://assets/table/settler.png"), preload("res://assets/table/crew.png"), preload("res://assets/table/plasma.png"), preload("res://assets/table/spice.png")]
const TILE_UNKNOWN: Texture2D = preload("res://assets/table/tile_unknown.webp")
const TILE_LAIR: Texture2D = preload("res://assets/table/tile_lair.webp")
const TILE_COLONY: Texture2D = preload("res://assets/table/tile_colony.webp")
const MISSION_COLORS: Array[Color] = [Color("ff6bd0"), Color("5fe0f0"), Color("ffa040")]
const GOOD_ART: Array[Texture2D] = [preload("res://assets/table/good0.png"), preload("res://assets/table/good1.png"), preload("res://assets/table/good2.png")]
const GOOD_COLORS: Array[Color] = [Color("f0e3b0"), Color("9fc4e8"), Color("3fd0c8")]
const TRACK_COLORS: Array[Color] = [Color("5fe0a0"), Color("ffc94d"), Color("6bc5ff")]
const SHORT_NAMES: Array[String] = ["Biom.", "Fibre", "Nutr.", "Argilla", "Metalli", "Dati", "Tessuto", "Lega"]
const TROOP_MODES: Array[StringName] = [&"promote", &"activate", &"kmove", &"chase"]
const HELP_KNIGHTS: Array[String] = [
	"Città e Cavalieri: le città su Selva, Prateria e Vette danno anche una merce. Con le merci compri gli Sviluppi.",
	"Il terzo dado: se esce la Flotta gli invasori avanzano; al settimo passo attaccano. Servono Sentinelle attive forti quanto le città sulla plancia, o chi difende meno perde una città.",
	"Se esce un colore, chi ha quello Sviluppo abbastanza alto pesca una carta progresso. Al livello 4 arriva la Metropoli: 2 punti.",
	"Le Mura alzano di 2 il limite di carte in mano quando esce il 7.",
]
const ART_PORT: Texture2D = preload("res://assets/table/port.png")
const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"whoosh": preload("res://assets/audio/tb_whoosh.mp3"),
	&"click": preload("res://assets/audio/tb_click.mp3"),
	&"beep": preload("res://assets/audio/tb_beep.mp3"),
	&"dice": preload("res://assets/audio/tb_dice.mp3"),
	&"raid": preload("res://assets/audio/tb_raid.mp3"),
}
const MUSIC: AudioStream = preload("res://assets/audio/tb_music.mp3")
## Quanto dura il montaggio della mappa dopo la scelta del sistema.
const BUILD_SECS: float = 2.6
const ART_OUTPOST: Texture2D = preload("res://assets/table/outpost.png")
const ART_CITY: Texture2D = preload("res://assets/table/city.png")
const ART_RAIDER: Texture2D = preload("res://assets/table/raider.png")
## Il colore di ogni posto.
var colors: Array[Color] = [PALETTE[0], PALETTE[1], PALETTE[2], PALETTE[3]]
var _last_names := PackedStringArray(["Tu", "Vael", "Orin", "Sita"])
var _last_rules: Dictionary = {}
## Partita in rete: i comandi passano dal server e si applicano quando tornano, uguali per tutti.
## `bot_seats` dice quali posti gioca un bot; li muove solo chi guida la stanza (`net.host`).
var net: TableNet
var online: bool = false
var bot_seats: Array = []
## Comandi miei spediti e non ancora tornati dal server.
var net_pending: int = 0
## Quando è partito l'ultimo comando ancora senza risposta: dopo dieci secondi si smette di aspettarlo.
var _pending_since: float = 0.0
var _offer_left: Array[int] = []
var _offer_hand: Array = []
## Vero mentre la mia proposta gira il tavolo in rete.
var _offer_open: bool = false
## Dopo «Due rotte» in rete: dopo la prima Navetta gratis si resta nel modo Navetta.
var _keep_ship: bool = false
## Esploratori: la casella da scegliere quando la Navetta ne tocca più d'una.
var _xhex_verb: String = ""
var _xhex_opts := PackedInt32Array()

var _font: Font
var _bold: Font
var _time: float = 0.0
var _wait: float = 0.0
var _side: float = 30.0
var _origin := Vector2.ZERO
## Lente sulla plancia: ingrandimento (1 = tutta la plancia), spostamento, e il riquadro che la plancia occupa.
const ZOOM_MAX: float = 2.6
var _zoom: float = 1.0
var _pan := Vector2.ZERO
var _area := Rect2()
var _fit_board: TableBoard
var _fit_box := Rect2(-5, -5, 10, 10)
## Il tocco in corso: dove è cominciato, se è diventato un trascinamento, le dita sullo schermo.
var _press_at := Vector2(-1, -1)
var _dragged: bool = false
var _fingers: Dictionary[int, Vector2] = {}
var _pinch_from: float = 0.0
var _pinch_zoom: float = 1.0
var _mode: StringName = &""
var _note: String = ""
var _hits: Array[Dictionary] = []
var _res_pos: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _chip_pos: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _fly: Array[Dictionary] = []
var _seen_roll: int = 0
var _roll_time: float = -10.0
var _raid_hex: int = -1
var _picks: Array[int] = []
var _pick_kind: int = -1
var _discard: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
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
## Il Razziatore: quando è arrivato sulla casella di oggi e da quale casella se n'è andato (solo per gli sprite).
var _raider_since: float = -10.0
var _raider_left: int = -1
## Quando è cominciata la partita: per qualche secondo si vede il Big Bang.
var _bang_time: float = -10.0
var _build_time: float = -10.0
var _build_step: int = 9
var _dice_top: float = 0.0
var _event_seen: String = ""
var _event_time: float = -10.0
var _players_sfx: Dictionary[StringName, AudioStreamPlayer] = {}
var _music: AudioStreamPlayer
## La chat della stanza (solo online): non fa parte della partita.
const CHAT_QUICK: PackedStringArray = ["Bella mossa!", "Chi scambia?", "Muoviti!", "Maledetto Razziatore"]
var _chat: Array[Dictionary] = []
var _chat_unread: int = 0
var _chat_time: float = -10.0
var _chat_edit: LineEdit
## Navigatori: alla fondazione si sceglie rotta o Navetta; la Navetta che si sta spostando; il Corsaro che deruba.
var _ship_first: bool = false
var _move_from: int = -1
var _raid_pirate: bool = false
## Città e Cavalieri: la Sentinella che si sta spostando, la carta progresso che si sta giocando con ciò che le serve
## ancora, i bersagli possibili del passo in corso, l'ultimo attacco della Flotta mostrato.
var _k_from: int = -1
var _card: Dictionary = {}
var _card_opts := PackedInt32Array()
var _attack_seen: int = 0
var _attack_time: float = -10.0
## Pirati ed Esploratori: la Navetta scelta, i passi ancora da mandare, che cosa si è già visto.
var _ship_sel: int = -1
var _sail_queue := PackedInt32Array()
var _sail_wait: float = 0.0
var _ship_at: Dictionary[int, Vector2] = {}
var _reveal_seen: int = 0
var _fight_seen: String = ""
var _fight_time: float = -10.0
const HELP_SEA: Array[String] = [
	"Navigatori: le Navette (1 Biomassa + 1 Fibre) viaggiano sui lati che toccano il Vuoto e portano ai Frammenti.",
	"Il primo avamposto su ogni Frammento vale 2 punti in più. I Giacimenti danno una risorsa a tua scelta.",
	"Con il 7 puoi muovere il Corsaro nel Vuoto: blocca le Navette vicine e deruba chi ne ha una lì.",
]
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
	for key: StringName in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = SOUNDS[key]
		player.max_polyphony = 4
		player.volume_db = -6.0
		add_child(player)
		_players_sfx[key] = player
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC
	_music.volume_db = -16.0
	add_child(_music)
	visibility_changed.connect(_sync_music)
	_chat_edit = LineEdit.new()
	_chat_edit.placeholder_text = "Scrivi un messaggio…"
	_chat_edit.max_length = 120
	_chat_edit.visible = false
	_chat_edit.theme = UiTheme.make()
	_chat_edit.text_submitted.connect(func(_text: String) -> void: _chat_send(_chat_edit.text))
	if OS.has_feature("web"):
		_chat_edit.focus_entered.connect(func() -> void:
			var answer: Variant = JavaScriptBridge.eval("prompt('Messaggio', '')")
			if answer is String:
				_chat_send(str(answer).left(120))
			_chat_edit.release_focus.call_deferred())
	add_child(_chat_edit)


func receive_chat(who: String, tone: int, text: String) -> void:
	_chat.append({"who": who, "color": PALETTE[clampi(tone, 0, PALETTE.size() - 1)], "text": text})
	if _chat.size() > 40:
		_chat.pop_front()
	if _panel != &"chat":
		_chat_unread += 1
		_chat_time = _time
		_sound(&"beep")
	queue_redraw()


func _chat_send(text: String) -> void:
	var clean: String = text.strip_edges()
	if clean != "" and online and net != null:
		net.send_chat(clean)
	_chat_edit.text = ""


## Vero mentre il menu sta sopra il tavolo: la musica del tavolo tace (suona quella del menu).
var menu_open: bool = false:
	set(value):
		menu_open = value
		_sync_music()


func _sync_music() -> void:
	var want: bool = is_visible_in_tree() and game != null and not menu_open
	if want and not _music.playing:
		_music.play()
	elif not want and _music.playing:
		_music.stop()


func _sound(key: StringName) -> void:
	if is_visible_in_tree() and bot_delay >= 0.2:
		_players_sfx[key].play()


## Partita in rete: stesso seme e stessi nomi per tutti, ognuno al suo posto.
func start_online(game_seed: int, names: PackedStringArray, seat: int, bots: Array, tones: Array = [], rules: Dictionary = {}) -> void:
	start(game_seed, names, seat, {"points": int(rules.get("points", 10)), "events": bool(rules.get("events", false)), "expansion": int(rules.get("expansion", 0))})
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
	_offer_open = false
	_keep_ship = false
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
		_pending_since = _time
	var why: String = game.command(clean)
	var verb: String = str(clean.get("verb", ""))
	if why != "":
		if p == human:
			_note = why
			_keep_ship = false
			if verb == "offer" and _offer_open:
				_offer_open = false
				_offer_left.clear()
				_trade_note = why
		elif _is_bot(p) and net.host and game.offer.is_empty() and not _bot_rescue(p).is_empty():
			_net_send(_bot_rescue(p))
	elif p == human:
		_note = ""
		_mode = &"ship" if _keep_ship and verb == "build_ship" and game.free_trails > 0 else &""
		_keep_ship = false
	_after_command()
	# La mia proposta gira il tavolo: dopo un no passa al prossimo.
	if _offer_open and game.offer.is_empty() and verb == "answer":
		if _held_all() != _offer_hand:
			_offer_open = false
			_offer_left.clear()
			_panel = &""
		elif _offer_left.is_empty():
			_offer_open = false
			_trade_note = "Nessuno accetta. Prova a offrire di più o a chiedere altro."
		else:
			_offer_next()


## Il comando di riserva quando la mossa di un bot è stata rifiutata: così la partita non si ferma.
func _bot_rescue(p: int) -> Dictionary:
	match game.phase:
		TableGame.Phase.MAIN:
			return {"p": p, "verb": "end"}
		TableGame.Phase.EXTRA:
			return {"p": p, "verb": "pass"}
		TableGame.Phase.ROLL:
			return {"p": p, "verb": "roll"}
	return {}


func _is_bot(p: int) -> bool:
	return p >= 0 and p < bot_seats.size() and bool(bot_seats[p])


func _net_send(cmd: Dictionary) -> void:
	net_pending += 1
	_pending_since = _time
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


func start(game_seed: int, names: PackedStringArray = PackedStringArray(["Tu", "Vael", "Orin", "Sita"]), seat: int = 0, rules: Dictionary = {}) -> void:
	game = TableGame.new(game_seed, names)
	# Per «Stesso seme» e «Rivincita»: gli stessi nomi e le stesse regole della partita appena giocata.
	_last_names = names
	_last_rules = {"points": int(rules.get("points", match_points)), "events": bool(rules.get("events", match_events)),
		"expansion": int(rules.get("expansion", match_expansion))}
	var wanted: int = clampi(int(rules.get("expansion", match_expansion)), 0, 3)
	if wanted > 0:
		game.command({"p": 0, "verb": "expansion", "id": wanted})
	_ship_first = false
	_move_from = -1
	_raid_pirate = false
	# Le regole scelte prima di cominciare: uguali su ogni dispositivo, e nel registro della partita.
	_k_from = -1
	_card = {}
	_attack_seen = 0
	_attack_time = -10.0
	# Meta 0 = la classica della variante (10, 13 con Città e Cavalieri, 17 con Pirati ed Esploratori).
	var target: int = int(rules.get("points", match_points))
	if target > 0:
		game.command({"p": 0, "verb": "goal", "points": clampi(target, 5, 20)})
	_ship_sel = -1
	_sail_queue.clear()
	_ship_at.clear()
	_zoom = 1.0
	_pan = Vector2.ZERO
	_fingers.clear()
	_press_at = Vector2(-1, -1)
	_dragged = false
	_reveal_seen = 0
	_fight_seen = str(game.last_fight)
	_fight_time = -10.0
	if bool(rules.get("events", match_events)) and wanted < 2:
		game.command({"p": 0, "verb": "events", "on": true})
	human = seat
	colors.clear()
	for p: int in names.size():
		colors.append(PALETTE[p % PALETTE.size()])
	_born_edge.clear()
	_born_vertex.clear()
	_bang_time = _time
	online = false
	net_pending = 0
	_offer_left.clear()
	_mode = &""
	_note = ""
	_panel = &""
	_chat.clear()
	_chat_unread = 0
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
	_build_time = -10.0
	_event_seen = ""
	_event_time = -10.0
	_sync_board()
	_sync_music()


## Finché il sistema non è scelto il pianeta è vuoto; poi compaiono le sue caselle e lo spazio prende il colore del bioma.
func _sync_board() -> void:
	var early: bool = game.phase <= TableGame.Phase.SYSTEM
	if game.board == _shown_board and early == _shown_early:
		return
	if not early and _shown_early and _shown_board != null:
		# Il sistema è appena stato scelto: la mappa si monta pezzo per pezzo.
		_build_time = _time
		_build_step = 0
		_sound(&"whoosh")
	_shown_board = game.board
	_shown_early = early
	var cells := PackedInt32Array()
	cells.resize(25)
	cells.fill(-1)
	if not early and game.expansion == 0 and not game.board.big:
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
	if game.expansion == 2 and not game.pending.is_empty():
		# Una scelta in sospeso viene prima di tutto: tocca a chi la deve fare.
		if int(game.pending[0]["p"]) != human or (online and net_pending > 0):
			return &"wait"
		return StringName("p_" + str(game.pending[0]["kind"]))
	if game.expansion == 1 and human >= 0 and game.gold_due[human] > 0 and not (online and net_pending > 0):
		return &"gold"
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
			if game.free_trails > 0:
				return &"ship" if _mode == &"ship" and game.expansion == 1 else &"trail"
			if not _card.is_empty():
				return &"card"
			return &"pick" if _mode == &"pick" else &"roll"
		TableGame.Phase.DISCARD:
			return &"discard"
		TableGame.Phase.RAIDER:
			return &"victim" if _raid_hex >= 0 else &"raider"
	if game.free_trails > 0:
		return &"ship" if _mode == &"ship" and game.expansion == 1 else &"trail"
	if not _card.is_empty():
		return &"card"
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
	var what: StringName = need()
	match what:
		&"spot":
			send({"p": human, "verb": "spot", "at": v})
		&"outpost":
			send({"p": human, "verb": "build_outpost", "at": v})
		&"city":
			send({"p": human, "verb": "build_city", "at": v})
		&"port":
			send({"p": human, "verb": "spaceport", "at": v})
		&"p_sack", &"p_metropolis", &"p_relocate":
			if TableKnights.pending_spots(game).has(v):
				send({"p": human, "verb": String(what).substr(2), "at": v})
		&"knight":
			send({"p": human, "verb": "knight", "at": v})
		&"promote":
			send({"p": human, "verb": "promote", "at": v})
		&"activate":
			send({"p": human, "verb": "activate", "at": v})
		&"wall":
			send({"p": human, "verb": "wall", "at": v})
		&"chase":
			if send({"p": human, "verb": "knight_chase", "at": v}) == "":
				_mode = &""
		&"kmove":
			if _k_from < 0:
				if TableKnights.acting_knights(game, human).has(v):
					_k_from = v
			elif _spots(what).has(v):
				var from: int = _k_from
				_k_from = -1
				_mode = &""
				send({"p": human, "verb": "knight_move", "from": from, "at": v})
			else:
				_k_from = -1
		&"card":
			if _card_need() == &"vertex" and _card_opts.has(v):
				_card_give(v)


## Gli angoli che si possono toccare adesso.
func _spots(what: StringName) -> PackedInt32Array:
	var g: TableGame = game
	match what:
		&"spot":
			return g.free_spots()
		&"outpost":
			return g.outpost_spots(human)
		&"city":
			return g.city_spots(human)
		&"port":
			return TableExplorers.spaceport_spots(g, human)
		&"p_sack", &"p_metropolis", &"p_relocate":
			return TableKnights.pending_spots(g)
		&"knight":
			if TableKnights.knight_count(g, human, 1) >= TableKnights.KNIGHTS_PER_RANK:
				return PackedInt32Array()
			return TableKnights.knight_spots(g, human)
		&"promote":
			return TableKnights.promotable(g, human)
		&"activate":
			return TableKnights.inactive_knights(g, human)
		&"wall":
			return TableKnights.wall_spots(g, human)
		&"chase":
			var out := PackedInt32Array()
			for v: int in TableKnights.acting_knights(g, human):
				if TableKnights.can_chase(g, human, v):
					out.append(v)
			return out
		&"kmove":
			if _k_from < 0:
				return TableKnights.acting_knights(g, human)
			var reach: PackedInt32Array = TableKnights.knight_moves(g, human, _k_from)
			reach.append_array(TableKnights.knight_displaces(g, human, _k_from))
			return reach
		&"card":
			if _card_need() == &"vertex":
				return _card_opts
	return PackedInt32Array()


# ---------------- Città e Cavalieri: le carte progresso ----------------

## Si comincia a giocare una carta: quello che le serve si chiede un passo alla volta.
func play_progress(kind: int) -> void:
	_panel = &""
	_note = ""
	_mode = &""
	_card = {"kind": kind}
	_card_advance()


## Il prossimo dato che manca alla carta: [chiave del comando, come si sceglie].
func _card_next() -> Array:
	if _card.is_empty():
		return ["", &""]
	match TableKnights.PROGRESS_INPUT[int(_card["kind"])]:
		"dice":
			if not _card.has("a"):
				return ["a", &"dice"]
			if not _card.has("b"):
				return ["b", &"dice"]
		"track":
			if not _card.has("a"):
				return ["a", &"track"]
		"at:wall", "at:outpost", "at:knight":
			if not _card.has("at"):
				return ["at", &"vertex"]
		"at:hex", "at:raider":
			if not _card.has("at"):
				return ["at", &"hex"]
		"swap":
			if not _card.has("a"):
				return ["a", &"hex"]
			if not _card.has("b"):
				return ["b", &"hex"]
		"knights":
			if not _card.has("a"):
				return ["a", &"vertex"]
			if not _card.has("b"):
				return ["b", &"vertex"]
		"res":
			if not _card.has("a"):
				return ["a", &"res"]
		"good":
			if not _card.has("a"):
				return ["a", &"good"]
		"card":
			if not _card.has("a"):
				return ["a", &"anycard"]
		"take2":
			if not _card.has("victim"):
				return ["victim", &"player"]
			if not _card.has("a"):
				return ["a", &"theirs"]
			if not _card.has("b"):
				return ["b", &"theirs"]
		"defect":
			if not _card.has("at"):
				return ["at", &"vertex"]
			if not _card.has("b"):
				return ["b", &"vertex"]
		"untrail":
			if not _card.has("at"):
				return ["at", &"edge"]
			if not _card.has("b"):
				return ["b", &"edge"]
		"peek":
			if not _card.has("victim"):
				return ["victim", &"player"]
			if not _card.has("a"):
				return ["a", &"theircards"]
	return ["", &""]


func _card_need() -> StringName:
	var step: StringName = _card_next()[1]
	return step


## Si può saltare il passo in corso (la seconda Sentinella, la propria dopo una Diserzione, la rotta da rimettere)?
func _card_optional() -> bool:
	if _card.is_empty():
		return false
	var key: String = _card_next()[0]
	var input: String = TableKnights.PROGRESS_INPUT[int(_card["kind"])]
	return key == "b" and (input == "knights" or input == "defect" or input == "untrail")


func _card_cmd() -> Dictionary:
	var cmd: Dictionary = {"p": human, "verb": "progress"}
	cmd.merge(_card)
	return cmd


## Prepara il passo che viene: i bersagli possibili, o il comando se non manca più niente.
func _card_advance() -> void:
	var g: TableGame = game
	for guard: int in 6:
		var next: Array = _card_next()
		var key: String = next[0]
		var step: StringName = next[1]
		if key == "":
			var cmd: Dictionary = _card_cmd()
			var why: String = TableKnights.progress_why(g, human, cmd)
			_card = {}
			_card_opts = PackedInt32Array()
			if why != "":
				_note = why
			else:
				send(cmd)
			return
		var kind: int = int(_card["kind"])
		var input: String = TableKnights.PROGRESS_INPUT[kind]
		_card_opts = PackedInt32Array()
		if input == "untrail" and key == "b" and g.edge_owner[int(_card["at"])] != human:
			_card["b"] = -1
			continue
		if input == "take2" and key == "b" and g.hand_total(int(_card["victim"])) <= 1:
			_card["b"] = -1
			continue
		if step != &"vertex" and step != &"hex" and step != &"edge" and step != &"player" and step != &"track":
			return
		if key == "b":
			# L'ultimo dato: si provano tutti i posti e restano quelli che le regole accettano.
			var count: int = g.board.hexes.size() if step == &"hex" else (g.board.edge_a.size() if step == &"edge" else g.board.vertex_pos.size())
			var probe: Dictionary = _card_cmd()
			for i: int in count:
				probe["b"] = i
				if not (input != "defect" and int(_card.get("a", -9)) == i) and TableKnights.progress_why(g, human, probe) == "":
					_card_opts.append(i)
		else:
			_card_opts = TableKnights.progress_targets(g, human, kind)
		if not _card_opts.is_empty():
			return
		if _card_optional():
			_card[key] = -1
			continue
		_note = "%s: adesso non c'è niente su cui usarla." % TableKnights.PROGRESS_NAMES[kind]
		_card = {}
		return


func _card_give(value: int) -> void:
	var key: String = _card_next()[0]
	if key == "":
		return
	_card[key] = value
	_card_advance()


## Le carte che il rivale scelto ha in mano, tolta quella già presa (Mediatore).
func _their_cards(i: int) -> int:
	var victim: int = int(_card.get("victim", -1))
	if victim < 0:
		return 0
	return TableKnights.held(game, victim, i) - (1 if int(_card.get("a", -1)) == i else 0)


func tap_edge(e: int) -> void:
	match need():
		&"first_trail":
			send({"p": human, "verb": "ship" if _ship_wanted() else "trail", "at": e})
		&"trail":
			send({"p": human, "verb": "build_trail", "at": e})
		&"ship":
			var keep: bool = game.free_trails > 1
			_keep_ship = keep and online
			send({"p": human, "verb": "build_ship", "at": e})
			if keep and _note == "" and not online:
				_mode = &"ship"
		&"card":
			if _card_need() == &"edge" and _card_opts.has(e):
				_card_give(e)
		&"xship":
			send({"p": human, "verb": "build_ship", "at": e})
		&"move":
			if _move_from < 0:
				if game.movable_ships(human).has(e):
					_move_from = e
			elif game.ship_moves(human, _move_from).has(e):
				var from: int = _move_from
				_move_from = -1
				send({"p": human, "verb": "move_ship", "from": from, "at": e})
			else:
				_move_from = -1


## Vero quando in fondazione si è scelta la Navetta e c'è davvero un lato sul Vuoto per farla partire.
func _ship_wanted() -> bool:
	return _ship_first and game.expansion > 0 and not game.setup_ship_edges().is_empty()


func tap_hex(h: int) -> void:
	if need() == &"xhex":
		if _xhex_opts.has(h):
			_mode = &""
			ship_do(_xhex_verb, h)
		return
	if need() == &"raider" and game.expansion == TableExplorers.ID and game.board.sea[h] == 0:
		_note = "Il Corsaro sta nel Vuoto: tocca una casella di Vuoto."
		return
	if need() == &"card":
		if _card_need() == &"hex" and _card_opts.has(h):
			_card_give(h)
		return
	if need() == &"raider" and game.expansion > 0 and game.board.sea[h] == 1:
		# Nel Vuoto va il Corsaro.
		if not game.can_pirate():
			_note = "Ora il Corsaro non può muoversi: tocca una casella di terra per il Razziatore."
			return
		if not game.pirate_allowed(h):
			_note = "Il Corsaro deve cambiare casella."
			return
		var prey: PackedInt32Array = game.pirate_victims(h, human)
		if prey.size() <= 1:
			send({"p": human, "verb": "pirate", "at": h, "victim": prey[0] if prey.size() == 1 else -1})
		else:
			_raid_hex = h
			_raid_pirate = true
		return
	_raid_pirate = false
	if need() != &"raider" or not game.raider_allowed(h):
		if need() == &"raider" and h == game.banned_hex:
			_note = "Stasi gravitazionale: il Razziatore non può tornare su quella casella."
		elif need() == &"raider":
			_note = "Il Razziatore deve cambiare casella: tocca una casella con il bordo verde." if h == game.raider_hex else "Lì il Razziatore non può andare: tocca una casella con il bordo verde."
		return
	var victims: PackedInt32Array = game.raider_victims(h, human)
	if victims.size() <= 1:
		send({"p": human, "verb": "raider", "at": h, "victim": victims[0] if victims.size() == 1 else -1})
	else:
		_raid_hex = h


func tap_player(p: int) -> void:
	if need() == &"card":
		if _card_need() == &"player" and _card_opts.has(p):
			_card_give(p)
		return
	if need() == &"victim" and _victims().has(p):
		var hex: int = _raid_hex
		_raid_hex = -1
		send({"p": human, "verb": "pirate" if _raid_pirate else "raider", "at": hex, "victim": p})
		_raid_pirate = false


## Chi si può derubare sulla casella scelta: dal Corsaro o dal Razziatore.
func _victims() -> PackedInt32Array:
	if _raid_hex < 0:
		return PackedInt32Array()
	return game.pirate_victims(_raid_hex, human) if _raid_pirate else game.raider_victims(_raid_hex, human)


## I lati che si possono toccare adesso.
func _open_edges(what: StringName) -> PackedInt32Array:
	match what:
		&"first_trail":
			return game.setup_ship_edges() if _ship_wanted() else game.setup_edges()
		&"trail":
			return game.trail_edges(human)
		&"ship":
			return game.ship_edges(human)
		&"xship":
			return TableExplorers.ship_edges(game, human)
		&"move":
			return game.movable_ships(human) if _move_from < 0 else game.ship_moves(human, _move_from)
	return PackedInt32Array()


func tap_resource(r: int) -> void:
	var cav: bool = game.expansion == 2
	match need():
		&"gold":
			send({"p": human, "verb": "gold", "res": r})
		&"p_pick":
			send({"p": human, "verb": "pick", "res": r})
		&"card":
			var step: StringName = _card_need()
			if (step == &"res" and r < 5) or (step == &"good" and r >= 5) or step == &"anycard":
				_card_give(r)
		&"discard":
			var own: int = TableKnights.held(game, human, r) if cav else game.hand[human][r]
			if _discard[r] < own:
				_discard[r] += 1
			var total: int = 0
			for n: int in _discard:
				total += n
			if total >= game.discard_need[human]:
				var cmd: Dictionary = {"p": human, "verb": "discard", "cards": Array(_discard.slice(0, 5))}
				if cav:
					cmd["goods"] = Array(_discard.slice(5, 8))
				_discard.fill(0)
				send(cmd)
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
	_move_from = -1
	_k_from = -1
	_ship_sel = -1
	_sail_queue.clear()
	_mode = &"" if _mode == mode else mode


# ---------------- Pirati ed Esploratori: le Navette ----------------

## Vero quando la persona è di turno, ha tirato e può muovere le sue Navette.
func _sea_turn() -> bool:
	return game != null and game.expansion == TableExplorers.ID and human >= 0 and TableExplorers.my_main(game, human)


## Che cosa può fare la Navetta scelta (vuoto se non ce n'è una).
func _ship_info() -> Dictionary:
	if game == null or game.expansion != TableExplorers.ID or _ship_sel < 0 or _ship_sel >= game.xship_owner.size():
		return {}
	if game.xship_owner[_ship_sel] != human or not _sea_turn():
		return {}
	return TableExplorers.ship_actions(game, human, _ship_sel)


## Un tocco sulla plancia durante il proprio turno: sceglie una Navetta, la muove o fa scendere il Pioniere.
func tap_sea(at: Vector2, v: int, e: int) -> void:
	var g: TableGame = game
	var b: TableBoard = g.board
	_note = ""
	var info: Dictionary = _ship_info()
	if not info.is_empty() and _sail_queue.is_empty():
		var land: PackedInt32Array = info["land"]
		if v >= 0 and land.has(v) and (e < 0 or at.distance_to(_point(b.vertex_pos[v])) <= at.distance_to(_point(b.edge_mid(e))) + _side * 0.12):
			send({"p": human, "verb": "land", "ship": _ship_sel, "at": v})
			return
		if e >= 0 and e != g.xship_edge[_ship_sel]:
			var paid: PackedInt32Array = info["tribute_steps"]
			var reach: PackedInt32Array = info["reach"]
			if reach.has(e):
				_sail_queue = TableExplorers.ship_path(g, _ship_sel, e)
				_sail_wait = 0.0
				_sail_next()
				return
			if paid.has(e):
				send({"p": human, "verb": "sail", "ship": _ship_sel, "to": e, "tribute": true})
				return
	if e >= 0:
		var mine := PackedInt32Array()
		for k: int in g.xship_owner.size():
			if g.xship_owner[k] == human and g.xship_edge[k] == e:
				mine.append(k)
		if not mine.is_empty():
			_ship_sel = mine[(mine.find(_ship_sel) + 1) % mine.size()]
			_sail_queue.clear()
			return
	_ship_sel = -1
	_sail_queue.clear()


## Manda il prossimo passo della rotta scelta; si ferma se la Navetta non può più andare avanti.
func _sail_next() -> void:
	if _sail_queue.is_empty():
		return
	var to: int = _sail_queue[0]
	_sail_queue.remove_at(0)
	if _ship_info().is_empty() or game.xship_moves[_ship_sel] <= 0 or not TableExplorers.sail_steps(game, _ship_sel).has(to) or TableExplorers.needs_tribute(game, _ship_sel, to):
		_sail_queue.clear()
		return
	if send({"p": human, "verb": "sail", "ship": _ship_sel, "to": to}) != "":
		_sail_queue.clear()


## Un comando della Navetta scelta.
## Con una sola casella possibile si agisce subito; con più caselle si tocca quella voluta.
func _ship_hex(verb: String, opts: PackedInt32Array) -> void:
	if opts.size() == 1:
		ship_do(verb, opts[0])
		return
	_xhex_verb = verb
	_xhex_opts = opts
	_mode = &"xhex"


func ship_do(verb: String, hex: int = -1) -> void:
	if _ship_sel < 0:
		return
	var cmd: Dictionary = {"p": human, "verb": verb, "ship": _ship_sel}
	if hex >= 0:
		cmd["hex"] = hex
	send(cmd)


func _ship_message(info: Dictionary) -> String:
	var cargo: PackedInt32Array = info["cargo"]
	var names: PackedStringArray = []
	for c: int in cargo:
		names.append(TableExplorers.CARGO_NAMES[c])
	var text: String = "Navetta: %d passi" % int(info["moves"])
	text += (", a bordo %s." % ", ".join(names)) if not names.is_empty() else ", stiva vuota."
	var land: PackedInt32Array = info["land"]
	var reach: PackedInt32Array = info["reach"]
	var paid: PackedInt32Array = info["tribute_steps"]
	if not land.is_empty():
		text += " Tocca un cerchio verde: lì scende il Pioniere."
	elif not reach.is_empty():
		text += " Tocca un lato verde per muoverla."
	elif not paid.is_empty():
		text += " Il Corsaro sbarra la strada: i lati viola costano 1 Credito."
	else:
		text += " Per oggi è ferma: usa i pulsanti qui sotto."
	return text


func _tile_art(t: int) -> Texture2D:
	match t:
		TableBoard.Terrain.UNKNOWN:
			return TILE_UNKNOWN
		TableBoard.Terrain.LAIR:
			return TILE_LAIR
		TableBoard.Terrain.COLONY:
			return TILE_COLONY
	return TILES[mini(t, TILES.size() - 1)]


## Una targhetta con una scritta, centrata in un punto.
func _tag(c: Vector2, text: String, tone: Color) -> void:
	var wide: float = _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10.0
	var rect := Rect2(c - Vector2(wide * 0.5, 7.0), Vector2(wide, 14.0))
	_box(rect, Color(0.02, 0.03, 0.05, 0.92), Color(tone, 0.7), 4)
	_say(rect.position + Vector2(0, 10.5), text, 8, tone, true, HORIZONTAL_ALIGNMENT_CENTER, wide)


## Quello che sta sopra una casella con Pirati ed Esploratori: settore coperto, Covo, Colonia, Consiglio.
func _draw_sector(h: int, t: int, center: Vector2) -> void:
	var g: TableGame = game
	var b: TableBoard = g.board
	if t == TableBoard.Terrain.UNKNOWN:
		_say(center + Vector2(-_side, _side * 0.22), "?", 22, Color(0.75, 0.85, 1.0, 0.55), true, HORIZONTAL_ALIGNMENT_CENTER, _side * 2.0)
	elif t == TableBoard.Terrain.LAIR:
		_tag(center + Vector2(0, -_side * 0.42), "COVO", MISSION_COLORS[0])
		var crews: PackedInt32Array = g.lair_crews[h]
		for k: int in TableExplorers.LAIR_CREWS:
			var at: Vector2 = center + Vector2((k - 1) * _side * 0.36, _side * 0.12)
			draw_circle(at, _side * 0.15, Color(0, 0, 0, 0.8))
			if k < crews.size():
				draw_circle(at, _side * 0.11, colors[crews[k]])
			else:
				draw_arc(at, _side * 0.11, 0.0, TAU, 14, Color(1, 1, 1, 0.45), 1.2, true)
	elif t == TableBoard.Terrain.COLONY:
		_tag(center + Vector2(0, -_side * 0.42), "COLONIA", MISSION_COLORS[2])
		if b.perk[h] >= 0:
			_tag(center + Vector2(0, _side * 0.02), TableExplorers.PERK_NAMES[b.perk[h]].to_upper(), INK)
		var shown: int = 0
		for p: int in g.players:
			if (g.colony_crew[h] >> p) & 1 == 1:
				draw_circle(center + Vector2((shown - 1.5) * _side * 0.26, _side * 0.44), _side * 0.1, Color(0, 0, 0, 0.8))
				draw_circle(center + Vector2((shown - 1.5) * _side * 0.26, _side * 0.44), _side * 0.075, colors[p])
				shown += 1
	if h == b.council_hex:
		draw_arc(center, _side * 0.78, 0.0, TAU, 32, Color(GOLD, 0.85), 2.0, true)
		_tag(center + Vector2(0, _side * 0.62), "CONSIGLIO", GOLD)


## Le Navette di Pirati ed Esploratori: una pedina per Navetta sul suo lato, con il carico sopra.
func _draw_ships(pulse: float) -> void:
	var g: TableGame = game
	var b: TableBoard = g.board
	var info: Dictionary = _ship_info()
	if not info.is_empty() and _mode == &"":
		var reach: PackedInt32Array = info["reach"]
		var paid: PackedInt32Array = info["tribute_steps"]
		var land: PackedInt32Array = info["land"]
		for e: int in reach:
			var a0: Vector2 = _point(b.vertex_pos[b.edge_a[e]])
			var c0: Vector2 = _point(b.vertex_pos[b.edge_b[e]])
			draw_line(a0.lerp(c0, 0.18), c0.lerp(a0, 0.18), Color(0, 0, 0, 0.6), 9.0, true)
			draw_line(a0.lerp(c0, 0.18), c0.lerp(a0, 0.18), Color(GREEN, 0.5 + 0.45 * pulse), 6.0, true)
		for e: int in paid:
			var a1: Vector2 = _point(b.vertex_pos[b.edge_a[e]])
			var c1: Vector2 = _point(b.vertex_pos[b.edge_b[e]])
			draw_line(a1.lerp(c1, 0.18), c1.lerp(a1, 0.18), Color(0, 0, 0, 0.6), 9.0, true)
			draw_line(a1.lerp(c1, 0.18), c1.lerp(a1, 0.18), Color(1.0, 0.4, 0.9, 0.5 + 0.45 * pulse), 6.0, true)
		for v: int in land:
			draw_circle(_point(b.vertex_pos[v]), 4.0, Color(0, 0, 0, 0.5))
			draw_arc(_point(b.vertex_pos[v]), 7.0 + 2.5 * pulse, 0.0, TAU, 16, Color(GREEN, 0.5 + 0.5 * pulse), 2.5, true)
	var stacked: Dictionary[int, int] = {}
	for k: int in g.xship_owner.size():
		var o: int = g.xship_owner[k]
		var e2: int = g.xship_edge[k]
		if o < 0 or e2 < 0:
			continue
		var n: int = stacked.get(e2, 0)
		stacked[e2] = n + 1
		var a: Vector2 = _point(b.vertex_pos[b.edge_a[e2]])
		var c: Vector2 = _point(b.vertex_pos[b.edge_b[e2]])
		var dir: Vector2 = (c - a).normalized()
		var slot: float = ceilf(n / 2.0) * (1.0 if n % 2 == 1 else -1.0)
		var target: Vector2 = (a + c) * 0.5 + Vector2(-dir.y, dir.x) * slot * _side * 0.36
		var cur: Vector2 = _ship_at.get(k, target)
		cur = cur.lerp(target, 0.28) if cur.distance_to(target) < _side * 6.0 else target
		_ship_at[k] = cur
		var held: bool = k == _ship_sel and not info.is_empty()
		var hue: Color = colors[o]
		var coat: Color = Color.from_hsv(hue.h, minf(1.0, hue.s * 1.4 + 0.1), hue.v).lerp(Color.WHITE, 0.12)
		var long: float = a.distance_to(c) * 0.82
		var body := Vector2(long, long * ART_SHIP.get_height() / ART_SHIP.get_width())
		if held:
			draw_arc(cur, _side * (0.62 + 0.06 * pulse), 0.0, TAU, 28, Color(LAMP, 0.9), 2.5, true)
		draw_set_transform(cur, dir.angle())
		if SpriteSet.has("ship"):
			SpriteSet.draw(self, "ship", "idle", 0.0, Vector2.ZERO, a.distance_to(c), Color.WHITE if held else coat)
		else:
			for off: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
				draw_texture_rect(ART_SHIP, Rect2(-body * 0.5 + off, body), false, Color(0, 0, 0, 0.85))
			draw_texture_rect(ART_SHIP, Rect2(-body * 0.5, body), false, Color.WHITE if held else coat)
		draw_set_transform(Vector2.ZERO)
		# Il carico: una pastiglia per ogni cosa a bordo.
		var cargo: PackedInt32Array = g.xship_cargo[k]
		for i: int in cargo.size():
			var at: Vector2 = cur + Vector2((i - (cargo.size() - 1) * 0.5) * _side * 0.42, -_side * 0.4)
			draw_circle(at, _side * 0.21, Color(0.02, 0.03, 0.05, 0.92))
			draw_arc(at, _side * 0.21, 0.0, TAU, 16, Color(hue, 0.9), 1.2, true)
			var art: Texture2D = CARGO_ART[cargo[i]]
			var tall: float = _side * 0.3
			var icon := Vector2(tall * art.get_width() / art.get_height(), tall)
			if icon.x > tall:
				icon = Vector2(tall, tall * art.get_height() / art.get_width())
			draw_texture_rect(art, Rect2(at - icon * 0.5, icon), false)


## Il dock di Pirati ed Esploratori: costruzioni sopra; scambi, Crediti, missioni e fine turno sotto.
func _draw_explorer_dock(what: StringName, top: float, w: float) -> void:
	var g: TableGame = game
	var info: Dictionary = _ship_info()
	var bw: float = (w - 18.0) / 4.0
	if what == &"" and not info.is_empty():
		# Una Navetta è scelta: quello che può fare dove si trova.
		var unload: PackedInt32Array = info["unload"]
		var trade: PackedInt32Array = info["trade"]
		var load: PackedInt32Array = info["load"]
		_button(Rect2(8.0, top, bw, 54.0), "Pioniere", bool(info["settler"]), ship_do.bind("settler"), false, TableExplorers.COST_SETTLER, false, &"outpost")
		_button(Rect2(8.0 + (bw + 6.0), top, bw, 54.0), "Equip.", bool(info["crew"]), ship_do.bind("crew"), false, TableExplorers.COST_CREW, false, &"knight")
		_button(Rect2(8.0 + 2.0 * (bw + 6.0), top, bw, 54.0), "Combatti", bool(info["fight"]), ship_do.bind("fight"), false, [], bool(info["fight"]))
		_button(Rect2(8.0 + 3.0 * (bw + 6.0), top, bw, 54.0), "Chiudi", true, func() -> void:
			_ship_sel = -1
			_sail_queue.clear())
		_button(Rect2(8.0, top + 60.0, bw, 52.0), "Al Covo", not unload.is_empty(), func() -> void: _ship_hex("unload_crew", unload), false, [], not unload.is_empty())
		_button(Rect2(8.0 + (bw + 6.0), top + 60.0, bw, 52.0), "Commercia", not trade.is_empty(), func() -> void: _ship_hex("trade_crew", trade), false, [], not trade.is_empty())
		_button(Rect2(8.0 + 2.0 * (bw + 6.0), top + 60.0, bw, 52.0), "Carica", not load.is_empty(), func() -> void: _ship_hex("load", load), false, [], not load.is_empty())
		_button(Rect2(8.0 + 3.0 * (bw + 6.0), top + 60.0, bw, 52.0), "Consegna", bool(info["deliver"]), ship_do.bind("deliver"), bool(info["deliver"]))
		return
	var route_cost: Array[int] = g.trail_cost(human)
	_button(Rect2(8.0, top, bw, 54.0), "Rotta", g.trails_left[human] > 0 and g.can_pay(human, route_cost),
		arm.bind(&"trail"), false, route_cost, what == &"trail", &"trail")
	_button(Rect2(8.0 + (bw + 6.0), top, bw, 54.0), "Avamp.", g.outposts_left[human] > 0 and g.can_pay(human, TableGame.COST_OUTPOST),
		arm.bind(&"outpost"), false, TableGame.COST_OUTPOST, what == &"outpost", &"outpost")
	_button(Rect2(8.0 + 2.0 * (bw + 6.0), top, bw, 54.0), "Spaziop.", g.can_pay(human, TableExplorers.COST_SPACEPORT) and not TableExplorers.spaceport_spots(g, human).is_empty(),
		arm.bind(&"port"), false, TableExplorers.COST_SPACEPORT, what == &"port", &"city")
	_button(Rect2(8.0 + 3.0 * (bw + 6.0), top, bw, 54.0), "Navetta", TableExplorers.ship_count(g, human) < TableExplorers.SHIPS_MAX and g.can_pay(human, TableExplorers.COST_SHIP) and not TableExplorers.ship_edges(g, human).is_empty(),
		arm.bind(&"xship"), false, TableExplorers.COST_SHIP, what == &"xship", &"ship")
	var open := func(panel: StringName) -> void:
		_mode = &""
		_ship_sel = -1
		_note = ""
		_trade_note = ""
		_give = [0, 0, 0, 0, 0]
		_take = [0, 0, 0, 0, 0]
		_panel = panel
	_button(Rect2(8.0, top + 60.0, bw, 52.0), "Scambia", true, open.bind(&"trade"))
	_button(Rect2(8.0 + (bw + 6.0), top + 60.0, bw, 52.0), "Crediti %d" % g.credits[human], true, open.bind(&"credits"), false, [], g.credits[human] >= TableExplorers.CREDIT_PRICE)
	_button(Rect2(8.0 + 2.0 * (bw + 6.0), top + 60.0, bw, 52.0), "Missioni", true, open.bind(&"missions"))
	_button(Rect2(8.0 + 3.0 * (bw + 6.0), top + 60.0, bw, 52.0), "Fine", true, func() -> void:
		_mode = &""
		_ship_sel = -1
		send({"p": human, "verb": "end"}), true)


## I Crediti: quanti ne hai e che cosa comprano.
func _draw_credits() -> void:
	var g: TableGame = game
	var rect: Rect2 = _open_panel(262.0, "Crediti")
	draw_texture_rect(ART_CREDIT, Rect2(rect.position + Vector2(20, 58), Vector2(44, 44 * ART_CREDIT.get_height() / ART_CREDIT.get_width())), false)
	_say(rect.position + Vector2(72, 92), str(g.credits[human]), 28, GOLD, true)
	_say(rect.position + Vector2(118, 76), "%d Crediti = 1 risorsa a scelta." % TableExplorers.CREDIT_PRICE, 12, INK)
	_say(rect.position + Vector2(118, 94), "Ne prendi 1 quando un tiro non ti dà niente.", 10, DIM, false, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 130.0)
	var bw: float = (rect.size.x - 40.0 - 24.0) / 5.0
	for r: int in TableBoard.RES_COUNT:
		var cell := Rect2(rect.position.x + 20.0 + r * (bw + 6.0), rect.position.y + 118.0, bw, 124.0)
		var ok: bool = _sea_turn() and g.credits[human] >= TableExplorers.CREDIT_PRICE and g.bank[r] > 0
		_button(cell, "", ok, func() -> void: send({"p": human, "verb": "credit_buy", "res": r}))
		draw_res(cell.position + Vector2(cell.size.x * 0.5, 40.0), r, 13.0, Color(1, 1, 1, 1.0 if ok else 0.45))
		_say(cell.position + Vector2(0, 88), TableBoard.RES_NAMES[r], 9, INK if ok else DIM, false, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x)
		_say(cell.position + Vector2(0, 108), "hai %d" % g.hand[human][r], 10, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x)


## Le missioni: i punti di ognuno, chi ha l'Encomio, i vantaggi presi nelle Colonie.
func _draw_missions() -> void:
	var g: TableGame = game
	var rect: Rect2 = _open_panel(476.0, "Missioni")
	var y: float = rect.position.y + 60.0
	for m: int in TableExplorers.MISSION_NAMES.size():
		var on: bool = TableExplorers.mission_on(g, m)
		var row := Rect2(rect.position.x + 14.0, y, rect.size.x - 28.0, 104.0)
		_glass(row, Color(0.03, 0.045, 0.07, 1.0), Color(MISSION_COLORS[m], 0.55 if on else 0.12), false, 8)
		_say(row.position + Vector2(12, 21), TableExplorers.MISSION_NAMES[m].to_upper(), 13, MISSION_COLORS[m] if on else DIM, true)
		y += 110.0
		if not on:
			_say(row.position + Vector2(12, 44), "Non in gioco in questa partita.", 11, DIM)
			continue
		var holder: int = TableExplorers.encomio(g, m)
		_say(row.position + Vector2(0, 21), "Encomio +1: %s" % (g.names[holder] if holder >= 0 else "nessuno"), 10, GOLD if holder >= 0 else DIM, holder >= 0, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 12.0)
		draw_multiline_string(_font, row.position + Vector2(12, 38), TableExplorers.MISSION_TEXT[m], HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 24.0, 10, 3, DIM)
		var cw: float = (row.size.x - 24.0) / g.players
		for p: int in g.players:
			var at: Vector2 = row.position + Vector2(12.0 + p * cw, 94.0)
			draw_circle(at + Vector2(5, -4), 4.0, colors[p])
			_say(at + Vector2(14, 0), "%s %d" % [g.names[p].substr(0, 6), g.mission_points[p][m]], 11, INK if p == human else DIM, p == human)
	var mine: PackedStringArray = []
	for k: int in TableExplorers.PERK_NAMES.size():
		if TableExplorers.has_perk(g, human, k):
			mine.append(TableExplorers.PERK_NAMES[k])
	_say(Vector2(rect.position.x + 22.0, y + 16.0), "I tuoi vantaggi: %s" % (", ".join(mine) if not mine.is_empty() else "nessuno (si prendono commerciando nelle Colonie)"), 11, INK, false, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 44.0)
	_say(Vector2(rect.position.x + 22.0, y + 36.0), "Meta %d punti · ne hai %d · Crediti %d" % [g.goal, g.points(human), g.credits[human]], 11, DIM)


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
	# In rete la partita va avanti anche dietro il menu o l'Universo condiviso: chi guida muove i bot.
	if game == null or (not visible and not online):
		return
	_time += delta
	_layout()
	# Una scelta da fare sulla plancia (Metropoli, Sentinella scacciata) chiude il pannello che la coprirebbe.
	if _panel != &"" and human >= 0:
		var asked: StringName = need()
		if asked == &"p_metropolis" or asked == &"p_relocate" or asked == &"p_sack":
			_panel = &""
	_sync_board()
	if bot_delay >= 0.2 and (_time - _bang_time < BANG_SECS or _time - _build_time < BUILD_SECS):
		# Durante il Big Bang e il montaggio della mappa nessuno muove; i colpi del montaggio hanno il loro suono.
		var built: float = _time - _build_time
		var step: int = 0 if built < 0.5 else (1 if built < 0.9 else (2 if built < 1.3 else (3 if built < 2.3 else 4)))
		if _time - _build_time < BUILD_SECS and step > _build_step:
			_build_step = step
			_sound(&"beep" if step == 4 else &"click")
		queue_redraw()
		return
	var ground: ShaderMaterial = _ground.material as ShaderMaterial
	ground.set_shader_parameter(&"style", 2 if tile_style == 1 else 0)
	ground.set_shader_parameter(&"rect_size", size)
	ground.set_shader_parameter(&"origin", _origin)
	ground.set_shader_parameter(&"side", _side)
	ground.set_shader_parameter(&"raider", _cell(game.raider_hex) if game.raider_hex >= 0 and game.expansion == 0 and not game.board.big else -1)
	if online and net_pending > 0 and _time - _pending_since > 10.0:
		# Un comando perso per strada non deve fermare la partita.
		net_pending = 0
	if _ship_sel >= 0 and (game.expansion != TableExplorers.ID or game.actor() != human or game.phase != TableGame.Phase.MAIN):
		_ship_sel = -1
		_sail_queue.clear()
	if not _sail_queue.is_empty():
		# La Navetta fa un passo alla volta: il prossimo parte quando il precedente è arrivato.
		if _note != "":
			_sail_queue.clear()
		elif not (online and net_pending > 0):
			_sail_wait += delta
			if _sail_wait >= 0.16:
				_sail_wait = 0.0
				_sail_next()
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
			if why != "":
				var rescue: Dictionary = _bot_rescue(p)
				if not rescue.is_empty():
					game.command(rescue)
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
	if _seen_levels.size() != game.vertex_level.size() or _seen_edges.size() != game.edge_owner.size():
		# La plancia è appena nata (con un'espansione è più grande): niente da confrontare.
		_seen_levels = game.vertex_level.duplicate()
		_seen_edges = game.edge_owner.duplicate()
	for v: int in b.vertex_pos.size():
		if game.vertex_level[v] != _seen_levels[v]:
			_pops.append({"at": b.vertex_pos[v], "t0": _time, "color": colors[game.vertex_owner[v]], "big": game.vertex_level[v] == 2})
			_born_vertex[v] = _time
	for e: int in b.edge_a.size():
		if game.edge_owner[e] != _seen_edges[e] and game.edge_owner[e] >= 0:
			_pops.append({"at": b.edge_mid(e), "t0": _time, "color": colors[game.edge_owner[e]], "big": false})
			_born_edge[e] = _time
	if game.expansion == 2 and game.attacks != _attack_seen:
		_attack_seen = game.attacks
		_attack_time = _time
		_sound(&"raid")
	if game.raider_hex != _seen_raider and game.raider_hex >= 0:
		_pops.append({"at": b.hex_center(game.raider_hex), "t0": _time, "color": RED, "big": true})
		_raider_left = _seen_raider
		_raider_since = _time
		_sound(&"raid")
	if game.expansion == TableExplorers.ID:
		if game.reveal_serial != _reveal_seen:
			_reveal_seen = game.reveal_serial
			if game.last_reveal.x >= 0:
				_pops.append({"at": b.hex_center(game.last_reveal.x), "t0": _time, "color": colors[clampi(game.last_reveal.y, 0, 3)], "big": true})
				_sound(&"whoosh")
		var fought: String = str(game.last_fight)
		if fought != _fight_seen:
			_fight_seen = fought
			if not game.last_fight.is_empty():
				_fight_time = _time
				_sound(&"raid")
	var told: String = str(game.last_event.get("text", "")) + str(game.last_event.get("turn", ""))
	if told != _event_seen:
		_event_seen = told
		_event_time = _time
	_seen_levels = game.vertex_level.duplicate()
	_seen_edges = game.edge_owner.duplicate()
	_seen_raider = game.raider_hex
	if game.roll_serial == _seen_roll:
		return
	_seen_roll = game.roll_serial
	_roll_time = _time
	_sound(&"dice")
	for gain: Vector4i in game.last_gains:
		var to: Vector2 = _res_pos[gain.z] if gain.y == human else _chip_pos[gain.y]
		_fly.append({"from": _point(game.board.hex_center(gain.x)), "to": to, "res": gain.z, "t0": _time + 0.25})


func _layout() -> void:
	_text_top = size.y - 182.0
	_dice_top = _text_top - 52.0
	_area = Rect2(8.0, 148.0, size.x - 16.0, _dice_top - 150.0)
	if game != null and game.board != _fit_board:
		_fit_board = game.board
		_fit_box = _board_box(game.board)
	# La plancia riempie il riquadro (larghezza o altezza, quella che finisce prima), centrata sulle sue caselle.
	var fit: float = minf(_area.size.x / _fit_box.size.x, _area.size.y / _fit_box.size.y)
	_side = fit * _zoom
	# La plancia si sposta sempre col dito: ingrandita fino ai bordi, intera di un terzo del riquadro.
	var reach: Vector2 = ((_fit_box.size * _side - _area.size) * 0.5).max(_area.size * 0.3)
	_pan = _pan.clamp(-reach, reach)
	_origin = _area.get_center() - _fit_box.get_center() * _side + _pan


## Il rettangolo (in unità di plancia) che contiene caselle, approdi e gettoni, con un po' di margine.
func _board_box(b: TableBoard) -> Rect2:
	if b == null or b.vertex_pos.is_empty():
		return Rect2(-5, -5, 10, 10)
	var box := Rect2(b.vertex_pos[0], Vector2.ZERO)
	for v: Vector2 in b.vertex_pos:
		box = box.expand(v)
	return box.grow(0.95)


## Ingrandisce la plancia tenendo fermo il punto toccato.
func _zoom_at(at: Vector2, wanted: float) -> void:
	var before: float = _zoom
	_zoom = clampf(wanted, 1.0, ZOOM_MAX)
	if is_equal_approx(before, _zoom):
		return
	var unit: Vector2 = _unpoint(at)
	_layout()
	_pan += at - _point(unit)
	_layout()
	queue_redraw()


## Dal piano della plancia (lato dell'esagono = 1) allo schermo.
func _point(unit: Vector2) -> Vector2:
	return _origin + unit * _side


## Il contrario di _point: dal punto dello schermo al piano della plancia.
func _unpoint(at: Vector2) -> Vector2:
	return (at - _origin) / _side


## Punti di aggancio per gli asset (pedine, rotte). Tutte le misure sono in lati di esagono, così restano uguali
## quando la plancia si sposta o si ingrandisce.
## Avamposto, città, metropoli: larghezza dell'immagine sulla plancia.
const PIECE_WIDTH: Dictionary[StringName, float] = {&"outpost": 0.8, &"city": 1.08, &"metro": 1.3}
## Il punto dell'immagine della pedina che sta esattamente sull'angolo (0..1: metà in larghezza, 2/3 in altezza,
## cioè dove poggia la base dell'edificio disegnato in prospettiva).
const PIECE_PIVOT: Vector2 = Vector2(0.5, 0.66)
## La rotta: spessore, e quanto si ferma prima di ogni angolo (le due estremità finiscono sotto le pedine).
const ROUTE_THICK: float = 0.3
const ROUTE_GAP: float = 0.17


## L'angolo `v` sullo schermo: dove poggia la base di avamposti, città e metropoli.
func vertex_anchor(v: int) -> Vector2:
	return _point(game.board.vertex_pos[v])


## Il lato `e` sullo schermo: origine nel punto di mezzo, asse x lungo il lato (da edge_a a edge_b, lungo quanto il
## lato), asse y perpendicolare della stessa lunghezza. Una rotta si disegna con draw_set_transform su questo.
func edge_anchor(e: int) -> Transform2D:
	var b: TableBoard = game.board
	var a: Vector2 = _point(b.vertex_pos[b.edge_a[e]])
	var c: Vector2 = _point(b.vertex_pos[b.edge_b[e]])
	var along: Vector2 = c - a
	return Transform2D(along, along.orthogonal(), (a + c) * 0.5)


## Il contorno di una casella sullo schermo.
func _hex_ring(h: int, scale: float, grow_out: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c: Vector2 = game.board.hex_center(h) * grow_out
	for corner: Vector2 in HexGrid.corners(Vector2.ZERO, scale):
		out.append(_point(c + corner))
	return out


# ---------------- Tocchi ----------------

func _gui_input(event: InputEvent) -> void:
	if game == null:
		return
	# Due dita: si allarga o si stringe la plancia. Un dito che trascina sposta la plancia ingrandita.
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_fingers[touch.index] = touch.position
		else:
			_fingers.erase(touch.index)
		if _fingers.size() == 2:
			var two: Array = _fingers.values()
			_pinch_from = maxf((two[0] as Vector2).distance_to(two[1] as Vector2), 1.0)
			_pinch_zoom = _zoom
			_dragged = true
		return
	var finger := event as InputEventScreenDrag
	if finger != null:
		_fingers[finger.index] = finger.position
		if _fingers.size() >= 2 and _pinch_from > 0.0:
			var both: Array = _fingers.values()
			var a: Vector2 = both[0]
			var c: Vector2 = both[1]
			_zoom_at((a + c) * 0.5, _pinch_zoom * a.distance_to(c) / _pinch_from)
			_dragged = true
		return
	var gesture := event as InputEventMagnifyGesture
	if gesture != null:
		_zoom_at(gesture.position, _zoom * gesture.factor)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _press_at.x >= 0.0 and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			if not _dragged and motion.position.distance_to(_press_at) > 12.0 and _area.has_point(_press_at):
				_dragged = true
			if _dragged and _fingers.size() < 2:
				_pan += motion.relative
				_layout()
				queue_redraw()
		return
	var click := event as InputEventMouseButton
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP or click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if click.pressed:
			_zoom_at(click.position, _zoom * (1.12 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12))
		accept_event()
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if click.pressed:
		# Il tocco vale quando il dito si alza senza aver trascinato la plancia.
		_press_at = click.position
		_dragged = _fingers.size() >= 2
		return
	var start: Vector2 = _press_at
	_press_at = Vector2(-1, -1)
	if _dragged or start.x < 0.0:
		_dragged = false
		return
	_tap_at(start)


## Un tocco: prima i pulsanti, poi la plancia.
func _tap_at(at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.position = at
	if _time - _build_time < BUILD_SECS:
		# Un tocco salta il montaggio.
		_build_time = -10.0
		return
	if _time - _bang_time < BANG_SECS:
		return
	for k: int in range(_hits.size() - 1, -1, -1):
		var rect: Rect2 = _hits[k]["rect"]
		if rect.has_point(click.position):
			var action: Callable = _hits[k]["action"]
			action.call()
			return
	if not _area.has_point(click.position):
		# Con la lente la plancia passa sotto i riquadri: lì un tocco non sceglie niente di nascosto.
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
	var asked: StringName = need()
	var step: StringName = _card_need() if asked == &"card" else &""
	if step == &"hex":
		var cell: Vector2i = HexGrid.from_point(_unpoint(click.position), 1.0)
		if b.hexes.find(cell) >= 0:
			tap_hex(b.hexes.find(cell))
		return
	if step == &"edge":
		if best_e >= 0:
			tap_edge(best_e)
		return
	if asked == &"" and _sea_turn():
		tap_sea(click.position, best_v, best_e)
		return
	match asked:
		&"spot", &"outpost", &"city", &"port", &"p_sack", &"p_metropolis", &"p_relocate", &"knight", &"promote", &"activate", &"wall", &"chase", &"kmove", &"card":
			if best_v >= 0:
				tap_vertex(best_v)
		&"first_trail", &"trail", &"ship", &"move", &"xship":
			if best_e >= 0:
				tap_edge(best_e)
		&"raider", &"xhex":
			var hex: Vector2i = HexGrid.from_point(_unpoint(click.position), 1.0)
			var h: int = b.hexes.find(hex)
			if h < 0:
				# Un tocco sul bordo o appena fuori: vale la casella più vicina.
				var near: float = _side * 1.1
				for k: int in b.hexes.size():
					var d: float = click.position.distance_to(_point(b.hex_center(k)))
					if d < near:
						near = d
						h = k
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
	var edge: Color = Color(0, 0, 0, 0) if gold else (LAMP if lit else Color(1, 1, 1, 0.12 if enabled else 0.04))
	var fill: Color = AMBER if gold else (Color(0.2, 0.11, 0.0, 1.0) if lit else Color(0.05, 0.07, 0.1, 1.0 if enabled else 0.7))
	_glass(rect, fill, edge, false, int(minf(9.0, rect.size.y * 0.5)))
	if gold and rect.size.x > 90.0:
		_hazard(Rect2(rect.position + Vector2(5, 5), Vector2(14, rect.size.y - 10.0)))
		_hazard(Rect2(Vector2(rect.end.x - 19.0, rect.position.y + 5.0), Vector2(14, rect.size.y - 10.0)))
	var ink: Color = Color("1a1206") if gold else (INK if live else Color("596270"))
	var has_cost: bool = not cost.is_empty()
	var label: String = title.to_upper()
	if icon != &"":
		_draw_icon(Vector2(rect.get_center().x, rect.position.y + 15.0), icon, Color.WHITE if live else Color(0.45, 0.47, 0.52, 0.8))
		_say(Vector2(rect.position.x, rect.position.y + 36.0), label, 10, ink, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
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
			draw_res(Vector2(x - 4.0, rect.end.y - 10.0), part.x, 4.5, Color(1, 1, 1, 1.0 if enabled or not lacking else 0.4))
			_say(Vector2(x + 3.0, rect.end.y - 6.0), str(part.y), 10, RED if lacking else ink)
			x += step
	if icon != &"":
		# La spia: accesa se si può fare adesso.
		draw_circle(rect.position + Vector2(9, 9), 3.0, Color(0, 0, 0, 0.7))
		draw_circle(rect.position + Vector2(9, 9), 2.0, LAMP if live else Color("3a4048"))
	if live:
		_hit(rect, action)


## Un pannello di vetro: fondo scuro traslucido, bordo sottile luminoso e, se serve, le staffe agli angoli.
func _glass(rect: Rect2, fill: Color, edge: Color, brackets: bool = false, radius: int = 7) -> void:
	if rect.size.x < 8.0 or rect.size.y < 8.0:
		draw_rect(rect, fill)
		return
	var pts: PackedVector2Array = _round_points(rect, float(radius))
	if fill.v > 0.6:
		# Una lastra verniciata (il pulsante principale): colore pieno, niente metallo a vista.
		draw_colored_polygon(pts, fill)
	else:
		var uvs := PackedVector2Array()
		var span: float = maxf(rect.size.x, rect.size.y)
		for pt: Vector2 in pts:
			uvs.append((pt - rect.position) / span)
		draw_colored_polygon(pts, Color(0.1 + fill.r, 0.11 + fill.g, 0.14 + fill.b, minf(1.0, fill.a + 0.14)), uvs)
	pts.append(pts[0])
	draw_polyline(pts, Color(0.01, 0.015, 0.03, 0.95), 2.0, true)
	# Lo smusso: chiaro in alto, scuro in basso.
	draw_line(rect.position + Vector2(radius, 2.0), Vector2(rect.end.x - radius, rect.position.y + 2.0), Color(1, 1, 1, 0.16), 1.0)
	draw_line(Vector2(rect.position.x + radius, rect.end.y - 2.0), rect.end - Vector2(radius, 2.0), Color(0, 0, 0, 0.35), 1.0)
	if edge.a > 0.02:
		var inner: PackedVector2Array = _round_points(rect.grow(-2.0), float(radius) - 1.5)
		inner.append(inner[0])
		draw_polyline(inner, edge, 1.2, true)
	if brackets and rect.size.x > 60.0 and rect.size.y > 40.0:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var c: Vector2 = rect.position + Vector2(8, 8) + (rect.size - Vector2(16, 16)) * corner
			draw_circle(c, 2.6, Color(0.02, 0.03, 0.05, 0.9))
			draw_circle(c + Vector2(-0.5, -0.5), 1.5, Color(0.6, 0.64, 0.7))


## Il contorno di un rettangolo con gli angoli arrotondati, da riempire con una texture.
func _round_points(rect: Rect2, radius: float) -> PackedVector2Array:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5 - 0.5)
	if r < 1.0:
		return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var pts := PackedVector2Array()
	var centers: Array[Vector2] = [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	for k: int in 4:
		for step: int in 4:
			pts.append(centers[k] + Vector2.from_angle(PI + k * PI * 0.5 + step * PI / 6.0) * r)
	return pts


## Strisce gialle e nere di pericolo dentro un rettangolo.
func _hazard(rect: Rect2) -> void:
	draw_rect(rect, Color("14100a"))
	var lean: float = 5.0
	var y0: float = rect.position.y
	while y0 + lean * 1.9 <= rect.end.y + 0.01:
		var y1: float = y0 + lean
		draw_colored_polygon(PackedVector2Array([Vector2(rect.position.x, y1), Vector2(rect.end.x, y0), Vector2(rect.end.x, minf(y0 + lean * 0.9, rect.end.y)), Vector2(rect.position.x, minf(y1 + lean * 0.9, rect.end.y))]), Color("f2c21a"))
		y0 += lean * 2.0


## Le figurine dei pulsanti: rotta, avamposto, città, carta.
func _draw_icon(c: Vector2, kind: StringName, color: Color) -> void:
	var art: Texture2D = ART_ROUTE
	var high: float = 11.0
	match kind:
		&"outpost":
			art = ART_OUTPOST
			high = 24.0
		&"city":
			art = ART_CITY
			high = 24.0
		&"card":
			_box(Rect2(c - Vector2(8, 12), Vector2(16, 24)), Color(color, 0.25), color, 3)
			return
		&"ship":
			art = ART_SHIP
			high = 20.0
		&"knight":
			art = ART_KNIGHT
			high = 24.0
		&"wall":
			_draw_block(c, 11.0, color)
			return
	var art_size := Vector2(high * art.get_width() / art.get_height(), high)
	draw_texture_rect(art, Rect2(c - art_size * 0.5, art_size), false, color)


## La forma di ogni risorsa: foglia, filo, chicco, mattone, lingotto.
func draw_res(c: Vector2, r: int, k: float, color: Color) -> void:
	if r >= 5:
		# Una merce di Città e Cavalieri.
		var good: Texture2D = GOOD_ART[r - 5]
		var box: float = k * 2.9
		var scale_by: float = box / maxf(good.get_width(), good.get_height())
		var good_size := Vector2(good.get_width(), good.get_height()) * scale_by
		draw_texture_rect(good, Rect2(c - good_size * 0.5, good_size), false, Color(1, 1, 1, color.a))
		return
	if SpriteSet.has("res%d" % r):
		SpriteSet.draw_fit(self, "res%d" % r, SpriteSet.frame_region("res%d" % r, "idle", 0), c, k * 3.0, Color(1, 1, 1, color.a))
		return
	# Segnaposto: un tassello del colore della risorsa con la sua iniziale.
	var half: float = k * 1.35
	_box(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), Color(RES_COLORS[r], 0.9 * color.a), Color(0, 0, 0, 0.6 * color.a), 3)
	_say(c + Vector2(-half, half * 0.55), RES_LETTERS[r], maxi(7, int(half * 1.3)), Color(0.05, 0.06, 0.08, color.a), true, HORIZONTAL_ALIGNMENT_CENTER, half * 2.0)


## Segnaposto del blocco (approdo chiuso, casella vietata, Razziatore): un disco rosso sbarrato.
func _draw_block(c: Vector2, r: float, color: Color = Color.WHITE) -> void:
	if SpriteSet.has("block"):
		SpriteSet.draw_fit(self, "block", SpriteSet.frame_region("block", "idle", 0), c, r * 2.3, Color(1, 1, 1, color.a))
		return
	draw_circle(c, r, Color(0.75, 0.1, 0.12, 0.95 * color.a))
	draw_arc(c, r, 0.0, TAU, 24, Color(0, 0, 0, 0.7 * color.a), 1.5, true)
	draw_line(c + Vector2(-r * 0.55, 0), c + Vector2(r * 0.55, 0), Color(1, 1, 1, color.a), maxf(2.0, r * 0.28))


func _draw() -> void:
	_hits.clear()
	if game == null:
		return
	var pulse: float = 0.5 + 0.5 * sin(_time * 5.0)
	var what: StringName = need()
	_draw_board(what, pulse)
	_draw_flights()
	_draw_top(what, pulse)
	if game.phase > TableGame.Phase.SYSTEM and _panel == &"" and what != &"over":
		# La lente: ingrandisce la plancia (si può anche allargare con due dita e spostare trascinando).
		var lens := Rect2(size.x - 56.0, _dice_top + 4.0, 44.0, 38.0)
		_glass(lens, Color(0.03, 0.045, 0.07, 1.0), Color(LAMP, 0.45 if _zoom > 1.001 else 0.2), false, 8)
		draw_arc(lens.get_center() + Vector2(-3, -3), 9.0, 0.0, TAU, 24, LAMP, 2.0, true)
		draw_line(lens.get_center() + Vector2(3.5, 3.5), lens.get_center() + Vector2(10, 10), LAMP, 3.0, true)
		_say(lens.position + Vector2(0, 23), "−" if _zoom > 1.001 else "+", 13, LAMP, true, HORIZONTAL_ALIGNMENT_CENTER, lens.size.x - 6.0)
		_hit(lens, func() -> void:
			if _zoom > 1.001:
				_zoom = 1.0
				_pan = Vector2.ZERO
				_layout()
			else:
				_zoom_at(_area.get_center(), 1.8))
	_draw_message(what)
	_draw_buttons(what)
	if _panel == &"trade":
		_draw_trade()
	elif _panel == &"cards":
		_draw_cards()
	elif _panel == &"help":
		_draw_help()
	elif _panel == &"improve":
		_draw_improve()
	elif _panel == &"troops":
		_draw_troops()
	elif _panel == &"credits":
		_draw_credits()
	elif _panel == &"missions":
		_draw_missions()
	elif _panel == &"progress" or what == &"p_progress_discard":
		_draw_progress(what == &"p_progress_discard")
	elif _panel == &"chat":
		_draw_chat()
	elif online and _time - _chat_time < 4.5 and not _chat.is_empty():
		# L'ultimo messaggio arrivato, per qualche secondo sopra i dadi.
		var last: Dictionary = _chat[_chat.size() - 1]
		var toast := Rect2(12.0, _dice_top - 36.0, size.x - 24.0, 30.0)
		_glass(toast, Color(0.03, 0.045, 0.07, 1.0), Color(last["color"], 0.7), false, 8)
		var who: String = "%s: " % str(last["who"])
		_say(toast.position + Vector2(12, 20), who, 12, last["color"], true)
		_say(toast.position + Vector2(12 + _bold.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, 20), str(last["text"]), 12, INK, false, HORIZONTAL_ALIGNMENT_LEFT, toast.size.x - 24.0 - _bold.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		_hit(toast, func() -> void: _panel = &"chat")
	var typing: bool = _panel == &"chat"
	if _chat_edit.visible != typing:
		_chat_edit.visible = typing
		if typing:
			_chat_unread = 0
	if what == &"over":
		_draw_over()
	if _time - _bang_time < BANG_SECS:
		_draw_bang((_time - _bang_time) / BANG_SECS)


func _draw_top(what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var setup: bool = g.phase == TableGame.Phase.SPOT or g.phase == TableGame.Phase.TRAIL
	var title: String = "CHI COMINCIA?" if g.phase == TableGame.Phase.ORDER else "SISTEMA SOLARE" if g.phase == TableGame.Phase.SYSTEM else ("FONDAZIONE" if setup else "T%02d · META %d" % [g.turn, g.goal])
	var who: int = g.actor()
	var mine: bool = who == human
	# La targa di stato: scala (ORIGIN finché il sistema non è scelto, poi SYS), turno, a chi tocca.
	var scale_tag: String = "ORIGIN" if g.phase <= TableGame.Phase.SYSTEM else "SYS"
	var bar := Rect2(8.0, 8.0, size.x - 16.0 - (126.0 if online else 84.0), 34.0)
	if online:
		var talk := Rect2(size.x - 128.0, 8.0, 38.0, 34.0)
		_button(talk, "", true, func() -> void: _panel = &"" if _panel == &"chat" else &"chat", false, [], _chat_unread > 0)
		# Un fumetto; con il numero dei messaggi non letti.
		_box(Rect2(talk.position + Vector2(10, 9), Vector2(18, 12)), INK, Color(0, 0, 0, 0), 4)
		draw_colored_polygon(PackedVector2Array([talk.position + Vector2(14, 20), talk.position + Vector2(20, 20), talk.position + Vector2(13, 26)]), INK)
		if _chat_unread > 0:
			draw_circle(talk.position + Vector2(31, 8), 7.0, RED)
			_say(talk.position + Vector2(24, 12), str(mini(_chat_unread, 9)), 9, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 14.0)
	_glass(bar, Color(0.03, 0.05, 0.08, 1.0), Color(1, 1, 1, 0.08), false, 8)
	draw_circle(bar.position + Vector2(14, 17), 5.0 + 1.5 * pulse, Color(colors[who], 0.25))
	draw_circle(bar.position + Vector2(14, 17), 3.2, LAMP if mine else colors[who])
	var head: String = "%s // %s // " % [scale_tag, title]
	_say(bar.position + Vector2(26, 22), head, 11, INK, true)
	var head_w: float = _bold.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_say(bar.position + Vector2(26 + head_w, 22), "TOCCA A TE" if mine else "GIOCA %s" % g.names[who].to_upper(), 11, LAMP if mine else colors[who], true, HORIZONTAL_ALIGNMENT_LEFT, bar.size.x - 30.0 - head_w)
	_button(Rect2(size.x - 86.0, 8.0, 38.0, 34.0), "?", true, func() -> void: _panel = &"" if _panel == &"help" else &"help")
	var menu := Rect2(size.x - 44.0, 8.0, 36.0, 34.0)
	_button(menu, "", true, func() -> void: menu_requested.emit())
	for k: int in 3:
		draw_rect(Rect2(menu.position + Vector2(10, 10 + k * 6), Vector2(16, 2)), INK)
	# I giocatori: spia, nome, punti; quello di turno ha il bordo acceso.
	var seats: int = maxi(g.players, 4)
	var gap: float = 6.0 if seats <= 4 else 3.0
	var chip_w: float = (size.x - 16.0 - gap * (seats - 1)) / seats
	var crowded: bool = seats > 4
	for p: int in g.players:
		var rect := Rect2(8.0 + p * (chip_w + gap), 48.0, chip_w, 44.0)
		_chip_pos[p] = rect.get_center()
		var target: bool = (what == &"victim" and _victims().has(p)) or (what == &"card" and _card_need() == &"player" and _card_opts.has(p))
		var turn: bool = p == who
		_glass(rect, Color(0.14, 0.09, 0.02, 1.0) if turn else Color(0.04, 0.06, 0.09, 1.0), Color(GREEN, 0.5 + 0.5 * pulse) if target else (Color(LAMP, 0.95) if turn else Color(1, 1, 1, 0.07)), false, 8)
		draw_circle(rect.position + Vector2(11, 13), 4.5, Color(0, 0, 0, 0.7))
		draw_circle(rect.position + Vector2(11, 13), 3.2, colors[p])
		_say(rect.position + Vector2(18, 17), g.names[p].substr(0, 4 if crowded else 7).to_upper(), 10 if crowded else 11, colors[p], true)
		_say(rect.position + Vector2(0, 22 if not crowded else 34), "%02d" % (g.points(p) if p == human else g.public_points(p)), 15 if crowded else 19, INK, true, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 5.0)
		var marks: String = "%d ris." % g.hand_total(p)
		if g.phase == TableGame.Phase.ORDER:
			marks = "tiro: %s" % (str(g.start_roll[p]) if g.start_roll[p] > 0 else ("—" if g.contenders.has(p) else "fuori"))
		if g.expansion == TableExplorers.ID and g.phase != TableGame.Phase.ORDER:
			marks += " · %d cr" % g.credits[p]
		if g.route_holder == p:
			marks += " · R"
		if g.guard_holder == p:
			marks += " · G"
		_say(rect.position + Vector2(6 if crowded else 8, 35), marks.get_slice(" · ", 0) if crowded else marks, 9 if crowded else 10, DIM)
		if target:
			_hit(rect, tap_player.bind(p))
	# Le risorse della persona: un contenitore per tipo.
	var me: int = maxi(human, 0)
	var cav: bool = g.expansion == 2
	var kinds: int = TableKnights.CARD_KINDS if cav else TableBoard.RES_COUNT
	var cell: float = (size.x - 16.0 + 4.0) / kinds
	var step: StringName = _card_need() if what == &"card" else &""
	for r: int in kinds:
		var rect2 := Rect2(8.0 + r * cell, 98.0, cell - 4.0, 44.0)
		_res_pos[r] = rect2.position + (Vector2(12.0, 19.0) if cav else Vector2(16.0, 22.0))
		var plain: bool = what == &"pick" or what == &"gold" or what == &"p_pick" or step == &"res"
		var active: bool = what == &"discard" or (plain and r < 5) or (step == &"good" and r >= 5) or step == &"anycard"
		var own: int = TableKnights.held(g, me, r) if cav else g.hand[me][r]
		var count: int = own - (_discard[r] if what == &"discard" else 0)
		var has: bool = count > 0
		var tone: Color = RES_COLORS[r] if r < 5 else GOOD_COLORS[r - 5]
		_glass(rect2, Color(0.03, 0.045, 0.07, 1.0), Color(GREEN, 0.4 + 0.6 * pulse) if active else Color(tone, 0.55 if has else 0.0), false, 8)
		draw_res(_res_pos[r], r, 7.0 if cav else 10.0, Color(1, 1, 1, 1.0 if has else 0.4))
		if cav:
			_say(rect2.position + Vector2(0, 25), str(count), 16, INK if has else Color(DIM, 0.55), true, HORIZONTAL_ALIGNMENT_RIGHT, rect2.size.x - 6.0)
			_say(rect2.position + Vector2(0, 39), SHORT_NAMES[r], 7, DIM if has else Color(DIM, 0.55), false, HORIZONTAL_ALIGNMENT_CENTER, rect2.size.x)
		else:
			_say(rect2.position + Vector2(30, 27), str(count), 20, INK if has else Color(DIM, 0.55), true)
			_say(rect2.position + Vector2(30, 38), TableBoard.RES_NAMES[r], 8, DIM if has else Color(DIM, 0.55))
		if active:
			_hit(rect2, tap_resource.bind(r))


func _draw_board(what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var b: TableBoard = g.board
	var rolled: int = g.dice.x + g.dice.y
	var fresh_roll: bool = _time - _roll_time < 1.6
	var xp: bool = g.expansion == TableExplorers.ID
	if g.phase <= TableGame.Phase.SYSTEM:
		_draw_dice()
		if g.phase == TableGame.Phase.SYSTEM:
			_draw_systems(what, pulse)
		return
	# Il montaggio: prima l'anello del radar, poi le caselle dal centro in fuori, infine porti e gettoni.
	var built: float = _time - _build_time
	var building: bool = built < BUILD_SECS
	if building:
		var sweep: float = clampf(built / 0.6, 0.0, 1.0)
		draw_arc(_origin, _side * 5.2 * sweep, 0.0, TAU, 64, Color(LAMP, 0.8 * (1.0 - sweep) + 0.1), 2.0, true)
		draw_line(_origin, _origin + Vector2.from_angle(built * 6.0) * _side * 5.2 * sweep, Color(LAMP, 0.5 * (1.0 - clampf(built / 1.2, 0.0, 1.0))), 2.0, true)
	# I porti: una piccola stazione fuori dal bordo, con il suo cambio.
	for i: int in b.harbor_edge.size():
		var e: int = b.harbor_edge[i]
		var mid: Vector2 = b.edge_mid(e)
		var shown: float = clampf((built - 1.6 - i * 0.05) / 0.3, 0.0, 1.0) if building else 1.0
		if shown <= 0.0:
			continue
		var at: Vector2 = _point(mid + mid.normalized() * 0.78) + Vector2(0, -_side * 1.2 * (1.0 - shown) * (1.0 - shown))
		var closed: bool = i == g.closed_harbor
		draw_line(at, _point(b.vertex_pos[b.edge_a[e]]), Color(0.75, 0.8, 0.85, 0.5 * shown), 2.0, true)
		draw_line(at, _point(b.vertex_pos[b.edge_b[e]]), Color(0.75, 0.8, 0.85, 0.5 * shown), 2.0, true)
		var port := Vector2(_side * 0.82, _side * 0.82 * ART_PORT.get_height() / ART_PORT.get_width())
		draw_texture_rect(ART_PORT, Rect2(at - port * Vector2(0.5, 0.62), port), false, Color(0.4, 0.4, 0.45, shown) if closed else Color(1, 1, 1, shown))
		var kind: int = b.harbor_kind[i]
		var tag := Rect2(at + Vector2(-_side * 0.36, _side * 0.14), Vector2(_side * 0.72, _side * 0.34))
		_box(tag, Color(0.03, 0.04, 0.06, 0.92 * shown), Color(0, 0, 0, 0), 4)
		if closed:
			_draw_block(at, _side * 0.24)
			_say(tag.position + Vector2(0, tag.size.y - 3.0), "CHIUSO", 8, RED, true, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
		elif kind == TableBoard.ANY:
			_say(tag.position + Vector2(0, tag.size.y - 3.0), "3:1", 10, Color(LAMP, shown), true, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
		else:
			draw_res(tag.position + Vector2(tag.size.x * 0.27, tag.size.y * 0.5), kind, _side * 0.085, Color(1, 1, 1, shown))
			_say(tag.position + Vector2(tag.size.x * 0.44, tag.size.y - 3.0), "2:1", 9, Color(LAMP, shown), true)
	# Le caselle: l'illustrazione del settore ritagliata a esagono, con la cornice di metallo.
	for h: int in b.hexes.size():
		var ring: int = HexGrid.distance(b.hexes[h], Vector2i.ZERO)
		var grow: float = clampf((built - 0.5 - ring * 0.32 - (h % 3) * 0.05) / 0.4, 0.0, 1.0) if building else 1.0
		if grow <= 0.0:
			continue
		# Entra un po' più grande e si assesta.
		var k: float = grow + 0.35 * sin(grow * PI) * (1.0 - grow)
		var center: Vector2 = _point(b.hex_center(h) * (1.0 + 0.25 * (1.0 - grow)))
		var corners: PackedVector2Array = _hex_ring(h, 0.96 * k, 1.0 + 0.25 * (1.0 - grow))
		var t: int = b.shown_terrain(h) if xp else b.terrain[h]
		if t == TableBoard.Terrain.VOID or t == TableBoard.Terrain.PLASMA:
			# Il Vuoto: solo una traccia sul radar; acceso dove può andare il Corsaro.
			var rim: PackedVector2Array = corners.duplicate()
			rim.append(rim[0])
			var sail: bool = what == &"raider" and g.can_pirate() and g.pirate_allowed(h)
			if t == TableBoard.Terrain.PLASMA:
				# Un Banco di plasma: una chiazza azzurra con il suo numero; il gettone compare quando esce.
				var ready: bool = g.plasma_at[h] == 1
				draw_colored_polygon(corners, Color(0.2, 0.85, 1.0, (0.16 + 0.08 * pulse) if ready else 0.07))
				var num: int = b.token[h]
				draw_circle(center + Vector2(0, _side * 0.3), _side * 0.24, Color(0.02, 0.05, 0.08, 0.9))
				draw_arc(center + Vector2(0, _side * 0.3), _side * 0.24, 0.0, TAU, 20, Color(MISSION_COLORS[1], 0.8), 1.2, true)
				_say(center + Vector2(-_side, _side * 0.42), str(num), 11, Color("ffd9d2") if num == 6 or num == 8 else INK, true, HORIZONTAL_ALIGNMENT_CENTER, _side * 2.0)
				var orb: float = _side * (0.62 if ready else 0.4)
				draw_texture_rect(CARGO_ART[TableExplorers.Cargo.PLASMA], Rect2(center + Vector2(-orb * 0.5, -_side * 0.32 - orb * 0.5), Vector2(orb, orb * CARGO_ART[2].get_height() / CARGO_ART[2].get_width())), false, Color(1, 1, 1, 1.0 if ready else 0.28))
			draw_polyline(rim, Color(1.0, 0.4, 0.9, 0.45 + 0.4 * pulse) if sail else Color(0.45, 0.8, 0.95, (0.3 if t == TableBoard.Terrain.PLASMA else 0.09) * grow), 2.0 if sail else 1.0, true)
			continue
		var raided: bool = h == g.raider_hex
		var hot: bool = fresh_roll and b.token[h] == rolled and not raided
		var uvs := PackedVector2Array()
		for corner: Vector2 in corners:
			uvs.append(Vector2(0.5, 0.5) + (corner - center) / (_side * 2.0 * k))
		var shade: float = 0.42 if raided else 1.0
		draw_colored_polygon(corners, Color(shade, shade, shade * 1.05, grow), uvs, _tile_art(t))
		if hot:
			draw_colored_polygon(corners, Color(1.0, 1.0, 0.85, 0.14 + 0.22 * pulse))
		corners.append(corners[0])
		var pick: bool = what == &"raider" and g.raider_allowed(h) and not xp
		draw_polyline(corners, Color(0.06, 0.07, 0.09, grow), 4.5, true)
		draw_polyline(corners, Color(GREEN, 0.6 + 0.4 * pulse) if pick else Color(0.62, 0.66, 0.72, 0.55 * grow), 1.4, true)
		if xp and not building:
			_draw_sector(h, t, center)
		if t != TableBoard.Terrain.WASTE and (not xp or (b.token[h] > 0 and t < TableBoard.Terrain.VOID)):
			# Il gettone di telemetria: il 6 e l'8 sono rossi e pulsano.
			var pop: float = clampf((built - 1.7 - ring * 0.12) / 0.25, 0.0, 1.0) if building else 1.0
			if pop > 0.0:
				var n: int = b.token[h]
				var strong: bool = n == 6 or n == 8
				var disc: float = _side * 0.4 * (pop + 0.5 * sin(pop * PI) * (1.0 - pop))
				var mid2: Vector2 = center + Vector2(0, _side * 0.08)
				if strong and not raided:
					draw_circle(mid2, disc * (1.25 + 0.12 * pulse), Color(1.0, 0.2, 0.15, 0.3 + 0.15 * pulse))
				draw_circle(mid2 + Vector2(0, 2), disc, Color(0, 0, 0, 0.45))
				# Il gettone: il disco di Blender (o il segnaposto), con l'anello del suo colore.
				if SpriteSet.has("token"):
					SpriteSet.draw_fit(self, "token", SpriteSet.frame_region("token", "idle", 0), mid2, disc * 2.1)
				else:
					draw_circle(mid2, disc, Color(0.08, 0.09, 0.12))
				draw_arc(mid2, disc - 1.0, 0.0, TAU, 32, Color("ff6a5c") if strong else (Color(1.0, 0.95, 0.7) if hot else Color(0.62, 0.66, 0.72)), 2.0, true)
				_say(mid2 + Vector2(-_side, _side * 0.1), str(n), 16 if strong else 14, Color("ffd9d2") if strong else INK, true, HORIZONTAL_ALIGNMENT_CENTER, _side * 2.0)
				var dots: int = TableBoard.pips(n)
				for d: int in dots:
					draw_circle(mid2 + Vector2((d - (dots - 1) * 0.5) * 3.6, _side * 0.21), 1.2, Color("ff8a80") if strong else DIM)
		if h == g.banned_hex and what == &"raider":
			_draw_block(center, _side * 0.3, Color(1, 1, 1, 0.9))
		if raided and not building:
			var beat: float = fposmod(_time * 0.7, 1.0)
			draw_arc(center, _side * (0.5 + 0.4 * beat), 0.0, TAU, 28, Color(1.0, 0.2, 0.25, 0.7 * (1.0 - beat)), 2.5, true)
			# Il dischetto di blocco accanto al numero e la corvetta sospesa sopra la casella.
			_draw_block(center + Vector2(-_side * 0.4, _side * 0.34), _side * 0.22)
			var base: Vector2 = center + Vector2(_side * 0.3, _side * 0.05)
			draw_circle(base, _side * 0.3, Color(0.6, 0.0, 0.05, 0.25))
			if SpriteSet.has("raider"):
				# Il buco nero: entra, poi gira su se stesso.
				var since: float = _time - _raider_since
				var enter: float = SpriteSet.duration("raider", "enter")
				if since < enter:
					SpriteSet.draw(self, "raider", "enter", since, base, _side)
				else:
					SpriteSet.draw(self, "raider", "idle_warp", since - enter, base, _side)
			else:
				var ship := Vector2(_side * 1.15, _side * 1.15 * ART_RAIDER.get_height() / ART_RAIDER.get_width())
				var hover: Vector2 = center + Vector2(_side * 0.3, -_side * 0.36 + sin(_time * 2.0) * 2.0)
				draw_texture_rect(ART_RAIDER, Rect2(hover - ship * 0.5, ship), false)
		elif h == _raider_left and SpriteSet.has("raider") and _time - _raider_since < SpriteSet.duration("raider", "exit"):
			# La casella appena lasciata: il buco nero si richiude.
			SpriteSet.draw(self, "raider", "exit", _time - _raider_since, center + Vector2(_side * 0.3, _side * 0.05), _side)
	if g.expansion > 0 and g.pirate_hex >= 0 and not building:
		# Il Corsaro sulla sua casella di Vuoto.
		var lair: Vector2 = _point(b.hex_center(g.pirate_hex))
		var throb: float = fposmod(_time * 0.7, 1.0)
		draw_arc(lair, _side * (0.5 + 0.4 * throb), 0.0, TAU, 28, Color(1.0, 0.3, 0.9, 0.7 * (1.0 - throb)), 2.5, true)
		if SpriteSet.has("corsair"):
			SpriteSet.draw(self, "corsair", "idle", 0.0, lair + Vector2(0, _side * 0.3 + sin(_time * 2.0) * 2.0), _side)
		else:
			var hull := Vector2(_side * 1.05 * ART_CORSAIR.get_width() / ART_CORSAIR.get_height(), _side * 1.05)
			draw_texture_rect(ART_CORSAIR, Rect2(lair - hull * 0.5 + Vector2(0, sin(_time * 2.0) * 2.0), hull), false)
	if building:
		_say(Vector2(0, _dice_top - 4.0), "tocca per saltare", 10, Color(DIM, 0.8), false, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	# Le rotte: un condotto nel colore del giocatore.
	for e: int in b.edge_a.size():
		if g.edge_owner[e] < 0:
			continue
		var a: Vector2 = _point(b.vertex_pos[b.edge_a[e]])
		var c: Vector2 = _point(b.vertex_pos[b.edge_b[e]])
		if g.expansion > 0 and g.edge_ship[e] == 1:
			# Una Navetta: il modello chiaro nel colore del giocatore, lungo il lato.
			var hue: Color = colors[g.edge_owner[e]]
			var coat: Color = Color.from_hsv(hue.h, minf(1.0, hue.s * 1.4 + 0.1), hue.v).lerp(Color.WHITE, 0.12)
			var long: float = a.distance_to(c) * 0.86
			var body := Vector2(long, long * ART_SHIP.get_height() / ART_SHIP.get_width())
			var held: bool = what == &"move" and _move_from == e
			draw_set_transform((a + c) * 0.5, (c - a).angle())
			if SpriteSet.has("ship"):
				SpriteSet.draw(self, "ship", "idle", 0.0, Vector2.ZERO, a.distance_to(c), Color.WHITE if held else coat)
			else:
				for off: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
					draw_texture_rect(ART_SHIP, Rect2(-body * 0.5 + off, body), false, Color(0, 0, 0, 0.85))
				draw_texture_rect(ART_SHIP, Rect2(-body * 0.5, body), false, Color.WHITE if held else coat)
			draw_set_transform(Vector2.ZERO)
			continue
		# Appena costruita si accende da un capo all'altro in un quarto di secondo.
		var grown: float = clampf((_time - float(_born_edge.get(e, -9.0))) / 0.28, 0.0, 1.0)
		var slot: Transform2D = edge_anchor(e)
		var full: float = slot.x.length() * (1.0 - 2.0 * ROUTE_GAP)
		var tone: Color = colors[g.edge_owner[e]]
		var paint: Color = Color.from_hsv(tone.h, minf(1.0, tone.s * 1.5 + 0.1), tone.v)
		var thick: float = _side * ROUTE_THICK
		var from: Vector2 = slot.origin - slot.x.normalized() * full * 0.5
		draw_set_transform(from, slot.x.angle())
		if SpriteSet.has("route"):
			# La Rotta di Blender: si estrude da un capo all'altro (Action «connect»).
			SpriteSet.draw(self, "route", "connect", _time - float(_born_edge.get(e, -9.0)), Vector2.ZERO, slot.x.length(), paint)
		else:
			draw_rect(Rect2(-1.5, -thick * 0.5 - 1.5, full * grown + 3.0, thick + 3.0), Color(0, 0, 0, 0.75))
			draw_texture_rect_region(ART_ROUTE, Rect2(0, -thick * 0.5, full * grown, thick), Rect2(0, 0, ART_ROUTE.get_width() * grown, ART_ROUTE.get_height()), paint)
		if grown < 1.0 and not SpriteSet.has("route"):
			draw_circle(Vector2(full * grown, 0), 6.0, Color(1, 1, 1, 0.95))
			draw_rect(Rect2(0, -1.0, full * grown, 2.0), Color(1, 1, 1, 0.8))
		draw_set_transform(Vector2.ZERO)
	if what == &"first_trail" or what == &"trail" or what == &"ship" or what == &"move" or what == &"xship":
		var open: PackedInt32Array = _open_edges(what)
		for e: int in open:
			var a2: Vector2 = _point(b.vertex_pos[b.edge_a[e]])
			var c2: Vector2 = _point(b.vertex_pos[b.edge_b[e]])
			draw_line(a2.lerp(c2, 0.18), c2.lerp(a2, 0.18), Color(0, 0, 0, 0.6), 9.0, true)
			draw_line(a2.lerp(c2, 0.18), c2.lerp(a2, 0.18), Color(GREEN, 0.45 + 0.5 * pulse), 6.0, true)
	if xp:
		_draw_ships(pulse)
	# Avamposti e città.
	for v: int in b.vertex_pos.size():
		var o: int = g.vertex_owner[v]
		if o < 0:
			continue
		var p: Vector2 = vertex_anchor(v)
		var k2: float = _side * 0.2
		# Appena costruito scende dall'alto con un piccolo rimbalzo.
		var landed: float = clampf((_time - float(_born_vertex.get(v, -9.0))) / 0.4, 0.0, 1.0)
		var drop: float = -_side * 1.3 * (1.0 - landed) * (1.0 - landed) - _side * 0.12 * sin(landed * PI) * (1.0 if landed > 0.6 else 0.0)
		draw_circle(p + Vector2(0, k2 * 0.9), k2 * (0.7 + 0.6 * landed), Color(0, 0, 0, 0.4 * landed))
		# La pedina: il modello chiaro prende il colore del giocatore, con un bordo scuro.
		var city: bool = g.vertex_level[v] == 2
		var metro: bool = g.expansion == 2 and city and TableKnights.is_metropolis(g, v)
		if g.expansion == 2 and g.walls[v] == 1:
			# Le Mura: un anello attorno alla città.
			draw_arc(p, _side * 0.56, 0.0, TAU, 28, Color(0, 0, 0, 0.8), 6.0, true)
			draw_arc(p, _side * 0.56, 0.0, TAU, 28, Color(INK, 0.95), 3.0, true)
		if metro:
			draw_circle(p, _side * 0.62, Color(GOLD, 0.16 + 0.08 * pulse))
		var art2: Texture2D = ART_METRO if metro else ((ART_SPACEPORT if xp else ART_CITY) if city else ART_OUTPOST)
		var piece_w: float = _side * (PIECE_WIDTH[&"metro"] if metro else (PIECE_WIDTH[&"city"] if city else PIECE_WIDTH[&"outpost"]))
		var piece := Vector2(piece_w, piece_w * art2.get_height() / art2.get_width())
		var tone2: Color = Color.from_hsv(colors[o].h, minf(1.0, colors[o].s * 1.5 + 0.1), colors[o].v)
		var sprite: String = "metropolis" if metro else (("spaceport" if xp else "city") if city else "outpost")
		if SpriteSet.has(sprite):
			# Il modello di Blender: la base esatta sull'angolo, l'Action «build» quando nasce.
			SpriteSet.draw(self, sprite, "build", _time - float(_born_vertex.get(v, -9.0)), p, _side, tone2.lerp(Color.WHITE, 0.1))
			continue
		draw_set_transform(Vector2(0, drop))
		var at2 := Rect2(p - piece * PIECE_PIVOT, piece)
		for off: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
			draw_texture_rect(art2, Rect2(at2.position + off, at2.size), false, Color(0, 0, 0, 0.85))
		draw_texture_rect(art2, at2, false, tone2.lerp(Color.WHITE, 0.1))
		draw_set_transform(Vector2.ZERO)
	if g.expansion == 2:
		_draw_knights(what, pulse)
	var spots: PackedInt32Array = _spots(what)
	for v: int in spots:
		draw_circle(_point(b.vertex_pos[v]), 4.0, Color(0, 0, 0, 0.5))
		draw_arc(_point(b.vertex_pos[v]), 6.0 + 2.5 * pulse, 0.0, TAU, 16, Color(GREEN, 0.5 + 0.5 * pulse), 2.5, true)
	# Costruzioni appena nate e Razziatore in arrivo: un anello che si allarga e qualche scintilla.
	for pop2: Dictionary in _pops:
		var t2: float = clampf((_time - float(pop2["t0"])) / 0.7, 0.0, 1.0)
		var where: Vector2 = _point(pop2["at"])
		var tone3: Color = pop2["color"]
		var reach: float = _side * (1.1 if bool(pop2["big"]) else 0.7)
		draw_arc(where, reach * (0.2 + 0.8 * t2), 0.0, TAU, 28, Color(tone3, 1.0 - t2), 3.0 * (1.0 - t2) + 1.0, true)
		for k3: int in 8:
			var dir := Vector2.from_angle(TAU * k3 / 8.0 + float(pop2["t0"]))
			draw_circle(where + dir * reach * (0.3 + 0.9 * t2), 2.2 * (1.0 - t2), Color(1, 1, 1, 1.0 - t2))
	# L'evento cosmico appena scattato: una targa sopra la mappa per qualche secondo.
	var since: float = _time - _event_time
	if since < 5.0 and not g.last_event.is_empty():
		var fade: float = clampf(since / 0.25, 0.0, 1.0) * clampf((5.0 - since) / 0.5, 0.0, 1.0)
		var note := Rect2(16.0, 152.0, size.x - 32.0, 52.0)
		draw_set_transform(Vector2(0, -10.0 * (1.0 - fade)))
		_glass(note, Color(0.16, 0.05, 0.03, fade), Color(RED, 0.8 * fade), true, 8)
		_hazard(Rect2(note.position + Vector2(6, 6), Vector2(10, note.size.y - 12.0)))
		_say(note.position + Vector2(24, 20), "EVENTO COSMICO // %s" % str(g.last_event.get("name", "")).to_upper(), 11, Color(GOLD, fade), true)
		draw_multiline_string(_font, note.position + Vector2(24, 35), str(g.last_event.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, note.size.x - 34.0, 10, 2, Color(INK, fade))
		draw_set_transform(Vector2.ZERO)
	if g.expansion == 2 and not building:
		_draw_fleet(what, pulse)
	var fought: float = _time - _fight_time
	if xp and fought < 4.5 and not g.last_fight.is_empty():
		# Lo scontro con il Corsaro: il dado e com'è finita.
		var seen: float = clampf(fought / 0.25, 0.0, 1.0) * clampf((4.5 - fought) / 0.5, 0.0, 1.0)
		var won: bool = bool(g.last_fight.get("won", false))
		var plate := Rect2(16.0, 152.0, size.x - 32.0, 40.0)
		_glass(plate, Color(0.1, 0.03, 0.09, seen), Color(GREEN if won else RED, 0.8 * seen), true, 8)
		_say(plate.position + Vector2(14, 17), "SCONTRO CON IL CORSARO // DADO %d" % int(g.last_fight.get("die", 0)), 10, Color(GOLD, seen), true)
		_say(plate.position + Vector2(14, 32), ("%s lo scaccia: +%d Credito." % [g.names[int(g.last_fight.get("p", 0))], TableExplorers.FIGHT_PRIZE]) if won else ("Il Corsaro resiste: a %s serviva almeno %d." % [g.names[int(g.last_fight.get("p", 0))], int(g.last_fight.get("need", 4))]), 11, Color(INK, seen))
	_draw_dice()


func _draw_dice() -> void:
	var g: TableGame = game
	var rolled: int = g.dice.x + g.dice.y
	var cav: bool = g.expansion == 2
	# Il vano dei dadi sta in basso, sopra il messaggio: griglia a sinistra, dadi al centro, totale a destra.
	var rolling: bool = _time - _roll_time < 0.5 and g.dice != Vector2i.ZERO
	var wide: float = 232.0 if cav else 192.0
	var tray := Rect2(size.x * 0.5 - wide * 0.5, _dice_top, wide, 46.0)
	_glass(tray, Color(0.03, 0.045, 0.07, 1.0), Color(1, 1, 1, 0.08), false, 9)
	for k: int in 5:
		draw_rect(Rect2(tray.position + Vector2(10 + k * 5, 12), Vector2(2.5, 22)), Color(0, 0, 0, 0.75))
	for i: int in 2:
		var shake := Vector2(sin(_time * 47.0 + i * 3.0), cos(_time * 39.0 + i * 5.0)) * (4.0 if rolling else 0.0)
		var face := Rect2(tray.position + Vector2(42 + i * 40.0, 6.0) + shake, Vector2(34.0, 34.0))
		_box(Rect2(face.position + Vector2(0, 3), face.size), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0), 6)
		var blank: Color = Color("f2efe6") if g.dice != Vector2i.ZERO else Color(0.6, 0.6, 0.62)
		if SpriteSet.has("die"):
			# Il dado di Blender: rotola, poi mostra la faccia uscita (il rosso di Città e Cavalieri è tinto).
			var tint: Color = Color.WHITE if g.dice != Vector2i.ZERO else Color(0.6, 0.6, 0.62)
			if cav and i == 1:
				tint *= Color(1.0, 0.55, 0.5)
			var shown_face: int = g.dice.x if i == 0 else g.dice.y
			var cut: Rect2 = SpriteSet.region("die", "roll", _time - _roll_time + i * 0.11) if rolling else SpriteSet.frame_region("die", "faces", maxi(shown_face, 1) - 1)
			SpriteSet.draw_fit(self, "die", cut, face.get_center(), 40.0, tint)
			continue
		_box(face, blank * Color(1.0, 0.62, 0.58) if cav and i == 1 else blank, Color(0, 0, 0, 0.4), 6)
		if g.dice != Vector2i.ZERO:
			_draw_pips(face, (int(_time * 24.0) * (3 + i * 2) + i) % 6 + 1 if rolling else (g.dice.x if i == 0 else g.dice.y))
	if cav:
		# Il dado degli eventi: il colore di un ramo, o la Flotta.
		var slot := Rect2(tray.position + Vector2(122.0, 6.0), Vector2(34.0, 34.0))
		var shown: int = g.event_die if not rolling else int(_time * 18.0) % 4
		var hue: Color = Color(0.25, 0.27, 0.3) if shown < 0 else (Color("7a1f1a") if shown == TableKnights.EVENT_FLEET else TRACK_COLORS[shown].darkened(0.35))
		_box(slot, hue, Color(0, 0, 0, 0.7), 6)
		if shown == TableKnights.EVENT_FLEET:
			var ship := Vector2(28.0, 28.0 * ART_FLEET.get_height() / ART_FLEET.get_width())
			draw_texture_rect(ART_FLEET, Rect2(slot.get_center() - ship * 0.5, ship), false)
		elif shown >= 0:
			_say(slot.position + Vector2(0, 22), TableKnights.EVENT_NAMES[shown].substr(0, 3).to_upper(), 10, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, slot.size.x)
	var screen := Rect2(tray.end.x - 66.0, tray.position.y + 9.0, 58.0, 28.0)
	_box(screen, Color("120c04"), Color(LAMP, 0.35), 5)
	var total: String = "--" if g.dice == Vector2i.ZERO or rolling else str(rolled)
	_say(screen.position + Vector2(0, 11), "TIRO", 7, Color(LAMP, 0.7), true, HORIZONTAL_ALIGNMENT_CENTER, screen.size.x)
	_say(screen.position + Vector2(0, 25), total, 14, RED if rolled == 7 and not rolling else LAMP, true, HORIZONTAL_ALIGNMENT_CENTER, screen.size.x)


## Città e Cavalieri sulla plancia: le Sentinelle sugli angoli e l'Emporio sulla sua casella.
func _draw_knights(what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var b: TableBoard = g.board
	if g.merchant_hex >= 0 and g.merchant_owner >= 0:
		var shop: Vector2 = _point(b.hex_center(g.merchant_hex)) + Vector2(0, _side * 0.5)
		draw_circle(shop, _side * 0.2, Color(0, 0, 0, 0.75))
		draw_circle(shop, _side * 0.16, colors[g.merchant_owner])
		_say(shop + Vector2(-_side * 0.2, 4.0), "2:1", 8, Color("1a1206"), true, HORIZONTAL_ALIGNMENT_CENTER, _side * 0.4)
	for v: int in g.knight_owner.size():
		var o: int = g.knight_owner[v]
		if o < 0:
			continue
		var at: Vector2 = _point(b.vertex_pos[v])
		var awake: bool = g.knight_active[v] == 1
		var high: float = _side * 0.74
		var body := Vector2(high * ART_KNIGHT.get_width() / ART_KNIGHT.get_height(), high)
		var tone: Color = Color.from_hsv(colors[o].h, minf(1.0, colors[o].s * 1.5 + 0.1), colors[o].v).lerp(Color.WHITE, 0.1)
		if not awake:
			tone = tone.darkened(0.5)
		var rect := Rect2(at - Vector2(body.x * 0.5, body.y * 0.62), body)
		if what == &"kmove" and _k_from == v:
			draw_circle(at, _side * 0.5, Color(GREEN, 0.25 + 0.2 * pulse))
		for off: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
			draw_texture_rect(ART_KNIGHT, Rect2(rect.position + off, rect.size), false, Color(0, 0, 0, 0.85))
		draw_texture_rect(ART_KNIGHT, rect, false, tone)
		# Il grado: da una a tre tacche; la spia verde dice che è attiva.
		for k: int in g.knight_rank[v]:
			var dot: Vector2 = at + Vector2((k - (g.knight_rank[v] - 1) * 0.5) * 6.0, body.y * 0.46)
			draw_circle(dot, 3.0, Color(0, 0, 0, 0.85))
			draw_circle(dot, 2.0, GOLD)
		if awake:
			draw_circle(rect.position + Vector2(body.x - 2.0, 3.0), 3.4, Color(0, 0, 0, 0.85))
			draw_circle(rect.position + Vector2(body.x - 2.0, 3.0), 2.3, GREEN)


## La Flotta in arrivo: i sette passi, la sua forza contro la difesa di tutti, e l'esito dell'ultimo attacco.
func _draw_fleet(_what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var bar := Rect2(8.0, 150.0, size.x - 16.0, 30.0)
	var force: int = TableKnights.fleet_strength(g)
	var shield: int = TableKnights.defence_total(g)
	var danger: bool = shield < force
	_glass(bar, Color(0.05, 0.02, 0.02, 0.92), Color(RED, 0.55 + 0.35 * pulse) if danger and g.fleet >= 4 else Color(1, 1, 1, 0.08), false, 8)
	var ship := Vector2(30.0, 30.0 * ART_FLEET.get_height() / ART_FLEET.get_width())
	draw_texture_rect(ART_FLEET, Rect2(bar.position + Vector2(6.0, 15.0 - ship.y * 0.5), ship), false)
	for k: int in TableKnights.FLEET_STEPS:
		var dot: Vector2 = bar.position + Vector2(50.0 + k * 15.0, 15.0)
		draw_circle(dot, 5.0, Color(0, 0, 0, 0.8))
		draw_circle(dot, 3.6, RED if k < g.fleet else Color(0.25, 0.27, 0.3))
	_say(bar.position + Vector2(0, 13), "FLOTTA %d  //  DIFESA %d" % [force, shield], 10, RED if danger else GREEN, true, HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x - 10.0)
	_say(bar.position + Vector2(0, 25), "la tua forza attiva: %d" % TableKnights.strength(g, maxi(human, 0)), 8, DIM, false, HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x - 10.0)
	var since: float = _time - _attack_time
	if since < 6.0 and not g.last_attack.is_empty():
		var fade: float = clampf(since / 0.25, 0.0, 1.0) * clampf((6.0 - since) / 0.5, 0.0, 1.0)
		var won: bool = bool(g.last_attack.get("won", false))
		var note := Rect2(16.0, 186.0, size.x - 32.0, 46.0)
		_glass(note, Color(0.03, 0.1, 0.06, fade) if won else Color(0.16, 0.05, 0.03, fade), Color(GREEN if won else RED, 0.8 * fade), true, 8)
		_say(note.position + Vector2(14, 19), "LA FLOTTA ATTACCA // %s" % ("RESPINTA" if won else "CITTÀ SACCHEGGIATE"), 11, Color(GOLD, fade), true)
		_say(note.position + Vector2(14, 35), "Forza %d contro difesa %d." % [int(g.last_attack.get("strength", 0)), int(g.last_attack.get("defence", 0))], 10, Color(INK, fade))


## Le tre proposte di sistema solare: chi ha vinto il tiro ne tocca una.
func _draw_systems(what: StringName, pulse: float) -> void:
	var g: TableGame = game
	var mine: bool = what == &"system"
	var top: float = 152.0
	var gap: float = 8.0
	var h: float = minf((_dice_top - 8.0 - top - gap * 2.0) / 3.0, 150.0)
	for k: int in g.offers.size():
		var offer: Dictionary = g.offers[k]
		var biome: int = int(offer["biome"])
		var glow: Color = TableSystem.GLOWS[biome]
		var rect := Rect2(12.0, top + k * (h + gap), size.x - 24.0, h)
		_glass(rect, Color(0.04, 0.055, 0.08, 1.0), Color(GREEN, 0.5 + 0.5 * pulse) if mine else Color(glow, 0.6), true, 9)
		# Lo schermo del radar con il nome del sistema e il riassunto del seme.
		var screen := Rect2(rect.position + Vector2(10, 10), Vector2(rect.size.x - 20.0, 50.0))
		_box(screen, Color(glow.r * 0.1, glow.g * 0.1 + 0.02, glow.b * 0.1 + 0.03, 1.0), Color(glow, 0.5), 5)
		draw_arc(screen.position + Vector2(22, 25), 13.0, 0.0, TAU, 24, Color(glow, 0.5), 1.0, true)
		draw_line(screen.position + Vector2(22, 25), screen.position + Vector2(22, 25) + Vector2.from_angle(_time * 2.0 + k) * 13.0, glow, 1.5, true)
		draw_circle(screen.position + Vector2(22, 25), 3.0, glow)
		_say(screen.position + Vector2(44, 22), str(offer["name"]).to_upper(), 16, INK, true)
		_say(screen.position + Vector2(44, 39), str(offer["summary"]), 10, glow, false, HORIZONTAL_ALIGNMENT_LEFT, screen.size.x - 50.0)
		var notes: String = TableSystem.BIOME_NOTES[biome]
		if g.events_on:
			notes = "Sul 7: %s. %s" % [TableGame.EVENT_NAMES[biome], TableGame.EVENT_TEXT[biome]]
		draw_multiline_string(_font, rect.position + Vector2(14, 76), notes, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 28.0, 10, 3, DIM)
		# Quante caselle dà ogni risorsa, e quali hanno due porti.
		var mix: Array = offer["mix"]
		var step: float = (rect.size.x - 28.0) / 5.0
		for r: int in TableBoard.RES_COUNT:
			var at: Vector2 = Vector2(rect.position.x + 24.0 + r * step, rect.end.y - 19.0)
			draw_res(at, r, 7.5, Color.WHITE)
			_say(at + Vector2(12, 6), "×%d" % int(mix[r]), 15, INK, true)
			if (offer["harbors"] as Array).count(r) > 1:
				_say(at + Vector2(36, 5), "2 porti", 8, DIM)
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
			draw_res(at, res, 7.0 - k * 1.2, Color(1, 1, 1, 1.0 - k * 0.28))


func _message(what: StringName) -> String:
	var g: TableGame = game
	if g.phase == TableGame.Phase.EXTRA and what == &"" and g.actor() == human:
		return "Costruzione straordinaria: finito il turno di %s puoi costruire o comprare una carta (niente scambi). Poi «Passa»." % g.names[g.current]
	match what:
		&"xhex":
			return "La Navetta tocca più caselle: tocca quella con il bordo verde dove vuoi farlo."
		&"wait":
			return _you(g.events[g.events.size() - 1]) if not g.events.is_empty() else ""
		&"port":
			return "Tocca un tuo avamposto sul Vuoto: diventa Spazioporto, vale 2 punti e da lì partono le Navette." if not TableExplorers.spaceport_spots(g, human).is_empty() else "Nessun tuo avamposto tocca il Vuoto."
		&"xship":
			return "Tocca un lato verde accanto a un tuo Spazioporto: lì nasce la Navetta." if not TableExplorers.ship_edges(g, human).is_empty() else "Serve uno Spazioporto con un lato sul Vuoto."
		&"spot":
			if g.expansion == TableExplorers.ID and TableExplorers.setup_is_port(g):
				return "Ora lo Spazioporto: tocca un cerchio verde sulla costa. Vale 2 punti e da lì partono le Navette."
			return "Tocca un cerchio verde: lì nasce il tuo avamposto. Riceverai le risorse delle caselle che tocca; i numeri rossi escono più spesso."
		&"first_trail":
			if _ship_wanted():
				return "Una Navetta al posto della rotta: tocca un lato verde che dà sul Vuoto."
			return "Ora una rotta: tocca un lato verde accanto all'avamposto."
		&"p_sack":
			return "La Flotta ha sfondato: tocca la città che cedi agli invasori (torna avamposto)."
		&"p_metropolis":
			return "Hai la Metropoli di %s: tocca la città dove metterla. Vale 2 punti e non si saccheggia." % TableKnights.TRACK_NAMES[int(g.pending[0].get("track", 0))]
		&"p_relocate":
			return "La tua Sentinella è stata scacciata: tocca l'angolo verde dove mandarla."
		&"p_draw":
			return "Attacco respinto a pari merito: scegli da quale mazzo pescare una carta progresso."
		&"p_pick":
			return "Scienza 3: i dadi non ti hanno dato niente. Tocca in alto la risorsa che vuoi."
		&"p_progress_discard":
			return "Hai più di 4 carte progresso: scegline una da scartare."
		&"knight":
			return "Tocca un angolo verde su una tua rotta: lì nasce la Sentinella (spenta: va attivata con 1 Nutrienti)." if not TableKnights.knight_spots(g, human).is_empty() else "Nessun angolo libero sulle tue rotte, oppure hai già due Sentinelle di grado 1."
		&"promote":
			return "Tocca la Sentinella da promuovere di un grado."
		&"activate":
			return "Tocca la Sentinella da attivare: costa 1 Nutrienti. Solo quelle attive difendono dalla Flotta."
		&"wall":
			return "Tocca una tua città: le Mura alzano di 2 le carte che puoi tenere quando esce il 7."
		&"chase":
			return "Tocca la tua Sentinella accanto al Razziatore: lo scaccia e lo sposti tu."
		&"kmove":
			return "Tocca la Sentinella attiva da muovere." if _k_from < 0 else "Ora tocca l'angolo verde: libero per spostarla, occupato da una Sentinella più debole per scacciarla."
		&"card":
			return _card_message()
		&"gold":
			return "Giacimento: tocca in alto la risorsa che vuoi. Te ne spettano %d." % g.gold_due[human]
		&"ship":
			return "Tocca un lato verde sul Vuoto: lì parte la Navetta." if not g.ship_edges(human).is_empty() else "Nessun lato libero: la Navetta parte da un tuo avamposto sulla costa o continua una tua Navetta."
		&"move":
			return "Tocca la Navetta da spostare (solo quella in fondo a una rotta aperta)." if _move_from < 0 else "Ora tocca il lato verde dove mandarla."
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
			if g.expansion == 2:
				return "Devi cedere %d carte: tocca in alto quelle che dai. Ne mancano %d." % [g.discard_need[human], left]
			return "È uscito 7 e hai più di 7 risorse: tocca in alto quelle da scartare. Ne mancano %d." % left
		&"raider":
			if g.expansion == TableExplorers.ID:
				return "È uscito 7: sposta il Corsaro su una casella di Vuoto (bordo viola). Deruba chi ha una Navetta lì accanto e sbarra il passo."
			if g.expansion > 0 and g.can_pirate():
				return "Sposta il Razziatore su una casella di terra, oppure il Corsaro nel Vuoto (caselle viola): blocca le Navette vicine."
			return "Sposta il Razziatore: tocca una casella. Finché ci resta, quella casella non produce."
		&"victim":
			return "Tocca in alto il rivale a cui rubare una risorsa."
		&"trail":
			return "Tocca un lato verde per stendere la rotta."
		&"outpost":
			return "Tocca un cerchio verde: serve una tua rotta che ci arrivi." if not g.outpost_spots(human).is_empty() else "Nessun angolo libero raggiunto dalle tue rotte: stendi prima una rotta."
		&"city":
			return "Tocca un tuo avamposto: diventa città e rende il doppio."
		&"pick":
			return "Tocca in alto la risorsa che vuoi." if _pick_kind == TableGame.Dev.MONOPOLY else "Tocca in alto due risorse da prendere."
		&"over":
			return ""
	var tail: String = "Costruisci, scambia o passa il turno."
	if g.expansion == TableExplorers.ID and what == &"":
		var info: Dictionary = _ship_info()
		if not info.is_empty():
			return _ship_message(info)
		if TableExplorers.ship_count(g, human) > 0:
			tail = "Tocca una tua Navetta per muoverla, costruisci o passa il turno."
		if human < g.last_credits.size() and g.last_credits[human] > 0:
			return "Il tiro non ti ha dato risorse: prendi %d Credito. %s" % [g.last_credits[human], tail]
	var got: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var any: bool = false
	for gain: Vector4i in g.last_gains:
		if gain.y == human and gain.z >= 0 and gain.z < 8:
			got[gain.z] += gain.w
			any = true
	if not any:
		return "Questo tiro non ti ha dato niente. %s" % tail
	var parts: PackedStringArray = []
	for r: int in got.size():
		if got[r] > 0:
			parts.append("%d %s" % [got[r], TableBoard.RES_NAMES[r] if r < 5 else TableKnights.GOOD_NAMES[r - 5]])
	return "Hai ricevuto %s. %s" % [", ".join(parts), tail]


## Che cosa chiede la carta progresso che si sta giocando.
func _card_message() -> String:
	var kind: int = int(_card.get("kind", 0))
	var next: Array = _card_next()
	var key: String = next[0]
	var step: StringName = next[1]
	var ask: String = "scegli."
	match TableKnights.PROGRESS_INPUT[kind]:
		"dice":
			ask = "scegli il valore del dado bianco." if key == "a" else "ora il dado rosso."
		"track":
			ask = "scegli lo Sviluppo da comprare con lo sconto."
		"at:wall":
			ask = "tocca la città dove alzare le Mura."
		"at:outpost":
			ask = "tocca l'avamposto che diventa città."
		"at:knight":
			ask = "tocca la Sentinella rivale da scacciare."
		"at:hex":
			ask = "tocca la casella dove mettere l'Emporio."
		"at:raider":
			ask = "tocca la casella dove mandare il Razziatore."
		"swap":
			ask = "tocca la prima casella." if key == "a" else "ora la seconda: i due numeri si scambiano."
		"knights":
			ask = "tocca la Sentinella da promuovere." if key == "a" else "tocca la seconda, oppure «Basta così»."
		"res":
			ask = "tocca in alto una risorsa."
		"good":
			ask = "tocca in alto una merce."
		"card":
			ask = "tocca in alto la risorsa o la merce da scambiare 2 a 1."
		"take2":
			ask = "tocca in alto il rivale." if step == &"player" else "scegli la carta da prendergli."
		"defect":
			ask = "tocca la Sentinella rivale da togliere." if key == "at" else "tocca dove nasce la tua, oppure «Nessuna»."
		"untrail":
			ask = "tocca la rotta aperta da togliere." if key == "at" else "tocca dove rimetterla, oppure «Non rimetterla»."
		"peek":
			ask = "tocca in alto il rivale." if step == &"player" else "scegli la carta progresso da prendergli."
	return "%s: %s" % [TableKnights.PROGRESS_NAMES[kind], ask]


func _draw_message(what: StringName) -> void:
	var rect := Rect2(8.0, _text_top, size.x - 16.0, 48.0)
	var alert: bool = _note != ""
	var tone: Color = RED if alert else (LAMP if what != &"wait" else Color(0.6, 0.64, 0.7))
	_glass(rect, Color(0.03, 0.045, 0.07, 1.0), Color(tone, 0.4), false, 8)
	var c: Vector2 = rect.position + Vector2(20.0, rect.size.y * 0.5)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(10, 8), c + Vector2(-10, 8)]), tone)
	_say(c + Vector2(-2.5, 6.0), "!", 11, Color("07101c"), true)
	var text: String = _note if alert else _message(what)
	var one_line: bool = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x <= rect.size.x - 46.0
	var three: bool = _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, 13).y > _font.get_height(13) * 2.2
	if one_line:
		draw_multiline_string(_font, rect.position + Vector2(38, 29), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, 13, 1, RED if alert else INK)
	elif three:
		draw_multiline_string(_font, rect.position + Vector2(38, 15), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, 11, 3, RED if alert else INK)
	else:
		draw_multiline_string(_font, rect.position + Vector2(38, 20), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, 13, 2, RED if alert else INK)


func _draw_buttons(what: StringName) -> void:
	var g: TableGame = game
	var top: float = _text_top + 56.0
	var w: float = size.x - 16.0
	# Il dock: una lastra unica sotto tutti i comandi.
	_glass(Rect2(2.0, top - 5.0, size.x - 4.0, 124.0), Color(0.015, 0.025, 0.045, 1.0), Color(1, 1, 1, 0.06), true, 10)
	if what == &"answer":
		_draw_offer(top, w)
		return
	if what == &"xhex":
		for h: int in _xhex_opts:
			var ring: PackedVector2Array = _hex_ring(h, 0.9)
			ring.append(ring[0])
			draw_polyline(ring, Color(GREEN, 0.6 + 0.4 * sin(_time * 5.0)), 3.0)
		_button(Rect2(8.0, top + 30.0, w, 54.0), "Annulla", true, func() -> void: _mode = &"")
		return
	if what == &"discard":
		var chosen: int = 0
		for n: int in _discard:
			chosen += n
		_say(Vector2(22.0, top + 22.0), "Scarti scelti: %d di %d. Tocca le risorse in basso." % [chosen, g.discard_need[human]], 13, INK)
		_button(Rect2(8.0, top + 40.0, w, 54.0), "Ricomincia la scelta", chosen > 0, func() -> void: _discard.fill(0))
		return
	if what == &"victim":
		_say(Vector2(22.0, top + 22.0), "Tocca in alto il rivale da derubare (bordo verde).", 13, INK)
		_button(Rect2(8.0, top + 40.0, w, 54.0), "Cambia casella", true, func() -> void:
			_raid_hex = -1
			_raid_pirate = false)
		return
	if what == &"pick":
		_say(Vector2(22.0, top + 22.0), "Tocca le risorse in basso." if _pick_kind == TableGame.Dev.MONOPOLY else "Tocca due risorse in basso (anche la stessa due volte).", 13, INK)
		_button(Rect2(8.0, top + 40.0, w, 54.0), "Annulla la carta", true, func() -> void:
			_mode = &""
			_picks.clear())
		return
	if what == &"start_roll":
		# Prima del primo tiro chi guida la partita decide se giocare con gli eventi cosmici sul 7.
		var fresh_game: bool = true
		for n: int in g.start_roll:
			fresh_game = fresh_game and n == 0
		var chooser: bool = fresh_game and not online and g.expansion < 2
		_button(Rect2(8.0, top, w, 112.0 if not chooser else 66.0), "Tira i dadi", true, func() -> void: send({"p": human, "verb": "start_roll"}), true)
		if chooser:
			_button(Rect2(8.0, top + 72.0, w, 40.0), "Eventi cosmici sul 7: %s" % ("SÌ" if g.events_on else "NO"), true, func() -> void: send({"p": human, "verb": "events", "on": not g.events_on}), false, [], g.events_on)
		return
	if what == &"card":
		_draw_card_dock(top, w)
		return
	if what == &"p_draw":
		var third: float = (w - 12.0) / 3.0
		for t: int in TableKnights.GOODS:
			_button(Rect2(8.0 + t * (third + 6.0), top, third, 112.0), TableKnights.TRACK_NAMES[t], not g.progress_decks[t].is_empty(), func() -> void: send({"p": human, "verb": "draw", "track": t}), false, [], true)
		return
	if what == &"roll" and g.expansion == 2:
		var trick: bool = g.progress[human].has(TableKnights.Card.DICE)
		_button(Rect2(8.0, top, w if not trick else w * 0.62, 112.0), "Tira i dadi", true, func() -> void: send({"p": human, "verb": "roll"}), true)
		if trick:
			_button(Rect2(8.0 + w * 0.64, top, w * 0.36, 112.0), "Trasmutatore", true, play_progress.bind(TableKnights.Card.DICE))
		return
	if what == &"roll":
		var playable: int = g.dev_total(human) - g.devs[human][TableGame.Dev.FINDING] - g.fresh[human][TableGame.Dev.FINDING]
		var has_card: bool = playable > 0 and not g.dev_played
		_button(Rect2(8.0, top, w if not has_card else w * 0.62, 112.0), "Tira i dadi", true, func() -> void: send({"p": human, "verb": "roll"}), true)
		if has_card:
			_button(Rect2(8.0 + w * 0.64, top, w * 0.36, 112.0), "Le tue carte", true, func() -> void: _panel = &"cards")
		return
	if what == &"first_trail" and g.expansion > 0 and not g.setup_ship_edges().is_empty():
		# Alla fondazione, sulla costa, si sceglie tra rotta di terra e Navetta.
		_button(Rect2(8.0, top + 30.0, w * 0.5 - 3.0, 54.0), "Rotta", true, func() -> void: _ship_first = false, false, [], not _ship_first, &"trail")
		_button(Rect2(8.0 + w * 0.5 + 3.0, top + 30.0, w * 0.5 - 3.0, 54.0), "Navetta", true, func() -> void: _ship_first = true, false, [], _ship_first, &"ship")
		_say(Vector2(22.0, top + 18.0), "Cosa parte dal tuo avamposto?", 12, DIM)
		return
	if g.expansion == 2 and g.phase == TableGame.Phase.MAIN and g.actor() == human and not String(what).begins_with("p_") and what != &"wait":
		_draw_knight_dock(what, top, w)
		return
	if g.phase == TableGame.Phase.EXTRA and g.actor() == human and what != &"wait":
		_draw_extra_dock(what, top, w)
		return
	var xp: bool = g.expansion == TableExplorers.ID
	if xp and g.phase == TableGame.Phase.MAIN and g.actor() == human and what != &"wait":
		_draw_explorer_dock(what, top, w)
		return
	if what == &"wait" or what == &"spot" or what == &"first_trail" or what == &"over" or what == &"system" or what == &"gold" or String(what).begins_with("p_") or ((xp or g.expansion == 2) and what == &"raider"):
		# Mentre giocano gli altri: le ultime mosse.
		var lines: int = mini(5, g.events.size() - 1)
		for i: int in lines:
			_say(Vector2(22.0, top + 20.0 + i * 20.0), _you(g.events[g.events.size() - 2 - i]), 12, Color(DIM, 1.0 - i * 0.17), false, HORIZONTAL_ALIGNMENT_LEFT, w - 28.0)
		return
	var busy: bool = what == &"discard" or what == &"raider" or what == &"victim" or what == &"pick"
	var free: bool = g.free_trails == 0
	var sea: bool = g.expansion > 0
	var count: int = 5 if sea else 4
	var bw: float = (w - 6.0 * (count - 1)) / count
	var x: float = 8.0
	var route_cost: Array[int] = g.trail_cost(human)
	_button(Rect2(x, top, bw, 54.0), "Rotta", not busy and g.trails_left[human] > 0 and (g.free_trails > 0 or g.can_pay(human, route_cost)),
		arm.bind(&"trail"), false, route_cost, what == &"trail", &"trail")
	x += bw + 6.0
	if sea:
		_button(Rect2(x, top, bw, 54.0), "Navetta", not busy and g.ships_left[human] > 0 and (g.free_trails > 0 or g.can_pay(human, TableGame.COST_SHIP)),
			arm.bind(&"ship"), false, TableGame.COST_SHIP, what == &"ship", &"ship")
		x += bw + 6.0
	_button(Rect2(x, top, bw, 54.0), "Avamp." if sea else "Avamposto", not busy and free and g.outposts_left[human] > 0 and g.can_pay(human, TableGame.COST_OUTPOST),
		arm.bind(&"outpost"), false, TableGame.COST_OUTPOST, what == &"outpost", &"outpost")
	x += bw + 6.0
	_button(Rect2(x, top, bw, 54.0), "Città", not busy and free and g.cities_left[human] > 0 and g.can_pay(human, TableGame.COST_CITY) and not g.city_spots(human).is_empty(),
		arm.bind(&"city"), false, TableGame.COST_CITY, what == &"city", &"city")
	x += bw + 6.0
	_button(Rect2(x, top, bw, 54.0), "Carta", not busy and free and not g.deck.is_empty() and g.can_pay(human, TableGame.COST_DEV),
		func() -> void: send({"p": human, "verb": "buy_dev"}), false, TableGame.COST_DEV, false, &"card")
	count = 4 if sea else 3
	var cw: float = (w - 6.0 * (count - 1)) / count
	x = 8.0
	_button(Rect2(x, top + 60.0, cw, 52.0), "Scambia", not busy and free, func() -> void:
		_give = [0, 0, 0, 0, 0]
		_take = [0, 0, 0, 0, 0]
		_trade_note = ""
		_panel = &"trade")
	x += cw + 6.0
	_button(Rect2(x, top + 60.0, cw, 52.0), "Carte (%d)" % g.dev_total(human), not busy and free and g.dev_total(human) > 0, func() -> void: _panel = &"cards")
	x += cw + 6.0
	if sea:
		_button(Rect2(x, top + 60.0, cw, 52.0), "Sposta", not busy and free and not g.movable_ships(human).is_empty(), arm.bind(&"move"), false, [], what == &"move")
		x += cw + 6.0
	_button(Rect2(x, top + 60.0, cw, 52.0), "Fine turno", not busy and free, func() -> void: send({"p": human, "verb": "end"}), true)

## La costruzione straordinaria (5-6 giocatori): alla fine del turno di un altro si può costruire o comprare una carta.
func _draw_extra_dock(what: StringName, top: float, w: float) -> void:
	var g: TableGame = game
	var can: PackedStringArray = g.extra_options(human)
	var bw: float = (w - 18.0) / 4.0
	var x: float = 8.0
	_button(Rect2(x, top, bw, 54.0), "Rotta", can.has("build_trail"), arm.bind(&"trail"), false, g.trail_cost(human), what == &"trail", &"trail")
	x += bw + 6.0
	_button(Rect2(x, top, bw, 54.0), "Avamposto", can.has("build_outpost"), arm.bind(&"outpost"), false, TableGame.COST_OUTPOST, what == &"outpost", &"outpost")
	x += bw + 6.0
	_button(Rect2(x, top, bw, 54.0), "Città", can.has("build_city"), arm.bind(&"city"), false, TableGame.COST_CITY, what == &"city", &"city")
	x += bw + 6.0
	_button(Rect2(x, top, bw, 54.0), "Carta", can.has("buy_dev"), func() -> void: send({"p": human, "verb": "buy_dev"}), false, TableGame.COST_DEV, false, &"card")
	_button(Rect2(8.0, top + 60.0, w, 52.0), "Passa", true, func() -> void:
		_mode = &""
		send({"p": human, "verb": "pass"}), true)


## Il dock di Città e Cavalieri: costruzioni sopra; scambi, Sviluppi, carte, Sentinelle e fine turno sotto.
func _draw_knight_dock(what: StringName, top: float, w: float) -> void:
	var g: TableGame = game
	var free: bool = g.free_trails == 0
	var bw: float = (w - 24.0) / 5.0
	var route_cost: Array[int] = g.trail_cost(human)
	_button(Rect2(8.0, top, bw, 54.0), "Rotta", g.trails_left[human] > 0 and (g.free_trails > 0 or g.can_pay(human, route_cost)),
		arm.bind(&"trail"), false, route_cost, what == &"trail", &"trail")
	_button(Rect2(8.0 + (bw + 6.0), top, bw, 54.0), "Avamp.", free and g.outposts_left[human] > 0 and g.can_pay(human, TableGame.COST_OUTPOST),
		arm.bind(&"outpost"), false, TableGame.COST_OUTPOST, what == &"outpost", &"outpost")
	_button(Rect2(8.0 + 2.0 * (bw + 6.0), top, bw, 54.0), "Città", free and g.cities_left[human] > 0 and g.can_pay(human, TableGame.COST_CITY) and not g.city_spots(human).is_empty(),
		arm.bind(&"city"), false, TableGame.COST_CITY, what == &"city", &"city")
	_button(Rect2(8.0 + 3.0 * (bw + 6.0), top, bw, 54.0), "Sentin.", free and g.can_pay(human, TableKnights.COST_KNIGHT) and TableKnights.knight_count(g, human, 1) < TableKnights.KNIGHTS_PER_RANK and not TableKnights.knight_spots(g, human).is_empty(),
		arm.bind(&"knight"), false, TableKnights.COST_KNIGHT, what == &"knight", &"knight")
	_button(Rect2(8.0 + 4.0 * (bw + 6.0), top, bw, 54.0), "Mura", free and g.can_pay(human, TableKnights.COST_WALL) and not TableKnights.wall_spots(g, human).is_empty(),
		arm.bind(&"wall"), false, TableKnights.COST_WALL, what == &"wall", &"wall")
	var open := func(panel: StringName) -> void:
		_mode = &""
		_k_from = -1
		_note = ""
		_trade_note = ""
		_give = [0, 0, 0, 0, 0, 0, 0, 0]
		_take = [0, 0, 0, 0, 0, 0, 0, 0]
		_panel = panel
	_button(Rect2(8.0, top + 60.0, bw, 52.0), "Scambia", free, open.bind(&"trade"))
	_button(Rect2(8.0 + (bw + 6.0), top + 60.0, bw, 52.0), "Sviluppi", free, open.bind(&"improve"), false, [], not TableKnights.improvable(g, human).is_empty())
	_button(Rect2(8.0 + 2.0 * (bw + 6.0), top + 60.0, bw, 52.0), "Carte %d" % g.progress[human].size(), free and not g.progress[human].is_empty(), open.bind(&"progress"))
	_button(Rect2(8.0 + 3.0 * (bw + 6.0), top + 60.0, bw, 52.0), "Truppe", free and not TableKnights.knights_of(g, human).is_empty(), open.bind(&"troops"), false, [], TROOP_MODES.has(what))
	_button(Rect2(8.0 + 4.0 * (bw + 6.0), top + 60.0, bw, 52.0), "Fine", free, func() -> void:
		_mode = &""
		send({"p": human, "verb": "end"}), true)


## Il dock mentre si gioca una carta progresso: le scelte del passo in corso e «Annulla».
func _draw_card_dock(top: float, w: float) -> void:
	var g: TableGame = game
	var step: StringName = _card_need()
	match step:
		&"dice":
			var dw: float = (w - 30.0) / 6.0
			for n: int in 6:
				_button(Rect2(8.0 + n * (dw + 6.0), top, dw, 54.0), str(n + 1), true, _card_give.bind(n + 1))
		&"track":
			var tw: float = (w - 12.0) / 3.0
			for t: int in TableKnights.GOODS:
				_button(Rect2(8.0 + t * (tw + 6.0), top, tw, 54.0), TableKnights.TRACK_NAMES[t], _card_opts.has(t), _card_give.bind(t))
		&"theirs":
			var cw: float = (w - 42.0) / 8.0
			for i: int in TableKnights.CARD_KINDS:
				var box := Rect2(8.0 + i * (cw + 6.0), top, cw, 54.0)
				var n2: int = _their_cards(i)
				_button(box, "", n2 > 0, _card_give.bind(i))
				draw_res(box.position + Vector2(cw * 0.5, 18.0), i, 6.5, Color(1, 1, 1, 1.0 if n2 > 0 else 0.35))
				_say(box.position + Vector2(0, 46), str(n2), 12, INK if n2 > 0 else DIM, true, HORIZONTAL_ALIGNMENT_CENTER, cw)
		&"theircards":
			var theirs: PackedInt32Array = g.progress[int(_card.get("victim", 0))]
			var seen: Array[int] = []
			for kind: int in theirs:
				if not seen.has(kind):
					seen.append(kind)
			var pw: float = (w - 6.0 * maxi(seen.size() - 1, 0)) / maxi(seen.size(), 1)
			for i: int in seen.size():
				_button(Rect2(8.0 + i * (pw + 6.0), top, pw, 54.0), TableKnights.PROGRESS_NAMES[seen[i]], true, _card_give.bind(seen[i]))
		_:
			_say(Vector2(8.0, top + 32.0), TableKnights.PROGRESS_TEXT[int(_card.get("kind", 0))], 11, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, w)
	var skip: bool = _card_optional()
	var half: float = (w - 6.0) / 2.0
	if skip:
		var label: String = "Basta così" if TableKnights.PROGRESS_INPUT[int(_card["kind"])] == "knights" else ("Nessuna" if TableKnights.PROGRESS_INPUT[int(_card["kind"])] == "defect" else "Non rimetterla")
		_button(Rect2(8.0, top + 60.0, half, 52.0), label, true, _card_give.bind(-1), true)
	_button(Rect2(8.0 + (half + 6.0 if skip else 0.0), top + 60.0, half if skip else w, 52.0), "Annulla", true, func() -> void:
		_card = {}
		_card_opts = PackedInt32Array())


## Gli Sviluppi della città: tre rami, cinque livelli, il potere del terzo e la Metropoli dal quarto.
func _draw_improve() -> void:
	var g: TableGame = game
	var rect: Rect2 = _open_panel(388.0, "Sviluppi della città")
	for t: int in TableKnights.GOODS:
		var row := Rect2(rect.position.x + 12.0, rect.position.y + 58.0 + t * 106.0, rect.size.x - 24.0, 100.0)
		var level: int = g.improve[human][t]
		_glass(row, Color(0.03, 0.045, 0.07, 1.0), Color(TRACK_COLORS[t], 0.5), false, 8)
		_say(row.position + Vector2(12, 20), TableKnights.TRACK_NAMES[t].to_upper(), 13, TRACK_COLORS[t], true)
		for k: int in TableKnights.LEVELS:
			var dot: Vector2 = row.position + Vector2(104.0 + k * 16.0, 15.0)
			draw_circle(dot, 6.0, Color(0, 0, 0, 0.8))
			draw_circle(dot, 4.4, TRACK_COLORS[t] if k < level else Color(0.22, 0.24, 0.28))
		var holder: int = g.metro_holder[t]
		_say(row.position + Vector2(0, 20), "Metropoli: %s" % (g.names[holder] if holder >= 0 else "libera"), 10, colors[holder] if holder >= 0 else DIM, true, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 12.0)
		draw_multiline_string(_font, row.position + Vector2(12, 38), TableKnights.TRACK_POWER[t], HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 24.0, 10, 2, Color(INK, 0.9))
		var why: String = TableKnights.improve_why(g, human, t) if level < TableKnights.LEVELS else "Ramo completo."
		var price: int = TableKnights.improve_cost(g, human, t) if level < TableKnights.LEVELS else 0
		var buy := Rect2(row.end.x - 150.0, row.end.y - 36.0, 142.0, 30.0)
		_button(buy, "Livello %d · %d" % [level + 1, price] if level < TableKnights.LEVELS else "Completo", why == "", func() -> void: send({"p": human, "verb": "improve", "track": t}), why == "")
		if level < TableKnights.LEVELS:
			draw_res(Vector2(buy.end.x - 16.0, buy.get_center().y), 5 + t, 5.5, Color.WHITE)
		_say(row.position + Vector2(12, row.size.y - 14.0), why if why != "" else "Hai %d %s." % [g.goods[human][t], TableKnights.GOOD_NAMES[t]], 10, DIM, false, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 170.0)


## Le Sentinelle: promuovere, attivare, spostare o scacciare, cacciare il Razziatore.
func _draw_troops() -> void:
	var g: TableGame = game
	var rect: Rect2 = _open_panel(262.0, "Sentinelle")
	_say(rect.position + Vector2(22, 68), "Forza attiva: tua %d, di tutti %d. La Flotta attacca con forza %d tra %d passi." % [TableKnights.strength(g, human), TableKnights.defence_total(g), TableKnights.fleet_strength(g), TableKnights.FLEET_STEPS - g.fleet], 11, INK, false, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 40.0)
	var bw: float = (rect.size.x - 30.0) / 2.0
	var go := func(mode: StringName) -> void:
		_panel = &""
		_note = ""
		_k_from = -1
		_mode = mode
	var chase: bool = false
	for v: int in TableKnights.acting_knights(g, human):
		chase = chase or TableKnights.can_chase(g, human, v)
	_button(Rect2(rect.position.x + 12.0, rect.position.y + 84.0, bw, 74.0), "Promuovi", g.can_pay(human, TableKnights.COST_KNIGHT) and not TableKnights.promotable(g, human).is_empty(), go.bind(&"promote"), false, TableKnights.COST_KNIGHT, false, &"knight")
	_button(Rect2(rect.position.x + 18.0 + bw, rect.position.y + 84.0, bw, 74.0), "Attiva", g.can_pay(human, TableKnights.COST_ACTIVATE) and not TableKnights.inactive_knights(g, human).is_empty(), go.bind(&"activate"), false, TableKnights.COST_ACTIVATE, false, &"knight")
	_button(Rect2(rect.position.x + 12.0, rect.position.y + 164.0, bw, 74.0), "Sposta o scaccia", not TableKnights.acting_knights(g, human).is_empty(), go.bind(&"kmove"), false, [], false, &"knight")
	_button(Rect2(rect.position.x + 18.0 + bw, rect.position.y + 164.0, bw, 74.0), "Caccia il Razziatore", chase, go.bind(&"chase"), false, [], false, &"knight")


## Le carte progresso in mano: si giocano da qui; oltre le quattro se ne scarta una.
func _draw_progress(discarding: bool) -> void:
	var g: TableGame = game
	var hand: PackedInt32Array = g.progress[human]
	var rect: Rect2 = _open_panel(96.0 + maxi(hand.size(), 1) * 76.0, "Scarta una carta" if discarding else "Carte progresso")
	if hand.is_empty():
		_say(rect.position + Vector2(22, 84), "Nessuna carta: si pescano quando il dado degli eventi dà il colore di un tuo Sviluppo.", 11, DIM, false, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 44.0)
	for i: int in hand.size():
		var kind: int = hand[i]
		var tone: Color = TRACK_COLORS[TableKnights.PROGRESS_TRACK[kind]]
		var row := Rect2(rect.position.x + 12.0, rect.position.y + 56.0 + i * 76.0, rect.size.x - 24.0, 70.0)
		_glass(row, Color(0.03, 0.045, 0.07, 1.0), Color(tone, 0.55), false, 8)
		draw_rect(Rect2(row.position + Vector2(5, 8), Vector2(3, row.size.y - 16.0)), tone)
		_say(row.position + Vector2(16, 19), TableKnights.PROGRESS_NAMES[kind].to_upper(), 12, tone, true)
		draw_multiline_string(_font, row.position + Vector2(16, 35), TableKnights.PROGRESS_TEXT[kind], HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 116.0, 10, 3, Color(INK, 0.92))
		var act := Rect2(row.end.x - 90.0, row.position.y + 17.0, 82.0, 36.0)
		if discarding:
			_button(act, "Scarta", true, func() -> void: send({"p": human, "verb": "progress_discard", "kind": kind}), true)
		else:
			var can: bool = TableKnights.progress_playable(g, human, kind)
			_button(act, "Gioca", can, play_progress.bind(kind), can)
	if g.point_cards[human] > 0:
		_say(Vector2(rect.position.x + 22.0, rect.end.y - 12.0), "Carte da 1 punto già rivelate: %d." % g.point_cards[human], 11, GOLD)


func _open_panel(height: float, title: String) -> Rect2:
	_hit(Rect2(Vector2.ZERO, size), func() -> void: _panel = &"")
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.01, 0.03, 0.66))
	var rect := Rect2(8.0, size.y - height - 8.0, size.x - 16.0, height)
	_glass(rect, Color(0.035, 0.05, 0.075, 1.0), Color(1, 1, 1, 0.1), true, 12)
	_hit(rect, func() -> void: pass)
	# La maniglia del foglio e il titolo con la sua riga.
	_box(Rect2(rect.get_center().x - 22.0, rect.position.y + 7.0, 44.0, 4.0), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), 2)
	_say(rect.position + Vector2(22, 37), title.to_upper(), 17, INK, true)
	draw_line(rect.position + Vector2(20, 47), rect.position + Vector2(rect.size.x - 20.0, 47), Color(0, 0, 0, 0.6), 2.0)
	draw_rect(Rect2(rect.position + Vector2(20, 46), Vector2(40, 2)), LAMP)
	_button(Rect2(rect.end.x - 92.0, rect.position.y + 13.0, 72.0, 28.0), "Chiudi", true, func() -> void: _panel = &"", false, [], true)
	return rect


func _draw_trade() -> void:
	var g: TableGame = game
	var cav: bool = g.expansion == 2
	var kinds: int = TableKnights.CARD_KINDS if cav else TableBoard.RES_COUNT
	if _give.size() != kinds:
		_give.resize(kinds)
		_give.fill(0)
		_take.resize(kinds)
		_take.fill(0)
	var rect: Rect2 = _open_panel(346.0, "Scambia")
	var cell: float = (rect.size.x - 24.0) / kinds
	var rows: Array = [["Dai", _give, 72.0], ["Vuoi", _take, 152.0]]
	for row: Array in rows:
		var list: Array = row[1]
		var y: float = rect.position.y + float(row[2])
		_say(Vector2(rect.position.x + 16.0, y - 6.0), str(row[0]).to_upper(), 11, LAMP, true)
		for r: int in kinds:
			var box := Rect2(rect.position.x + 12.0 + r * cell, y, cell - 4.0, 56.0)
			var n: int = int(list[r])
			var tone: Color = RES_COLORS[r] if r < 5 else GOOD_COLORS[r - 5]
			var own: int = TableKnights.held(g, human, r) if cav else g.hand[human][r]
			var rate: int = TableKnights.card_ratio(g, human, r) if cav else g.ratio(human, r)
			_glass(box, Color(0.03, 0.045, 0.07, 1.0), Color(tone, 0.9 if n > 0 else 0.0), false, 8)
			if cav:
				draw_res(box.position + Vector2(11, 18), r, 6.5, Color.WHITE)
				_say(box.position + Vector2(0, 26), str(n), 16, INK if n > 0 else DIM, true, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 5.0)
			else:
				draw_res(box.position + Vector2(16, 20), r, 9.0, Color.WHITE)
				_say(box.position + Vector2(30, 25), str(n), 20, INK if n > 0 else DIM, true)
			var giving: bool = str(row[0]) == "Dai"
			var limit: int = own if giving else 4
			_say(box.position + Vector2(0, 48), "hai %d" % own, 9 if cav else 10, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
			if giving:
				_say(box.position + Vector2(0, 11), "%d:1" % rate, 8 if cav else 9, LAMP, true, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 4.0)
			_hit(box, func() -> void:
				list[r] = 0 if int(list[r]) >= limit else int(list[r]) + 1
				_trade_note = "")
	_say(Vector2(rect.position.x + 14.0, rect.position.y + 232.0), "In alto a destra in «Dai»: quante uguali chiede la riserva per una.", 11, DIM)
	var note: String = _trade_note if _trade_note != "" else _bank_hint()
	_say(Vector2(rect.position.x + 14.0, rect.position.y + 254.0), note, 12, INK)
	var bw: float = (rect.size.x - 30.0) / 2.0
	_button(Rect2(rect.position.x + 12.0, rect.end.y - 64.0, bw, 52.0), "Con la riserva", _bank_plan().x >= 0, _trade_bank)
	_button(Rect2(rect.position.x + 18.0 + bw, rect.end.y - 64.0, bw, 52.0), "Proponi ai rivali", _sum(_give) > 0 and _sum(_take) > 0, _trade_rivals, true)


## Tutto quello che la persona ha in mano, risorse e merci: per capire se uno scambio è andato in porto.
func _held_all() -> Array:
	var out: Array = Array(game.hand[human])
	if game.expansion == 2:
		out.append_array(Array(game.goods[human]))
	return out


## La proposta ai rivali come comando: con Città e Cavalieri le merci viaggiano a parte.
func _offer_cmd(q: int) -> Dictionary:
	var cmd: Dictionary = {"p": human, "verb": "offer", "with": q, "give": _give.slice(0, 5), "get": _take.slice(0, 5)}
	if game.expansion == 2:
		cmd["give_goods"] = _give.slice(5, 8)
		cmd["get_goods"] = _take.slice(5, 8)
	return cmd


func _sum(list: Array) -> int:
	var total: int = 0
	for n: int in list:
		total += n
	return total


## La risorsa che si darebbe alla riserva e quante ne servono (x < 0 = lo scambio non torna).
func _bank_plan() -> Vector2i:
	var give: int = -1
	for r: int in _give.size():
		if int(_give[r]) > 0:
			if give >= 0:
				return Vector2i(-1, 0)
			give = r
	var wanted: int = _sum(_take)
	if give < 0 or wanted == 0 or int(_take[give]) > 0:
		return Vector2i(-1, 0)
	var needed: int = (TableKnights.card_ratio(game, human, give) if game.expansion == 2 else game.ratio(human, give)) * wanted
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
	for r: int in _take.size():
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
		_offer_hand = _held_all()
		_offer_open = true
		_trade_note = "Proposta inviata: aspetto le risposte."
		_offer_next()
		return
	var before: Array = _held_all()
	for step: int in range(1, game.players):
		var q: int = (human + step) % game.players
		var why: String = game.command(_offer_cmd(q))
		if why != "":
			_trade_note = why
			return
		game.command(TableBot.next_command(game, q))
		if _held_all() != before:
			_panel = &""
			_note = ""
			return
	_trade_note = "Nessun rivale accetta. Prova a offrire di più o a chiedere altro."


func _offer_next() -> void:
	if _offer_left.is_empty():
		_trade_note = "Nessuno accetta. Prova a offrire di più o a chiedere altro."
		return
	var q: int = _offer_left.pop_front()
	_net_send(_offer_cmd(q))


## La proposta ricevuta da un rivale: che cosa ti dà, che cosa vuole, e i due pulsanti.
func _draw_offer(top: float, w: float) -> void:
	var from: int = int(game.offer["from"])
	var sides: Array = [["Ti dà", game.offer["give"]], ["Vuole", game.offer["get"]]]
	for i: int in 2:
		var x: float = 16.0 + i * (w * 0.5 + 3.0)
		_glass(Rect2(8.0 + i * (w * 0.5 + 3.0), top, w * 0.5 - 3.0, 34.0), GLASS, Color(colors[from] if i == 0 else LAMP, 0.6), false, 10)
		_say(Vector2(x, top + 20.0), str(sides[i][0]), 13, colors[from] if i == 0 else DIM, true)
		var list: Array = Array(sides[i][1]).duplicate()
		if game.expansion == 2:
			list.append_array(Array(game.offer.get("give_goods" if i == 0 else "get_goods", [0, 0, 0])))
		var dx: float = 52.0
		var kinds: int = 0
		for n: Variant in list:
			if int(n) > 0:
				kinds += 1
		var step: float = minf(30.0, (w * 0.5 - 62.0) / maxf(1.0, kinds))
		for r: int in list.size():
			if int(list[r]) > 0:
				draw_res(Vector2(x + dx, top + 15.0), r, 7.0, Color.WHITE)
				_say(Vector2(x + dx + 9.0, top + 21.0), str(int(list[r])), 12 if step < 30.0 else 13, INK, true)
				dx += step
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
	var card_h: float = 262.0
	var rect: Rect2 = _open_panel(84.0 + rows * (card_h + 8.0), "Le tue carte")
	var card_w: float = (rect.size.x - 24.0 - 16.0) / 3.0
	var k: float = card_w / 280.0
	for i: int in kinds.size():
		var kind: int = kinds[i]
		var ready: int = g.devs[human][kind]
		var total: int = ready + g.fresh[human][kind]
		# La spia dice il tipo: rossa il Guardiano, oro i punti, ambra i progressi.
		var tone: Color = RED if kind == TableGame.Dev.GUARD else (GOLD if kind == TableGame.Dev.FINDING else LAMP)
		@warning_ignore("integer_division")
		var card := Rect2(rect.position.x + 12.0 + (i % 3) * (card_w + 8.0), rect.position.y + 56.0 + (i / 3) * (card_h + 8.0), card_w, card_h - 34.0)
		# Segnaposto della carta: riquadro con lo schermo in alto e il testo sotto.
		var top_h: float = 250.0 * k
		_box(card, Color(0.09, 0.1, 0.13), Color(tone, 0.7), 6)
		_box(Rect2(card.position + Vector2(6, 6), Vector2(card_w - 12.0, top_h - 10.0)), Color(0.02, 0.03, 0.05), Color(0, 0, 0, 0), 4)
		_draw_dev_art(card.position + Vector2(card_w * 0.5, top_h * 0.5 - 2.0), kind, LAMP)
		_say(card.position + Vector2(0, 22), "×%d" % total, 11, INK, true, HORIZONTAL_ALIGNMENT_RIGHT, card_w - 16.0)
		draw_circle(Vector2(card.end.x - 11.0, card.end.y - 9.0), 3.0, tone)
		_say(card.position + Vector2(12, top_h + 4.0), TableGame.DEV_NAMES[kind].to_upper(), 9, tone, true)
		draw_multiline_string(_font, card.position + Vector2(12, top_h + 15.0), TableGame.DEV_TEXT[kind], HORIZONTAL_ALIGNMENT_LEFT, card_w - 24.0, 8, 6, Color(INK, 0.92))
		if kind == TableGame.Dev.FINDING:
			_say(Vector2(card.position.x, card.end.y + 22.0), "1 PUNTO", 11, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, card_w)
		else:
			var can: bool = ready > 0 and not g.dev_played
			_button(Rect2(card.position.x + 2.0, card.end.y + 4.0, card_w - 4.0, 28.0), "Gioca" if ready > 0 else "Dal prossimo", can, play_dev.bind(kind), can)
	if g.dev_played:
		_say(Vector2(rect.position.x + 22.0, rect.end.y - 12.0), "Hai già giocato una carta in questo turno.", 11, DIM)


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



func _draw_chat() -> void:
	var rect: Rect2 = _open_panel(372.0, "Chat della stanza")
	var shown: int = mini(_chat.size(), 9)
	if shown == 0:
		_say(rect.position + Vector2(22, 80), "Ancora nessun messaggio. Scrivi qui sotto o tocca una frase pronta.", 11, DIM, false, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 44.0)
	for i: int in shown:
		var line: Dictionary = _chat[_chat.size() - shown + i]
		var y: float = rect.position.y + 74.0 + i * 22.0
		var who: String = "%s: " % str(line["who"])
		_say(Vector2(rect.position.x + 22.0, y), who, 12, line["color"], true)
		var used: float = _bold.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_say(Vector2(rect.position.x + 22.0 + used, y), str(line["text"]), 12, INK, false, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 44.0 - used)
	var qw: float = (rect.size.x - 24.0 - 6.0) / 2.0
	for i: int in CHAT_QUICK.size():
		@warning_ignore("integer_division")
		_button(Rect2(rect.position.x + 12.0 + (i % 2) * (qw + 6.0), rect.end.y - 118.0 + (i / 2) * 32.0, qw, 28.0), CHAT_QUICK[i], true, _chat_send.bind(CHAT_QUICK[i]))
	_chat_edit.position = Vector2(rect.position.x + 12.0, rect.end.y - 50.0)
	_chat_edit.size = Vector2(rect.size.x - 24.0 - 86.0, 40.0)
	_button(Rect2(rect.end.x - 92.0, rect.end.y - 50.0, 80.0, 40.0), "Invia", true, func() -> void: _chat_send(_chat_edit.text), true)


func _draw_help() -> void:
	var rect: Rect2 = _open_panel(560.0 if game.expansion == 1 else (640.0 if game.expansion >= 2 else 420.0), "Come si vince")
	var y: float = rect.position.y + 72.0
	var lines: Array[String] = (HELP + HELP_SEA).duplicate() if game.expansion == 1 else HELP.duplicate()
	if game.expansion == 2:
		# Con Città e Cavalieri non ci sono Guardiani né Scoperte, e le Mura alzano il limite del 7.
		lines = [HELP[0], "Avamposto 1 punto, città 2 punti, Metropoli 2 punti in più.", HELP[2], HELP[5],
			"Con il 7 non produce nessuno: chi ha più di 7 carte (più 2 per ogni Mura) ne scarta metà e il Razziatore blocca una casella."]
		lines.append_array(HELP_KNIGHTS)
	lines[0] = "Vince chi arriva per primo a %d punti, nel suo turno." % game.goal
	if game.expansion == TableExplorers.ID:
		lines = ["Vince chi arriva per primo a %d punti: 1 per avamposto, 2 per Spazioporto, più i punti missione e gli Encomi. Niente città né carte." % game.goal]
		lines.append_array(TableExplorers.HELP)
	var small: bool = game.expansion >= 2
	for line: String in lines:
		draw_circle(Vector2(rect.position.x + 20.0, y - 4.0), 2.5, LAMP)
		var fs: int = 11 if small else 13
		draw_multiline_string(_font, Vector2(rect.position.x + 32.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, fs, 4 if small else 3, INK)
		y += (18.0 if small else 22.0) * ceilf(_font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 48.0, fs).y / _font.get_height(fs)) + 6.0



func _draw_over() -> void:
	var g: TableGame = game
	_hit(Rect2(Vector2.ZERO, size), func() -> void: pass)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.01, 0.03, 0.74))
	var tone: Color = colors[g.winner]
	var high: float = minf(size.y - 40.0, 214.0 + g.players * 52.0 + 150.0)
	var rect := Rect2(14.0, (size.y - high) * 0.5, size.x - 28.0, high)
	_glass(rect, Color(0.035, 0.05, 0.075, 1.0), Color(tone, 0.7), true, 12)
	_hazard(Rect2(rect.position + Vector2(20, 14), Vector2(rect.size.x - 40.0, 6)))
	_say(rect.position + Vector2(0, 42), "FINE PARTITA // %d TURNI" % g.turn, 11, DIM, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	_say(rect.position + Vector2(0, 76), "HAI VINTO!" if g.winner == human else "VINCE %s" % g.names[g.winner].to_upper(), 28, tone, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	# Il distintivo di chi ha vinto.
	var badge := Rect2(rect.get_center().x - 96.0, rect.position.y + 86.0, 192.0, 22.0)
	_box(badge, Color("120c04"), Color(GOLD, 0.7), 11)
	_say(badge.position + Vector2(0, 15), "SALVATORE DEL SISTEMA", 10, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x)
	# La classifica: una riga a testa con da dove vengono i punti.
	var rank: Array = range(g.players)
	rank.sort_custom(func(a: int, b: int) -> bool: return g.points(a) > g.points(b) or (g.points(a) == g.points(b) and a < b))
	for i: int in rank.size():
		var p: int = rank[i]
		var row := Rect2(rect.position.x + 12.0, rect.position.y + 118.0 + i * 52.0, rect.size.x - 24.0, 46.0)
		_glass(row, Color(colors[p].r * 0.1, colors[p].g * 0.1, colors[p].b * 0.1 + 0.02, 1.0), Color(colors[p], 0.85 if p == g.winner else 0.25), false, 8)
		_say(row.position + Vector2(10, 21), str(i + 1), 14, DIM, true)
		draw_circle(row.position + Vector2(32, 16), 4.5, colors[p])
		_say(row.position + Vector2(42, 21), g.names[p], 15, colors[p], true)
		var detail: Dictionary = g.points_detail(p)
		var parts: PackedStringArray = []
		parts.append("%d avamposti" % int(detail.get("outpost_count", 0)))
		if g.expansion == TableExplorers.ID:
			parts.append("%d spazioporti" % int(detail.get("spaceport_count", 0)))
			if int(detail.get("missions", 0)) > 0:
				parts.append("missioni +%d" % int(detail.get("missions", 0)))
			if int(detail.get("encomi", 0)) > 0:
				parts.append("encomi +%d" % int(detail.get("encomi", 0)))
		else:
			parts.append("%d città" % int(detail.get("city_count", 0)))
		if int(detail.get("cards", 0)) > 0:
			parts.append("%d scoperte" % int(detail.get("cards", 0)))
		if int(detail.get("longest", 0)) > 0:
			parts.append("rotta +2")
		if int(detail.get("guard", 0)) > 0:
			parts.append("guardia +2")
		if int(detail.get("metropolis", 0)) > 0:
			parts.append("metropoli +%d" % int(detail.get("metropolis", 0)))
		if int(detail.get("defender", 0)) > 0:
			parts.append("difensore +%d" % int(detail.get("defender", 0)))
		if int(detail.get("progress", 0)) > 0:
			parts.append("carte +%d" % int(detail.get("progress", 0)))
		if int(detail.get("merchant", 0)) > 0:
			parts.append("emporio +1")
		if int(detail.get("islands", 0)) > 0:
			parts.append("frammenti +%d" % int(detail.get("islands", 0)))
		_say(row.position + Vector2(10, 38), " · ".join(parts), 10, DIM, false, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 60.0)
		_say(row.position + Vector2(0, 31), "%02d" % g.points(p), 22, INK, true, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 12.0)
	# I tiri della partita: quante volte è uscito ogni numero.
	var chart := Rect2(rect.position.x + 12.0, rect.position.y + 124.0 + rank.size() * 52.0, rect.size.x - 24.0, 78.0)
	_box(chart, Color("0b0f15"), Color(1, 1, 1, 0.08), 6)
	_say(chart.position + Vector2(8, 13), "TIRI DELLA PARTITA", 8, DIM, true)
	var most: int = 1
	for n: int in range(2, 13):
		most = maxi(most, g.roll_counts[n])
	var bar_w: float = (chart.size.x - 16.0) / 11.0
	for n: int in range(2, 13):
		var x: float = chart.position.x + 8.0 + (n - 2) * bar_w
		var tall: float = 34.0 * g.roll_counts[n] / most
		draw_rect(Rect2(x + 3.0, chart.end.y - 16.0 - tall, bar_w - 6.0, tall), RED if n == 7 else (LAMP if n == 6 or n == 8 else Color(0.6, 0.64, 0.7)))
		_say(Vector2(x, chart.end.y - 4.0), str(n), 9, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, bar_w)
		if g.roll_counts[n] > 0:
			_say(Vector2(x, chart.end.y - 19.0 - tall), str(g.roll_counts[n]), 8, INK, false, HORIZONTAL_ALIGNMENT_CENTER, bar_w)
	var bw: float = (rect.size.x - 36.0) / 3.0
	if online and net != null and net.host and not net.legacy:
		# Chi guida riporta tutti nella sala d'attesa: rivincita con gli stessi amici.
		var half: float = (rect.size.x - 30.0) * 0.5
		_button(Rect2(rect.position.x + 12.0, rect.end.y - 60.0, half, 48.0), "Menu", true, func() -> void: menu_requested.emit())
		_button(Rect2(rect.position.x + 18.0 + half, rect.end.y - 60.0, half, 48.0), "Alla stanza", true, func() -> void: net.back_to_room(), true)
	elif online:
		_button(Rect2(rect.position.x + 12.0, rect.end.y - 60.0, rect.size.x - 24.0, 48.0), "Menu", true, func() -> void: menu_requested.emit(), true)
	else:
		_button(Rect2(rect.position.x + 12.0, rect.end.y - 60.0, bw, 48.0), "Menu", true, func() -> void: menu_requested.emit())
		_button(Rect2(rect.position.x + 18.0 + bw, rect.end.y - 60.0, bw, 48.0), "Stesso seme", true, func() -> void: start(g.seed_used, _last_names, maxi(human, 0), _last_rules))
		_button(Rect2(rect.position.x + 24.0 + bw * 2.0, rect.end.y - 60.0, bw, 48.0), "Rivincita", true, func() -> void: start(g.seed_used + 1, _last_names, maxi(human, 0), _last_rules), true)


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


## I verbi alla seconda persona quando chi agisce è «Tu» («Tu fondi», non «Tu fonda»).
const YOU_VERBS: Dictionary[String, String] = {
	"affronta": "affronti", "alza": "alzi", "apre": "apri", "arriva": "arrivi", "arruola": "arruoli", "attiva": "attivi",
	"caccia": "cacci", "cambia": "cambi", "carica": "carichi", "commercia": "commerci", "compra": "compri",
	"consegna": "consegni", "dà": "dai", "fa": "fai", "fonda": "fondi", "gioca": "giochi", "ha": "hai",
	"imbarca": "imbarchi", "lancia": "lanci", "paga": "paghi", "passa": "passi", "perde": "perdi", "pesca": "peschi",
	"porta": "porti", "prende": "prendi", "promuove": "promuovi", "propone": "proponi", "raggiunge": "raggiungi",
	"rifiuta": "rifiuti", "rivela": "riveli", "sbarca": "sbarchi", "scaccia": "scacci", "scambia": "scambi",
	"scarta": "scarti", "sceglie": "scegli", "scopre": "scopri", "sposta": "sposti", "stende": "stendi", "tira": "tiri",
	"vince": "vinci", "agita": "agiti", "riceve": "ricevi", "costruisce": "costruisci", "è": "sei", "accetta": "accetti", "ruba": "rubi",
	"muove": "muovi", "manda": "mandi", "mette": "metti", "combatte": "combatti", "sale": "sali", "va": "vai",
}


func _you(line: String) -> String:
	if not line.begins_with("Tu "):
		return line
	var rest: String = line.substr(3)
	var cut: int = rest.find(" ")
	var verb: String = rest if cut < 0 else rest.substr(0, cut)
	var tail: String = "" if cut < 0 else rest.substr(cut)
	var clean: String = verb.rstrip(".,:;!")
	if YOU_VERBS.has(clean):
		return "Tu " + YOU_VERBS[clean] + verb.substr(clean.length()) + tail
	if clean == "si" and tail.begins_with(" "):
		# «Tu si agita» → «Tu ti agiti».
		return "Tu ti" + _you("Tu" + tail).substr(2)
	return line
