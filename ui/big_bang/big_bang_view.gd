class_name BigBangView
extends Control
## Mostra il Big Bang simulato: gas che si espande, la gravità che lo addensa, le prime stelle che esplodono
## e fabbricano gli elementi pesanti, poi le stelle di oggi. Legge un BigBangSim, non calcola nulla.
## Un tocco salta l'animazione.

const DURATION: float = 12.0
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


func skip() -> void:
	_time = DURATION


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
	var fade: float = 1.0 - smoothstep(0.9, 1.0, u)
	draw_rect(Rect2(Vector2.ZERO, size), Color(BACKGROUND, fade))
	var center: Vector2 = size * 0.5
	var k: float = minf(size.x, size.y) / 230.0
	# Tempo della simulazione (0..1): l'universo si espande e la gravità addensa il gas; poi il collasso nelle stelle.
	var t: float = clampf((u - 0.04) / 0.66, 0.0, 1.0)
	var grow: float = 0.06 + 0.94 * BigBangSim.expansion(t)
	var fall: float = smoothstep(0.7, 0.86, u)
	var cube: float = maxf(2.0, 3.2 * k)
	var gas: Color = BigBangSim.ELEMENT_COLORS[BigBangSim.Element.GAS]
	for i: int in BigBangSim.FRAGMENTS:
		var p: Vector2 = _birth.position_at(i, t) * grow
		# Tutto nasce gas; un frammento prende il colore del suo elemento quando un'esplosione lo arricchisce.
		var born: float = _birth.enriched_at[i]
		var color: Color = gas
		var spark: float = 0.0
		if born >= 0.0 and t >= born:
			color = BigBangSim.ELEMENT_COLORS[_birth.element[i]]
			spark = 1.0 - smoothstep(0.0, 0.06, t - born)
			color = color.lerp(Color.WHITE, spark)
		var alpha: float = fade
		var s: int = _birth.system_of[i]
		if s >= 0:
			p = p.lerp(_birth.system_position[s], fall * fall)
			alpha *= 1.0 - 0.75 * fall
		else:
			alpha *= 1.0 - 0.6 * fall
		color = Color.WHITE.lerp(color, smoothstep(0.03, 0.14, u))
		var at: Vector2 = center + p * k
		var side: float = cube * (1.0 + 0.8 * spark)
		draw_rect(Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), Color(color, alpha))
	# Le esplosioni delle prime stelle: un lampo e un'onda che si allarga.
	for b: Dictionary in _birth.blasts:
		var age: float = (t - (b["time"] as float)) / 0.07
		if age < 0.0 or age > 1.0 or t >= 1.0:
			continue
		var at: Vector2 = center + (b["at"] as Vector2) * grow * k
		var tint: Color = [Color(0.7, 0.85, 1.0), Color(0.6, 1.0, 0.6), Color(1.0, 0.7, 0.5)][b["kind"] as int]
		draw_circle(at, (3.0 + 5.0 * (1.0 - age)) * maxf(k, 0.8), Color(1, 1, 1, (1.0 - age) * fade))
		draw_arc(at, (b["radius"] as float) * grow * k * age, 0.0, TAU, 28, Color(tint, (1.0 - age) * 0.8 * fade), 1.5)
	# Il lampo iniziale.
	var flash: float = 1.0 - smoothstep(0.0, 0.1, u)
	if flash > 0.0:
		draw_circle(center, (8.0 + 220.0 * u / 0.1) * k, Color(1.0, 0.97, 0.9, flash))
	# Le stelle di oggi si accendono dove la materia è collassata.
	var lit: float = smoothstep(0.74, 0.9, u)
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
	var caption: String = "Big Bang: all'inizio c'è solo gas, idrogeno ed elio."
	var first_blast: float = (_birth.blasts[0]["time"] as float) if not _birth.blasts.is_empty() else 0.3
	if u > 0.72:
		caption = "Dalla polvere di stelle nascono le stelle di oggi e i loro pianeti."
	elif t >= first_blast:
		caption = "Le prime stelle esplodono e fabbricano gli elementi pesanti."
	elif u > 0.12:
		caption = "Lo spazio si espande. La gravità addensa il gas dove è più fitto."
	var width: float = size.x - 40.0
	draw_multiline_string(_font, Vector2(20.0, size.y * 0.22), caption, HORIZONTAL_ALIGNMENT_CENTER, width, 19, 2, Color(1, 1, 1, fade))
	# Legenda: ogni elemento scritto nel suo colore; quelli pesanti compaiono quando le stelle li fabbricano.
	var slot: float = minf(width / BigBangSim.Element.size(), 78.0)
	var x: float = size.x * 0.5 - slot * BigBangSim.Element.size() * 0.5
	for e: int in BigBangSim.Element.size():
		var shown: float = fade if e == 0 else fade * smoothstep(first_blast, first_blast + 0.1, t)
		draw_string(_font, Vector2(x + e * slot, size.y * 0.22 + 52.0), BigBangSim.ELEMENT_NAMES[e],
			HORIZONTAL_ALIGNMENT_CENTER, slot, 14, Color(BigBangSim.ELEMENT_COLORS[e], shown))
