class_name BoardView
extends Control
## La partita a schermo intero: plancia a esagoni, risorse, occhio dell'IA e mosse grandi in basso.
## Solo grafica e comandi: legge Cosmos.card_match e gioca con Cosmos.play_move / take_loot.
## Tutto quello che non è un pulsante è disegnato qui in _draw, così le animazioni attraversano lo schermo.

signal start_chosen(system: int)
signal peek_requested
signal menu_requested
## La partita guidata è arrivata in fondo.
signal tutorial_finished

const RES_COLORS: Array[Color] = [Color("c9a86a"), Color("7fdc8a"), Color("ffd166"), Color("7cc4ff")]
const ALERT_COLORS: Array[Color] = [Color("5b6a8c"), Color("ffe08a"), Color("ff9d5c"), Color("ff5c5c")]
const ALERT_WORDS: Array[String] = ["L'IA dorme", "L'IA ti ascolta", "L'IA è in allarme", "L'IA sta potando"]
const GOLD: Color = Color("ffd98a")
const DIM: Color = Color("93a0bd")
const INK: Color = Color("e8ecf8")
const GREEN: Color = Color(0.35, 1.0, 0.7)
const MOVE_NAMES: Dictionary[StringName, String] = {
	&"seme": "Accendi", &"nicchia": "Cresci", &"studio": "Studia",
	&"rotta": "Espandi", &"silenzio": "Nasconditi", &"raccolto": "Raccogli",
}
const MOVE_TEXT: Dictionary[StringName, String] = {
	&"seme": "Accendi: la vita ha molte più occasioni di nascere nel tuo sistema.",
	&"nicchia": "Cresci: la tua vita aumenta in ogni tua casella.",
	&"studio": "Studia: la tua stirpe si sviluppa. Serve per far partire le navi.",
	&"rotta": "Espandi: una nave porta la tua vita in una casella vicina.",
	&"silenzio": "Nasconditi: l'occhio dell'IA si richiude.",
	&"raccolto": "Raccogli: prendi 1 Materia e 2 Biomassa.",
}
const FIRST_HELP: String = "Fai nascere la vita, falla crescere e portala in altre caselle. Vince chi ne lascia di più."

var picking_start: bool = false

var _font: Font
var _bold: Font
var _selected: int = -1
var _armed: StringName = &""
var _target_move: StringName = &""
var _info: String = ""
var _bottom: MarginContainer
var _move_row: HBoxContainer
var _special_row: HBoxContainer
var _start_button: Button
var _moves: Array[MoveButton] = []
var _specials_shown: Array[StringName] = []
var _loot_shade: ColorRect
var _loot_cards: HBoxContainer
var _loot_text: Label
var _loot_take: Button
var _loot_views: Array[CardView] = []
var _loot_pick: int = -1
var _fly: Array[Dictionary] = []
var _pulses: Array[Dictionary] = []
var _seen_epoch: int = -99
var _seen_match: MatchSim
var _seen_species := PackedInt32Array()
var _bump := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _res_pos: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _side: float = 20.0
var _origin: Vector2 = Vector2.ZERO
var _text_top: float = 0.0
var _dust := PackedVector3Array()
var _area := Rect2()
## Guida: quante schede iniziali sono state lette, se l'occhio è stato spiegato, se la fine è stata annunciata.
var _coach_card: int = 0
var _eye_told: bool = false
var _coach_done: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	for i: int in 90:
		_dust.append(Vector3(rng.randf(), rng.randf(), rng.randf()))

	var corner := HBoxContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_top = 10.0
	corner.offset_right = -10.0
	corner.add_theme_constant_override("separation", 6)
	add_child(corner)
	_small_button(corner, "Sistema", func() -> void: peek_requested.emit())
	_small_button(corner, "Menu", func() -> void: menu_requested.emit())

	_bottom = MarginContainer.new()
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_theme_constant_override("margin_bottom", 26)
	_bottom.add_theme_constant_override("margin_left", 8)
	_bottom.add_theme_constant_override("margin_right", 8)
	add_child(_bottom)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	_bottom.add_child(box)
	_special_row = HBoxContainer.new()
	_special_row.add_theme_constant_override("separation", 6)
	box.add_child(_special_row)
	_move_row = HBoxContainer.new()
	_move_row.add_theme_constant_override("separation", 6)
	box.add_child(_move_row)
	for i: int in 5:
		var b := MoveButton.new()
		b.pressed.connect(func() -> void: _on_move(b.id))
		_move_row.add_child(b)
		_moves.append(b)
	_start_button = Button.new()
	_start_button.text = "Comincia qui"
	_start_button.theme_type_variation = UiTheme.SELECTED_BUTTON
	_start_button.custom_minimum_size = Vector2(0, 64)
	_start_button.add_theme_font_size_override("font_size", 20)
	_start_button.pressed.connect(confirm_start)
	box.add_child(_start_button)
	_build_loot()


