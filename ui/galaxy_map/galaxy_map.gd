class_name GalaxyMap
extends Control
## Mappa galattica: i sistemi con vita sono puntini colorati; quando una specie impara a
## viaggiare i puntini diventano regioni. Linee verdi = rotte di scambio, rosse = guerre.
## Solo lettura della galassia; le richieste escono come segnali.

signal travel_requested(system: int)
signal close_requested
## Il giocatore ha scelto da dove cominciare il ciclo.
signal start_chosen(system: int)
signal approach_chosen(approach: GalaxySim.Approach)
## Il giocatore dà un ordine alla sua stirpe (nave, direttiva): lo esegue Cosmos.command.
signal command_requested(cmd: Dictionary)

const BACKGROUND := Color(0.015, 0.015, 0.05, 0.97)
const TRADE_COLOR := Color(0.3, 0.95, 0.75)
const WAR_COLOR := Color(1.0, 0.25, 0.2)
const RAIDER_COLOR := Color(0.75, 0.3, 1.0)
const TAP_RADIUS: float = 44.0

var selected: int = -1
## Nebulosa, ammasso o buco nero centrale scelto (indice in GalaxyFeatures.objects); -1 = è scelto un sistema.
var selected_feature: int = -1
## A inizio ciclo la mappa serve a scegliere il sistema di partenza.
var choosing_start: bool = false
const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 5.0
var _zoom: float = 1.0
## Punto della galassia al centro dello schermo.
var _pan: Vector2 = Vector2.ZERO
var _touches: Dictionary[int, Vector2] = {}
var _pinch_span: float = 0.0
var _pinch_zoom: float = 1.0
var _drag_travel: float = 0.0
var _mouse_down: bool = false
var _close_button: Button
## Pannello da mettere sopra la barra del tempo: lo posiziona l'HUD.
var info_panel: PanelContainer
## Spazio occupato in alto e in basso dal resto dell'HUD: la mappa si disegna in mezzo.
var inset_top: float = 160.0
var inset_bottom: float = 320.0

var _title: Label
var _details: Label
var _raider: Label
var _travel_button: Button
var _contact_label: Label
var _contact_row: HBoxContainer
var _lineage_label: Label
var _doctrine_row: HBoxContainer
var _doctrine_buttons: Array[Button] = []
var _ship_button: Button
## Lampi brevi sulla mappa: {from, to, color, left}.
var _flashes: Array[Dictionary] = []
## La plancia a esagoni (solo durante la partita) e la galassia per cui è stata costruita.
## Vero mentre il giocatore sceglie dove mandare una nave: le caselle raggiungibili si accendono.
var picking_route: bool = false
const RES_COLORS: Array[Color] = [Color("c9a86a"), Color("7fdc8a"), Color("ffd166"), Color("7cc4ff")]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_info()


func _build_info() -> void:
	info_panel = PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(540, 0)
	info_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	info_panel.visible = false
	var pad := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	info_panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	pad.add_child(col)
	_title = _label(col, 20)
	_details = _label(col, 16)
	_raider = _label(col, 15)
	_raider.modulate = Color("d9a3ff")
	_contact_label = _label(col, 17)
	_contact_label.modulate = Color("fff2b0")
	_contact_row = HBoxContainer.new()
	_contact_row.add_theme_constant_override("separation", 6)
	col.add_child(_contact_row)
	for approach: int in GalaxySim.APPROACH_NAMES.size():
		var b := _button(_contact_row, GalaxySim.APPROACH_NAMES[approach], approach_chosen.emit.bind(approach))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# La tua stirpe: che direttiva segue, e dove mandare la prossima nave.
	_lineage_label = _label(col, 15)
	_lineage_label.modulate = Color("b6ffd8")
	_doctrine_row = HBoxContainer.new()
	_doctrine_row.add_theme_constant_override("separation", 4)
	col.add_child(_doctrine_row)
	for value: int in GalaxySim.DOCTRINE_NAMES.size():
		var d := _button(_doctrine_row, GalaxySim.DOCTRINE_NAMES[value], func() -> void:
			command_requested.emit({"verb": "doctrine", "value": value}))
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_theme_font_size_override("font_size", 14)
		_doctrine_buttons.append(d)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	_ship_button = _button(row, "Manda una nave", func() -> void:
		command_requested.emit({"verb": "ship", "to": selected}))
	_ship_button.theme_type_variation = UiTheme.ACTION_BUTTON
	_travel_button = _button(row, "Viaggia qui", func() -> void:
		if choosing_start:
			start_chosen.emit(selected)
		else:
			travel_requested.emit(selected))
	_close_button = _button(row, "Torna al sistema", func() -> void:
		if choosing_start:
			start_chosen.emit(Cosmos.view_index)
		else:
			close_requested.emit())


