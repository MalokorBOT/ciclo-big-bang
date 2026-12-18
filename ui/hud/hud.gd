class_name Hud
extends CanvasLayer
## Interfaccia del sistema solare. Solo lettura dello stato + richieste al mondo tramite segnali.
## Costruita in codice: una colonna in alto (ciclo, AI) e una in basso (pianeta, tempo),
## così funziona uguale in orizzontale (PC) e in verticale (telefono).

## Il giocatore vuole inquadrare un pianeta (-1 = tutto il sistema).
signal focus_requested(planet: int)
## Il giocatore vuole spostare l'orbita del pianeta selezionato (+1 allontana, -1 avvicina).
signal nudge_requested(direction: float)
## Il giocatore vuole ripulire il pianeta selezionato dalla corruzione.
signal purify_requested
signal deflect_requested
signal comet_requested
signal surface_requested
signal region_requested(step: int)
signal reset_requested
## Il giocatore vuole spostarsi su un altro sistema della galassia.
signal travel_requested(system: int)
## Il giocatore ha scelto come la sua specie si presenta a un'altra.
signal approach_chosen(approach: GalaxySim.Approach)
## Il giocatore ha chiuso la schermata iniziale (primo tocco: da qui l'audio può partire sul Web).
signal started

const BIG_BANG_SHADER: Shader = preload("res://shaders/big_bang.gdshader")
const PANEL_WIDTH: float = 540.0

var selected_planet: int = -1

var _cycle_label: Label
var _cycle_bar: ProgressBar
var _score_label: Label
var _purify_button: Button
var _surface_button: Button
var _region_buttons: Array[Button] = []
## Vista della superficie aperta: titolo e testo della regione (vuoti = vista normale).
var _surface_title: String = ""
var _surface_text: String = ""
var _hint_label: Label
var _air_label: Label
var _surface_label: Label
var _raider_label: Label
var _raider_bar: ProgressBar
var _toast: Label
var _toast_time: float = 0.0
var _focus_row: HBoxContainer
var _moon_row: HBoxContainer
var _names := PackedStringArray()
var _parents := PackedInt32Array()
var _planet_panel: PanelContainer
var _planet_title: Label
var _planet_climate: Label
var _window_label: Label
var _window_bar: ProgressBar
var _planet_life: Label
var _origin_label: Label
var _energy_label: Label
var _closer_button: Button
var _farther_button: Button
var _summary_panel: PanelContainer
var _summary_label: Label
var _summary_time: float = 0.0
var _flash: ColorRect
var _big_bang: BigBangView
var _flash_material: ShaderMaterial
var _map: GalaxyMap
var _galaxy_label: Label
var _top_box: VBoxContainer
var _map_button: Button
var _intro: MainMenu
var _speed_before_intro: float = 1.0
var _hazard_label: Label
var _log_label: Label
var _comet_button: Button
var _deflect_button: Button
var _action_row: HBoxContainer
var _speed_before_choice: float = 1.0
var _choice_pending: bool = false
var _star_label: Label
var _rank_label: Label
var _type_label: Label
var _facts_label: Label
var _stats_grid: GridContainer
var _stat_values: Array[Label] = []
var _stat_bars: Array[ProgressBar] = []
var _traits_grid: GridContainer
var _trait_labels: Array[Label] = []
var _trait_bars: Array[ProgressBar] = []
var _window_box: VBoxContainer
var _hazard_panel: PanelContainer
var _details_open: bool = false
var _match_bar: MatchBar
var _board: BoardView
## Il gioco da tavolo sul pianeta: è lo schermo della partita di una persona.
var _table: TableView
## Vero mentre il giocatore guarda il sistema solare invece della plancia.
var _peek: bool = false
var _back_button: Button
var _details_button: Button
var _pip_box: HBoxContainer
var _pips: Array[Panel] = []
var _focus_buttons: Dictionary = {}
## Vero dopo che una persona ha premuto Gioca: solo allora a inizio ciclo si chiede da dove cominciare.
var ask_start: bool = false


func _ready() -> void:
	_map = GalaxyMap.new()
	add_child(_map)
	_map.travel_requested.connect(travel_requested.emit)
	_map.approach_chosen.connect(approach_chosen.emit)
	_map.close_requested.connect(set_map_open.bind(false))
	_map.start_chosen.connect(_on_start_chosen)
	_map.command_requested.connect(_on_map_command)
	_build_flash()
	_big_bang = BigBangView.new()
	add_child(_big_bang)
	_build_top()
	_build_bottom()
	_build_board()
	_build_summary()
	_build_intro()
	# Un CanvasLayer non passa il tema ai figli: lo riceve ogni pannello di primo livello, e da lì scende.
	var look: Theme = UiTheme.make()
	for child: Node in get_children():
		if child is Control:
			(child as Control).theme = look


# ---------------- Costruzione ----------------

func _build_top() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)
	_top_box = box

	_cycle_label = _label(box, 24, true)
	_cycle_label.theme_type_variation = UiTheme.TITLE
	_star_label = _label(box, 15, true)
	_star_label.modulate = Color("c9d3ea")
	_cycle_bar = _bar(box, UiTheme.GOLD)
	_cycle_bar.custom_minimum_size.y = 5.0
	_score_label = _label(box, 17, true)
	_score_label.modulate = Color("9dffc7")
	_galaxy_label = _label(box, 15, true)
	_galaxy_label.modulate = Color("a8d4ff")
	_galaxy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rank_label = _label(box, 15, true)
	_rank_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_raider_label = _label(box, 15, true)
	_raider_label.modulate = Color("d9a3ff")
	_raider_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_raider_bar = _bar(box, Color("a64dff"))
	_raider_label.visible = RaiderAISystem.enabled
	_raider_bar.visible = RaiderAISystem.enabled
	# L'avviso sta in una targhetta sua, così si legge sopra qualunque sfondo.
	_toast = _label(box, 19)
	_toast.add_theme_stylebox_override("normal", UiTheme.box(Color(0.1, 0.08, 0.02, 0.88), 12, UiTheme.GOLD, 14.0, 8.0))
	_toast.modulate = Color("fff2b0")
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false


