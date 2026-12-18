class_name MatchBar
extends PanelContainer
## La plancia della partita. In alto dice sempre che cosa fare adesso; poi Epoca, evento, risorse, quanto l'IA ti
## nota, la mano di carte (ognuna dice che cosa fa) e, dopo ogni Epoca, che cosa è cambiato.
## Solo interfaccia: legge Cosmos.card_match e comanda con Cosmos.play_card / pass_epoch / purge_card / take_loot.

const RES_COLORS: Array[Color] = [Color("c9a86a"), Color("7fdc8a"), Color("ffd166"), Color("7cc4ff")]
const BRANCH_COLORS: Array[Color] = [Color("ff9d5c"), Color("7fdc8a"), Color("7cc4ff"), Color("c38bff")]
const ALERT_COLORS: Array[Color] = [Color("93a0bd"), Color("ffe08a"), Color("ff9d5c"), Color("ff5c5c")]
const ROMAN: Array[String] = ["I", "II", "III", "IV"]
const ALERT_WORDS: Array[String] = ["non guarda", "ascolta", "è in allarme", "sta potando"]
const HELP: String = "Ogni Epoca giochi una carta. Poi passano milioni di anni e vedi che cosa è cambiato. Vince chi lascia più vita nella galassia."

## Vero mentre altro occupa lo schermo (schermata iniziale, Big Bang, scelta del sistema): le carte aspettano.
var locked: bool = false:
	set(value):
		if locked != value:
			locked = value
			_rebuild()

var _headline: Label
var _title: Label
var _alert_bar: ProgressBar
var _alert: Label
var _event: Label
var _res_labels: Array[Label] = []
var _status: Label
var _cards: HBoxContainer
var _play: Button
var _purge: Button
var _pass: Button
var _mode: Button
var _selected: int = -1
var _card_buttons: Array[Button] = []


func _ready() -> void:
	custom_minimum_size = Vector2(540, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pad := MarginContainer.new()
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	for side: String in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	pad.add_child(col)

	_headline = _text(col, 20)
	_headline.theme_type_variation = UiTheme.TITLE
	_headline.add_theme_color_override("font_color", UiTheme.GOLD)
	_headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title = _text(col, 14)
	_title.theme_type_variation = UiTheme.DIM_LABEL
	_event = _text(col, 14)
	_event.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var res := HBoxContainer.new()
	res.add_theme_constant_override("separation", 10)
	col.add_child(res)
	for r: int in 4:
		var label: Label = _text(res, 15)
		label.add_theme_color_override("font_color", RES_COLORS[r])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_res_labels.append(label)

	var watch := HBoxContainer.new()
	watch.add_theme_constant_override("separation", 8)
	col.add_child(watch)
	_alert = _text(watch, 14)
	_alert_bar = ProgressBar.new()
	_alert_bar.min_value = 0.0
	_alert_bar.max_value = 1.0
	_alert_bar.show_percentage = false
	_alert_bar.custom_minimum_size = Vector2(0, 8)
	_alert_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alert_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_alert_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	watch.add_child(_alert_bar)

	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 6)
	col.add_child(_cards)
	_status = _text(col, 15)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 66.0

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	_play = _action(row, "Gioca", _on_play)
	_play.theme_type_variation = UiTheme.SELECTED_BUTTON
	_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_purge = _action(row, "Togli dal mazzo", _on_purge)
	_pass = _action(row, "Passa", func() -> void:
		_selected = -1
		Cosmos.pass_epoch())
	_mode = _action(row, "", func() -> void:
		Sim.set_mode(SimClock.Mode.LOCAL if Cosmos.is_universal() else SimClock.Mode.UNIVERSAL))

	Cosmos.match_changed.connect(_on_match_changed)
	Cosmos.big_bang.connect(func(_cycle: int) -> void: _on_match_changed())
	Sim.mode_changed.connect(func(_m: SimClock.Mode) -> void: _on_match_changed())
	_rebuild()


