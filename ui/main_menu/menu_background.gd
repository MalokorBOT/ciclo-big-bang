class_name MenuBackground
extends Control
## Lo sfondo del menu: una galassia di cubetti che ruota. Ogni tocco è un Big Bang: tutto parte dal punto toccato,
## esplode e si raccoglie in una galassia nuova, con bracci e colori diversi. Solo grafica, niente simulazione.

signal universe_born(count: int)

const COUNT: int = 640
const KEYART: Texture2D = preload("res://assets/table/keyart.webp")
const SQUASH: float = 0.62
const PALETTES: Array[Array] = [
	[Color("ffe2a8"), Color("7cc4ff")], [Color("fff0c9"), Color("c38bff")], [Color("ffd9b0"), Color("7fdc8a")],
	[Color("ffe9d6"), Color("ff9d5c")], [Color("e8f4ff"), Color("5fe0d0")],
]

var universes: int = 0
## Che forma ha preso l'ultimo universo.
var shape_name: String = "galassia"

const SHAPES: Array[String] = ["galassia", "cuore", "faccina", "pisello", "pizza", "gatto", "fantasma"]
var _shape: int = 0

var _pos: PackedVector2Array = []
var _vel: PackedVector2Array = []
var _home: PackedVector2Array = []
var _color: PackedColorArray = []
var _side: PackedFloat32Array = []
var _center: Vector2 = Vector2.ZERO
var _spin: float = 0.0
var _flash: float = 0.0
var _rng := RandomNumberGenerator.new()
var _placed: bool = false
var _glow: Color = Color(0.5, 0.45, 0.8)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	_pos.resize(COUNT)
	_vel.resize(COUNT)
	_home.resize(COUNT)
	_color.resize(COUNT)
	_side.resize(COUNT)
	_make_galaxy()


## È dentro la forma? Il punto è tra -1 e 1, con la y che cresce verso il basso.
func _inside(shape: int, p: Vector2) -> bool:
	match shape:
		1:
			var q := Vector2(p.x * 1.25, -p.y * 1.25 + 0.15)
			var a: float = q.x * q.x + q.y * q.y - 1.0
			return a * a * a - q.x * q.x * q.y * q.y * q.y <= 0.0
		2:
			var r: float = p.length()
			var eyes: bool = (p - Vector2(-0.32, -0.25)).length() < 0.12 or (p - Vector2(0.32, -0.25)).length() < 0.12
			var smile: bool = absf(r - 0.55) < 0.06 and p.y > 0.12
			return (r < 0.95 and r > 0.83) or eyes or smile
		3:
			var shaft: bool = absf(p.x) < 0.2 and p.y > -0.6 and p.y < 0.45
			var tip: bool = (p - Vector2(0, -0.66)).length() < 0.26
			var balls: bool = (p - Vector2(-0.27, 0.58)).length() < 0.3 or (p - Vector2(0.27, 0.58)).length() < 0.3
			return shaft or tip or balls
		4:
			var crust: bool = p.y < -0.62 and p.y > -0.85 and absf(p.x) < 0.72
			var slice: bool = p.y >= -0.62 and p.y < 0.9 and absf(p.x) < (0.9 - p.y) * 0.44
			var holes: bool = (p - Vector2(-0.2, -0.3)).length() < 0.11 or (p - Vector2(0.22, -0.1)).length() < 0.11 or (p - Vector2(0.0, 0.3)).length() < 0.1
			return crust or (slice and not holes)
		5:
			var head: bool = (p - Vector2(0, 0.15)).length() < 0.68
			var ears: bool = p.y < -0.2 and p.y > -0.9 and (absf(absf(p.x) - 0.45) < (p.y + 0.9) * 0.35)
			var face: bool = (p - Vector2(-0.26, 0.05)).length() < 0.1 or (p - Vector2(0.26, 0.05)).length() < 0.1 or (absf(p.x) < 0.07 and absf(p.y - 0.33) < 0.05)
			return (head or ears) and not face
		6:
			var dome: bool = (p - Vector2(0, -0.2)).length() < 0.6
			var sheet: bool = absf(p.x) < 0.6 and p.y >= -0.2 and p.y < 0.7 + 0.1 * sin(p.x * 16.0)
			var holes2: bool = (p - Vector2(-0.22, -0.25)).length() < 0.11 or (p - Vector2(0.22, -0.25)).length() < 0.11 or (p - Vector2(0, 0.05)).length() < 0.09
			return (dome or sheet) and not holes2
	return true


## Una forma buffa al posto della galassia: i cubetti la riempiono.
func _make_shape(shape: int) -> void:
	var palette: Array = PALETTES[_rng.randi_range(0, PALETTES.size() - 1)]
	var core: Color = palette[0]
	var rim: Color = palette[1]
	_glow = core.lerp(rim, 0.5)
	for i: int in COUNT:
		if i % 8 == 0:
			_home[i] = Vector2(_rng.randf_range(-2.2, 2.2), _rng.randf_range(-2.6, 2.6))
			_color[i] = Color(0.75, 0.82, 1.0, _rng.randf_range(0.25, 0.6))
			_side[i] = _rng.randf_range(1.5, 2.5)
			continue
		var p := Vector2.ZERO
		for attempt: int in 200:
			p = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
			if _inside(shape, p):
				break
		_home[i] = p * 0.9
		_color[i] = Color(core.lerp(rim, _rng.randf()), _rng.randf_range(0.8, 1.0))
		_side[i] = _rng.randf_range(4.0, 6.5)