func _label(parent: Node, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 48)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func open() -> void:
	visible = true
	info_panel.visible = true
	selected_feature = -1
	_zoom = 1.0
	_pan = Vector2.ZERO
	_touches.clear()
	if selected < 0:
		selected = Cosmos.view_index


func close() -> void:
	visible = false
	info_panel.visible = false


## Lampo tra due sistemi (sonda, colonizzazione, colpo del Razziatore).
func flash(from_system: int, to_system: int, color: Color) -> void:
	_flashes.append({"from": from_system, "to": to_system, "color": color, "left": 2.5})


func _process(delta: float) -> void:
	for i: int in range(_flashes.size() - 1, -1, -1):
		_flashes[i]["left"] -= delta
		if _flashes[i]["left"] <= 0.0:
			_flashes.remove_at(i)
	if not visible:
		return
	_refresh_info()
	queue_redraw()


# ---------------- Disegno ----------------

func _map_scale() -> float:
	return maxf(minf(size.x, size.y - inset_top - inset_bottom), 120.0) / (240.0 if board() != null else 300.0) * _zoom


func _map_center() -> Vector2:
	return Vector2(size.x * 0.5, inset_top + (size.y - inset_top - inset_bottom) * 0.5)


func _to_screen(p: Vector2) -> Vector2:
	return _map_center() + (p - _pan) * _map_scale()


## Durante la partita la mappa è una plancia a esagoni; fuori (universo condiviso) restano le posizioni vere.
func board() -> HexGrid:
	var g: GalaxySim = Cosmos.galaxy
	if g == null or Cosmos.card_match == null:
		return null
	return Cosmos.card_match.board


## Dove si disegna un sistema: al centro della sua casella, o al suo posto vero se non c'è plancia.
func _spos(s: StarSystemState) -> Vector2:
	var b: HexGrid = board()
	return b.point_of(s.index) if b != null else s.position


func _zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	if _zoom <= MIN_ZOOM + 0.01:
		_pan = Vector2.ZERO


func _pan_by(pixels: Vector2) -> void:
	var limit: float = BigBangSim.GALAXY_RADIUS * 1.5
	_pan = (_pan - pixels / _map_scale()).clamp(Vector2(-limit, -limit), Vector2(limit, limit))


