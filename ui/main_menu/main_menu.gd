class_name MainMenu
extends Control
## Il menu principale, a pagine: casa, nuova partita, come si gioca, opzioni. Sta sopra il gioco già acceso e copre
## tutto lo schermo; dietro ha MenuBackground. Non decide niente: chiede con i segnali, Hud esegue.

signal play_requested
signal resume_requested
signal watch_requested
signal reset_requested

const OPTIONS_PATH: String = "user://opzioni.cfg"
const HOW_TO: Array[String] = [
	"Si gioca sulla superficie di un pianeta, divisa in caselle. Ogni casella ha un numero e dà una risorsa.",
	"Ognuno tira i dadi: chi fa di più sceglie il sistema solare, che decide quali risorse abbondano. Poi fondi due avamposti, ognuno con una rotta.",
	"A ogni turno tiri i dadi: le caselle con quel numero danno risorse a chi ha fondato sui loro angoli.",
	"Con le risorse stendi rotte, fondi avamposti, li fai diventare città e compri carte. Puoi scambiare con i rivali e con la riserva.",
	"Con il 7 arriva il Razziatore: blocca una casella e ruba. Vince chi arriva per primo alla meta: 10 punti, o quelli scelti in «Configurazione partita».",
	"Navigatori: un pianeta a isole nel Vuoto. Navette al posto delle rotte sul Vuoto, Frammenti da raggiungere (2 punti in più), Giacimenti e il Corsaro.",
	"Città e Cavalieri: le città danno Merci, con cui si alzano gli Sviluppi; Sentinelle e Mura difendono dalla Flotta. Al posto delle carte, le carte progresso. Meta 13.",
	"Pirati ed Esploratori: si scopre il pianeta con le Navette, si fondano Spazioporti, si portano Pionieri, Equipaggi, Plasma e Spezie. Niente città né carte. Meta 17.",
	"Da 5 o 6 giocatori (online) si gioca il gioco base su una plancia più grande, con una costruzione in più alla fine di ogni turno.",
]

## Il riquadro d'invito nel browser: il link e due pulsanti veri (condividi, copia).
const INVITE_JS: String = """(function(u,t){
var old=document.getElementById('bkb-invito'); if(old){old.remove();}
var d=document.createElement('div'); d.id='bkb-invito';
d.style.cssText='position:fixed;left:8px;right:8px;bottom:8px;z-index:9999;background:#14171cf2;border:1px solid #ff9d2e;border-radius:14px;padding:12px;font-family:system-ui,sans-serif;color:#efe9d8;box-shadow:0 0 24px #000';
var i=document.createElement('input'); i.value=u; i.readOnly=true;
i.style.cssText='width:100%%;box-sizing:border-box;padding:10px;border-radius:8px;border:1px solid #33415c;background:#060a14;color:#ffc23a;font-size:14px;margin-bottom:10px';
var row=document.createElement('div'); row.style.cssText='display:flex;gap:8px';
function b(label,gold,fn){var e=document.createElement('button'); e.textContent=label; e.onclick=fn;
e.style.cssText='flex:1;padding:12px 4px;border-radius:10px;font-size:15px;font-weight:700;border:1px solid '+(gold?'#ffc23a':'#ff9d2e')+';background:'+(gold?'#3a2a08':'#1b1e24')+';color:'+(gold?'#ffc23a':'#efe9d8'); row.appendChild(e); return e;}
function copy(e){var done=function(){e.textContent='Copiato!';};
if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(u).then(done,function(){i.focus();i.select();i.setSelectionRange(0,9999);document.execCommand('copy');done();});}
else{i.focus();i.select();i.setSelectionRange(0,9999);document.execCommand('copy');done();}}
if(navigator.share){b('Condividi',true,function(){navigator.share({title:'BIG Katan BENG!',text:t,url:u}).catch(function(){});});}
var c=b('Copia',!navigator.share,function(){copy(c);});
b('Chiudi',false,function(){d.remove();});
d.appendChild(i); d.appendChild(row); document.body.appendChild(d);
})(%s,%s)"""

var background: MenuBackground
## Vero se c'è una partita al tavolo da riprendere (lo dice Hud).
var table_running: bool = false
## Il collegamento con le stanze online (lo dà Hud).
var net: TableNet
var _name_edit: LineEdit
var _code_edit: LineEdit
var _net_note: Label
var _room_code: Label
var _room_list: Label
var _room_start: MenuPlate
var _room_wait: Label
var _invite_note: Label
var _swatches: Array[Button] = []