func _small_button(parent: Node, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(action)
	parent.add_child(b)


func _build_loot() -> void:
	_loot_shade = ColorRect.new()
	_loot_shade.color = Color(0.0, 0.0, 0.02, 0.78)
	_loot_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loot_shade.visible = false
	add_child(_loot_shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loot_shade.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Atto finito: scegli un premio"
	title.theme_type_variation = UiTheme.TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_loot_cards = HBoxContainer.new()
	_loot_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_loot_cards.add_theme_constant_override("separation", 6)
	box.add_child(_loot_cards)
	_loot_text = Label.new()
	_loot_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loot_text.custom_minimum_size = Vector2(340, 62)
	_loot_text.add_theme_font_size_override("font_size", 14)
	box.add_child(_loot_text)
	_loot_take = Button.new()
	_loot_take.text = "Prendi"
	_loot_take.theme_type_variation = UiTheme.SELECTED_BUTTON
	_loot_take.custom_minimum_size = Vector2(0, 54)
	_loot_take.pressed.connect(func() -> void: take_loot(_loot_pick))
	box.add_child(_loot_take)


# ---------------- Comandi (usati anche dalle prove automatiche) ----------------

## Comincia la scelta della casella di partenza; suggested è quella consigliata.
func begin_start_pick(suggested: int) -> void:
	picking_start = true
	_selected = suggested
	_armed = &""
	_target_move = &""
	_info = ""


func confirm_start() -> void:
	if not picking_start or _start_refusal(_selected) != "":
		return
	picking_start = false
	var chosen: int = _selected
	_selected = -1
	_info = ""
	start_chosen.emit(chosen)


## Come toccare un pulsante mossa.
func tap_move(id: StringName) -> void:
	_on_move(id)


## Come toccare una casella della plancia.
func tap_tile(system: int) -> void:
	var m: MatchSim = Cosmos.card_match
	if m == null or system < 0:
		return
	if picking_start:
		_selected = system
		return
	if _target_move != &"":
		if m.route_targets(0).has(system):
			var why: String = Cosmos.play_move(_target_move, system)
			_target_move = &""
			_info = why
		else:
			_info = "Lì la nave non arriva: scegli una casella verde."
		return
	_selected = -1 if _selected == system else system
	_info = _describe(system) if _selected >= 0 else ""


func take_loot(index: int) -> void:
	if index < 0:
		return
	_loot_pick = -1
	_loot_shade.visible = false
	Cosmos.take_loot(index)


## La mossa che conviene adesso: il pulsante lampeggia, così chi non legge sa dove toccare.
func suggested_move() -> StringName:
	var m: MatchSim = Cosmos.card_match
	if m == null:
		return &""
	var order: Array[StringName] = []
	if m.galaxy.lineage_of(0) == null:
		order = [&"seme", &"raccolto"]
	else:
		var population: float = 0.0
		var tech: float = 0.0
		for s: StarSystemState in m.worlds_of(0):
			population = maxf(population, s.population)
			tech = maxf(tech, s.tech)
		if m.alert >= MatchSim.Alert.ALARM and m._top_signature() == 0:
			order.append(&"silenzio")
		order.append(&"rotta")
		if population < 0.6:
			order.append(&"nicchia")
		if tech < GalaxySim.TECH_FOR_TRAVEL:
			order.append(&"studio")
		order.append_array([&"nicchia", &"studio", &"raccolto"])
	for id: StringName in order:
		if m.move_refusal(0, id) == "":
			return id
	return &"raccolto"


# ---------------- Guida (tutorial) ----------------

## Vero mentre la guida mostra una scheda da leggere: un tocco qualsiasi va avanti.
func coach_modal() -> bool:
	if not Cosmos.tutorial or not _waiting():
		return false
	return _coach_card < 2 or (not _eye_told and Cosmos.card_match.alert >= MatchSim.Alert.WATCH)


func coach_next() -> void:
	if _coach_card < 2:
		_coach_card += 1
	else:
		_eye_told = true


func _button_top(id: StringName) -> Vector2:
	for b: MoveButton in _moves:
		if b.id == id:
			return b.global_position - global_position + Vector2(b.size.x * 0.5, 4.0)
	return Vector2(-1, -1)


## Che cosa dice la guida adesso, e che cosa indica (x < 0 = niente).
func _coach() -> Array:
	var none := Vector2(-1, -1)
	var m: MatchSim = Cosmos.card_match
	if picking_start:
		return ["Ogni esagono con una stella è una casella. Quella col bordo giallo sarà la tua: premi «Comincia qui». Puoi anche toccarne un'altra.", _sys_pos(_selected) if _selected >= 0 else none]
	if m.ended:
		return ["Partita finita: vince chi ha lasciato più vita. Adesso sai giocare.", none]
	if Cosmos.epoch_running:
		return ["Passano milioni di anni. Guarda le caselle: la vita nasce, cresce e viaggia.", none]
	if m.loot_pending():
		return ["", none]
	if _coach_card == 0:
		return ["Queste sono le tue risorse: servono per fare le mosse. A ogni turno le tue caselle te ne danno.", Vector2(size.x * 0.5, 118.0)]
	if _coach_card == 1:
		return ["Qui vedi chi ha lasciato più vita. Dopo 8 turni vince chi ne ha di più.", Vector2(40.0, 76.0)]
	if coach_modal():
		return ["L'IA si è accorta di te. Più la barra si riempie, più rischi che tagli la tua vita. «Nasconditi» la fa scendere.", Vector2(24.0, 160.0)]
	if _target_move != &"":
		var routes: PackedInt32Array = m.route_targets(0)
		return ["Tocca una casella verde: la nave partirà verso quella.", _sys_pos(routes[0]) if not routes.is_empty() else none]
	if _armed != &"":
		return ["Tocca ancora lo stesso pulsante per confermare.", _button_top(_armed)]
	var id: StringName = suggested_move()
	var text: String = ""
	match id:
		&"seme":
			text = "Tocca «Accendi»: provi a far nascere la vita nella tua casella." if m.epoch == 0 else "La vita non è ancora nata: è il caso. Riprova con «Accendi»."
		&"nicchia":
			text = "La tua casella si riempie del tuo colore: è la tua vita. Tocca «Cresci» per farla aumentare."
		&"studio":
			text = "Per mandare navi la tua stirpe deve svilupparsi. Tocca «Studia»."
		&"rotta":
			text = "Ora puoi espanderti: più caselle, più vita, più risorse. Tocca «Espandi»."
		&"silenzio":
			text = "L'IA ti sta guardando troppo. Tocca «Nasconditi»."
		_:
			text = "Per le altre mosse ti mancano risorse. Tocca «Raccogli»."
	if _info != "":
		text = _info + "\n" + text
	return [text, _button_top(id)]


func _draw_coach(pulse: float) -> void:
	if not Cosmos.tutorial or Cosmos.card_match == null:
		return
	var said: Array = _coach()
	var text: String = said[0]
	var target: Vector2 = said[1]
	if text == "":
		return
	var box := Rect2(8.0, _text_top - 2.0, size.x - 16.0, 94.0)
	draw_rect(box, Color("141a2e"))
	draw_rect(box, GOLD, false, 2.0)
	var lines: int = _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 24.0, 15).y / _font.get_height(15)
	draw_multiline_string(_font, box.position + Vector2(12, 50.0 - 10.0 * minf(lines, 4.0) + (8.0 if coach_modal() else 14.0)), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 24.0, 15, 4, INK)
	if coach_modal():
		_say(box.position + Vector2(0, box.size.y - 8.0), "Tocca per continuare", 11, Color(GOLD, 0.5 + 0.5 * pulse), false, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	if target.x < 0.0:
		return
	# Un anello sul punto da guardare e una freccia che rimbalza: sopra, o sotto se il punto è in cima allo schermo.
	draw_arc(target, 15.0 + 5.0 * pulse, 0.0, TAU, 24, GOLD, 3.0, true)
	var up: float = 1.0 if target.y < 130.0 else -1.0
	var tip: Vector2 = target + Vector2(0, up * (24.0 + 8.0 * pulse))
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-11, up * 18.0), tip + Vector2(11, up * 18.0)]), GOLD)
	draw_rect(Rect2(tip.x - 4.0, minf(tip.y + up * 18.0, tip.y + up * 34.0), 8.0, 16.0), GOLD)


