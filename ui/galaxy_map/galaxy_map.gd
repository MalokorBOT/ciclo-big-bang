class_name GalaxyMap
extends Control
## Mappa galattica: i sistemi con vita sono puntini colorati; quando una specie impara a
## viaggiare i puntini diventano regioni. Linee verdi = rotte di scambio, rosse = guerre.
## Solo lettura della galassia; le richieste escono come segnali.

signal travel_requested(system: int)
signal close_requested
signal approach_chosen(approach: GalaxySim.Approach)

const BACKGROUND := Color(0.015, 0.015, 0.05, 0.97)
const TRADE_COLOR := Color(0.3, 0.95, 0.75)
const WAR_COLOR := Color(1.0, 0.25, 0.2)
const RAIDER_COLOR := Color(0.75, 0.3, 1.0)
const TAP_RADIUS: float = 44.0

var selected: int = -1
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
## Lampi brevi sulla mappa: {from, to, color, left}.
var _flashes: Array[Dictionary] = []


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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	_travel_button = _button(row, "Viaggia qui", func() -> void: travel_requested.emit(selected))
	_button(row, "Torna al sistema", func() -> void: close_requested.emit())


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
	return maxf(minf(size.x, size.y - inset_top - inset_bottom), 120.0) / 275.0


func _map_center() -> Vector2:
	return Vector2(size.x * 0.5, inset_top + (size.y - inset_top - inset_bottom) * 0.5)


func _to_screen(p: Vector2) -> Vector2:
	return _map_center() + p * _map_scale()


func _draw() -> void:
	var g: GalaxySim = Cosmos.galaxy
	if g == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var k: float = _map_scale()
	# Polvere: i frammenti del Big Bang che non sono finiti in nessuna stella.
	if g.birth != null:
		for i: int in BigBangSim.FRAGMENTS:
			if g.birth.system_of[i] < 0:
				var c: Color = BigBangSim.ELEMENT_COLORS[g.birth.element[i]]
				draw_rect(Rect2(_to_screen(g.birth.free_position[i]) - Vector2(1, 1), Vector2(2, 2)), Color(c, 0.3))
	var pulse: float = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 250.0)
	# Regioni: aloni delle specie che sanno viaggiare.
	for s: StarSystemState in g.systems:
		if s.has_life() and s.tech >= GalaxySim.TECH_FOR_TRAVEL:
			var c: Color = g.species[s.species_id].color
			draw_circle(_to_screen(s.position), k * (10.0 + 16.0 * s.tech * s.population), Color(c.r, c.g, c.b, 0.22))
	# Legami: stessa specie = regione, scambio, guerra.
	for pair: Vector2i in g.neighbor_pairs:
		var a: StarSystemState = g.systems[pair.x]
		var b: StarSystemState = g.systems[pair.y]
		if not a.has_life() or not b.has_life():
			continue
		var pa: Vector2 = _to_screen(a.position)
		var pb: Vector2 = _to_screen(b.position)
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
		draw_line(_to_screen(g.systems[f["from"]].position), _to_screen(g.systems[f["to"]].position), Color(c.r, c.g, c.b, alpha), 1.5)
		draw_arc(_to_screen(g.systems[f["to"]].position), 14.0 * (1.2 - alpha) + 6.0, 0.0, TAU, 24, Color(c.r, c.g, c.b, alpha), 2.0)
	# Sistemi.
	var font: Font = get_theme_default_font()
	for s: StarSystemState in g.systems:
		var p: Vector2 = _to_screen(s.position)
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
		if s.index == selected:
			draw_arc(p, 22.0, 0.0, TAU, 28, Color(1.0, 0.9, 0.4), 2.0)
		if s.index == selected or s.index == Cosmos.view_index or (s.has_life() and s.tech >= GalaxySim.TECH_FOR_TRAVEL):
			draw_string(font, p + Vector2(12, 5), s.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.9, 0.95, 0.9))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	var best: int = -1
	var best_distance: float = TAP_RADIUS
	for s: StarSystemState in Cosmos.galaxy.systems:
		var d: float = _to_screen(s.position).distance_to(button.position)
		if d < best_distance:
			best_distance = d
			best = s.index
	if best >= 0:
		selected = best
	accept_event()


# ---------------- Pannello ----------------

func _refresh_info() -> void:
	var g: GalaxySim = Cosmos.galaxy
	if selected < 0 or selected >= g.systems.size():
		selected = Cosmos.view_index
	var s: StarSystemState = g.systems[selected]
	_title.text = "%s%s" % [s.display_name, " (sei qui)" if selected == Cosmos.view_index else ""]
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
	var pending: bool = g.pending_contact.x >= 0
	_contact_label.visible = pending
	_contact_row.visible = pending
	if pending:
		var mine: SpeciesState = g.species[g.pending_contact.x]
		var other: SpeciesState = g.species[g.pending_contact.y]
		_contact_label.text = "Primo contatto: i %s incontrano i %s (%s). Come si presentano?" % [
			mine.display_name, other.display_name, _temper(other)]


## Il punto sulla mappa ha il colore e la taglia del tipo di stella; il buco nero è un anello.
func _draw_star(p: Vector2, kind: int, size: float) -> void:
	var radius: float = (1.6 + 2.2 * StarCatalog.INFO[kind]["size"]) * size
	if kind == StarCatalog.Kind.BLACK_HOLE:
		draw_circle(p, radius + 1.5, StarCatalog.color(kind))
		draw_circle(p, radius, Color.BLACK)
	else:
		draw_circle(p, radius, StarCatalog.color(kind))


func _describe(g: GalaxySim, s: StarSystemState) -> String:
	if s.collapsed:
		return "La stella è collassata. Qui non resta nulla."
	var left: float = (s.collapse_step - g.steps_done) * SimClock.STEP_YEARS
	var text: String = "%s di %.1f masse solari · " % [StarCatalog.kind_name(s.star_kind), s.star_mass]
	if StarCatalog.is_remnant(s.star_kind):
		text += "resto di una stella esplosa.\n"
	elif s.collapse_step > g.total_steps:
		text += "vivrà più dell'universo.\n"
	else:
		text += "muore tra %s.\n" % TimeControls.format_years(left)
	text += BigBangSim.describe_matter(s.matter) + "\n"
	if s.planet_count == 0:
		text += "Nessun pianeta: qui la materia non si è mai unita. "
	else:
		text += "%d %s%s. " % [s.planet_count, "pianeta" if s.planet_count == 1 else "pianeti",
			(" e %d %s" % [s.moon_count, "luna" if s.moon_count == 1 else "lune"]) if s.moon_count > 0 else ""]
	if not s.has_life():
		var open: bool = s.index != Cosmos.view_index and g.window_of(s) > 0.6
		return text + ("Sterile, ma la finestra di vita è aperta." if open else "Sterile.")
	var sp: SpeciesState = g.species[s.species_id]
	text += "Specie: %s (%s) · popolazione %d%% · sviluppo %d%%" % [
		sp.display_name, _temper(sp), roundi(s.population * 100.0), roundi(s.tech * 100.0)]
	if s.tech >= GalaxySim.TECH_FOR_TRAVEL:
		text += " · viaggia tra le stelle (regione di %d sistemi)" % g.region_size(sp.id)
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
