class_name MatchBar
extends PanelContainer
## La plancia della partita: Epoca e Atto, evento cosmico, risorse, firma letta dall'IA, mano di carte, bottino.
## Solo interfaccia: legge Cosmos.card_match e comanda con Cosmos.play_card / pass_epoch / purge_card / take_loot.

const RES_COLORS: Array[Color] = [Color("c9a86a"), Color("7fdc8a"), Color("ffd166"), Color("7cc4ff")]
const BRANCH_COLORS: Array[Color] = [Color("ff9d5c"), Color("7fdc8a"), Color("7cc4ff"), Color("c38bff")]
const ALERT_COLORS: Array[Color] = [Color("93a0bd"), Color("ffe08a"), Color("ff9d5c"), Color("ff5c5c")]
const ROMAN: Array[String] = ["I", "II", "III", "IV"]

## Vero mentre altro occupa lo schermo (schermata iniziale, Big Bang, scelta del sistema): le carte aspettano.
var locked: bool = false:
	set(value):
		if locked != value:
			locked = value
			_rebuild()

var _title: Label
var _alert: Label
var _event: Label
var _res_labels: Array[Label] = []
var _signature: Label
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

	var head := HBoxContainer.new()
	col.add_child(head)
	_title = _text(head, 17)
	_title.theme_type_variation = UiTheme.TITLE
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alert = _text(head, 15)
	_event = _text(col, 14)
	_event.theme_type_variation = UiTheme.DIM_LABEL
	_event.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var res := HBoxContainer.new()
	res.add_theme_constant_override("separation", 10)
	col.add_child(res)
	for r: int in 4:
		var label: Label = _text(res, 15)
		label.add_theme_color_override("font_color", RES_COLORS[r])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_res_labels.append(label)
	_signature = _text(res, 15)

	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 6)
	col.add_child(_cards)
	_status = _text(col, 15)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 44.0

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
	_mode.add_theme_font_size_override("font_size", 13)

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
	_mode.text = "Universo\ncondiviso" if Cosmos.is_universal() else "Single\nplayer"
	var playing: bool = m != null and m.epoch >= 0
	for node: Control in [_alert, _event, _signature, _cards, _play, _purge, _pass]:
		node.visible = playing
	for label: Label in _res_labels:
		label.visible = playing
	if not playing:
		_title.text = "Universo condiviso: si osserva soltanto" if Cosmos.is_universal() else "La partita sta per cominciare"
		_status.text = ""
		return
	var seat: MatchSeat = m.seats[0]
	_title.text = "Epoca %d di %d · Atto %s" % [m.epoch + 1, m.epoch_count(), MatchSim.ACT_NAMES[m.act()]]
	_alert.text = "IA: %s" % MatchSim.ALERT_NAMES[m.alert].to_lower()
	if seat.knows_threat:
		_alert.text += " (%d su %d)" % [roundi(m.threat_index), roundi(MatchSim.PRUNE_AT + m.patience)]
	_alert.add_theme_color_override("font_color", ALERT_COLORS[m.alert])
	_event.text = "%s. %s" % [CardCatalog.event_title(m.event), CardCatalog.event_text(m.event)]
	for r: int in 4:
		_res_labels[r].text = "%s %d" % [CardData.RES_NAMES[r], seat.resources[r]]
	_signature.text = "Firma %s" % ("%.1f" % seat.signature).replace(".", ",")
	_signature.add_theme_color_override("font_color", ALERT_COLORS[1] if seat.quarantined else UiTheme.INK)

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
	button.custom_minimum_size = Vector2(0, 92)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 14)
	var hidden: bool = not _choosing_loot() and card.tier > m.act() + 1
	var second: String = "coperta fino all'Atto %s" % ROMAN[card.tier - 1] if hidden else _cost_line(card)
	button.text = "%s\n%s" % [card.title, second]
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
	if card.signature_delta != 0:
		line += " · firma %+d" % card.signature_delta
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
		_status.text = "Prima scegli da dove guardare l'universo."
	elif m.ended:
		_status.text = "Le stelle sono spente. Arriva un nuovo Big Bang."
	elif Cosmos.epoch_running:
		_status.text = "L'Epoca si svolge. %s" % _rivals_line()
	elif _selected < 0 or _selected >= options.size():
		_play.disabled = true
		_purge.visible = false
		var notes: String = _last_notes()
		if loot:
			_status.text = "Fine dell'Atto: scegli una carta da aggiungere al mazzo."
		else:
			_status.text = (notes + " " if notes != "" else "") + "Scegli una carta, o passa."
	else:
		var card: CardData = CardCatalog.card(options[_selected])
		var why: String = "" if loot else m.refusal(0, _selected)
		_play.disabled = why != ""
		_purge.visible = not loot and card.purge and not m.seats[0].purged
		var tags: String = " Maledetta." if card.cursed else (" Cicatrice di un ciclo passato." if card.scar else "")
		_status.text = "%s (%s): %s%s%s" % [card.title, CardData.BRANCH_NAMES[card.branch], card.text, tags, ("\n" + why) if why != "" else ""]


## Che cosa hanno giocato i rivali in quest'Epoca (si vede solo dopo la risoluzione: la scelta è simultanea).
func _rivals_line() -> String:
	var m: MatchSim = Cosmos.card_match
	var parts: PackedStringArray = []
	for seat: MatchSeat in m.seats:
		var title: String = CardCatalog.card(seat.last_played).title if seat.last_played != &"" else "passa"
		parts.append("%s: %s" % [m.galaxy.gardeners[seat.gardener].display_name, title])
	return " · ".join(parts)


## Quello che l'IA e i rivali hanno fatto nell'Epoca appena chiusa.
func _last_notes() -> String:
	var m: MatchSim = Cosmos.card_match
	var notes: PackedStringArray = []
	var headers: int = 0
	for k: int in range(m.log.size() - 1, -1, -1):
		if m.log[k].begins_with("Epoca"):
			headers += 1
			if headers == 2:
				break
		elif headers == 1:
			notes.insert(0, m.log[k].strip_edges())
	return " ".join(notes)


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
		_status.text = "L'Epoca si svolge: %s dal Big Bang.\n%s" % [SimClock.format_years(Cosmos.galaxy.time_years()), _rivals_line()]
