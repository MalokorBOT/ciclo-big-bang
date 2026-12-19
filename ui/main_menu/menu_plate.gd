class_name MenuPlate
extends Button
## Un pulsante del menu fatto come una targa di metallo: figurina a sinistra, titolo, nota sotto, spia o etichetta a destra.
## Il titolo è `text`; tutto il resto è disegnato qui (il tema non disegna niente).

const METAL: Texture2D = preload("res://assets/table/metal.webp")
const INK: Color = Color("efe9d8")
const DIM: Color = Color("9aa3ad")
const LAMP: Color = Color("ff9d2e")
const GREEN: Color = Color("7fdc8a")

## La figurina: bang, people, gear, book, folder, back, play, sound; vuota = titolo al centro.
var glyph: StringName = &""
var note: String = "":
	set(value):
		note = value
		queue_redraw()
## Il pulsante principale: lastra ambra con il bordo acceso.
var primary: bool = false
## La spia a destra.
var lamp: bool = false:
	set(value):
		lamp = value
		queue_redraw()
## Un'etichetta a destra al posto della spia, tipo [ONLINE].
var tag: String = "":
	set(value):
		tag = value
		queue_redraw()

static var _bold: FontVariation


func _init() -> void:
	var none := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, none)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color", "font_focus_color"]:
		add_theme_color_override(state, Color(0, 0, 0, 0))
	focus_mode = Control.FOCUS_NONE
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.8
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