# ---------------- Stato ----------------

func _waiting() -> bool:
	var m: MatchSim = Cosmos.card_match
	return m != null and m.epoch >= 0 and not picking_start and not Cosmos.epoch_running and not m.ended and not m.loot_pending()


func _why_not(id: StringName) -> String:
	var m: MatchSim = Cosmos.card_match
	if id == &"rotta" or id == &"cicatrice_fuga":
		if m.galaxy.lineage_of(0) == null:
			return "Prima deve nascere la vita nel tuo sistema."
		var population: float = 0.0
		var tech: float = 0.0
		for s: StarSystemState in m.worlds_of(0):
			population = maxf(population, s.population)
			tech = maxf(tech, s.tech)
		if tech < GalaxySim.TECH_FOR_TRAVEL:
			return "La tua stirpe non sa ancora viaggiare: usa Studia (sviluppo %d%%, serve 50%%)." % roundi(tech * 100.0)
		if population < 0.5:
			return "La tua vita è ancora poca per partire: usa Cresci (popolazione %d%%, serve 50%%)." % roundi(population * 100.0)
	if (id == &"nicchia" or id == &"studio") and m.galaxy.lineage_of(0) == null:
		return "Prima deve nascere la vita nel tuo sistema: usa Accendi."
	return m.move_refusal(0, id)


func _on_move(id: StringName) -> void:
	if coach_modal():
		coach_next()
		return
	if not _waiting() or id == &"":
		return
	_selected = -1
	var why: String = _why_not(id)
	if why != "":
		_info = why
		_armed = &""
		_target_move = &""
		return
	if id == &"rotta" or id == &"cicatrice_fuga":
		_armed = &""
		_target_move = &"" if _target_move == id else id
		_info = "Le caselle verdi sono quelle dove la tua nave può arrivare." if _target_move != &"" else ""
		return
	_target_move = &""
	if _armed == id:
		_armed = &""
		_info = Cosmos.play_move(id)
	else:
		_armed = id
		_info = _move_text(id)