func _text(parent: Node, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _action(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 46)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _on_match_changed() -> void:
	_selected = -1
	_rebuild()


## Le carte tra cui si sceglie adesso: il bottino di fine Atto, se c'è, altrimenti la mano.
func _options() -> Array[StringName]:
	var m: MatchSim = Cosmos.card_match
	if m == null:
		return []
	return m.seats[0].loot if not m.seats[0].loot.is_empty() else m.seats[0].hand


func _choosing_loot() -> bool:
	return Cosmos.card_match != null and not Cosmos.card_match.seats[0].loot.is_empty()


func _rebuild() -> void:
	if not is_node_ready():
		return
	for button: Button in _card_buttons:
		button.queue_free()
	_card_buttons.clear()
	var m: MatchSim = Cosmos.card_match
	_mode.text = "Torna alla partita"
	_mode.visible = Cosmos.is_universal()
	var playing: bool = m != null and m.epoch >= 0
	for node: Control in [_title, _alert, _alert_bar, _event, _cards, _play, _purge, _pass]:
		node.visible = playing
	for label: Label in _res_labels:
		label.visible = playing
	if not playing:
		_headline.text = "Universo condiviso: qui si guarda soltanto" if Cosmos.is_universal() else "La partita sta per cominciare"
		_status.text = ""
		return
	var seat: MatchSeat = m.seats[0]
	_title.text = "Epoca %d di %d · %s" % [m.epoch + 1, m.epoch_count(), MatchSim.ACT_NAMES[m.act()].get_slice(" · ", 1)]
	_event.text = "Evento: %s. %s" % [CardCatalog.event_title(m.event), CardCatalog.event_text(m.event)]
	for r: int in 4:
		_res_labels[r].text = "%s %d" % [CardData.RES_NAMES[r], seat.resources[r]]
	_alert.text = "L'IA %s" % ALERT_WORDS[m.alert]
	_alert.add_theme_color_override("font_color", ALERT_COLORS[m.alert])
	# Quanto ti fai notare, rispetto a quanto basta per essere potati.
	_alert_bar.value = clampf(seat.signature / (MatchSim.PRUNE_AT + m.patience), 0.0, 1.0)
	_alert_bar.add_theme_stylebox_override("fill", UiTheme.box(ALERT_COLORS[maxi(m.alert, 1)], 4))

	var waiting: bool = not locked and not Cosmos.epoch_running and not m.ended
	_cards.visible = waiting
	_play.visible = waiting
	_pass.visible = waiting and not _choosing_loot()
	_purge.visible = false
	if waiting:
		var options: Array[StringName] = _options()
		for index: int in options.size():
			_card_buttons.append(_card_button(options[index], index))
	_refresh_selection()


func _card_button(id: StringName, index: int) -> Button:
	var m: MatchSim = Cosmos.card_match
	var card: CardData = CardCatalog.card(id)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(0, 108)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 14)
	var hidden: bool = not _choosing_loot() and card.tier > m.act() + 1
	var second: String = "coperta fino all'Atto %s" % ROMAN[card.tier - 1] if hidden else _cost_line(card)
	button.text = "%s\n%s\n%s" % [card.title.to_upper(), "" if hidden else CardCatalog.short(id), second]
	# Una striscia in alto del colore del ramo: Espansione, Biologia, Tecnologia, Anomalia.
	var style: StyleBoxFlat = UiTheme.box(UiTheme.BUTTON, 10, BRANCH_COLORS[card.branch], 6.0, 6.0)
	style.border_width_top = 5
	button.add_theme_stylebox_override("normal", style)
	var playable: bool = _choosing_loot() or m.refusal(0, index) == ""
	button.modulate = Color.WHITE if playable else Color(1, 1, 1, 0.5)
	button.pressed.connect(func() -> void:
		_selected = index
		_refresh_selection())
	_cards.add_child(button)
	return button


func _cost_line(card: CardData) -> String:
	var cost: PackedInt32Array = card.cost if _choosing_loot() else Cosmos.card_match.cost_of(0, card)
	var parts: PackedStringArray = []
	for r: int in 4:
		if cost[r] > 0:
			parts.append("%d %s" % [cost[r], CardData.RES_NAMES[r]])
	var line: String = ", ".join(parts) if not parts.is_empty() else "gratis"
	return line


func _refresh_selection() -> void:
	var m: MatchSim = Cosmos.card_match
	if m == null or m.epoch < 0:
		return
	for index: int in _card_buttons.size():
		_card_buttons[index].set_pressed_no_signal(index == _selected)
	var options: Array[StringName] = _options()
	var loot: bool = _choosing_loot()
	_play.text = "Prendi" if loot else "Gioca"
	if locked:
		_headline.text = "Scegli da dove cominciare"
		_status.text = "Tocca una stella sulla mappa, poi «Comincia qui»."
	elif m.ended:
		_headline.text = "Il ciclo è finito"
		_status.text = "Le stelle sono spente. Arriva un nuovo Big Bang."
	elif Cosmos.epoch_running:
		_headline.text = "Il tempo scorre…"
		_status.text = _rivals_line()
	elif _selected < 0 or _selected >= options.size():
		_play.disabled = true
		_purge.visible = false
		if loot:
			_headline.text = "Atto finito: prendi una carta nuova"
			_status.text = "\n".join(Cosmos.epoch_report)
		else:
			_headline.text = "Tocca una carta"
			_status.text = "\n".join(Cosmos.epoch_report) if not Cosmos.epoch_report.is_empty() else HELP
	else:
		var card: CardData = CardCatalog.card(options[_selected])
		var why: String = "" if loot else m.refusal(0, _selected)
		_play.disabled = why != ""
		_purge.visible = not loot and card.purge and not m.seats[0].purged
		if why != "":
			_headline.text = "Questa carta adesso non si può giocare"
		else:
			_headline.text = "Premi %s" % ("Prendi per aggiungerla al mazzo" if loot else "Gioca")
		var notice: String = ""
		if card.signature_delta > 0:
			notice = " L'IA ti nota di più (+%d)." % card.signature_delta
		elif card.signature_delta < 0:
			notice = " L'IA ti nota di meno (%d)." % card.signature_delta
		_status.text = "%s. %s%s%s" % [card.title, card.text, notice, ("\n" + why) if why != "" else ""]


## Che cosa hanno giocato i rivali in quest'Epoca (si vede solo dopo la risoluzione: la scelta è simultanea).
func _rivals_line() -> String:
	var m: MatchSim = Cosmos.card_match
	var parts: PackedStringArray = []
	for seat: MatchSeat in m.seats:
		var title: String = CardCatalog.card(seat.last_played).title if seat.last_played != &"" else "passa"
		if seat.gardener != 0:
			parts.append("%s %s" % [m.galaxy.gardeners[seat.gardener].display_name, title])
	return "I rivali: " + ", ".join(parts) + "."


func _on_play() -> void:
	var index: int = _selected
	if index < 0:
		return
	var why: String = Cosmos.take_loot(index) if _choosing_loot() else Cosmos.play_card(index)
	if why != "":
		_status.text = why


func _on_purge() -> void:
	if _selected >= 0:
		var why: String = Cosmos.purge_card(_selected)
		if why != "":
			_status.text = why


func _process(_delta: float) -> void:
	if Cosmos.epoch_running and Cosmos.card_match != null and not locked:
		_status.text = "%s dal Big Bang.\n%s" % [SimClock.format_years(Cosmos.galaxy.time_years()), _rivals_line()]