func _draw() -> void:
	var g: GalaxySim = Cosmos.galaxy
	if g == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var k: float = _map_scale()
	_draw_features(g, k)
	_draw_board(g, k)
	var pulse: float = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 250.0)
	# Regioni: aloni delle specie che sanno viaggiare.
	for s: StarSystemState in g.systems:
		if s.has_life() and s.tech >= GalaxySim.TECH_FOR_TRAVEL:
			var c: Color = g.species[s.species_id].color
			draw_circle(_to_screen(_spos(s)), k * (10.0 + 16.0 * s.tech * s.population), Color(c.r, c.g, c.b, 0.22))
	# Legami: stessa specie = regione, scambio, guerra.
	for pair: Vector2i in g.neighbor_pairs:
		var a: StarSystemState = g.systems[pair.x]
		var b: StarSystemState = g.systems[pair.y]
		if not a.has_life() or not b.has_life():
			continue
		var pa: Vector2 = _to_screen(_spos(a))
		var pb: Vector2 = _to_screen(_spos(b))
		if a.species_id == b.species_id:
			var c: Color = g.species[a.species_id].color
			draw_line(pa, pb, Color(c.r, c.g, c.b, 0.45), 2.0)
		else:
			var rel: float = g.relation(a.species_id, b.species_id)
			if rel >= GalaxySim.TRADE_FROM:
				draw_dashed_line(pa, pb, TRADE_COLOR, 2.0, 6.0)
			elif rel <= GalaxySim.WAR_FROM:
				draw_line(pa, pb, Color(WAR_COLOR.r, WAR_COLOR.g, WAR_COLOR.b, pulse), 3.0)
	for f: Dictionary in _flashes:
		var c: Color = f["color"]
		var alpha: float = clampf(float(f["left"]) / 2.5, 0.0, 1.0)
		draw_line(_to_screen(_spos(g.systems[f["from"]])), _to_screen(_spos(g.systems[f["to"]])), Color(c.r, c.g, c.b, alpha), 1.5)
		draw_arc(_to_screen(_spos(g.systems[f["to"]])), 14.0 * (1.2 - alpha) + 6.0, 0.0, TAU, 24, Color(c.r, c.g, c.b, alpha), 2.0)
	# Navi di coloni in viaggio: un punto che avanza lungo la rotta, alla velocità che la specie sa raggiungere.
	for ship: Dictionary in g.ships:
		var from: Vector2 = _to_screen(_spos(g.systems[ship["from"]]))
		var to: Vector2 = _to_screen(_spos(g.systems[ship["to"]]))
		var c: Color = g.species[ship["species"]].color
		var done: float = clampf(float(g.steps_done - (ship["depart"] as int)) / maxf(float((ship["arrive"] as int) - (ship["depart"] as int)), 1.0), 0.0, 1.0)
		draw_dashed_line(from, to, Color(c, 0.35), 1.0, 4.0)
		draw_circle(from.lerp(to, done), 3.0, c)
		draw_arc(from.lerp(to, done), 5.5, 0.0, TAU, 12, Color(c, 0.6), 1.0)
	# Sistemi.
	var font: Font = get_theme_default_font()
	# I mondi che una tua nave può raggiungere adesso pulsano in verde.
	var ship_targets: PackedInt32Array = PackedInt32Array()
	if not g.gardeners.is_empty() and not choosing_start:
		ship_targets = Cosmos.card_match.route_targets(0) if Cosmos.card_match != null else g.ship_targets(0)
	for s: StarSystemState in g.systems:
		var p: Vector2 = _to_screen(_spos(s))
		if s.collapsed:
			draw_line(p - Vector2(4, 4), p + Vector2(4, 4), Color(0.35, 0.3, 0.3), 1.5)
			draw_line(p - Vector2(4, -4), p + Vector2(4, -4), Color(0.35, 0.3, 0.3), 1.5)
		elif s.has_life():
			draw_circle(p, 4.0 + 5.0 * s.population, g.species[s.species_id].color)
			_draw_star(p, s.star_kind, 0.6)
			if s.hybrid_of >= 0:
				draw_circle(p + Vector2(8, -8), 3.0, g.species[s.hybrid_of].color)
			if s.infiltrated:
				draw_arc(p, 12.0, 0.0, TAU, 20, RAIDER_COLOR, 2.0)
		else:
			_draw_star(p, s.star_kind, 1.0)
			if s.index != Cosmos.view_index and g.window_of(s) > 0.6:
				draw_arc(p, 7.0, 0.0, TAU, 16, Color(0.3, 0.85, 0.8, 0.8), 1.5)
		if s.corruption > 0.15:
			draw_arc(p, 16.0, 0.0, TAU, 20, Color(RAIDER_COLOR.r, RAIDER_COLOR.g, RAIDER_COLOR.b, pulse), 2.0)
		if s.index == Cosmos.view_index:
			draw_arc(p, 18.0, 0.0, TAU, 28, Color.WHITE, 2.0)
			draw_string(font, p + Vector2(-9, -24), "TU", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		# Di chi è: l'anello ha il colore del giardiniere che cura il sistema o guida la specie che ci vive.
		var keeper: int = g.species[s.species_id].gardener if s.has_life() else g._home_of(s.index)
		if keeper > 0 and not s.collapsed:
			draw_arc(p, 14.0, 0.0, TAU, 24, g.gardeners[keeper].color, 2.0)
			if g.gardeners[keeper].home == s.index:
				draw_string(font, p + Vector2(-14, 28), g.gardeners[keeper].display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, g.gardeners[keeper].color)
		elif keeper == 0 and s.has_life() and s.index != Cosmos.view_index:
			draw_arc(p, 14.0, 0.0, TAU, 24, g.gardeners[0].color, 2.0)
		if ship_targets.has(s.index):
			draw_arc(p, 10.0 + 2.0 * pulse, 0.0, TAU, 20, Color(0.45, 1.0, 0.8, 0.9), 1.5)
		if s.index == selected:
			draw_arc(p, 22.0, 0.0, TAU, 28, Color(1.0, 0.9, 0.4), 2.0)
		if s.index == selected or s.index == Cosmos.view_index or (s.has_life() and s.tech >= GalaxySim.TECH_FOR_TRAVEL):
			draw_string(font, p + Vector2(12, 5), s.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.9, 0.95, 0.9))