func _move_text(id: StringName) -> String:
	if MOVE_TEXT.has(id):
		return MOVE_TEXT[id]
	var card: CardData = CardCatalog.card(id)
	return "%s: %s Si usa una volta sola." % [card.title, card.text]


func _start_refusal(system: int) -> String:
	var g: GalaxySim = Cosmos.galaxy
	if g == null or system < 0 or system >= g.systems.size():
		return "Tocca una casella con una stella."
	var s: StarSystemState = g.systems[system]
	if s.collapsed:
		return "Questa stella è già morta."
	if s.planet_count == 0:
		return "Qui non ci sono pianeti: la vita non può nascere."
	if s.has_life():
		return "Qui la vita c'è già."
	var keeper: int = g._home_of(system)
	if keeper > 0:
		return "Questa casella è già di %s." % g.gardeners[keeper].display_name
	return ""


func _describe(system: int) -> String:
	var m: MatchSim = Cosmos.card_match
	var g: GalaxySim = m.galaxy
	var s: StarSystemState = g.systems[system]
	var head: String = "%s · casella di %s." % [s.display_name, CardData.RES_NAMES[m.board.resource_of[system]]]
	if s.collapsed:
		return head + " La stella è morta."
	if s.has_life():
		var keeper: int = g.species[s.species_id].gardener
		if keeper == 0:
			return head + " È tua: popolazione %d%%, sviluppo %d%%." % [roundi(s.population * 100.0), roundi(s.tech * 100.0)]
		if keeper > 0:
			return head + " È di %s." % g.gardeners[keeper].display_name
		return head + " Vita selvatica: non è di nessuno."
	var home_of: int = g._home_of(system)
	if home_of == 0:
		return head + " La curi tu: la vita non è ancora nata."
	if home_of > 0:
		return head + " La cura %s." % g.gardeners[home_of].display_name
	if s.planet_count == 0:
		return head + " Senza pianeti."
	return head + " Libera."


func _layout() -> void:
	var w: float = size.x
	var bottom_top: float = _bottom.position.y if _bottom.size.y > 1.0 else size.y - 130.0
	_text_top = bottom_top - 98.0
	var top: float = 166.0
	_area = Rect2(4.0, top, w - 8.0, maxf(_text_top - top - 4.0, 80.0))
	# La plancia si stringe attorno alle caselle che hanno una stella: così sono grandi quanto lo schermo permette.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for hex: Vector2i in Cosmos.card_match.board.system_at:
		var p: Vector2 = HexGrid.to_point(hex, 1.0)
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(0.95, 1.05)
	hi += Vector2(0.95, 1.05)
	_side = minf(minf(_area.size.x / (hi.x - lo.x), _area.size.y / (hi.y - lo.y)), 46.0)
	_origin = _area.get_center() - (lo + hi) * 0.5 * _side
	for r: int in 4:
		_res_pos[r] = Vector2(w * (0.25 * r) + 24.0, 100.0)


func _sys_pos(system: int) -> Vector2:
	return _origin + HexGrid.to_point(Cosmos.card_match.board.hex_of[system], _side)


func _process(delta: float) -> void:
	if not visible:
		return
	var m: MatchSim = Cosmos.card_match
	if m == null:
		return
	_layout()
	var g: GalaxySim = m.galaxy
	if m != _seen_match:
		_seen_match = m
		_seen_epoch = -99
		_seen_species = PackedInt32Array()
		_coach_card = 0
		_eye_told = false
		_coach_done = false
		_fly.clear()
		_pulses.clear()
	if m.epoch != _seen_epoch:
		_seen_epoch = m.epoch
		_armed = &""
		_target_move = &""
		_info = ""
		_selected = -1 if not picking_start else _selected
		if m.epoch >= 0 and not picking_start:
			_spawn_income(m)
	# Vita che nasce, arriva o si spegne: si vede sulla casella.
	if _seen_species.size() != g.systems.size():
		_seen_species.resize(g.systems.size())
		for s: StarSystemState in g.systems:
			_seen_species[s.index] = s.species_id if s.has_life() else -1
	for s: StarSystemState in g.systems:
		var now: int = s.species_id if s.has_life() else -1
		if now != _seen_species[s.index]:
			_seen_species[s.index] = now
			var keeper: int = g.species[now].gardener if now >= 0 else -1
			_pulses.append({"system": s.index, "t": 0.0,
				"color": Color("ff5c5c") if now < 0 else (g.gardeners[keeper].color if keeper >= 0 else Color.WHITE)})
	for p: Dictionary in _pulses:
		p["t"] = float(p["t"]) + delta / 1.6
	_pulses = _pulses.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 1.0)
	for f: Dictionary in _fly:
		f["t"] = float(f["t"]) + delta / 0.75
		if float(f["t"]) >= 1.0:
			_bump[int(f["res"])] = 1.0
	_fly = _fly.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.0)
	for r: int in 4:
		_bump[r] = maxf(_bump[r] - delta * 3.0, 0.0)
	if Cosmos.tutorial and m.ended and not _coach_done:
		_coach_done = true
		tutorial_finished.emit()
	_refresh_buttons(m)
	_refresh_loot(m)
	queue_redraw()


