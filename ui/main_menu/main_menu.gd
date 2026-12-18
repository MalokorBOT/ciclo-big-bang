class_name MainMenu
extends Control
## Il menu principale, a pagine: casa, nuova partita, come si gioca, opzioni. Sta sopra il gioco già acceso e copre
## tutto lo schermo; dietro ha MenuBackground. Non decide niente: chiede con i segnali, Hud esegue.

signal play_requested
signal tutorial_requested
signal resume_requested
signal watch_requested
signal reset_requested

const OPTIONS_PATH: String = "user://opzioni.cfg"
const HOW_TO: Array[String] = [
	"Scegli una stella: curi tutto il suo sistema, pianeti e lune. Su uno di loro proverà a nascere la vita: sarà la tua stirpe.",
	"Ogni turno fai una mossa: accendi la vita, falla crescere, falla studiare, mandala in una casella vicina.",
	"Poi passano milioni di anni e lo vedi sulla plancia: le caselle si riempiono, le navi partono.",
	"Non crescere troppo in fretta: un'IA osserva e pota chi fa più rumore.",
	"Dopo 8 turni le stelle si spengono. Vince chi ha lasciato più vita. Poi un nuovo Big Bang, e ricominci con quello che hai imparato.",
]

var background: MenuBackground

var _pages: Dictionary[StringName, Control] = {}
var _hint: Label
var _resume: Button
var _reset: Button
var _reset_armed: bool = false
var _volume: float = 1.0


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
	pad.add_theme_constant_override("margin_top", 70)
	pad.add_theme_constant_override("margin_bottom", 26)
	add_child(pad)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	pad.add_child(col)

	var title: Label = _text(col, "Il Ciclo\ndel Big Bang", 40)
	title.theme_type_variation = UiTheme.TITLE
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	title.add_theme_constant_override("line_spacing", -6)
	_text(col, "Ogni universo nasce, vive e muore. Tu ci coltivi la vita.", 15, UiTheme.INK)
	_spacer(col)

	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(holder)
	_build_home(holder)
	_build_new_game(holder)
	_build_how(holder)
	_build_options(holder)

	_hint = _text(col, "Tocca lo spazio: nasce un universo.", 13, UiTheme.DIM)
	background.universe_born.connect(func(count: int) -> void:
		_hint.text = "Universi creati: %d. Nessuno uguale a un altro." % count)
	visibility_changed.connect(show_home)
	_load_options()
	show_home()


func show_home() -> void:
	_show(&"home")


func _show(page: StringName) -> void:
	for key: StringName in _pages:
		_pages[key].visible = key == page
	# "Continua" c'è solo se una persona ha già una partita in corso.
	_resume.visible = not Cosmos.autoplay and not Cosmos.is_universal()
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
	_button(page, "Tutorial: impara giocando", func() -> void: tutorial_requested.emit())
	_button(page, "Come si gioca", func() -> void: _show(&"how"))
	_button(page, "Opzioni", func() -> void: _show(&"options"))


func _build_new_game(holder: Control) -> void:
	var page: VBoxContainer = _page(holder, &"new")
	_button(page, "Da solo, contro tre rivali", func() -> void: play_requested.emit(), true)
	_text(page, "Una partita: 8 turni, una mossa per turno.", 13, UiTheme.DIM)
	var friends: Button = _button(page, "Con gli amici (in arrivo)", func() -> void: pass)
	friends.disabled = true
	_text(page, "Le regole sono già pronte, manca la rete.", 13, UiTheme.DIM)
	_button(page, "Universo condiviso", func() -> void: watch_requested.emit())
	_text(page, "Lo stesso universo per tutti, in tempo reale. Qui si guarda soltanto.", 13, UiTheme.DIM)
	_button(page, "Indietro", show_home)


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
	(_pages[&"options"].get_node("Volume") as HSlider).set_value_no_signal(_volume)
	_apply_volume()


func _save_options() -> void:
	var file := ConfigFile.new()
	file.set_value("audio", "volume", _volume)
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