var _pages: Dictionary[StringName, Control] = {}
var _hint: Label
var _resume: MenuPlate
var _reset: MenuPlate
var _reset_armed: bool = false
var _volume: float = 1.0
var _music: AudioStreamPlayer
var _preview: Array[TextureRect] = []
var _screen: MenuScreen
var _gap: Control
var _play: MenuPlate
var _config: MenuPlate
var _goal_plates: Array[MenuPlate] = []
var _event_plates: Array[MenuPlate] = []
var _sea_plates: Array[MenuPlate] = []
var _sound: MenuPlate
var _status: Label
var _captain: Label
var _room_rules: Label
var _scroll: ScrollContainer
var _holder: VBoxContainer
var _page_now: StringName = &"home"
var _volume_before: float = 1.0
var _connecting: bool = false
var _leave_armed: bool = false
var _tiles: MenuPlate
var _seats_plate: MenuPlate
var _room_chat: Label
var _chat_lines: PackedStringArray = []
## Vero quando c'è una partita in rete in corso: «Avvia» chiede conferma prima di lasciarla.
var online_running: bool = false
## I punti per vincere tra cui si sceglie.
## 0 = la meta classica della variante scelta.
const GOALS: Array[int] = [0, 8, 10, 12, 13, 15, 17, 20]
const CLASSIC: Array[int] = [10, 10, 13, 17]
const METAL: Texture2D = preload("res://assets/table/metal.webp")


func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 10)
	add_child(pad)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	pad.add_child(col)

	var title := TextureRect.new()
	title.texture = preload("res://assets/table/logo.png")
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.custom_minimum_size = Vector2(300, 118)
	title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title)
	_text(col, "SIMULATORE COSMICO DA TAVOLO", 11, UiTheme.DIM)

	_screen = MenuScreen.new()
	background = _screen.background
	_screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_screen)

	# Le pagine scorrono se lo schermo è basso (telefono girato, finestra piccola).
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(_scroll)
	var holder := VBoxContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(holder)
	_holder = holder
	_build_home(holder)
	_build_config(holder)
	_build_friends(holder)
	_check_invite.call_deferred()
	_build_room(holder)
	_build_how(holder)
	_build_options(holder)
	_gap = Control.new()
	_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_gap)

	# La striscia in basso: versione, audio, chi sei.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	col.add_child(foot)
	_status = _foot_label(foot, "SISTEMA TELEMETRICO\nATTIVO // v%s" % str(ProjectSettings.get_setting("application/config/version", "")))
	_sound = MenuPlate.new()
	_sound.glyph = &"sound"
	_sound.custom_minimum_size = Vector2(96, 40)
	_sound.pressed.connect(func() -> void:
		if _volume > 0.0:
			_volume_before = _volume
			_volume = 0.0
		else:
			_volume = maxf(_volume_before, 0.05)
		(_pages[&"options"].get_node("Volume") as HSlider).set_value_no_signal(_volume)
		_apply_volume()
		_save_options())
	foot.add_child(_sound)
	_captain = _foot_label(foot, "")

	background.universe_born.connect(func(count: int) -> void:
		background.caption = "UNIVERSI CREATI: %d // FORMA: %s" % [count, background.shape_name.to_upper()])
	visibility_changed.connect(show_home)
	_music = AudioStreamPlayer.new()
	_music.stream = preload("res://assets/audio/tb_menu.mp3")
	_music.volume_db = -14.0
	add_child(_music)
	visibility_changed.connect(_sync_music)
	_sync_music.call_deferred()
	_load_options()
	show_home()