func _spawn_income(m: MatchSim) -> void:
	var k: int = 0
	for t: Vector3i in m.tile_yields(0):
		for n: int in t.z:
			_fly.append({"from": _sys_pos(t.x), "res": t.y, "t": -0.12 * k})
			k += 1
	# La Materia che cade dal cielo a ogni Epoca.
	_fly.append({"from": Vector2(size.x * 0.5, 170.0), "res": CardData.Res.MATTER, "t": -0.12 * k})


func _refresh_buttons(m: MatchSim) -> void:
	var waiting: bool = _waiting()
	_start_button.visible = picking_start
	_start_button.disabled = _start_refusal(_selected) != ""
	_move_row.visible = not picking_start
	var has_life: bool = m.galaxy.lineage_of(0) != null
	var ids: Array[StringName] = [&"nicchia" if has_life else &"seme", &"studio", &"rotta", &"silenzio", &"raccolto"]
	var hint: StringName = suggested_move() if waiting and _armed == &"" and _target_move == &"" and not coach_modal() else &""
	for i: int in 5:
		_set_button(_moves[i], m, ids[i], waiting, hint)
	var specials: Array[StringName] = []
	for id: StringName in m.seats[0].specials:
		if not MatchSim.MOVES.has(id):
			specials.append(id)
	if specials != _specials_shown:
		_specials_shown = specials.duplicate()
		for child: Node in _special_row.get_children():
			child.queue_free()
		for id: StringName in specials:
			var b := MoveButton.new()
			b.special = true
			b.custom_minimum_size = Vector2(72, 70)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.pressed.connect(func() -> void: _on_move(b.id))
			b.id = id
			_special_row.add_child(b)
	_special_row.visible = not picking_start and not specials.is_empty()
	for child: Node in _special_row.get_children():
		var b: MoveButton = child as MoveButton
		if b != null and not b.is_queued_for_deletion():
			_set_button(b, m, b.id, waiting, &"")


func _set_button(b: MoveButton, m: MatchSim, id: StringName, waiting: bool, hint: StringName) -> void:
	b.id = id
	b.title = MOVE_NAMES[id] if MOVE_NAMES.has(id) else CardCatalog.card(id).title
	b.cost = m.cost_of(0, CardCatalog.card(id))
	b.dim = not waiting or _why_not(id) != ""
	b.armed = _armed == id or _target_move == id
	b.hint = hint == id
	b.queue_redraw()


func _refresh_loot(m: MatchSim) -> void:
	var loot: Array[StringName] = m.seats[0].loot
	var wanted: bool = not loot.is_empty() and not picking_start and not Cosmos.epoch_running
	if wanted and not _loot_shade.visible:
		for view: CardView in _loot_views:
			view.queue_free()
		_loot_views.clear()
		_loot_pick = -1
		for i: int in loot.size():
			var card: CardData = CardCatalog.card(loot[i])
			var view := CardView.new()
			view.custom_minimum_size = Vector2(108, 196)
			_loot_cards.add_child(view)
			view.setup(card, m.cost_of(0, card))
			view.pressed.connect(func() -> void:
				_loot_pick = i
				for k: int in _loot_views.size():
					_loot_views[k].selected = k == i
				_loot_text.text = "%s. Diventa una mossa in più, da usare una volta." % card.text.trim_suffix("."))
			_loot_views.append(view)
		_loot_text.text = "Tocca una carta per leggerla."
	_loot_shade.visible = wanted
	_loot_take.disabled = _loot_pick < 0


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var m: MatchSim = Cosmos.card_match
	if m == null:
		return
	if coach_modal():
		coach_next()
		accept_event()
		return
	var hex: Vector2i = HexGrid.from_point(click.position - _origin, _side)
	if m.board.system_at.has(hex):
		tap_tile(m.board.system_at[hex])
		accept_event()


# ---------------- Disegno ----------------

static func draw_res(ci: CanvasItem, r: int, c: Vector2, k: float, color: Color) -> void:
	match r:
		0:
			ci.draw_rect(Rect2(c - Vector2(k, k) * 0.85, Vector2(k, k) * 1.7), color)
		1:
			ci.draw_circle(c, k, color)
		2:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k * 1.15), c + Vector2(k * 1.1, k * 0.85), c + Vector2(-k * 1.1, k * 0.85)]), color)
		_:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k * 1.25), c + Vector2(k, 0), c + Vector2(0, k * 1.25), c + Vector2(-k, 0)]), color)