func _build_bottom() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_bottom", 30)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	_focus_row = HBoxContainer.new()
	_focus_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_focus_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_row.add_theme_constant_override("separation", 6)
	box.add_child(_focus_row)

	_moon_row = HBoxContainer.new()
	_moon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_moon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moon_row.add_theme_constant_override("separation", 8)
	_moon_row.visible = false
	box.add_child(_moon_row)

	_planet_panel = PanelContainer.new()
	_planet_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	_planet_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_planet_panel)
	var pad := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 14)
	_planet_panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	pad.add_child(col)

	# Intestazione: nome grande, tipo di mondo a destra, una riga di numeri sotto.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	_planet_title = _label(head, 23)
	_planet_title.theme_type_variation = UiTheme.TITLE
	_planet_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_planet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_type_label = _label(head, 15)
	_type_label.modulate = UiTheme.GOLD
	_type_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_facts_label = _label(col, 15)
	_facts_label.theme_type_variation = UiTheme.DIM_LABEL
	_facts_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Lo stato del mondo in quattro barre: si legge con un'occhiata.
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.add_theme_constant_override("h_separation", 16)
	_stats_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(_stats_grid)
	var stat_colors: Array[Color] = [Color("ffb072"), Color("4aa8ff"), Color("cfe9ff"), Color("b9c4d6")]
	for k: int in 4:
		_gauge(_stats_grid, ["Temperatura", "Mari", "Ghiacci", "Aria"][k], stat_colors[k], _stat_values, _stat_bars)

	_hint_label = _label(col, 16)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_window_box = VBoxContainer.new()
	_window_box.add_theme_constant_override("separation", 3)
	col.add_child(_window_box)
	var window_row := HBoxContainer.new()
	_window_box.add_child(window_row)
	var window_name: Label = _label(window_row, 14)
	window_name.theme_type_variation = UiTheme.DIM_LABEL
	window_name.text = "Può nascere la vita?"
	window_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_window_label = _label(window_row, 14)
	_window_bar = _bar(_window_box, Color("3ad6b0"))

	_planet_life = _label(col, 17)
	_planet_life.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_planet_life.modulate = Color("b6ffd8")
	_traits_grid = GridContainer.new()
	_traits_grid.columns = 4
	_traits_grid.add_theme_constant_override("h_separation", 10)
	col.add_child(_traits_grid)
	var trait_colors: Array[Color] = [Color("ff8a5c"), Color("ffd166"), Color("ff6b9a"), Color("b88cff")]
	for k: int in 4:
		_gauge(_traits_grid, LifeChemistry.INDICATOR_NAMES[k], trait_colors[k], _trait_labels, _trait_bars, true)

	_hazard_panel = PanelContainer.new()
	_hazard_panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.DANGER, 10, Color(1.0, 0.55, 0.3, 0.6), 10.0, 6.0))
	col.add_child(_hazard_panel)
	_hazard_label = _label(_hazard_panel, 16)
	_hazard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hazard_label.modulate = Color("ffd2b8")

	# Dettagli: i numeri per chi li vuole, chiusi finché non si chiedono.
	_planet_climate = _label(col, 15)
	_planet_climate.theme_type_variation = UiTheme.DIM_LABEL
	_planet_climate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_air_label = _label(col, 15)
	_air_label.theme_type_variation = UiTheme.DIM_LABEL
	_air_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_surface_label = _label(col, 15)
	_surface_label.modulate = Color("9fd8ff")
	_surface_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_origin_label = _label(col, 15)
	_origin_label.modulate = Color("ffd9a0")
	_origin_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label = _label(col, 14)
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.modulate = Color("c8d4ff")
	_log_label.visible = false

	# Prima riga: cosa guardare. Seconda riga: gli interventi (quanti ne restano lo dicono i pallini).
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	_region_buttons.append(_button(row, "< Regione", func() -> void: region_requested.emit(-1)))
	_region_buttons.append(_button(row, "Regione >", func() -> void: region_requested.emit(1)))
	for b: Button in _region_buttons:
		b.visible = false
	_surface_button = _button(row, "Superficie", func() -> void: surface_requested.emit())
	_details_button = _button(row, "Dettagli", func() -> void:
		_details_open = not _details_open
		_details_button.text = "Meno" if _details_open else "Dettagli"
		refresh())
	_button(row, "Registro", func() -> void:
		_log_label.visible = not _log_label.visible
		refresh())
	_pip_box = HBoxContainer.new()
	_pip_box.alignment = BoxContainer.ALIGNMENT_END
	_pip_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pip_box.add_theme_constant_override("separation", 5)
	row.add_child(_pip_box)
	_energy_label = _label(_pip_box, 14)
	_energy_label.theme_type_variation = UiTheme.DIM_LABEL
	_energy_label.text = "Interventi"
	for k: int in int(SolarSystemSim.GARDENER_ENERGY_MAX):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(13, 13)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pip_box.add_child(pip)
		_pips.append(pip)

	_action_row = HBoxContainer.new()
	_action_row.add_theme_constant_override("separation", 6)
	col.add_child(_action_row)
	_closer_button = _button(_action_row, "Avvicina", func() -> void: nudge_requested.emit(-1.0))
	_farther_button = _button(_action_row, "Allontana", func() -> void: nudge_requested.emit(1.0))
	_purify_button = _button(_action_row, "Proteggi", func() -> void: purify_requested.emit())
	_deflect_button = _button(_action_row, "Devia", func() -> void: deflect_requested.emit())
	_comet_button = _button(_action_row, "Cometa", func() -> void: comet_requested.emit())
	for b: Button in [_closer_button, _farther_button, _purify_button, _deflect_button, _comet_button]:
		b.theme_type_variation = UiTheme.ACTION_BUTTON
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 15)
	_planet_panel.visible = false

	box.add_child(_map.info_panel)
	_match_bar = MatchBar.new()
	box.add_child(_match_bar)
	_match_bar.route_pick_requested.connect(func() -> void:
		if not _map.visible:
			set_map_open(true))


