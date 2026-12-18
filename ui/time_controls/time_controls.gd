class_name TimeControls
extends PanelContainer
## Barra del tempo: Pausa, x1, x4, x16 (single player) e cambio modalità Locale/Universale.
## Solo interfaccia: legge e comanda l'autoload Sim, non contiene logica di simulazione.

const SPEED_LABELS: Array[String] = ["Pausa", "x1", "x4", "x16"]
const DAYS_PER_YEAR: float = 365.25

var _speed_buttons: Array[Button] = []

@onready var _buttons_row: HBoxContainer = %ButtonsRow
@onready var _mode_button: Button = %ModeButton
@onready var _time_label: Label = %TimeLabel


func _ready() -> void:
	for i: int in SimClock.SPEEDS.size():
		var button := Button.new()
		button.text = SPEED_LABELS[i]
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(76, 52)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(Sim.set_speed.bind(SimClock.SPEEDS[i]))
		_buttons_row.add_child(button)
		_speed_buttons.append(button)
	_mode_button.pressed.connect(_toggle_mode)
	Sim.speed_changed.connect(func(_speed: float) -> void: _refresh())
	Sim.mode_changed.connect(func(_mode: SimClock.Mode) -> void: _refresh())
	_refresh()


func _process(_delta: float) -> void:
	var days: float = Sim.clock.time_days
	_time_label.text = "Giorno %s · Anno %.2f" % [_thousands(floori(days)), days / DAYS_PER_YEAR]


func _toggle_mode() -> void:
	var universal: bool = Sim.clock.mode == SimClock.Mode.UNIVERSAL
	Sim.set_mode(SimClock.Mode.LOCAL if universal else SimClock.Mode.UNIVERSAL)


func _refresh() -> void:
	var universal: bool = Sim.clock.mode == SimClock.Mode.UNIVERSAL
	_mode_button.text = "Universo condiviso" if universal else "Single player"
	for i: int in _speed_buttons.size():
		_speed_buttons[i].disabled = universal
		_speed_buttons[i].set_pressed_no_signal(not universal and is_equal_approx(Sim.clock.speed, SimClock.SPEEDS[i]))


static func _thousands(value: int) -> String:
	var text: String = str(value)
	var out: String = ""
	for i: int in text.length():
		if i > 0 and (text.length() - i) % 3 == 0:
			out += "."
		out += text[i]
	return out