static func draw_icon(ci: CanvasItem, id: StringName, c: Vector2, k: float, color: Color) -> void:
	match id:
		&"seme":
			ci.draw_circle(c, k * 0.42, color)
			for i: int in 8:
				var d: Vector2 = Vector2.from_angle(TAU * i / 8.0)
				ci.draw_line(c + d * k * 0.65, c + d * k * 1.05, color, 2.0, true)
		&"nicchia":
			ci.draw_circle(c + Vector2(-k * 0.85, k * 0.45), k * 0.28, color)
			ci.draw_circle(c + Vector2(-k * 0.15, k * 0.2), k * 0.42, color)
			ci.draw_circle(c + Vector2(k * 0.7, -k * 0.15), k * 0.6, color)
		&"studio":
			ci.draw_circle(c, k * 0.26, color)
			ci.draw_arc(c, k * 0.95, 0.0, TAU, 28, color, 2.0, true)
			ci.draw_circle(c + Vector2.from_angle(-0.7) * k * 0.95, k * 0.2, color)
		&"rotta", &"cicatrice_fuga":
			ci.draw_line(c + Vector2(-k, k * 0.7), c + Vector2(k * 0.2, -k * 0.2), color, 2.5, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(k, -k * 0.9), c + Vector2(k * 0.55, k * 0.15), c + Vector2(-k * 0.1, -k * 0.55)]), color)
		&"silenzio":
			ci.draw_arc(c + Vector2(0, -k * 0.5), k, 0.5, PI - 0.5, 16, color, 2.5, true)
			for i: int in 3:
				var x: float = (i - 1) * k * 0.6
				ci.draw_line(c + Vector2(x, k * 0.5), c + Vector2(x * 1.25, k * 0.95), color, 2.0, true)
		&"raccolto":
			draw_res(ci, 0, c + Vector2(-k * 0.6, k * 0.35), k * 0.36, RES_COLORS[0])
			draw_res(ci, 1, c + Vector2(k * 0.6, k * 0.35), k * 0.38, RES_COLORS[1])
			draw_res(ci, 1, c + Vector2(0, -k * 0.5), k * 0.38, RES_COLORS[1])
		_:
			var pts := PackedVector2Array()
			for i: int in 8:
				pts.append(c + Vector2.from_angle(TAU * i / 8.0 - PI * 0.5) * (k if i % 2 == 0 else k * 0.4))
			ci.draw_colored_polygon(pts, color)