## La parete di metallo dietro tutto: lastra, prese d'aria, strisce di pericolo, rivetti.
func _draw() -> void:
	draw_texture_rect(METAL, Rect2(Vector2.ZERO, size), true, Color(0.5, 0.55, 0.58))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.05, 0.22))
	for side: float in [0.0, 1.0]:
		var x: float = side * (size.x - 9.0)
		for k: int in 7:
			draw_rect(Rect2(x + 1.0, 96.0 + k * 9.0, 7.0, 4.0), Color(0, 0, 0, 0.7))
		var y: float = size.y * 0.72
		draw_rect(Rect2(x, y, 9.0, 70.0), Color("14100a"))
		for k: int in 6:
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + 8.0 + k * 12.0), Vector2(x + 9.0, y + k * 12.0), Vector2(x + 9.0, y + 6.0 + k * 12.0), Vector2(x, y + 14.0 + k * 12.0)]), Color("f2c21a"))
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var c: Vector2 = Vector2(8, 8) + (size - Vector2(16, 16)) * corner
		draw_circle(c, 3.4, Color(0, 0, 0, 0.8))
		draw_circle(c + Vector2(-0.6, -0.6), 2.0, Color(0.55, 0.6, 0.64))


func _foot_label(parent: Node, text: String) -> Label:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.04, 0.05, 0.9), 8, Color(1, 1, 1, 0.12), 8.0, 4.0))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var label: Label = _text(box, text, 10, UiTheme.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	return label


func _sync_music() -> void:
	var want: bool = is_visible_in_tree()
	if want and not _music.playing:
		_music.play()
	elif not want and _music.playing:
		_music.stop()


func show_home() -> void:
	_show(&"home")


func show_room() -> void:
	_show(&"room")
	_on_room_changed()


## Sulla prima pagina lo schermo con il sistema solare prende lo spazio che avanza; sulle altre scorrono le pagine.
func _fit_scroll() -> void:
	_scroll.scroll_vertical = 0
	if _page_now == &"home":
		var need: float = _holder.get_combined_minimum_size().y
		_scroll.custom_minimum_size.y = minf(need, maxf(160.0, size.y - 380.0))
		_scroll.size_flags_vertical = Control.SIZE_FILL
	else:
		_scroll.custom_minimum_size.y = 0.0
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _show(page: StringName) -> void:
	for key: StringName in _pages:
		_pages[key].visible = key == page
	# Lo schermo con il sistema solare sta solo sulla prima pagina: le altre hanno bisogno dello spazio.
	_screen.visible = page == &"home"
	_gap.visible = false
	_page_now = page
	_leave_armed = false
	_fit_scroll.call_deferred()
	if background.universes == 0:
		background.caption = "INIZIALIZZAZIONE BIG BANG // SEED: %s" % ("BKB_%04d" % (Time.get_ticks_msec() % 10000))
	# "Riprendi" c'è solo se una persona ha già una partita in corso.
	_resume.visible = table_running
	_reset_armed = false
	_reset.text = "Azzera memoria ed eredità"
	_refresh_rules()


## Le scritte che dipendono dalle regole scelte, dal volume e dal nome.
func _refresh_rules() -> void:
	var solo_goal: int = _goal_of(TableView.match_points, TableView.match_expansion)
	var rules: String = "Meta %d punti · eventi sul 7: %s" % [solo_goal, ("sì" if TableView.match_events else "no") if TableView.match_expansion < 2 else "no"]
	_play.note = "Da solo contro %d rivali · meta %d punti" % [TableView.match_seats - 1, solo_goal]
	_seats_plate.text = "Giocatori: %d (tu e %d bot)" % [TableView.match_seats, TableView.match_seats - 1]
	_config.note = rules + (" · Navigatori" if TableView.match_expansion == 1 else (" · Città e Cavalieri" if TableView.match_expansion == 2 else (" · Pirati ed Esploratori" if TableView.match_expansion == 3 else " · gioco base")))
	var room_points: int = int(net.options.get("points", 0)) if net != null else 0
	var room_events: bool = bool(net.options.get("events", false)) if net != null else false
	var in_room: bool = _pages[&"room"].visible
	var room_sea: int = int(net.options.get("expansion", 0)) if net != null else 0
	for plate: MenuPlate in _goal_plates:
		var in_net: bool = plate.get_meta(&"room", false)
		var chosen: int = room_points if in_net else TableView.match_points
		var variant: int = room_sea if in_net else TableView.match_expansion
		plate.text = "Meta: classica, %d punti" % CLASSIC[clampi(variant, 0, 3)] if chosen <= 0 else "Meta: %d punti" % chosen
	for plate: MenuPlate in _event_plates:
		var of_room: bool = plate.get_meta(&"room", false)
		var on: bool = room_events if of_room else TableView.match_events
		var allowed: bool = (room_sea if of_room else TableView.match_expansion) < 2
		plate.text = "Eventi cosmici sul 7: %s" % (("sì" if on else "no") if allowed else "no (non con questa espansione)")
		plate.lamp = on and allowed
	for plate: MenuPlate in _sea_plates:
		var which: int = int(plate.get_meta(&"exp", 1))
		var sea_on: bool = (room_sea if plate.get_meta(&"room", false) else TableView.match_expansion) == which
		plate.text = "%s: %s" % ["Espansione Navigatori" if which == 1 else ("Città e Cavalieri" if which == 2 else "Pirati ed Esploratori"), "sì" if sea_on else "no"]
		plate.lamp = sea_on
	_sound.text = "ON" if _volume > 0.0 else "OFF"
	if _tiles != null:
		_tiles.text = "Caselle: %s" % ("pianeti" if TableView.tile_style == 1 else "terreni")
	var who: String = _name_edit.text.strip_edges() if _name_edit.text.strip_edges() != "" else "TU"
	var tone: String = "—"
	if in_room and net.you >= 0 and net.you < net.colors.size():
		tone = TableView.PALETTE_NAMES[clampi(int(net.colors[net.you]), 0, TableView.PALETTE_NAMES.size() - 1)]
	_captain.text = "COMANDANTE: %s\n// COLORE: %s" % [who.to_upper(), tone.to_upper()]


func _page(holder: Control, key: StringName) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.custom_minimum_size = Vector2(300, 0)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", 8)
	holder.add_child(page)
	_pages[key] = page
	return page


func _build_home(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"home")
	_resume = _button(page, "Riprendi la partita", func() -> void: resume_requested.emit(), false, &"play")
	_resume.lamp = true
	_play = _button(page, "Avvia Big Bang (nuova partita)", func() -> void:
		# Da una partita online si esce solo con un secondo tocco: il tuo posto lo prenderebbe un bot.
		if online_running and not _leave_armed:
			_leave_armed = true
			_play.note = "Sei in una partita online: tocca ancora per lasciarla"
			return
		_leave_armed = false
		play_requested.emit(), true, &"bang")
	_play.lamp = true
	var lobby: MenuPlate = _button(page, "Lobby multiplayer (amici)", func() -> void: _show(&"friends"), false, &"people")
	lobby.tag = "[ONLINE]"
	_config = _button(page, "Configurazione partita", func() -> void: _show(&"config"), false, &"gear")
	_config.lamp = true
	var archive: MenuPlate = _button(page, "Universo condiviso", func() -> void: watch_requested.emit(), false, &"folder")
	archive.note = "La galassia simulata, uguale per tutti: da guardare"
	_button(page, "Manuale di bordo & opzioni", func() -> void: _show(&"options"), false, &"book")


## Le regole della partita da soli: punti per vincere, eventi sul 7, espansioni.
func _build_config(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"config")
	_text(page, "CONFIGURAZIONE PARTITA", 15, UiTheme.GOLD)
	_text(page, "Vale per le partite da soli. Online decide chi guida la stanza.", 12, UiTheme.DIM)
	var goal: MenuPlate = _button(page, "", func() -> void:
		TableView.match_points = GOALS[(GOALS.find(TableView.match_points) + 1) % GOALS.size()]
		_save_options()
		_refresh_rules(), false, &"gear")
	goal.note = "Tocca per cambiare: classica, 8, 10, 12, 13, 15, 17 o 20"
	_goal_plates.append(goal)
	var events: MenuPlate = _button(page, "", func() -> void:
		TableView.match_events = not TableView.match_events
		_save_options()
		_refresh_rules(), false, &"bang")
	events.note = "Ogni sistema ha il suo evento quando esce il 7"
	_event_plates.append(events)
	_seats_plate = _button(page, "", func() -> void:
		TableView.match_seats = 4 + (TableView.match_seats - 3) % 3
		if TableView.match_seats > 4:
			TableView.match_expansion = 0
		_save_options()
		_refresh_rules(), false, &"gear")
	_seats_plate.note = "Con 5 o 6 giocatori: plancia più grande, solo gioco base"
	_text(page, "ESPANSIONI", 13, UiTheme.DIM)
	var seas: MenuPlate = _button(page, "", func() -> void:
		TableView.match_expansion = 0 if TableView.match_expansion == 1 else 1
		TableView.match_seats = 4
		_save_options()
		_refresh_rules(), false, &"folder")
	seas.note = "Mappa più grande con il Vuoto, Navette, Frammenti, Giacimenti e il Corsaro"
	seas.set_meta(&"exp", 1)
	_sea_plates.append(seas)
	var towns: MenuPlate = _button(page, "", func() -> void:
		TableView.match_expansion = 0 if TableView.match_expansion == 2 else 2
		TableView.match_seats = 4
		_save_options()
		_refresh_rules(), false, &"folder")
	towns.note = "Merci, Sviluppi, Sentinelle, Mura, Metropoli e la Flotta che attacca · meta 13"
	towns.set_meta(&"exp", 2)
	_sea_plates.append(towns)
	var scouts: MenuPlate = _button(page, "", func() -> void:
		TableView.match_expansion = 0 if TableView.match_expansion == 3 else 3
		TableView.match_seats = 4
		_save_options()
		_refresh_rules(), false, &"folder")
	scouts.note = "Settori da scoprire, Spazioporti, Navette, Crediti e missioni · meta 17"
	scouts.set_meta(&"exp", 3)
	_sea_plates.append(scouts)
	_button(page, "Indietro", show_home, false, &"back")


func _build_friends(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"friends")
	_text(page, "Il tuo nome", 15)
	_name_edit = _field(page, "Giocatore", 12)
	_button(page, "Crea una stanza", func() -> void:
		if _connecting:
			return
		_connecting = true
		_net_note.text = "Mi collego… (se il server dormiva ci vuole fino a un minuto)"
		_save_options()
		net.create_room(_name_edit.text), true)
	_text(page, "Oppure entra con il codice di un amico", 13, UiTheme.DIM)
	_code_edit = _field(page, "CODICE", 4)
	_button(page, "Entra nella stanza", func() -> void:
		if _connecting:
			return
		_connecting = true
		_net_note.text = "Mi collego… (se il server dormiva ci vuole fino a un minuto)"
		_save_options()
		net.join_room(_code_edit.text.to_upper(), _name_edit.text))
	_net_note = _text(page, "", 13, UiTheme.GOLD)
	_button(page, "Indietro", show_home, false, &"back")
	if net != null:
		net.room_changed.connect(_on_room_changed)
		net.started.connect(func(_s: int, _n: PackedStringArray, _p: int, _b: Array, _c: Array, _o: Dictionary) -> void:
			_close_invite())
		net.failed.connect(func(text: String) -> void:
			_connecting = false
			_net_note.text = text
			if _pages[&"room"].visible:
				_show(&"friends"))


func _build_room(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"room")
	_text(page, "Codice della stanza", 13, UiTheme.DIM)
	_room_code = _text(page, "----", 36, UiTheme.GOLD)
	_room_code.theme_type_variation = UiTheme.TITLE
	_button(page, "Invita un amico", _invite)
	_invite_note = _text(page, "Manda il link: chi lo apre entra con un tocco. I posti vuoti li giocano i bot.", 12, UiTheme.DIM)
	_room_list = _text(page, "", 17)
	# La chat della sala d'attesa (la stessa della partita).
	_room_chat = _text(page, "Chat: scrivi agli amici mentre aspettate.", 13, UiTheme.DIM)
	_room_chat.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if OS.has_feature("web"):
		# Nel browser del telefono la tastiera di Godot non si apre: si chiede con quella del browser.
		_button(page, "Scrivi in chat", func() -> void:
			var answer: Variant = JavaScriptBridge.eval("prompt('Messaggio', '')")
			if answer is String and str(answer).strip_edges() != "":
				net.send_chat(str(answer).strip_edges().left(120)), false, &"book")
	else:
		var say := LineEdit.new()
		say.placeholder_text = "Scrivi e premi Invio"
		say.max_length = 120
		say.custom_minimum_size = Vector2(0, 40)
		say.text_submitted.connect(func(text: String) -> void:
			if text.strip_edges() != "":
				net.send_chat(text.strip_edges())
			say.text = "")
		page.add_child(say)
	if net != null:
		net.chat_received.connect(func(who: String, _tone: int, text: String) -> void:
			_chat_lines.append("%s: %s" % [who, text])
			while _chat_lines.size() > 6:
				_chat_lines.remove_at(0)
			_room_chat.text = "\n".join(_chat_lines)
			_room_chat.add_theme_color_override("font_color", UiTheme.INK))
	_text(page, "Il tuo colore", 13, UiTheme.DIM)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	for k: int in TableView.PALETTE.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(40, 40)
		swatch.tooltip_text = TableView.PALETTE_NAMES[k]
		swatch.pressed.connect(func() -> void: net.set_color(k))
		row.add_child(swatch)
		_swatches.append(swatch)
	# Le tue pedine nel colore scelto.
	var pieces := HBoxContainer.new()
	pieces.alignment = BoxContainer.ALIGNMENT_CENTER
	pieces.add_theme_constant_override("separation", 14)
	page.add_child(pieces)
	for art: Texture2D in [TableView.ART_OUTPOST, TableView.ART_CITY]:
		var piece := TextureRect.new()
		piece.texture = art
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		piece.custom_minimum_size = Vector2(72, 60)
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pieces.add_child(piece)
		_preview.append(piece)
	var goal: MenuPlate = _button(page, "", func() -> void:
		var now: int = int(net.options.get("points", 0))
		net.set_options(GOALS[(GOALS.find(now) + 1) % GOALS.size()], bool(net.options.get("events", false)), int(net.options.get("expansion", 0))))
	goal.set_meta(&"room", true)
	goal.custom_minimum_size.y = 42
	_goal_plates.append(goal)
	var events: MenuPlate = _button(page, "", func() -> void:
		net.set_options(int(net.options.get("points", 0)), not bool(net.options.get("events", false)), int(net.options.get("expansion", 0))))
	events.set_meta(&"room", true)
	events.custom_minimum_size.y = 42
	_event_plates.append(events)
	var seas: MenuPlate = _button(page, "", func() -> void:
		net.set_options(int(net.options.get("points", 0)), bool(net.options.get("events", false)), 0 if int(net.options.get("expansion", 0)) == 1 else 1))
	seas.set_meta(&"room", true)
	seas.set_meta(&"exp", 1)
	seas.custom_minimum_size.y = 42
	_sea_plates.append(seas)
	var towns: MenuPlate = _button(page, "", func() -> void:
		net.set_options(int(net.options.get("points", 0)), bool(net.options.get("events", false)), 0 if int(net.options.get("expansion", 0)) == 2 else 2))
	towns.set_meta(&"room", true)
	towns.set_meta(&"exp", 2)
	towns.custom_minimum_size.y = 42
	_sea_plates.append(towns)
	var scouts: MenuPlate = _button(page, "", func() -> void:
		net.set_options(int(net.options.get("points", 0)), bool(net.options.get("events", false)), 0 if int(net.options.get("expansion", 0)) == 3 else 3))
	scouts.set_meta(&"room", true)
	scouts.set_meta(&"exp", 3)
	scouts.custom_minimum_size.y = 42
	_sea_plates.append(scouts)
	_room_rules = _text(page, "Le regole le sceglie chi guida la stanza.", 12, UiTheme.DIM)
	_room_start = _button(page, "Inizia la partita", func() -> void: net.start_game(), true, &"bang")
	_room_wait = _text(page, "Aspetta che chi guida la stanza inizi.", 13, UiTheme.DIM)
	_button(page, "Esci dalla stanza", func() -> void:
		_close_invite()
		_chat_lines.clear()
		_room_chat.text = "Chat: scrivi agli amici mentre aspettate."
		net.leave()
		_net_note.text = ""
		_show(&"friends"))


## L'indirizzo che porta dritti nella stanza.
func invite_link(code: String) -> String:
	var base: String = "https://malokorbot.github.io/ciclo-big-bang/"
	if OS.has_feature("web"):
		var here: Variant = JavaScriptBridge.eval("location.origin + location.pathname")
		if here is String and str(here).begins_with("http"):
			base = str(here)
	var link: String = "%s?stanza=%s" % [base, code]
	# Con un server diverso dal solito l'amico deve arrivare sullo stesso.
	if TableNet.server_url() != TableNet.DEFAULT_URL:
		link += "&server=" + TableNet.server_url().uri_encode()
	return link


## Condivide il link d'invito (su telefono si apre la condivisione, altrimenti si copia).
func _invite() -> void:
	var link: String = invite_link(net.code)
	if OS.has_feature("web"):
		# Su iPhone copia e condivisione partono solo da un tocco su un pulsante vero della pagina: lo si mostra sopra il gioco.
		var text: String = "Vieni a giocare a BIG Katan BENG!! Stanza %s" % net.code
		JavaScriptBridge.eval(INVITE_JS % [JSON.stringify(link), JSON.stringify(text)])
		_invite_note.text = "Tocca Condividi o Copia nel riquadro in basso."
	else:
		DisplayServer.clipboard_set(link)
		_invite_note.text = "Link copiato: incollalo in chat."


## Chi apre il gioco da un link d'invito (…?stanza=ABCD) trova il codice già scritto.
func _check_invite() -> void:
	var asked: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("stanza="):
			asked = arg.trim_prefix("stanza=")
	if OS.has_feature("web"):
		var found: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('stanza') || ''")
		if found is String:
			asked = str(found)
	var code: String = ""
	for letter: String in asked.to_upper():
		if letter >= "A" and letter <= "Z":
			code += letter
	if code.length() != 4 or net == null:
		return
	_code_edit.text = code
	_net_note.text = "Sei stato invitato nella stanza %s: scrivi il tuo nome e premi «Entra nella stanza»." % code
	_show(&"friends")


func _close_invite() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){var d=document.getElementById('bkb-invito'); if(d){d.remove();}})()")