## Una galassia nuova: quanti bracci, quanto si avvolgono, che colori.
func _make_galaxy() -> void:
	var arms: int = _rng.randi_range(2, 5)
	var twist: float = _rng.randf_range(2.4, 5.2) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var palette: Array = PALETTES[_rng.randi_range(0, PALETTES.size() - 1)]
	var core: Color = palette[0]
	var rim: Color = palette[1]
	_glow = core.lerp(rim, 0.5)
	for i: int in COUNT:
		if i % 8 == 0:
			# Stelle sparse sullo sfondo.
			_home[i] = Vector2(_rng.randf_range(-2.2, 2.2), _rng.randf_range(-2.6, 2.6))
			_color[i] = Color(0.75, 0.82, 1.0, _rng.randf_range(0.25, 0.6))
			_side[i] = _rng.randf_range(1.5, 2.5)
			continue
		var t: float = sqrt(_rng.randf())
		var angle: float = float(i % arms) * TAU / float(arms) + t * twist + _rng.randfn(0.0, 0.22)
		_home[i] = Vector2(cos(angle), sin(angle)) * t
		var tint: Color = core.lerp(rim, clampf(t * 1.2 + _rng.randf_range(-0.15, 0.15), 0.0, 1.0))
		_color[i] = Color(tint, _rng.randf_range(0.75, 1.0))
		_side[i] = lerpf(7.5, 3.0, t) * _rng.randf_range(0.8, 1.4)


func _target(i: int, scale_px: float) -> Vector2:
	if i % 8 == 0:
		return size * 0.5 + _home[i] * scale_px * 0.5
	if _shape > 0:
		# Le forme stanno dritte e dondolano appena.
		return _center + _home[i].rotated(sin(_spin * 9.0) * 0.06) * scale_px
	var h: Vector2 = _home[i].rotated(_spin)
	return _center + Vector2(h.x, h.y * SQUASH) * scale_px


## Big Bang nel punto toccato.
func bang(at: Vector2, forced: int = -1) -> void:
	_center = at
	# Ogni tocco una forma diversa dalla precedente; ogni tanto torna la galassia.
	var next: int = _rng.randi_range(0, SHAPES.size() - 2)
	_shape = next if next < _shape else next + 1
	if forced >= 0:
		_shape = forced
	shape_name = SHAPES[_shape]
	if _shape == 0:
		_make_galaxy()
	else:
		_make_shape(_shape)
	for i: int in COUNT:
		_pos[i] = at
		_vel[i] = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(150.0, 950.0)
	_flash = 1.0
	universes += 1
	universe_born.emit(universes)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		bang((event as InputEventMouseButton).position)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or size.x < 2.0:
		return
	var step: float = minf(delta, 0.05)
	var scale_px: float = minf(size.x, size.y) * 0.46
	if not _placed:
		_placed = true
		_center = size * 0.5
		for i: int in COUNT:
			_pos[i] = _target(i, scale_px)
			_vel[i] = Vector2.ZERO
	_spin += step * 0.07
	_center = _center.lerp(size * Vector2(0.5, 0.42), step * 0.5)
	_flash = maxf(_flash - step * 1.4, 0.0)
	# Le forme si ricompongono più in fretta della galassia, così si riconoscono subito.
	var pull: float = 16.0 if _shape > 0 else 5.0
	var drag: float = exp(-(5.0 if _shape > 0 else 2.6) * step)
	for i: int in COUNT:
		var v: Vector2 = (_vel[i] + (_target(i, scale_px) - _pos[i]) * pull * step) * drag
		_vel[i] = v
		_pos[i] += v * step
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.014, 0.04))
	# Il dipinto del Big Bang riempie lo schermo, un po' scurito perché scritte e cubetti si leggano.
	var fit: float = maxf(size.x / KEYART.get_width(), size.y / KEYART.get_height())
	var art_size: Vector2 = Vector2(KEYART.get_size()) * fit
	draw_texture_rect(KEYART, Rect2((size - art_size) * Vector2(0.5, 0.0), art_size), false, Color(0.78, 0.78, 0.85))
	var glow: float = minf(size.x, size.y) * 0.42
	for k: int in 7:
		draw_circle(_center, glow * (1.0 - 0.13 * k), Color(_glow, 0.012 + 0.006 * k))
	for i: int in COUNT:
		var s: float = _side[i]
		draw_rect(Rect2(_pos[i] - Vector2(s, s) * 0.5, Vector2(s, s)), _color[i])
	if _flash > 0.0:
		draw_circle(_center, (1.0 - _flash) * size.length() * 0.7 + 12.0, Color(1.0, 0.95, 0.82, _flash * 0.55))