func _say(pos: Vector2, text: String, font_size: int, color: Color, bold: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(_bold if bold else _font, pos, text, align, width, font_size, color)


func _draw() -> void:
	_font = get_theme_default_font()
	if _font == null:
		_font = ThemeDB.fallback_font
	_bold = get_theme_font(&"font", UiTheme.TITLE)
	if _bold == null:
		_bold = _font
	var w: float = size.x
	draw_rect(Rect2(Vector2.ZERO, size), Color("060913"))
	var now: float = Time.get_ticks_msec() / 1000.0
	for d: Vector3 in _dust:
		draw_circle(Vector2(d.x * w, d.y * size.y), 0.6 + d.z, Color(0.75, 0.82, 1.0, 0.08 + 0.1 * d.z * (0.6 + 0.4 * sin(now * (0.5 + d.z) + d.x * 40.0))))
	var m: MatchSim = Cosmos.card_match
	if m == null or m.epoch < 0:
		return
	var g: GalaxySim = m.galaxy
	var seat: MatchSeat = m.seats[0]
	var pulse: float = 0.5 + 0.5 * sin(now * 5.0)

	# Turno.
	_say(Vector2(12, 34), "Turno %d di %d" % [m.epoch + 1, m.epoch_count()], 21, INK, true)

	# Classifica: chi sta lasciando più vita.
	_say(Vector2(12, 54), "VITA LASCIATA", 10, DIM)
	var rows: Array[Dictionary] = m.ranking()
	for i: int in rows.size():
		var who: int = rows[i]["id"]
		var x: float = 12.0 + (w - 24.0) * i / rows.size()
		draw_circle(Vector2(x + 5.0, 67.0), 5.0, g.gardeners[who].color)
		_say(Vector2(x + 14.0, 72.0), "%s %d" % [rows[i]["name"], roundi(rows[i]["score"])], 13, INK if who == 0 else DIM, who == 0)

	# Risorse.
	for r: int in 4:
		var c: Vector2 = _res_pos[r]
		draw_res(self, r, c, 8.0 + 3.0 * _bump[r], RES_COLORS[r])
		var number: String = str(seat.resources[r])
		var number_size: int = 23 + roundi(5.0 * _bump[r])
		_say(c + Vector2(15, 9), number, number_size, INK, true)
		if seat.last_gain[r] > 0:
			var nw: float = _bold.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
			_say(c + Vector2(19 + nw, 8), "+%d" % seat.last_gain[r], 13, RES_COLORS[r])
		_say(c + Vector2(-9, 27), CardData.RES_NAMES[r], 11, DIM)

	# L'occhio dell'IA.
	var alert_color: Color = ALERT_COLORS[m.alert]
	var eye := Vector2(24, 148)
	draw_arc(eye + Vector2(0, 7), 13.0, PI + 0.55, TAU - 0.55, 14, alert_color, 2.0, true)
	draw_arc(eye + Vector2(0, -7), 13.0, 0.55, PI - 0.55, 14, alert_color, 2.0, true)
	draw_circle(eye, 2.0 + 1.6 * m.alert, alert_color)
	var watching_me: bool = m.alert >= MatchSim.Alert.WATCH and m._top_signature() == 0
	_say(Vector2(46, 144), ALERT_WORDS[m.alert] + (": guarda te" if watching_me else ""), 12, alert_color)
	var bar := Rect2(46, 150, w - 58, 7)
	draw_rect(bar, Color(1, 1, 1, 0.08))
	var limit: float = MatchSim.PRUNE_AT
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(seat.signature / limit, 0.0, 1.0), bar.size.y)), alert_color if watching_me else Color(alert_color, 0.6))
	for mark: float in [MatchSim.WATCH_AT, MatchSim.ALARM_AT]:
		draw_rect(Rect2(bar.position.x + bar.size.x * mark / limit, bar.position.y - 2.0, 1.5, bar.size.y + 4.0), Color(1, 1, 1, 0.35))

	_draw_tiles(m, g, pulse)

	# Che cosa fare, e che cosa è successo.
	var headline: String = "Scegli una mossa"
	if picking_start:
		headline = "Tocca una casella per cominciare"
	elif m.ended:
		headline = "Il ciclo è finito"
	elif Cosmos.epoch_running:
		var first: int = 0 if m.epoch == 0 else m.epoch_end_step(m.epoch - 1)
		var last: int = m.epoch_end_step()
		headline = "Passano %s…" % SimClock.format_years(float(last - first) * SimClock.STEP_YEARS)
		var done: float = clampf(float(g.steps_done - first) / maxf(float(last - first), 1.0), 0.0, 1.0)
		draw_rect(Rect2(w * 0.2, _text_top + 30.0, w * 0.6, 4.0), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(w * 0.2, _text_top + 30.0, w * 0.6 * done, 4.0), GOLD)
	elif m.loot_pending():
		headline = "Scegli un premio"
	elif _target_move != &"":
		headline = "Tocca una casella verde"
	elif _armed != &"":
		headline = "Tocca ancora per confermare"
	_say(Vector2(0, _text_top + 22.0), headline, 19, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, w)
	var info: String = _info
	if picking_start:
		var why: String = _start_refusal(_selected)
		info = why if why != "" else "%s Ogni Epoca ti darà 1 %s." % [_describe(_selected).trim_suffix(" Libera.").trim_suffix(" La curi tu: la vita non è ancora nata."), CardData.RES_NAMES[m.board.resource_of[_selected]]]
	elif info == "" and not Cosmos.epoch_running:
		var lines := PackedStringArray()
		if not m.ended:
			lines.append("Evento: %s." % CardCatalog.event_title(m.event))
		if m.epoch == 0:
			lines.append(FIRST_HELP)
		else:
			lines.append_array(Cosmos.epoch_report)
		info = "\n".join(lines)
	if info != "":
		draw_multiline_string(_font, Vector2(14, _text_top + 52.0), info, HORIZONTAL_ALIGNMENT_CENTER, w - 28.0, 13, 3, INK)

	_draw_coach(pulse)

	# Le risorse che arrivano dalle caselle.
	for f: Dictionary in _fly:
		var t: float = float(f["t"])
		if t < 0.0:
			continue
		var e: float = ease(t, -1.8)
		var from: Vector2 = f["from"]
		var to: Vector2 = _res_pos[int(f["res"])]
		var p: Vector2 = from.lerp(to, e) + Vector2(0, -40.0 * sin(e * PI))
		draw_res(self, int(f["res"]), p, 6.0, RES_COLORS[int(f["res"])])


