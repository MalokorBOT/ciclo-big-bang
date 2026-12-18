class_name CardView
extends PanelContainer
## Una carta disegnata: fascia con Atto e ramo, illustrazione, nome, effetto, costi e quanto fa rumore per l'IA.
## Coperta mostra il retro con il sigillo del mazzo e l'Atto in cui si rivela. Solo grafica: i dati sono in CardData.

signal pressed

const BRANCH_COLORS: Array[Color] = [Color("ff9d5c"), Color("7fdc8a"), Color("7cc4ff"), Color("c38bff")]
const RES_COLORS: Array[Color] = [Color("c9a86a"), Color("7fdc8a"), Color("ffd166"), Color("7cc4ff")]
const ROMAN: Array[String] = ["I", "II", "III", "IV"]
const PAPER: Color = Color(0.06, 0.07, 0.13)
const ART_FOLDER: String = "res://assets/cards/"

var card: CardData
var selected: bool = false:
	set(value):
		selected = value
		_apply_frame()
var dimmed: bool = false:
	set(value):
		dimmed = value
		modulate = Color(1, 1, 1, 0.55) if dimmed else Color.WHITE

var _big: bool = false
var _face_down: bool = false


## cost: il costo vero in questo momento (può essere scontato). big: la carta ingrandita, con il testo intero.
func setup(p_card: CardData, cost: PackedInt32Array, face_down: bool = false, big: bool = false) -> void:
	card = p_card
	_big = big
	_face_down = face_down
	for child: Node in get_children():
		child.queue_free()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_frame()
	if face_down:
		_build_back()
	else:
		_build_front(cost)


func _size(base: int) -> int:
	return roundi(base * 1.7) if _big else base


func _apply_frame() -> void:
	if card == null:
		return
	var edge: Color = UiTheme.GOLD if selected else BRANCH_COLORS[card.branch]
	var style: StyleBoxFlat = UiTheme.box(PAPER, 10 if not _big else 16, edge)
	style.set_border_width_all(3 if selected or _big else 2)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 10 if _big else 3
	add_theme_stylebox_override("panel", style)


func _text(parent: Node, text: String, font_size: int, color: Color = UiTheme.INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", _size(font_size))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _build_front(cost: PackedInt32Array) -> void:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", _size(3))
	add_child(col)

	# Fascia: Atto a sinistra, ramo al centro, a destra il segno delle carte speciali.
	var band := PanelContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band_style: StyleBoxFlat = UiTheme.box(BRANCH_COLORS[card.branch], 0, Color(0, 0, 0, 0), _size(6), _size(2))
	band_style.corner_radius_top_left = 8 if not _big else 13
	band_style.corner_radius_top_right = band_style.corner_radius_top_left
	band.add_theme_stylebox_override("panel", band_style)
	col.add_child(band)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(row)
	var ink := Color(0.05, 0.05, 0.1)
	_text(row, ROMAN[card.tier - 1], 12, ink).theme_type_variation = UiTheme.TITLE
	var branch: Label = _text(row, CardData.BRANCH_NAMES[card.branch].to_upper(), 10, ink)
	branch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branch.clip_text = true
	_text(row, "☠" if card.cursed else ("✦" if card.scar else ("↺" if card.purge else " ")), 12, ink)

	# Illustrazione: riempie la finestra tagliando i bordi, mai deformata.
	var art := TextureRect.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = Vector2(0, _size(78))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.clip_contents = true
	var path: String = ART_FOLDER + card.front_asset() + ".webp"
	if ResourceLoader.exists(path):
		art.texture = load(path)
	else:
		# Senza illustrazione: una sfumatura del colore del ramo, così la carta resta leggibile.
		var gradient := Gradient.new()
		gradient.set_color(0, BRANCH_COLORS[card.branch].darkened(0.55))
		gradient.set_color(1, PAPER)
		var fill := GradientTexture2D.new()
		fill.gradient = gradient
		fill.fill = GradientTexture2D.FILL_RADIAL
		fill.fill_from = Vector2(0.5, 0.5)
		fill.fill_to = Vector2(1.0, 1.0)
		fill.width = 64
		fill.height = 48
		art.texture = fill
	col.add_child(art)

	var title: Label = _text(col, card.title, 13)
	title.theme_type_variation = UiTheme.TITLE
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var effect: Label = _text(col, card.text if _big else CardCatalog.short(card.id), 11, Color("c9d3ea"))
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.custom_minimum_size.y = _size(30) if not _big else 0.0
	effect.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# Barra dei costi: un tondo colorato per risorsa (gli stessi colori della riga delle risorse) e il rumore per l'IA.
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, _size(5))
	col.add_child(pad)
	var costs := HBoxContainer.new()
	costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	costs.add_theme_constant_override("separation", _size(5))
	pad.add_child(costs)
	var free: bool = true
	for r: int in 4:
		if cost[r] > 0:
			free = false
			var chip: Label = _text(costs, ("%d %s" % [cost[r], CardData.RES_NAMES[r]]) if _big else str(cost[r]), 12, Color(0.05, 0.05, 0.1))
			chip.theme_type_variation = UiTheme.TITLE
			chip.add_theme_stylebox_override("normal", UiTheme.box(RES_COLORS[r], 20, Color(0, 0, 0, 0), _size(6), 0.0))
	if free:
		_text(costs, "gratis", 11, UiTheme.DIM)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	costs.add_child(gap)
	if card.signature_delta != 0:
		_text(costs, "IA %+d" % card.signature_delta, 11, Color("ff7a6b") if card.signature_delta > 0 else Color("7fdc8a"))


func _build_back() -> void:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(col)
	var sigil := CardSigil.new()
	sigil.color = BRANCH_COLORS[card.branch].darkened(0.25)
	sigil.custom_minimum_size = Vector2(0, _size(86))
	sigil.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sigil)
	_text(col, "COPERTA", 11, UiTheme.DIM)
	_text(col, "si rivela\nnell'Atto %s" % ROMAN[card.tier - 1], 11, UiTheme.INK)
	var foot := Control.new()
	foot.custom_minimum_size.y = _size(6)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(foot)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


## Il sigillo del retro: rombi concentrici e un'orbita, leggibile anche in piccolo.
class CardSigil:
	extends Control
	var color: Color = Color.WHITE

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.36
		draw_arc(c, r * 1.15, 0.0, TAU, 48, Color(color, 0.5), 1.5, true)
		for k: int in 3:
			var d: float = r * (1.0 - 0.3 * k)
			var points := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0), c + Vector2(0, -d)])
			draw_polyline(points, Color(color, 1.0 - 0.25 * k), 2.0, true)
		draw_circle(c, r * 0.1, color)