## La plancia: è lo schermo della partita quando gioca una persona. Il sistema solare resta dietro ("Sistema").
func _build_board() -> void:
	_board = BoardView.new()
	_board.visible = false
	add_child(_board)
	_board.start_chosen.connect(_on_start_chosen)
	_board.menu_requested.connect(open_intro)
	_board.tutorial_finished.connect(_on_tutorial_finished)
	_board.peek_requested.connect(func() -> void:
		_peek = true
		set_map_open(false))
	_table = TableView.new()
	_table.visible = false
	add_child(_table)
	_table.menu_requested.connect(open_intro)
	_back_button = Button.new()
	_back_button.text = "Torna alla plancia"
	_back_button.theme_type_variation = UiTheme.SELECTED_BUTTON
	_back_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_back_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_back_button.offset_top = 10.0
	_back_button.offset_right = -10.0
	_back_button.visible = false
	_back_button.pressed.connect(func() -> void: _peek = false)
	add_child(_back_button)


## Vero quando la partita la gioca una persona: allora lo schermo è la plancia.
func board_mode() -> bool:
	return not Cosmos.autoplay and not Cosmos.is_universal() and Cosmos.card_match != null


func _build_summary() -> void:
	_summary_panel = PanelContainer.new()
	_summary_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_summary_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_summary_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_summary_panel.custom_minimum_size = Vector2(PANEL_WIDTH - 40.0, 0)
	_summary_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_summary_panel)
	var pad := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	_summary_panel.add_child(pad)
	_summary_label = _label(pad, 18)
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_panel.visible = false


func _build_flash() -> void:
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = BIG_BANG_SHADER
	_flash_material.set_shader_parameter("progress", 1.0)
	_flash.material = _flash_material
	add_child(_flash)


func _label(parent: Node, font_size: int, outlined: bool = false) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	if outlined:
		# Scritte libere sopra la scena 3D: serve il contorno per leggerle.
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _bar(parent: Node, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 7)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("fill", UiTheme.box(color, 4))
	parent.add_child(bar)
	return bar


## Una voce con nome, valore e barra. In versione stretta (indicatori) le scritte sono più piccole.
func _gauge(parent: Node, caption: String, color: Color, values: Array[Label], bars: Array[ProgressBar], narrow: bool = false) -> void:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 3)
	parent.add_child(cell)
	var line := HBoxContainer.new()
	cell.add_child(line)
	var name_label: Label = _label(line, 13 if narrow else 14)
	name_label.theme_type_variation = UiTheme.DIM_LABEL
	name_label.text = caption
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if narrow:
		name_label.clip_text = true
	var value: Label = _label(line, 13 if narrow else 15)
	values.append(value)
	bars.append(_bar(cell, color))


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 46)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


# ---------------- Aggiornamento ----------------

## Ricrea i pulsanti di inquadratura per i pianeti del ciclo corrente.
func set_planets(names: PackedStringArray, parents: PackedInt32Array = PackedInt32Array()) -> void:
	_names = names
	_parents = parents
	if _parents.size() != names.size():
		_parents.resize(names.size())
		_parents.fill(-1)
	for child: Node in _focus_row.get_children():
		child.queue_free()
	_focus_buttons.clear()
	_map_button = _button(_focus_row, "Galassia", func() -> void: set_map_open(true))
	_button(_focus_row, "Sistema", func() -> void: focus_requested.emit(-1))
	# Con tanti pianeti i pulsanti mostrano solo il numero romano (l'ultima parola del nome). Le lune hanno una riga loro.
	for i: int in names.size():
		if _parents[i] >= 0:
			continue
		var short: String = names[i].get_slice(" ", names[i].get_slice_count(" ") - 1) if names.size() > 2 else names[i]
		var b: Button = _button(_focus_row, short, focus_requested.emit.bind(i))
		b.custom_minimum_size.x = 42.0
		_focus_buttons[i] = b
	_button(_focus_row, "Menu", open_intro)
	_build_moon_row()
	_mark_focus()


## Riga delle lune del pianeta scelto (o del pianeta attorno a cui gira la luna scelta).
func _build_moon_row() -> void:
	for child: Node in _moon_row.get_children():
		child.queue_free()
	var root: int = selected_planet
	if root >= 0 and root < _parents.size() and _parents[root] >= 0:
		root = _parents[root]
	var count: int = 0
	if root >= 0 and root < _names.size():
		for i: int in _names.size():
			if _parents[i] != root:
				continue
			if count == 0:
				_button(_moon_row, _names[root].get_slice(" ", _names[root].get_slice_count(" ") - 1), focus_requested.emit.bind(root))
			count += 1
			_button(_moon_row, "Luna %s" % _names[i].right(1), focus_requested.emit.bind(i))
	_moon_row.visible = count > 0 and not _map.visible


## Apre o chiude la mappa galattica (al posto del pannello del pianeta).
func set_map_open(open: bool) -> void:
	if open:
		_map.selected = Cosmos.view_index
		_map.open()
	else:
		_map.close()
	_focus_row.visible = not open
	_planet_panel.visible = not open and selected_planet >= 0


