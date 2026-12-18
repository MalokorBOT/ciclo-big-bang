class_name BigBangView
extends Control
## Mostra il Big Bang simulato: i frammenti esplodono dal centro, si disperdono in modo non uniforme
## e dove sono più fitti collassano in stelle. Legge un BigBangSim, non calcola nulla.
## Un tocco salta l'animazione.

const DURATION: float = 9.0
const BACKGROUND := Color(0.01, 0.01, 0.04)

var _birth: BigBangSim
var _kinds: PackedInt32Array = PackedInt32Array()
var _time: float = DURATION
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = ThemeDB.fallback_font


func play(birth: BigBangSim, star_kinds: PackedInt32Array) -> void:
	_birth = birth
	_kinds = star_kinds
	_time = 0.0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func is_playing() -> bool:
	return visible


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed() and _time > 0.6:
		_time = DURATION


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _time >= DURATION:
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	queue_redraw()


func _draw() -> void:
	if _birth == null:
		return
	var u: float = _time / DURATION
	var fade: float = 1.0 - smoothstep(0.88, 1.0, u)
	draw_rect(Rect2(Vector2.ZERO, size), Color(BACKGROUND, fade))
	var center: Vector2 = size * 0.5
	var k: float = minf(size.x, size.y) / 230.0
	# Prima il volo libero (rallenta piano), poi il collasso verso le stelle.
	var out: float = 1.0 - pow(1.0 - clampf(u / 0.5, 0.0, 1.0), 2.5)
	var fall: float = smoothstep(0.52, 0.82, u)
	var cube: float = maxf(2.0, 3.2 * k)
	for i: int in BigBangSim.FRAGMENTS:
		var p: Vector2 = _birth.free_position[i] * out
		var color: Color = BigBangSim.ELEMENT_COLORS[_birth.element[i]]
		var alpha: float = fade
		var s: int = _birth.system_of[i]
		if s >= 0:
			p = p.lerp(_birth.system_position[s], fall * fall)
			alpha *= 1.0 - 0.75 * fall
		else:
			alpha *= 1.0 - 0.6 * fall
		# All'inizio tutto è bianco incandescente, poi ogni elemento prende il suo colore.
		color = Color.WHITE.lerp(color, smoothstep(0.05, 0.3, u))
		var at: Vector2 = center + p * k
		draw_rect(Rect2(at - Vector2(cube, cube) * 0.5, Vector2(cube, cube)), Color(color, alpha))
	# Il lampo iniziale.
	var flash: float = 1.0 - smoothstep(0.0, 0.12, u)
	if flash > 0.0:
		draw_circle(center, (8.0 + 220.0 * u / 0.12) * k, Color(1.0, 0.97, 0.9, flash))
	# Le stelle si accendono dove la materia è collassata.
	var lit: float = smoothstep(0.62, 0.85, u)
	if lit > 0.0:
		for s: int in _birth.system_position.size():
			var kind: int = _kinds[s] if s < _kinds.size() else StarCatalog.Kind.YELLOW_DWARF
			var radius: float = (2.0 + 3.0 * StarCatalog.INFO[kind]["size"]) * lit * maxf(k, 0.8)
			var at: Vector2 = center + _birth.system_position[s] * k
			if kind == StarCatalog.Kind.BLACK_HOLE:
				draw_circle(at, radius + 2.0, Color(StarCatalog.color(kind), fade))
				draw_circle(at, radius, Color(0, 0, 0, fade))
			else:
				draw_circle(at, radius * 2.2, Color(StarCatalog.color(kind), 0.18 * fade))
				draw_circle(at, radius, Color(StarCatalog.color(kind), fade))
	var caption: String = "Big Bang"
	if u > 0.62:
		caption = "Dove la materia è più fitta nascono le stelle."
	elif u > 0.18:
		caption = "La materia vola via, ma non in modo uniforme."
	var width: float = size.x - 40.0
	draw_string(_font, Vector2(20.0, size.y * 0.24), caption, HORIZONTAL_ALIGNMENT_CENTER, width, 20, Color(1, 1, 1, fade))
	if u > 0.18:
		# Legenda: ogni elemento scritto nel suo colore.
		var slot: float = minf(width / BigBangSim.Element.size(), 78.0)
		var x: float = size.x * 0.5 - slot * BigBangSim.Element.size() * 0.5
		for e: int in BigBangSim.Element.size():
			draw_string(_font, Vector2(x + e * slot, size.y * 0.24 + 26.0), BigBangSim.ELEMENT_NAMES[e],
				HORIZONTAL_ALIGNMENT_CENTER, slot, 14, Color(BigBangSim.ELEMENT_COLORS[e], fade))