func _on_room_changed() -> void:
	_connecting = false
	if net.playing:
		_close_invite()
	_room_code.text = net.code
	var lines := PackedStringArray()
	for k: int in net.players.size():
		var tone: int = int(net.colors[k]) if k < net.colors.size() else 0
		lines.append("● %s · %s%s%s" % [net.players[k], TableView.PALETTE_NAMES[tone], "  (tu)" if k == net.you else "", "  · guida la stanza" if k == 0 else ""])
		if k == net.you:
			var mine_tone: Color = TableView.PALETTE[clampi(tone, 0, TableView.PALETTE.size() - 1)]
			for piece: TextureRect in _preview:
				piece.modulate = Color.from_hsv(mine_tone.h, minf(1.0, mine_tone.s * 1.5 + 0.1), mine_tone.v)
	_room_list.text = "\n".join(lines)
	_room_start.visible = net.host
	# Le tessere dei colori: la tua ha il bordo bianco, quelle prese dagli altri sono spente e bloccate.
	for k: int in _swatches.size():
		var owner_at: int = net.colors.find(float(k))
		if owner_at < 0:
			owner_at = net.colors.find(k)
		var mine: bool = owner_at == net.you
		var taken: bool = owner_at >= 0 and not mine
		var style := StyleBoxFlat.new()
		style.bg_color = Color(TableView.PALETTE[k], 0.25 if taken else 1.0)
		style.set_corner_radius_all(20)
		style.set_border_width_all(3 if mine else 0)
		style.border_color = Color.WHITE
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			_swatches[k].add_theme_stylebox_override(state, style)
		_swatches[k].disabled = taken
		_swatches[k].text = "✕" if taken else ""
	_room_wait.visible = not net.host
	# Con il server vecchio chi non guida non riceve le regole prima dell'avvio: non si mostrano regole false.
	var blind: bool = net.legacy and not net.host
	for plate: MenuPlate in _goal_plates + _event_plates + _sea_plates:
		if plate.get_meta(&"room", false):
			plate.disabled = not net.host
			plate.visible = not blind
	_room_rules.text = "Le regole le decide chi guida la stanza e arrivano all'avvio." if blind else "Le regole le sceglie chi guida la stanza."
	_refresh_rules.call_deferred()
	# Si va nella stanza solo se si è ancora nelle pagine online (non dopo «Indietro»).
	if not net.playing and visible and (_page_now == &"friends" or _page_now == &"room"):
		_show(&"room")