## Un ordine dato dalla mappa alla propria stirpe: lo esegue la galassia, qui si dice com'è andata.
func _on_map_command(cmd: Dictionary) -> void:
	var why: String = Cosmos.command(cmd)
	if why != "":
		toast(why, 4.0)
	elif cmd["verb"] == "ship":
		toast("Nave partita verso %s." % Cosmos.galaxy.systems[cmd["to"]].display_name, 4.0)
	elif cmd["verb"] == "doctrine":
		toast("Nuova direttiva: %s." % GalaxySim.DOCTRINE_NAMES[cmd["value"]].to_lower(), 4.0)


func map_flash(from_system: int, to_system: int, color: Color) -> void:
	_map.flash(from_system, to_system, color)


## Vista della superficie: il pannello mostra la regione e il suo ecosistema al posto dei dati del pianeta.
func set_surface_info(title: String, text: String) -> void:
	var changed: bool = (title != "") != (_surface_title != "")
	_surface_title = title
	_surface_text = text
	var on: bool = title != ""
	if changed:
		for b: Button in _region_buttons:
			b.visible = on
		for node: Control in [_type_label, _facts_label, _stats_grid, _hint_label, _window_box, _planet_life,
				_closer_button, _farther_button, _pip_box, _details_button, _focus_row, _moon_row]:
			node.visible = not on
		if not on:
			_build_moon_row()
			refresh()
	if on:
		for node: Control in [_traits_grid, _hazard_panel, _planet_climate, _air_label, _origin_label]:
			node.visible = false
		_surface_label.visible = true
		_planet_title.text = title
		_surface_label.text = text


## Dice al pulsante se la camera è già scesa sulla superficie.
func set_surface_view(low: bool) -> void:
	var text: String = "Risali" if low else "Superficie"
	if _surface_button.text != text:
		_surface_button.text = text


## Il pulsante del corpo inquadrato resta acceso.
func _mark_focus() -> void:
	for index: int in _focus_buttons:
		var b: Button = _focus_buttons[index]
		if is_instance_valid(b):
			b.theme_type_variation = UiTheme.SELECTED_BUTTON if index == selected_planet else &""


func select(planet: int) -> void:
	selected_planet = planet
	_mark_focus()
	_build_moon_row()
	_planet_panel.visible = planet >= 0 and not _map.visible