static func round_points(rect: Rect2, radius: float) -> PackedVector2Array:
	var r: float = clampf(radius, 1.0, minf(rect.size.x, rect.size.y) * 0.5 - 0.5)
	var pts := PackedVector2Array()
	var centers: Array[Vector2] = [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	for k: int in 4:
		for step: int in 4:
			pts.append(centers[k] + Vector2.from_angle(PI + k * PI * 0.5 + step * PI / 6.0) * r)
	return pts


## Una lastra di metallo con lo smusso: la usano anche il menu e lo schermo.
static func plate(on: CanvasItem, rect: Rect2, tint: Color, edge: Color, radius: float = 9.0) -> void:
	if rect.size.x < 8.0 or rect.size.y < 8.0:
		return
	var pts: PackedVector2Array = round_points(rect, radius)
	var uvs := PackedVector2Array()
	var span: float = maxf(rect.size.x, rect.size.y)
	for pt: Vector2 in pts:
		uvs.append((pt - rect.position) / span)
	on.draw_colored_polygon(pts, tint, uvs, METAL)
	pts.append(pts[0])
	on.draw_polyline(pts, Color(0.01, 0.015, 0.02, 0.95), 2.5, true)
	on.draw_line(rect.position + Vector2(radius, 2.5), Vector2(rect.end.x - radius, rect.position.y + 2.5), Color(1, 1, 1, 0.2), 1.0)
	on.draw_line(Vector2(rect.position.x + radius, rect.end.y - 2.5), rect.end - Vector2(radius, 2.5), Color(0, 0, 0, 0.4), 1.0)
	if edge.a > 0.02:
		var inner: PackedVector2Array = round_points(rect.grow(-2.5), radius - 2.0)
		inner.append(inner[0])
		on.draw_polyline(inner, edge, 1.6, true)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var down: bool = button_pressed or is_pressed()
	var live: float = 0.45 if disabled else 1.0
	var tint: Color = Color(0.78, 0.52, 0.2) if primary else Color(0.5, 0.54, 0.58)
	if is_hovered() and not disabled:
		tint = tint.lightened(0.12)
	if down:
		tint = tint.darkened(0.25)
	tint.a = live
	if primary and not disabled:
		# L'alone acceso attorno al pulsante principale.
		var halo: PackedVector2Array = round_points(rect.grow(1.5), 11.0)
		halo.append(halo[0])
		draw_polyline(halo, Color(LAMP, 0.35), 5.0, true)
	plate(self, rect, tint, Color(LAMP, 0.95 * live) if primary else Color(1, 1, 1, 0.1 * live))
	var ink: Color = Color(INK, live)
	var left: float = 14.0
	if glyph != &"":
		_draw_glyph(Vector2(30.0, size.y * 0.5), Color(1.0, 0.86, 0.55, live) if primary else ink)
		left = 56.0
	var right: float = 14.0
	if tag != "":
		var tag_w: float = _bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(_bold, Vector2(size.x - 14.0 - tag_w, size.y * 0.5 + 4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(GREEN, live))
		right = tag_w + 22.0
	elif lamp:
		draw_circle(Vector2(size.x - 24.0, size.y * 0.5), 8.5, Color(0, 0, 0, 0.7))
		draw_circle(Vector2(size.x - 24.0, size.y * 0.5), 6.0, Color(LAMP, live))
		draw_circle(Vector2(size.x - 26.0, size.y * 0.5 - 2.0), 2.0, Color(1, 0.9, 0.7, 0.8 * live))
		right = 44.0
	var label: String = text.to_upper()
	var room: float = size.x - left - right
	var font_size: int = 15 if size.y >= 44.0 else 12
	while font_size > 9 and _bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
		font_size -= 1
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if glyph != &"" else HORIZONTAL_ALIGNMENT_CENTER
	if glyph == &"":
		left = 8.0
		room = size.x - 16.0
	var base: float = size.y * 0.5 + font_size * 0.36 - (7.0 if note != "" else 0.0)
	draw_string(_bold, Vector2(left, base), label, align, room, font_size, ink)
	if note != "":
		draw_string(ThemeDB.fallback_font, Vector2(left, base + 15.0), note, align, room, 11, Color(INK if primary else DIM, live))


func _draw_glyph(c: Vector2, color: Color) -> void:
	match glyph:
		&"bang":
			for k: int in 8:
				var dir := Vector2.from_angle(TAU * k / 8.0)
				var reach: float = 13.0 if k % 2 == 0 else 8.0
				draw_colored_polygon(PackedVector2Array([c + dir * reach, c + dir.rotated(0.5) * 4.0, c + dir.rotated(-0.5) * 4.0]), color)
			draw_circle(c, 5.0, color)
		&"people":
			for k: int in 3:
				var at: Vector2 = c + Vector2((k - 1) * 9.0, 0.0 if k == 1 else 2.0)
				draw_circle(at + Vector2(0, -5), 4.0 if k == 1 else 3.2, color)
				draw_rect(Rect2(at + Vector2(-5.0 if k == 1 else -4.0, 1), Vector2(10.0 if k == 1 else 8.0, 8)), color)
		&"gear":
			for k: int in 8:
				var dir2 := Vector2.from_angle(TAU * k / 8.0)
				draw_line(c + dir2 * 7.0, c + dir2 * 12.0, color, 4.5)
			draw_circle(c, 9.0, color)
			draw_circle(c, 3.5, Color(0.12, 0.13, 0.15))
		&"book":
			draw_rect(Rect2(c + Vector2(-9, -11), Vector2(18, 22)), color)
			draw_rect(Rect2(c + Vector2(-5, -6), Vector2(10, 2)), Color(0.12, 0.13, 0.15))
			draw_rect(Rect2(c + Vector2(-5, -1), Vector2(10, 2)), Color(0.12, 0.13, 0.15))
			draw_rect(Rect2(c + Vector2(-9, 7), Vector2(18, 2)), Color(0.12, 0.13, 0.15))
		&"folder":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -9), c + Vector2(-3, -9), c + Vector2(0, -5), c + Vector2(12, -5), c + Vector2(12, 9), c + Vector2(-12, 9)]), color)
			draw_line(c + Vector2(-12, -2), c + Vector2(12, -2), Color(0.12, 0.13, 0.15), 1.5)
		&"back":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 0), c + Vector2(1, -10), c + Vector2(1, 10)]), color)
			draw_rect(Rect2(c + Vector2(0, -3.5), Vector2(11, 7)), color)
		&"play":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -11), c + Vector2(11, 0), c + Vector2(-8, 11)]), color)
		&"sound":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -4), c + Vector2(-5, -4), c + Vector2(2, -10), c + Vector2(2, 10), c + Vector2(-5, 4), c + Vector2(-11, 4)]), color)
			draw_arc(c + Vector2(2, 0), 7.0, -0.9, 0.9, 8, color, 2.0, true)
			draw_arc(c + Vector2(2, 0), 11.0, -0.9, 0.9, 10, color, 2.0, true)
