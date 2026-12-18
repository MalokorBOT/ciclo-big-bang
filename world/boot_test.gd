extends Node3D
## Scena di prova dei Task 1–2: valida progetto, build Web e orologio della simulazione.
## La sfera compie un giro ogni 30.000 anni simulati (30 secondi a x1): la sua posizione dipende solo dal tempo,
## quindi in modalità "Universo condiviso" è identica su ogni dispositivo.
## Verrà sostituita da world/solar_system.tscn al Task 3.

const YEARS_PER_TURN: float = 30000.0

var _taps: int = 0
var _steps_seen: int = 0
var _sphere_material: StandardMaterial3D

@onready var _sphere: MeshInstance3D = $Sphere
@onready var _info: Label = $UI/Info
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_sphere_material = StandardMaterial3D.new()
	_sphere_material.albedo_color = Color("e0a050")
	_sphere_material.roughness = 0.7
	_sphere.material_override = _sphere_material
	DisplayAdapter.orientation_changed.connect(func(_portrait: bool) -> void: DisplayAdapter.apply_to_camera(_camera))
	DisplayAdapter.apply_to_camera(_camera)
	Sim.stepped.connect(func(_step: int, _time: float) -> void: _steps_seen += 1)


func _process(_delta: float) -> void:
	_sphere.rotation.y = fposmod(Sim.clock.time_years, YEARS_PER_TURN) / YEARS_PER_TURN * TAU
	_info.text = "Il Ciclo del Big Bang  v%s\n%d FPS · %s · %s\nPasso %d · seme %d · controllo %d\nTocchi: %d" % [
		ProjectSettings.get_setting("application/config/version"),
		Engine.get_frames_per_second(),
		OS.get_name(),
		RenderingServer.get_current_rendering_method(),
		Sim.clock.step_index,
		Sim.universe_seed,
		SimRandom.make(42, "genoma").randi(),
		_taps,
	]


func _unhandled_input(event: InputEvent) -> void:
	# Con emulate_mouse_from_touch il tocco arriva anche come mouse: un solo percorso di input.
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		_taps += 1
		_sphere_material.albedo_color = Color.from_hsv(randf(), 0.6, 0.95)