## Le caselle: vuote appena accennate, quelle con un sistema colorate secondo la risorsa che danno,
## con il bordo del giardiniere che le tiene.
func _draw_board(g: GalaxySim, k: float) -> void:
	var b: HexGrid = board()
	if b == null:
		return
	var font: Font = get_theme_default_font()
	var side: float = b.hex_size * k * 0.96
	var routes: PackedInt32Array = Cosmos.card_match.route_targets(0) if picking_route else PackedInt32Array()
	var glow: float = 0.3 + 0.2 * sin(Time.get_ticks_msec() / 200.0)
	for hex: Vector2i in b.cells:
		var center: Vector2 = _to_screen(HexGrid.to_point(hex, b.hex_size))
		var outline: PackedVector2Array = HexGrid.corners(center, side)
		outline.append(outline[0])
		if not b.system_at.has(hex):
			draw_polyline(outline, Color(0.55, 0.68, 1.0, 0.1), 1.0, true)
			continue
		var s: StarSystemState = g.systems[b.system_at[hex]]
		var tint: Color = Color(0.4, 0.4, 0.45) if s.collapsed else RES_COLORS[b.resource_of[s.index]]
		draw_colored_polygon(HexGrid.corners(center, side), Color(tint, 0.16))
		if routes.has(s.index):
			draw_colored_polygon(HexGrid.corners(center, side), Color(0.35, 1.0, 0.7, glow))
		var keeper: int = g.species[s.species_id].gardener if s.has_life() else g._home_of(s.index)
		if keeper >= 0 and not s.collapsed:
			draw_polyline(outline, g.gardeners[keeper].color, 3.0, true)
		else:
			draw_polyline(outline, Color(tint, 0.6), 1.5, true)
		if not s.collapsed and side > 13.0:
			var word: String = CardData.RES_NAMES[b.resource_of[s.index]]
			var text: String = word if side > 34.0 else word.left(1)
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, center + Vector2(-width * 0.5, side * 0.72), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(tint, 0.95))