func _draw_tiles(m: MatchSim, g: GalaxySim, pulse: float) -> void:
	var b: HexGrid = m.board
	var routes: PackedInt32Array = m.route_targets(0) if _target_move != &"" else PackedInt32Array()
	var home: int = g.gardeners[0].home
	for hex: Vector2i in b.cells:
		var center: Vector2 = _origin + HexGrid.to_point(hex, _side)
		var shape: PackedVector2Array = HexGrid.corners(center, _side * 0.94)
		var outline: PackedVector2Array = shape.duplicate()
		outline.append(outline[0])
		if not b.system_at.has(hex):
			if not _area.grow(-_side * 0.8).has_point(center):
				continue
			draw_colored_polygon(shape, Color(0.5, 0.62, 1.0, 0.025))
			draw_polyline(outline, Color(0.55, 0.68, 1.0, 0.07), 1.0, true)
			continue
		var s: StarSystemState = g.systems[b.system_at[hex]]
		var res: int = b.resource_of[s.index]
		var tint: Color = Color(0.4, 0.4, 0.45) if s.collapsed else RES_COLORS[res]
		draw_colored_polygon(shape, Color(tint, 0.2))
		var keeper: int = g.species[s.species_id].gardener if s.has_life() else g._home_of(s.index)
		var tone: Color = g.gardeners[keeper].color if keeper >= 0 else Color.WHITE
		if s.has_life():
			# La vita si vede crescere: più popolazione, più casella piena.
			draw_colored_polygon(HexGrid.corners(center, _side * (0.3 + 0.6 * clampf(s.population, 0.0, 1.0))), Color(tone, 0.55 if keeper >= 0 else 0.25))
		if routes.has(s.index):
			draw_colored_polygon(shape, Color(GREEN, 0.3 + 0.3 * pulse))
			draw_polyline(outline, GREEN, 3.0, true)
		elif keeper >= 0 and not s.collapsed:
			draw_polyline(outline, tone, 4.0 if keeper == 0 else 2.5, true)
		else:
			draw_polyline(outline, Color(tint, 0.5), 1.5, true)
		if s.collapsed:
			draw_arc(center, _side * 0.22, 0.0, TAU, 16, Color(0.6, 0.6, 0.65, 0.5), 1.5, true)
			continue
		draw_circle(center + Vector2(0, -_side * 0.14), _side * 0.2, StarCatalog.color(s.star_kind))
		if s.has_life() and s.tech > MatchSim.CITY_TECH:
			draw_arc(center + Vector2(0, -_side * 0.14), _side * 0.34, 0.0, TAU, 20, Color.WHITE, 1.5, true)
		draw_res(self, res, center + Vector2(0, _side * 0.5), _side * 0.15, tint)
		if s.index == home and not s.has_life():
			_say(center + Vector2(-_side, -_side * 0.48), "TU", 10, tone, true, HORIZONTAL_ALIGNMENT_CENTER, _side * 2.0)
		if s.index == _selected:
			draw_polyline(outline, Color(1.0, 0.95, 0.5, 0.6 + 0.4 * pulse), 3.0, true)
	# Navi in viaggio.
	for ship: Dictionary in g.ships:
		var from: Vector2 = _sys_pos(int(ship["from"]))
		var to: Vector2 = _sys_pos(int(ship["to"]))
		var keeper: int = g.species[int(ship["species"])].gardener
		var color: Color = g.gardeners[keeper].color if keeper >= 0 else Color.WHITE
		var span: float = maxf(float(int(ship["arrive"]) - int(ship["depart"])), 1.0)
		var t: float = clampf(float(g.steps_done - int(ship["depart"])) / span, 0.0, 1.0)
		draw_dashed_line(from, to, Color(color, 0.5), 1.5, 5.0)
		draw_circle(from.lerp(to, t), 4.5, color)
		draw_arc(from.lerp(to, t), 7.0, 0.0, TAU, 14, Color(color, 0.5), 1.5, true)
	# Nascite, arrivi ed estinzioni.
	for p: Dictionary in _pulses:
		var t: float = float(p["t"])
		var at: Vector2 = _sys_pos(int(p["system"]))
		var color: Color = p["color"]
		for ring: int in 2:
			var tt: float = fposmod(t * 2.0 + ring * 0.5, 1.0)
			draw_arc(at, _side * (0.5 + 1.8 * tt), 0.0, TAU, 28, Color(color, (1.0 - tt) * (1.0 - t)), 3.0, true)


## Un pulsante mossa: icona, nome, costo. Sbiadito se adesso non si può fare; dorato quando aspetta la conferma.
class MoveButton extends Button:
	var id: StringName = &""
	var title: String = ""
	var cost := PackedInt32Array([0, 0, 0, 0])
	var dim: bool = false
	var armed: bool = false
	var hint: bool = false
	var special: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 90)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		clip_text = true

	func _process(_delta: float) -> void:
		if hint and is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		if id == &"":
			return
		var font: Font = get_theme_default_font()
		var w: float = size.x
		var h: float = size.y
		var fade: float = 0.35 if dim else 1.0
		if armed:
			draw_rect(Rect2(2, 2, w - 4, h - 4), Color(BoardView.GOLD, 0.9))
		elif hint:
			var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
			draw_rect(Rect2(1, 1, w - 2, h - 2), Color(BoardView.GOLD, 0.4 + 0.6 * beat), false, 2.5)
		var ink: Color = Color(0.1, 0.08, 0.02) if armed else Color(BoardView.INK, fade)
		var icon_color: Color = ink if armed else Color(BoardView.GOLD if special else BoardView.INK, fade)
		BoardView.draw_icon(self, id, Vector2(w * 0.5, h * 0.28), minf(h * 0.15, 13.0), icon_color)
		draw_string(font, Vector2(0, h * 0.64), "Conferma" if armed else title, HORIZONTAL_ALIGNMENT_CENTER, w, 12, ink)
		var parts: Array[Vector2i] = []
		for r: int in 4:
			if cost[r] > 0:
				parts.append(Vector2i(r, cost[r]))
		if parts.is_empty():
			draw_string(font, Vector2(0, h * 0.87), "gratis", HORIZONTAL_ALIGNMENT_CENTER, w, 11, Color(ink, 0.6 * fade))
			return
		var x: float = w * 0.5 - parts.size() * 13.0
		for part: Vector2i in parts:
			BoardView.draw_res(self, part.x, Vector2(x + 6.0, h * 0.82), 4.5, Color(BoardView.RES_COLORS[part.x], fade) if not armed else ink)
			draw_string(font, Vector2(x + 13.0, h * 0.87), str(part.y), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
			x += 26.0
