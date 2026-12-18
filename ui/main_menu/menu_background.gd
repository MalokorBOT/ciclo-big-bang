class_name MenuBackground
extends Control
## Lo sfondo del menu: una galassia di cubetti che ruota. Ogni tocco è un Big Bang: tutto parte dal punto toccato,
## esplode e si raccoglie in una galassia nuova, con bracci e colori diversi. Solo grafica, niente simulazione.

signal universe_born(count: int)

const COUNT: int = 640
const SQUASH: float = 0.62
const PALETTES: Array[Array] = [
	[Color("ffe2a8"), Color("7cc4ff")], [Color("fff0c9"), Color("c38bff")], [Color("ffd9b0"), Color("7fdc8a")],
	[Color("ffe9d6"), Color("ff9d5c")], [Color("e8f4ff"), Color("5fe0d0")],
]

var universes: int = 0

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
	var h: Vector2 = _home[i].rotated(_spin)
	return _center + Vector2(h.x, h.y * SQUASH) * scale_px


## Big Bang nel punto toccato.
func bang(at: Vector2) -> void:
	_center = at
	_make_galaxy()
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
	var drag: float = exp(-2.6 * step)
	for i: int in COUNT:
		var v: Vector2 = (_vel[i] + (_target(i, scale_px) - _pos[i]) * 5.0 * step) * drag
		_vel[i] = v
		_pos[i] += v * step
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.014, 0.04))
	var glow: float = minf(size.x, size.y) * 0.42
	for k: int in 7:
		draw_circle(_center, glow * (1.0 - 0.13 * k), Color(_glow, 0.03 + 0.012 * k))
	for i: int in COUNT:
		var s: float = _side[i]
		draw_rect(Rect2(_pos[i] - Vector2(s, s) * 0.5, Vector2(s, s)), _color[i])
	if _flash > 0.0:
		draw_circle(_center, (1.0 - _flash) * size.length() * 0.7 + 12.0, Color(1.0, 0.95, 0.82, _flash * 0.55))
