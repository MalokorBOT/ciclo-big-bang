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
	"Con il 7 arriva il Razziatore: blocca una casella e ruba. Vince chi arriva per primo a 10 punti.",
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
var _room_start: Button
var _room_wait: Label
var _tiles: Button
var _invite_note: Label
var _swatches: Array[Button] = []

var _pages: Dictionary[StringName, Control] = {}
var _hint: Label
var _resume: Button
var _reset: Button
var _reset_armed: bool = false
var _volume: float = 1.0
var _music: AudioStreamPlayer
var _preview: Array[TextureRect] = []


func _ready() -> void:
	theme = UiTheme.make()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	background = MenuBackground.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 28)
	pad.add_theme_constant_override("margin_top", 34)
	pad.add_theme_constant_override("margin_bottom", 26)
	add_child(pad)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	pad.add_child(col)

	var title := TextureRect.new()
	title.texture = preload("res://assets/table/logo.png")
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.custom_minimum_size = Vector2(300, 132)
	title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title)
	_text(col, "Dadi, pianeti e amici. Vince chi arriva a 10 punti.", 15, UiTheme.INK)
	_spacer(col)

	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(holder)
	_build_home(holder)
	_build_new_game(holder)
	_build_friends(holder)
	_check_invite.call_deferred()
	_build_room(holder)
	_build_how(holder)
	_build_options(holder)

	_hint = _text(col, "Tocca lo spazio: nasce un universo.", 13, UiTheme.DIM)
	background.universe_born.connect(func(count: int) -> void:
		_hint.text = "Universi creati: %d. Ultimo: %s." % [count, background.shape_name])
	visibility_changed.connect(show_home)
	_music = AudioStreamPlayer.new()
	_music.stream = preload("res://assets/audio/tb_menu.mp3")
	_music.volume_db = -14.0
	add_child(_music)
	visibility_changed.connect(_sync_music)
	_sync_music.call_deferred()
	_load_options()
	show_home()


func _sync_music() -> void:
	var want: bool = is_visible_in_tree()
	if want and not _music.playing:
		_music.play()
	elif not want and _music.playing:
		_music.stop()


func show_home() -> void:
	_show(&"home")


func _show(page: StringName) -> void:
	for key: StringName in _pages:
		_pages[key].visible = key == page
	# "Continua" c'è solo se una persona ha già una partita in corso.
	_resume.visible = table_running
	_reset_armed = false
	_reset.text = "Azzera memoria ed eredità"


func _page(holder: Control, key: StringName) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.custom_minimum_size = Vector2(300, 0)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", 10)
	holder.add_child(page)
	_pages[key] = page
	return page


func _build_home(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"home")
	_resume = _button(page, "Continua", func() -> void: resume_requested.emit(), true)
	_button(page, "Nuova partita", func() -> void: _show(&"new"), true)
	_button(page, "Come si gioca", func() -> void: _show(&"how"))
	_button(page, "Opzioni", func() -> void: _show(&"options"))


func _build_new_game(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"new")
	_button(page, "Da solo, contro tre rivali", func() -> void: play_requested.emit(), true)
	_text(page, "Dadi, risorse, avamposti e città: vince chi arriva a 10 punti.", 13, UiTheme.DIM)
	_button(page, "Con gli amici, online", func() -> void: _show(&"friends"))
	_text(page, "Crea una stanza e passa il codice, o entra in quella di un amico.", 13, UiTheme.DIM)
	_button(page, "Universo condiviso", func() -> void: watch_requested.emit())
	_text(page, "Lo stesso universo per tutti, in tempo reale. Qui si guarda soltanto.", 13, UiTheme.DIM)
	_button(page, "Indietro", show_home)