## Una casella di testo. Nel browser del telefono la tastiera di Godot non è affidabile: si chiede con quella del browser.
func _field(parent: Node, hint: String, limit: int) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = hint
	edit.max_length = limit
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size = Vector2(0, 48)
	edit.add_theme_font_size_override("font_size", 20)
	if OS.has_feature("web"):
		edit.focus_entered.connect(func() -> void:
			var answer: Variant = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(hint), JSON.stringify(edit.text)])
			if answer is String:
				edit.text = str(answer).substr(0, limit)
			edit.release_focus.call_deferred())
	parent.add_child(edit)
	return edit


func _build_how(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"how")
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, 12, UiTheme.LINE, 14.0, 12.0))
	page.add_child(box)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 10)
	box.add_child(lines)
	for k: int in HOW_TO.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		lines.add_child(row)
		var number: Label = _text(row, str(k + 1), 22, UiTheme.GOLD)
		number.theme_type_variation = UiTheme.TITLE
		number.custom_minimum_size.x = 20
		var line: Label = _text(row, HOW_TO[k], 15)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(page, "Indietro", show_home, false, &"back")


func _build_options(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"options")
	_text(page, "Volume", 15)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(0, 36)
	slider.value_changed.connect(func(value: float) -> void:
		_volume = value
		_apply_volume()
		_refresh_rules()
		_save_options())
	page.add_child(slider)
	slider.name = "Volume"
	_button(page, "Manuale di bordo: come si gioca", func() -> void: _show(&"how"), false, &"book")
	_reset = _button(page, "", func() -> void:
		# Due tocchi: il primo chiede conferma, il secondo cancella.
		if not _reset_armed:
			_reset_armed = true
			_reset.text = "Sicuro? Tocca ancora per cancellare"
			return
		reset_requested.emit()
		_reset_armed = false
		_reset.text = "Fatto: si riparte dal primo ciclo")
	_text(page, "Riguarda l'Universo condiviso: cancella i cicli e la memoria della galassia simulata. Le partite al tavolo non cambiano.", 12, UiTheme.DIM)
	_button(page, "Indietro", show_home, false, &"back")