## Nebulose, ammassi, buco nero centrale e stelle di fondo: lo sfondo vero della galassia.
func _draw_features(g: GalaxySim, k: float) -> void:
	var f: GalaxyFeatures = g.features
	if f == null:
		return
	var view := Rect2(Vector2.ZERO, size).grow(30.0)
	var dot: float = 1.0 if _zoom < 2.0 else 2.0
	for i: int in f.field_stars.size():
		var p: Vector2 = _to_screen(f.field_stars[i])
		if view.has_point(p):
			draw_rect(Rect2(p, Vector2(dot, dot)), f.field_colors[i])
	var font: Font = get_theme_default_font()
	for i: int in f.objects.size():
		var o: Dictionary = f.objects[i]
		var p: Vector2 = _to_screen(o["position"])
		var r: float = (o["radius"] as float) * k
		if not view.grow(r).has_point(p):
			continue
		var c: Color = o["color"]
		match o["kind"] as int:
			GalaxyFeatures.Kind.OPEN_CLUSTER, GalaxyFeatures.Kind.GLOBULAR_CLUSTER:
				if o["kind"] == GalaxyFeatures.Kind.GLOBULAR_CLUSTER:
					draw_circle(p, r * 0.7, Color(c, 0.12))
				for star: Vector2 in o["stars"] as PackedVector2Array:
					draw_rect(Rect2(p + star * k, Vector2(1.5, 1.5)), Color(c, 0.85))
			GalaxyFeatures.Kind.CORE:
				draw_circle(p, r * 1.6, Color(c, 0.08))
				draw_circle(p, r, Color(c, 0.16))
				draw_circle(p, r * 0.5, Color(c, 0.4))
				draw_arc(p, r * 0.34, 0.0, TAU, 24, Color(1.0, 0.95, 0.8), 1.5)
				draw_circle(p, r * 0.28, Color.BLACK)
			_:
				# Una nube: più dischi sfumati, spostati un po' tra loro.
				for n: int in 5:
					var shift := Vector2(cos(n * 2.4 + i), sin(n * 1.7 + i * 2.0)) * r * 0.45
					draw_circle(p + shift, r * (0.75 - n * 0.07), Color(c, 0.07 if o["kind"] != GalaxyFeatures.Kind.EMISSION_NEBULA else 0.1))
		if i == selected_feature:
			draw_arc(p, r + 6.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.4), 2.0)
			draw_string(font, p + Vector2(r + 10.0, 5.0), o["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.9, 0.95, 0.9))
	# Attorno ai resti di stelle esplose resta il guscio dell'esplosione; attorno alle nane bianche, il gas soffiato via.
	for s: StarSystemState in g.systems:
		if s.collapsed:
			continue
		var p: Vector2 = _to_screen(_spos(s))
		if s.star_kind == StarCatalog.Kind.NEUTRON_STAR or s.star_kind == StarCatalog.Kind.BLACK_HOLE:
			draw_arc(p, 5.5 * k, 0.0, TAU, 28, Color(0.5, 0.9, 1.0, 0.35), 2.0)
			draw_arc(p, 4.2 * k, 0.4, 4.6, 20, Color(1.0, 0.5, 0.4, 0.3), 1.5)
		elif s.star_kind == StarCatalog.Kind.WHITE_DWARF:
			draw_arc(p, 3.2 * k, 0.0, TAU, 24, Color(0.4, 1.0, 0.8, 0.45), 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = touch.position
			_drag_travel = 0.0
			if _touches.size() == 2:
				_pinch_span = _span()
				_pinch_zoom = _zoom
		else:
			if _touches.size() == 1 and _drag_travel < 12.0:
				_tap(touch.position)
			_touches.erase(touch.index)
		accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_touches[drag.index] = drag.position
		_drag_travel += drag.relative.length()
		if _touches.size() == 1:
			_pan_by(drag.relative)
		elif _touches.size() >= 2 and _pinch_span > 1.0:
			_zoom = clampf(_pinch_zoom * _span() / _pinch_span, MIN_ZOOM, MAX_ZOOM)
		accept_event()
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		var button := event as InputEventMouseButton
		if button != null:
			if button.button_index == MOUSE_BUTTON_LEFT:
				_mouse_down = button.pressed
				if button.pressed:
					_drag_travel = 0.0
				elif _drag_travel < 6.0:
					_tap(button.position)
			elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
				_zoom_by(1.15)
			elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
				_zoom_by(1.0 / 1.15)
		var motion := event as InputEventMouseMotion
		if motion != null and _mouse_down:
			_drag_travel += motion.relative.length()
			_pan_by(motion.relative)
		accept_event()


func _span() -> float:
	var points: Array = _touches.values()
	return (points[0] as Vector2).distance_to(points[1]) if points.size() >= 2 else 0.0


## Un tocco sceglie il sistema più vicino; se non ce n'è uno vicino, la nebulosa o l'ammasso sotto il dito.
func _tap(at: Vector2) -> void:
	var best: int = -1
	var best_distance: float = TAP_RADIUS
	for s: StarSystemState in Cosmos.galaxy.systems:
		var d: float = _to_screen(_spos(s)).distance_to(at)
		if d < best_distance:
			best_distance = d
			best = s.index
	var f: GalaxyFeatures = Cosmos.galaxy.features
	var feature: int = -1
	if f != null:
		# Un corpo sotto il dito vince su un sistema solo se il dito è più vicino al suo centro.
		for i: int in f.objects.size():
			var o: Dictionary = f.objects[i]
			var d: float = _to_screen(o["position"]).distance_to(at)
			if d < maxf((o["radius"] as float) * _map_scale(), 22.0) and d < best_distance * 0.7:
				best_distance = d / 0.7
				feature = i
	if feature >= 0:
		selected_feature = feature
	elif best >= 0:
		selected = best
		selected_feature = -1


# ---------------- Pannello ----------------

func _refresh_info() -> void:
	var g: GalaxySim = Cosmos.galaxy
	if selected < 0 or selected >= g.systems.size():
		selected = Cosmos.view_index
	_close_button.text = "Resta dove sei" if choosing_start else "Torna al sistema"
	if selected_feature >= 0 and g.features != null and selected_feature < g.features.objects.size():
		var o: Dictionary = g.features.objects[selected_feature]
		_title.text = o["name"]
		_details.text = "%s\nNon è un sistema: si può solo osservare." % o["text"]
		_raider.visible = false
		_contact_label.visible = false
		_contact_row.visible = false
		_lineage_label.visible = false
		_doctrine_row.visible = false
		_ship_button.visible = false
		_travel_button.disabled = true
		_travel_button.text = "Solo da osservare"
		return
	var s: StarSystemState = g.systems[selected]
	_title.text = "%s%s" % [s.display_name, " (sei qui)" if selected == Cosmos.view_index else ""]
	if choosing_start:
		_title.text = "Scegli da dove cominciare · %s%s" % [s.display_name, " (consigliato)" if selected == Cosmos.view_index else ""]
	_details.text = _describe(g, s)
	_raider.visible = RaiderAISystem.enabled
	_raider.text = "Razziatore: %s" % g.raider_thought
	var here: bool = selected == Cosmos.view_index
	_travel_button.disabled = here or not g.can_travel_to(selected)
	if g.bound:
		_travel_button.text = "Vincolato a %s" % g.systems[g.bound_system].display_name
	elif s.collapsed:
		_travel_button.text = "Stella collassata"
	else:
		_travel_button.text = "Sei qui" if here else "Viaggia qui"
	if choosing_start and not s.collapsed:
		_travel_button.disabled = false
		_travel_button.text = "Comincia qui"
	_refresh_lineage(g, s)
	var pending: bool = g.pending_contact.x >= 0
	_contact_label.visible = pending
	_contact_row.visible = pending
	if pending:
		var mine: SpeciesState = g.species[g.pending_contact.x]
		var other: SpeciesState = g.species[g.pending_contact.y]
		_contact_label.text = "Primo contatto: i %s incontrano i %s (%s). Come si presentano?" % [
			mine.display_name, other.display_name, _temper(other)]


## Quello che il giocatore decide per la sua stirpe: direttiva (sui suoi mondi) e navi (verso i mondi liberi).
func _refresh_lineage(g: GalaxySim, s: StarSystemState) -> void:
	var me: GardenerState = Cosmos.player()
	var mine: SpeciesState = g.lineage_of(0) if me != null else null
	var own_world: bool = mine != null and s.has_life() and s.species_id == mine.id
	var free_world: bool = mine != null and not s.collapsed and s.species_id < 0 and not choosing_start
	# Nella partita a carte direttive e navi si decidono con le carte, non da qui.
	var by_cards: bool = Cosmos.card_match != null
	free_world = free_world and not by_cards
	_doctrine_row.visible = own_world and not by_cards
	_ship_button.visible = free_world
	_lineage_label.visible = own_world or free_world
	if own_world:
		_lineage_label.text = "La tua stirpe, i %s. Direttiva: %s (%s)." % [mine.display_name,
			GalaxySim.DOCTRINE_NAMES[me.doctrine].to_lower(), GalaxySim.DOCTRINE_TEXT[me.doctrine]]
		for value: int in _doctrine_buttons.size():
			_doctrine_buttons[value].theme_type_variation = UiTheme.SELECTED_BUTTON if value == me.doctrine else &""
			_doctrine_buttons[value].disabled = value != me.doctrine and g.steps_done < me.doctrine_ready_at
	elif free_world:
		var why: String = g.ship_refusal(0, s.index)
		_ship_button.disabled = why != ""
		if why == "":
			var from: StarSystemState = g.systems[g.ship_source(0, s.index)]
			_lineage_label.text = "Una nave dei %s può partire da %s: arriva tra %s." % [mine.display_name, from.display_name,
				SimClock.format_years(g.travel_steps(from, s) * SimClock.STEP_YEARS)]
		else:
			_lineage_label.text = "Nave: %s" % why


## Il punto sulla mappa ha il colore e la taglia del tipo di stella; il buco nero è un anello.
func _draw_star(p: Vector2, kind: int, size: float) -> void:
	var radius: float = (1.6 + 2.2 * StarCatalog.INFO[kind]["size"]) * size
	if kind == StarCatalog.Kind.BLACK_HOLE:
		draw_circle(p, radius + 1.5, StarCatalog.color(kind))
		draw_circle(p, radius, Color.BLACK)
	else:
		draw_circle(p, radius, StarCatalog.color(kind))


static func _thousands(value: float) -> String:
	var n: int = roundi(value / 100.0) * 100
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


func _describe(g: GalaxySim, s: StarSystemState) -> String:
	if s.collapsed:
		return "La stella è collassata. Qui non resta nulla."
	var away: String = ""
	if s.index != Cosmos.view_index:
		var ly: float = Astro.light_years(s.position.distance_to(g.systems[Cosmos.view_index].position))
		away = "A %s anni luce da te: lo vedi com'era %s anni fa. Una nave ci mette da %s a %s.\n" % [_thousands(ly), _thousands(ly),
			SimClock.format_years(Astro.travel_years(ly, Astro.SHIP_SPEED_MAX_C) / SimClock.REAL_YEARS_PER_YEAR),
			SimClock.format_years(Astro.travel_years(ly, Astro.SHIP_SPEED_MIN_C) / SimClock.REAL_YEARS_PER_YEAR)]
	for ship: Dictionary in g.ships:
		if ship["to"] == s.index:
			away += "Una nave dei %s è in viaggio verso qui: arriva tra %s.\n" % [g.species[ship["species"]].display_name,
				SimClock.format_years(maxi((ship["arrive"] as int) - g.steps_done, 0) * SimClock.STEP_YEARS)]
	var left: float = (s.collapse_step - g.steps_done) * SimClock.STEP_YEARS
	var text: String = "%s di %.1f masse solari · " % [StarCatalog.kind_name(s.star_kind), s.star_mass]
	if StarCatalog.is_remnant(s.star_kind):
		text += "resto di una stella esplosa.\n"
	elif s.collapse_step > g.total_steps:
		text += "vivrà più dell'universo.\n"
	else:
		text += "muore tra %s.\n" % TimeControls.format_years(left)
	text += BigBangSim.describe_matter(s.matter) + "\n" + away
	var b: HexGrid = board()
	if b != null:
		var near: PackedStringArray = []
		for other: int in b.adjacent_systems(s.index):
			near.append(g.systems[other].display_name)
		text += "Casella: dà %s. Confina con %s.\n" % [CardData.RES_NAMES[b.resource_of[s.index]], ", ".join(near) if not near.is_empty() else "nessun sistema"]
	if s.planet_count == 0:
		text += "Nessun pianeta: qui la materia non si è mai unita. "
	else:
		text += "%d %s%s. " % [s.planet_count, "pianeta" if s.planet_count == 1 else "pianeti",
			(" e %d %s" % [s.moon_count, "luna" if s.moon_count == 1 else "lune"]) if s.moon_count > 0 else ""]
	for k: GardenerState in g.gardeners:
		if k.bot and k.home == s.index and not s.has_life():
			text += "Lo sta curando %s, un giardiniere rivale. " % k.display_name
	if not s.has_life():
		var open: bool = s.index != Cosmos.view_index and g.window_of(s) > 0.6
		return text + ("Sterile, ma la finestra di vita è aperta." if open else "Sterile.")
	var sp: SpeciesState = g.species[s.species_id]
	text += "Specie: %s (%s) · popolazione %d%% · sviluppo %d%%" % [
		sp.display_name, _temper(sp), roundi(s.population * 100.0), roundi(s.tech * 100.0)]
	if s.tech >= GalaxySim.TECH_FOR_TRAVEL:
		text += " · viaggia tra le stelle (regione di %d sistemi)" % g.region_size(sp.id)
	if sp.gardener > 0:
		text += "\nÈ la stirpe di %s, un giardiniere rivale." % g.gardeners[sp.gardener].display_name
	if sp.witnessed:
		text += "\nL'hai vista nascere tu: la sua vita conta per la tua eredità."
	if s.hybrid_of >= 0:
		text += "\nOspita un ibrido dei %s." % g.species[s.hybrid_of].display_name
	if s.infiltrated:
		text += "\nIl Razziatore vi ha piantato un ibrido di studio: i suoi colpi qui valgono doppio."
	return text


func _temper(sp: SpeciesState) -> String:
	if sp.aggression > 0.66:
		return "aggressiva"
	if sp.aggression < 0.33:
		return "pacifica"
	return "prudente"