func _build_friends(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"friends")
	_text(page, "Il tuo nome", 15)
	_name_edit = _field(page, "Giocatore", 12)
	_button(page, "Crea una stanza", func() -> void:
		_net_note.text = "Mi collego…"
		_save_options()
		net.create_room(_name_edit.text), true)
	_text(page, "Oppure entra con il codice di un amico", 13, UiTheme.DIM)
	_code_edit = _field(page, "CODICE", 4)
	_button(page, "Entra nella stanza", func() -> void:
		_net_note.text = "Mi collego…"
		_save_options()
		net.join_room(_code_edit.text.to_upper(), _name_edit.text))
	_net_note = _text(page, "", 13, UiTheme.GOLD)
	_button(page, "Indietro", show_home)
	if net != null:
		net.room_changed.connect(_on_room_changed)
		net.failed.connect(func(text: String) -> void:
			_net_note.text = text
			if _pages[&"room"].visible:
				_show(&"friends"))


func _build_room(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"room")
	_text(page, "Codice della stanza", 13, UiTheme.DIM)
	_room_code = _text(page, "----", 44, UiTheme.GOLD)
	_room_code.theme_type_variation = UiTheme.TITLE
	_button(page, "Invita un amico", _invite)
	_invite_note = _text(page, "Manda il link: chi lo apre entra con un tocco.", 13, UiTheme.DIM)
	_room_list = _text(page, "", 17)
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
	_room_start = _button(page, "Inizia la partita", func() -> void: net.start_game(), true)
	_room_wait = _text(page, "Aspetta che chi ha creato la stanza inizi.", 13, UiTheme.DIM)
	_text(page, "I posti vuoti li giocano i bot.", 13, UiTheme.DIM)
	_button(page, "Esci dalla stanza", func() -> void:
		_close_invite()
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
	return "%s?stanza=%s" % [base, code]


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
	if net.playing:
		_close_invite()
	_room_code.text = net.code
	var lines := PackedStringArray()
	for k: int in net.players.size():
		var tone: int = int(net.colors[k]) if k < net.colors.size() else 0
		lines.append("● %s · %s%s%s" % [net.players[k], TableView.PALETTE_NAMES[tone], "  (tu)" if k == net.you else "", "  · guida la stanza" if k == 0 else "  · pronto"])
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
	if not net.playing and visible:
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
	_button(page, "Indietro", show_home)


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
		_save_options())
	page.add_child(slider)
	slider.name = "Volume"
	_text(page, "Caselle della mappa", 15)
	_tiles = _button(page, "", func() -> void:
		TableView.tile_style = 1 - TableView.tile_style
		var file := ConfigFile.new()
		file.load("user://opzioni.cfg")
		file.set_value("grafica", "caselle2", TableView.tile_style)
		file.save("user://opzioni.cfg")
		_tiles.text = "Stile: Pianeti" if TableView.tile_style == 1 else "Stile: Terreni")
	_tiles.text = "Stile: Pianeti" if TableView.tile_style == 1 else "Stile: Terreni"
	_reset = _button(page, "", func() -> void:
		# Due tocchi: il primo chiede conferma, il secondo cancella.
		if not _reset_armed:
			_reset_armed = true
			_reset.text = "Sicuro? Tocca ancora per cancellare"
			return
		reset_requested.emit()
		_reset_armed = false
		_reset.text = "Fatto: si riparte dal primo ciclo")
	_text(page, "Cancella tratti, cicatrici e cicli vinti.", 13, UiTheme.DIM)
	_button(page, "Indietro", show_home)


func _apply_volume() -> void:
	AudioServer.set_bus_mute(0, _volume <= 0.0)
	if _volume > 0.0:
		AudioServer.set_bus_volume_linear(0, _volume)


func _load_options() -> void:
	var file := ConfigFile.new()
	if file.load(OPTIONS_PATH) == OK:
		_volume = clampf(float(file.get_value("audio", "volume", 1.0)), 0.0, 1.0)
		_name_edit.text = str(file.get_value("rete", "nome", ""))
	(_pages[&"options"].get_node("Volume") as HSlider).set_value_no_signal(_volume)
	_apply_volume()


func _save_options() -> void:
	var file := ConfigFile.new()
	file.load(OPTIONS_PATH)
	file.set_value("audio", "volume", _volume)
	file.set_value("rete", "nome", _name_edit.text)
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


func _button(parent: Node, text: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 54 if primary else 46)
	button.add_theme_font_size_override("font_size", 19 if primary else 16)
	if primary:
		button.theme_type_variation = UiTheme.SELECTED_BUTTON
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _spacer(parent: Node) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