func _apply_volume() -> void:
	AudioServer.set_bus_mute(0, _volume <= 0.0)
	if _volume > 0.0:
		AudioServer.set_bus_volume_linear(0, _volume)


func _load_options() -> void:
	var file := ConfigFile.new()
	if file.load(OPTIONS_PATH) == OK:
		_volume = clampf(float(file.get_value("audio", "volume", 1.0)), 0.0, 1.0)
		_name_edit.text = str(file.get_value("rete", "nome", ""))
		# «punti2»: 0 è la meta classica (la vecchia chiave «punti» valeva sempre almeno 5).
		var saved_goal: int = int(file.get_value("partita", "punti2", 0))
		TableView.match_points = 0 if saved_goal <= 0 else clampi(saved_goal, 5, 20)
		TableView.match_events = bool(file.get_value("partita", "eventi", false))
		TableView.match_expansion = clampi(int(file.get_value("partita", "espansione", 0)), 0, 3)
		TableView.tile_style = clampi(int(file.get_value("grafica", "caselle2", 1)), 0, 1)
		TableView.match_seats = clampi(int(file.get_value("partita", "giocatori", 4)), 4, 6)
		if TableView.match_seats > 4:
			TableView.match_expansion = 0
	(_pages[&"options"].get_node("Volume") as HSlider).set_value_no_signal(_volume)
	_apply_volume()


func _save_options() -> void:
	var file := ConfigFile.new()
	file.load(OPTIONS_PATH)
	file.set_value("audio", "volume", _volume)
	file.set_value("rete", "nome", _name_edit.text)
	file.set_value("partita", "punti2", TableView.match_points)
	file.set_value("partita", "eventi", TableView.match_events)
	file.set_value("partita", "espansione", TableView.match_expansion)
	file.set_value("grafica", "caselle2", TableView.tile_style)
	file.set_value("partita", "giocatori", TableView.match_seats)
	file.save(OPTIONS_PATH)


func _text(parent: Node, text: String, font_size: int, color: Color = UiTheme.INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable, primary: bool = false, glyph: StringName = &"") -> MenuPlate:
	var button := MenuPlate.new()
	button.text = text
	button.glyph = glyph
	button.primary = primary
	button.custom_minimum_size = Vector2(0, 62 if primary else 54)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _spacer(parent: Node) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)


## I punti per vincere che valgono davvero: la scelta, o la classica della variante.
static func _goal_of(points: int, expansion: int) -> int:
	return CLASSIC[clampi(expansion, 0, 3)] if points <= 0 else points