func refresh() -> void:
	var sim: SolarSystemSim = Cosmos.sim
	var g: GalaxySim = Cosmos.galaxy
	var here: StarSystemState = Cosmos.current_system()
	_cycle_label.text = "%s · ciclo %d" % [here.display_name, Cosmos.cycle_index + 1]
	_star_label.text = "%s · %s · luce %s × Sole" % [StarCatalog.kind_name(here.star_kind), SolarSystemSim.PHASE_NAMES[sim.phase],
		("%.2f" if sim.luminosity >= 0.1 else "%.3f") % sim.luminosity]
	_cycle_bar.value = g.progress()
	_score_label.text = "Eredità del ciclo: %d · record: %d" % [roundi(Cosmos.cycle_score()), int(Cosmos.legacy.get("best_score", 0))]
	if Cosmos.card_match != null:
		# Nella partita conta una cosa sola: la vita lasciata dalla tua stirpe, misurata come per i rivali.
		_score_label.text = "Vita lasciata dalla tua stirpe: %s" % _thousands(roundi(Cosmos.card_match.score_of(0)))
	# Nella partita in alto resta solo quello che serve: dove sei, quanta vita hai lasciato, la classifica.
	_star_label.visible = Cosmos.card_match == null
	_galaxy_label.visible = Cosmos.card_match == null
	var state: String = "libero di viaggiare"
	if Cosmos.is_universal():
		state = "universo condiviso, solo osservazione"
	elif g.bound:
		state = "vincolato a %s finché la specie vive" % g.systems[g.bound_system].display_name
	_galaxy_label.text = "Galassia: sistemi vivi %d su %d · %s" % [g.living_systems(), g.systems.size(), state]
	if here.hybrid_of >= 0:
		_galaxy_label.text += " · qui c'è un ibrido dei %s" % g.species[here.hybrid_of].display_name
	if here.infiltrated:
		_galaxy_label.text += " · ibrido del Razziatore presente"
	var memory: RaiderMemory = sim.raider.memory
	# Il Razziatore pensa a due scale: le placche di questo sistema e la galassia.
	var local: bool = sim.raider.last_excess > 0.0 and sim.phase != SolarSystemSim.Phase.ENDED
	_raider_label.text = "Razziatore (cicli ricordati: %d) · %s" % [
		memory.cycles_seen, sim.raider.last_thought if local else g.raider_thought]
	_raider_bar.value = clampf(maxf(sim.raider.last_excess if local else 0.0, g.raider_excess), 0.0, 1.0)
	# Classifica dei giardinieri: chi sta lasciando più vita.
	var rows: Array[Dictionary] = Cosmos.ranking()
	_rank_label.visible = not rows.is_empty()
	var places: PackedStringArray = []
	for k: int in rows.size():
		places.append("%d° %s %s" % [k + 1, rows[k]["name"], _thousands(roundi(rows[k]["score"]))])
	_rank_label.text = ("Classifica: " if Cosmos.card_match != null else "Stirpi: ") + " · ".join(places)
	if not rows.is_empty():
		_rank_label.modulate = Color("ffe9a8") if rows[0]["id"] == 0 else Color("d6dcf0")
	var ship_ready: bool = not g.gardeners.is_empty() and not g.ship_targets(0).is_empty()
	if g.pending_contact.x >= 0 and not _map.visible:
		_map_button.modulate = Color("fff2b0")
		_map_button.text = "Galassia (!)"
	elif ship_ready and Cosmos.card_match == null and not _map.visible and is_instance_valid(_map_button):
		_map_button.modulate = Color("9dffd9")
		_map_button.text = "Galassia · nave pronta"
	elif is_instance_valid(_map_button):
		_map_button.modulate = Color.WHITE
		_map_button.text = "Galassia"
	if selected_planet < 0 or selected_planet >= sim.planets.size():
		return
	var p: PlanetState = sim.planets[selected_planet]
	var d: PlanetData = p.data
	if _surface_title != "":
		_planet_title.text = _surface_title
		_surface_label.text = _surface_text
		return
	if d.parent >= 0 and d.parent < sim.planets.size():
		_facts_label.text = "Luna di %s, a %s km" % [sim.planets[d.parent].data.display_name, _thousands(roundi(d.moon_distance_km))]
	else:
		_facts_label.text = "A %s UA dalla stella · orbita %s%s" % [_au_text(p.semi_major_axis_au),
			"quasi tonda" if p.eccentricity < 0.08 else ("allungata" if p.eccentricity < 0.3 else "molto allungata"), " · anelli" if d.rings else ""]
	_planet_title.text = d.display_name
	_type_label.text = SurfaceSystem.world_type(p)
	_facts_label.text += " · %s Terre · gravità %s g" % [_short(d.mass_earth), _short(Astro.gravity(d.mass_earth, d.radius_earth))]
	# Le quattro barre: temperatura (da 50 a 600 K), mari, ghiacci, aria.
	var celsius: int = roundi(p.mean_temperature_k - 273.15)
	_stat_values[0].text = "%d °C" % celsius
	_stat_bars[0].value = clampf((p.mean_temperature_k - 50.0) / 550.0, 0.02, 1.0)
	var heat: float = clampf((p.mean_temperature_k - 200.0) / 250.0, 0.0, 1.0)
	(_stat_bars[0].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color("6fb7ff").lerp(Color("ff7a4a"), heat)
	_stat_values[1].text = "—" if d.is_giant() else "%d%%" % roundi(p.ocean * 100.0)
	_stat_bars[1].value = 0.0 if d.is_giant() else p.ocean
	_stat_values[2].text = "—" if d.is_giant() else "%d%%" % roundi(p.ice_cover * 100.0)
	_stat_bars[2].value = 0.0 if d.is_giant() else p.ice_cover
	_stat_values[3].text = "solo gas" if d.is_giant() else _air_name(p.atmosphere)
	_stat_bars[3].value = 1.0 if d.is_giant() else clampf(p.atmosphere, 0.0, 1.0)
	var body: String = ("Massa %s Terre · raggio %s · gravità %s g" % [_short(d.mass_earth), _short(d.radius_earth), _short(Astro.gravity(d.mass_earth, d.radius_earth))])
	if d.is_giant():
		_surface_label.text = "Nessuna superficie solida: nubi di %s, tempeste e fulmini." % _gas_text(d)
		_planet_climate.text = "%s · alle nubi %d K" % [body, roundi(p.mean_temperature_k)]
		_air_label.text = "Più giù la pressione sale e fa più caldo: c'è uno strato tiepido."
	var parts: PackedStringArray = []
	if d.is_giant():
		pass
	elif p.water < 0.03:
		parts.append("Acqua: quasi nessuna")
	else:
		parts.append("Acqua: mari %d%% · ghiacci %d%%" % [roundi(p.ocean * 100.0), roundi(p.ice_cover * 100.0)])
		parts.append("piogge %s" % _rain_name(p.rain))
	var lava: int = roundi(p.lava_cover() * 100.0)
	if not d.is_giant():
		parts.append("lava %d%%" % lava if lava > 0 else "niente lava")
		if p.subsurface > 0.3:
			parts.append("oceano sotto il ghiaccio")
		if p.tidal_flux > 0.05:
			parts.append("scaldato dalle maree")
		_surface_label.text = " · ".join(parts)
		_planet_climate.text = "%s · %d K · regioni integre %d/20" % [body, roundi(p.mean_temperature_k), p.attached_plates()]
		var gases: String = _gas_text(d)
		_air_label.text = "Atmosfera: %s%s · effetto serra +%d K" % [
			_air_name(p.atmosphere), " di %s" % gases if gases != "" and p.atmosphere >= 0.006 else "", roundi(p.greenhouse_now_k())]
	_hint_label.text = _climate_hint(sim, selected_planet)
	# Con la vita presente la riga verde dice già dove cresce: niente doppione.
	_hint_label.visible = not (p.life_alive and _hint_label.text.begins_with("La vita cresce"))
	var open: bool = p.window_strength > AbiogenesisSystem.WINDOW_THRESHOLD
	_window_label.text = "sì, ora" if open else ("quasi" if p.window_strength > 0.25 else "no")
	_window_label.modulate = Color("7dffd9") if open else Color(1, 1, 1, 0.75)
	_window_box.visible = not p.life_alive
	_window_bar.value = p.window_strength
	if p.life_alive:
		_planet_life.text = "Vita %s · %d regioni su 20" % [LifeChemistry.describe(p.dominant_genome()), p.colonized_plates()]
	elif p.life_ever_born:
		_planet_life.text = "La vita qui si è estinta."
	_planet_life.visible = p.life_alive or p.life_ever_born
	_traits_grid.visible = p.life_alive
	if p.life_alive:
		var marks: PackedFloat32Array = LifeChemistry.indicators(p.dominant_genome())
		for k: int in mini(marks.size(), _trait_bars.size()):
			_trait_labels[k].text = "%d%%" % roundi(marks[k] * 100.0)
			_trait_bars[k].value = marks[k]
	var danger: Dictionary = sim.next_hazard(selected_planet)
	_hazard_panel.visible = not danger.is_empty() or p.field_weak_steps > 0
	if not danger.is_empty():
		_hazard_label.text = "Pericolo: %s, tra %s." % [HazardSystem.describe_inline(sim, danger),
			SimClock.format_years(maxi((danger["at"] as int) - sim.steps_done, 0) * SimClock.STEP_YEARS)]
	elif p.field_weak_steps > 0:
		_hazard_label.text = "Campo magnetico spento: il vento della stella porta via l'aria."
	if _log_label.visible:
		var lines: PackedStringArray = []
		for k: int in range(maxi(sim.log.size() - 4, 0), sim.log.size()):
			lines.append("%s: %s" % [SimClock.format_years((sim.log[k]["step"] as int) * SimClock.STEP_YEARS), sim.log[k]["text"]])
		_log_label.text = "\n".join(lines) if not lines.is_empty() else "Registro: ancora niente da ricordare."
	_origin_label.text = _origin_text(p)
	_origin_label.visible = _details_open and _origin_label.text != ""
	for node: Control in [_planet_climate, _air_label, _surface_label]:
		node.visible = _details_open
	# Nella partita si agisce con le carte: i pulsanti d'intervento restano solo fuori dalla partita.
	_action_row.visible = Cosmos.card_match == null
	_pip_box.visible = Cosmos.card_match == null and _surface_title == ""
	var charges: int = floori(sim.gardener_energy)
	for k: int in _pips.size():
		_pips[k].add_theme_stylebox_override("panel", UiTheme.box(UiTheme.GOLD if k < charges else Color(1, 1, 1, 0.14), 7))
	_closer_button.disabled = charges < 1
	_farther_button.disabled = charges < 1
	var dirty: bool = sim.max_corruption(selected_planet) >= 0.05
	# Niente da proteggere su un pianeta senza vita e senza corruzione: evita interventi sprecati.
	_purify_button.disabled = (charges < 1 or (not dirty and not p.life_alive)
		or (not dirty and p.shield_steps > SolarSystemSim.SHIELD_STEPS / 2))
	_purify_button.modulate = Color("e0b0ff") if dirty else Color.WHITE
	_comet_button.disabled = charges < 1 or d.is_giant() or p.water >= 1.0
	var incoming: bool = false
	for event: Dictionary in sim.hazards:
		incoming = incoming or ((event["kind"] as int) == HazardSystem.Kind.IMPACT and not event["averted"])
	_deflect_button.disabled = charges < 1 or not incoming
	_deflect_button.modulate = Color("ffb38a") if incoming else Color.WHITE


## I gas principali dell'atmosfera, a parole.
func _gas_text(d: PlanetData) -> String:
	var total: float = 0.0
	for g: float in d.gases:
		total += g
	if total <= 0.0:
		return ""
	var order: Array[int] = [0, 1, 2, 3, 4]
	order.sort_custom(func(a: int, b: int) -> bool: return d.gases[a] > d.gases[b])
	var names: PackedStringArray = []
	for i: int in order:
		if d.gases[i] / total > 0.08 and names.size() < 2:
			names.append(Astro.GAS_NAMES[i])
	return " e ".join(names)


func _short(value: float) -> String:
	return (("%.2f" if value < 10.0 else "%.0f") % value).replace(".", ",")


func _au_text(au: float) -> String:
	return (("%.3f" if au < 0.1 else "%.2f") % au).replace(".", ",")


func _thousands(value: int) -> String:
	var text: String = str(value)
	var out: String = ""
	for i: int in text.length():
		if i > 0 and (text.length() - i) % 3 == 0:
			out += "."
		out += text[i]
	return out


func _rain_name(rain: float) -> String:
	if rain < 0.05:
		return "assenti"
	if rain < 0.35:
		return "rare"
	if rain < 0.7:
		return "regolari"
	return "torrenziali"


func _air_name(atmosphere: float) -> String:
	if atmosphere < 0.08:
		return "quasi assente"
	if atmosphere < 0.35:
		return "sottile"
	if atmosphere < 0.65:
		return "media"
	return "densa"


## Come è nata la vita su questo pianeta, e se le colonie si stanno unendo in una mente sola.
func _origin_text(p: PlanetState) -> String:
	if p.origin.is_empty():
		return ""
	var g: Genome = p.origin["genome"]
	var when: String = TimeControls.format_years(p.origin["years"])
	var text: String
	if p.origin["arrived"]:
		text = "Origine: arrivata da un'altra stella dopo %s; qui vive %s." % [when, LifeChemistry.MEDIUM_PLACES[LifeChemistry.medium_of(g)]]
	else:
		text = "Origine: nata per caso dopo %s %s, dall'energia di %s. Corpo di %s." % [
			when, LifeChemistry.MEDIUM_PLACES[LifeChemistry.medium_of(g)],
			LifeChemistry.ENERGY_NAMES[LifeChemistry.energy_of(g)], LifeChemistry.MATERIAL_NAMES[LifeChemistry.material_of(g)]]
	if p.collective:
		text += "\nMente collettiva: %d regioni pensano come un solo essere." % p.mind_links
	elif p.mind_links >= 2:
		text += "\nRete: %d regioni collegate (a %d diventa una mente sola)." % [p.mind_links, GenomeSystem.MIND_THRESHOLD]
	return text


## Una riga che dice al giocatore cosa serve al pianeta adesso.
func _climate_hint(sim: SolarSystemSim, planet: int) -> String:
	var p: PlanetState = sim.planets[planet]
	if p.data.is_giant():
		if p.life_alive:
			return "La vita galleggia tra le nubi, nello strato tiepido."
		if p.window_strength > AbiogenesisSystem.WINDOW_THRESHOLD:
			return "Tra le nubi la vita può nascere: ora è questione di caso."
		return "Niente suolo e niente mari: qui può nascere solo vita che galleggia nell'aria."
	if p.attached_plates() == 0:
		return "Pianeta distrutto."
	if p.subsurface > 0.3 and not p.life_alive and p.mean_temperature_k < 250.0:
		return "Gelo in superficie, ma sotto il ghiaccio c'è un oceano liquido: lì la vita può nascere."
	if sim.max_corruption(planet) >= 0.25:
		return "Il Razziatore lo sta corrodendo: Proteggi."
	if p.lava_cover() > 0.4:
		return "Superficie fusa: la vita qui non regge finché la lava non si raffredda."
	if p.shield_steps > 0:
		return "Protetto dal Razziatore ancora per %s." % TimeControls.format_years(p.shield_steps * SimClock.STEP_YEARS)
	var place: String = LifeChemistry.MEDIUM_PLACES[p.window_medium]
	if p.life_alive:
		return "La vita cresce %s." % LifeChemistry.MEDIUM_PLACES[LifeChemistry.medium_of(p.dominant_genome())]
	if p.window_strength > AbiogenesisSystem.WINDOW_THRESHOLD:
		return "Qui la vita può nascere %s: ora è questione di caso." % place
	if p.window_strength > 0.25:
		return "Quasi: %s le condizioni ci sono a metà. Prova a spostare l'orbita." % place
	var diff: float = p.mean_temperature_k - AbiogenesisSystem.IDEAL_TEMPERATURE_K
	if diff < -10.0:
		if diff < -45.0:
			return "Mondo gelido (%d K sotto l'ideale): niente acqua liquida. Qui può nascere solo vita diversa dalla nostra." % roundi(-diff)
		return "Troppo freddo per la vita ad acqua (%d K sotto l'ideale): avvicina l'orbita." % roundi(-diff)
	if diff > 10.0:
		if diff > 45.0:
			return "Mondo rovente (%d K sopra l'ideale): niente acqua liquida. Qui può nascere solo vita diversa dalla nostra." % roundi(diff)
		return "Troppo caldo per la vita ad acqua (%d K sopra l'ideale): allontana l'orbita." % roundi(diff)
	if not p.life_alive and p.atmosphere < SurfaceSystem.MIN_ATMOSPHERE:
		return "Temperatura giusta ma senz'aria: l'acqua non resta liquida. Aspetta i vulcani."
	if not p.life_alive and p.ocean < 0.05:
		return "Temperatura giusta ma quasi senz'acqua: la vita qui è molto improbabile."
	if not p.life_alive:
		return "Clima giusto e acqua liquida: la vita può nascere, ma è questione di caso."
	return "Clima giusto: la vita cresce. La stella intanto si scalda."


func toast(text: String, seconds: float = 3.5) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_time = seconds


func play_big_bang() -> void:
	# L'esplosione simulata: i frammenti che diventano le stelle di questa galassia.
	var g: GalaxySim = Cosmos.galaxy
	if g != null and g.birth != null and not _intro.visible:
		var kinds := PackedInt32Array()
		for s: StarSystemState in g.systems:
			kinds.append(s.star_kind)
		_big_bang.play(g.birth, kinds)
	var tween: Tween = create_tween()
	tween.tween_method(func(v: float) -> void: _flash_material.set_shader_parameter("progress", v), 0.0, 1.0, 1.8)


func show_summary(summary: Dictionary, before: Dictionary, after: Dictionary) -> void:
	var lines: PackedStringArray = [
		"Fine del ciclo %d · eredità %d" % [int(summary.get("cycle", 0)) + 1, int(summary.get("score", 0))],
		"Specie nate: %d · sistemi vivi al massimo: %d" % [summary.get("species_born", 0), summary.get("peak_living", 0)],
		"Regione più grande: %d sistemi · rotte di scambio: %d" % [summary.get("peak_region", 0), summary.get("trades", 0)],
		"Guerre: %d · conquiste: %d · ibridi: %d" % [summary.get("wars", 0), summary.get("conquests", 0), summary.get("hybrids", 0)],
	]
	var rows: Array = summary.get("ranking", [])
	if not rows.is_empty():
		lines.append("")
		lines.append("Hai vinto il ciclo." if rows[0]["id"] == 0 and rows[0]["score"] > 0.0 else "Ha vinto %s." % rows[0]["name"])
		for k: int in rows.size():
			lines.append("  %d° %s · %s%s" % [k + 1, rows[k]["name"], _thousands(roundi(rows[k]["score"])),
				(" · i %s" % rows[k]["species"]) if rows[k]["species"] != "" else ""])
	var played: Dictionary = summary.get("match", {})
	if not played.is_empty():
		lines.append("")
		var pruned: int = played.get("pruned", -1)
		if pruned >= 0:
			lines.append("L'IA ha potato %s." % ("i tuoi mondi" if pruned == 0 else "i mondi di %s" % Cosmos.RIVALS[pruned - 1][0]))
		else:
			lines.append("L'IA non ha potato nessuno (picco: %s)." % MatchSim.ALERT_NAMES[played.get("peak_alert", 0)].to_lower())
		var mine: Array = Cosmos.legacy.get("match", [])
		if not mine.is_empty():
			var names: PackedStringArray = []
			for id: Variant in mine[0]["imprints"] as Array:
				names.append(CardCatalog.imprint_title(StringName(str(id))))
			for id: Variant in mine[0]["scars"] as Array:
				names.append(CardCatalog.card(StringName(str(id))).title)
			lines.append("Ti porti nel prossimo ciclo: %s." % ", ".join(names))
	if RaiderAISystem.enabled:
		lines.append_array(PackedStringArray([
		"",
		"Il Razziatore ricorda (prima > dopo):",
		"  sistemi vivi tollerati %.1f > %.1f" % [before.get("tolerance_systems", 0.0), after.get("tolerance_systems", 0.0)],
		"  regione tollerata %.1f > %.1f" % [before.get("tolerance_region", 0.0), after.get("tolerance_region", 0.0)],
		"  biomassa tollerata %.2f > %.2f" % [before.get("tolerance_biomass", 0.0), after.get("tolerance_biomass", 0.0)],
		"  aggressività %.2f > %.2f" % [before.get("aggression", 0.0), after.get("aggression", 0.0)],
		"  conoscenza degli ibridi %.1f > %.1f" % [before.get("hybrid_knowledge", 0.0), after.get("hybrid_knowledge", 0.0)],
		]))
	if RaiderAISystem.enabled and float(before.get("hybrid_knowledge", 0.0)) < 1.0 and float(after.get("hybrid_knowledge", 0.0)) >= 1.0:
		lines.append("Dal prossimo ciclo creerà ibridi di studio.")
	_summary_label.text = "\n".join(lines)
	_summary_panel.visible = true
	_summary_time = 12.0


# ---------------- Schermata iniziale ----------------

func _build_intro() -> void:
	# Il menu principale copre tutto lo schermo e ferma i tocchi. Chiede, Hud esegue.
	_intro = MainMenu.new()
	add_child(_intro)
	# La prima partita è sempre guidata; poi il tutorial si rifà dal suo pulsante.
	_intro.play_requested.connect(func() -> void: _start_match(not _tutorial_done()))
	_intro.tutorial_requested.connect(func() -> void: _start_match(true))
	_intro.resume_requested.connect(close_intro)
	_intro.watch_requested.connect(func() -> void:
		_table.visible = false
		if not Cosmos.is_universal():
			Sim.set_mode(SimClock.Mode.UNIVERSAL)
		close_intro())
	_intro.reset_requested.connect(func() -> void:
		reset_requested.emit()
		toast("Eredità e memoria azzerate.", 4.0))
	open_intro()


func _start_match(_guided: bool) -> void:
	if Cosmos.is_universal():
		Sim.set_mode(SimClock.Mode.LOCAL)
	elif not Cosmos.autoplay:
		# C'era già una partita: se ne comincia una nuova, da un nuovo Big Bang.
		Cosmos.restart_cycle()
	Cosmos.tutorial = false
	# La partita è il gioco da tavolo sul pianeta; l'universo dietro resta fermo.
	_table.start(randi())
	_table.visible = true
	close_intro()


func _tutorial_done() -> bool:
	var file := ConfigFile.new()
	return file.load(MainMenu.OPTIONS_PATH) == OK and bool(file.get_value("gioco", "tutorial_fatto", false))


func _on_tutorial_finished() -> void:
	Cosmos.tutorial = false
	var file := ConfigFile.new()
	file.load(MainMenu.OPTIONS_PATH)
	file.set_value("gioco", "tutorial_fatto", true)
	file.save(MainMenu.OPTIONS_PATH)


func open_intro() -> void:
	if _intro.visible and Sim.clock.speed == 0.0:
		return
	_speed_before_intro = maxf(Sim.clock.speed, 1.0)
	_intro.table_running = _table.visible and _table.game != null and _table.game.phase != TableGame.Phase.OVER
	_intro.show_home()
	_intro.visible = true
	if not Cosmos.is_universal():
		Sim.set_speed(0.0)


## A inizio ciclo il giocatore sceglie dalla mappa da quale sistema guardare l'universo. Il tempo aspetta.
func begin_start_choice() -> void:
	if not ask_start or Cosmos.is_universal() or Cosmos.galaxy == null or _map.choosing_start or _choice_pending or _board.picking_start:
		return
	_speed_before_choice = maxf(Sim.clock.speed, 1.0)
	Sim.set_speed(0.0)
	# La mappa si apre quando il Big Bang ha finito di mostrarsi (vedi _process).
	_choice_pending = true


func _on_start_chosen(system: int) -> void:
	_map.choosing_start = false
	Sim.set_speed(_speed_before_choice)
	if system != Cosmos.view_index:
		travel_requested.emit(system)
	set_map_open(false)


func close_intro() -> void:
	if not _intro.visible:
		return
	_intro.visible = false
	if not Cosmos.is_universal():
		Sim.set_speed(_speed_before_intro)
	started.emit()
	if Cosmos.galaxy != null and Cosmos.galaxy.steps_done < 600 and not _table.visible:
		play_big_bang()


func _process(delta: float) -> void:
	var playing: bool = board_mode()
	var at_table: bool = _table.visible and not _intro.visible
	if at_table and Sim.clock.speed != 0.0 and not Cosmos.is_universal():
		Sim.set_speed(0.0)
	if not playing:
		_peek = false
	_board.visible = playing and not _peek and not _intro.visible and not _big_bang.is_playing()
	# Quando gioca una persona il vecchio pannello si vede solo se guarda il sistema solare (non durante il Big Bang).
	_top_box.get_parent().visible = (not playing or _peek) and not _table.visible
	_match_bar.get_parent().get_parent().visible = (not playing or _peek) and not _table.visible
	_match_bar.visible = not playing
	_back_button.visible = playing and _peek and not _intro.visible
	get_viewport().disable_3d = _board.visible or _table.visible
	_match_bar.locked = _intro.visible or _choice_pending or _map.choosing_start or _board.picking_start or _big_bang.is_playing()
	_match_bar.route_pick = _map.selected if _map.visible else -1
	_map.picking_route = _match_bar.is_picking_route()
	if _choice_pending and not _big_bang.is_playing() and not _intro.visible:
		_choice_pending = false
		if board_mode():
			_board.begin_start_pick(Cosmos.view_index)
		else:
			_map.choosing_start = true
			set_map_open(true)
	if _map.visible:
		_map.inset_top = _top_box.get_global_rect().end.y
		_map.inset_bottom = _map.size.y - _map.info_panel.get_global_rect().position.y
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.visible = false
	if _summary_time > 0.0:
		_summary_time -= delta
		if _summary_time <= 0.0:
			_summary_panel.visible = false
