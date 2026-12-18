extends Node3D
## Task 1 di M1: scena di prova per validare progetto, renderer e build Web.
## Una sfera che ruota, contatore FPS e risposta a tocco/mouse.
## Verrà sostituita da world/solar_system.tscn al Task 3.

@export var spin_speed: float = 0.6
@export var drag_sensitivity: float = 0.008

var _taps: int = 0
var _dragging: bool = false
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


func _process(delta: float) -> void:
	if not _dragging:
		_sphere.rotate_y(spin_speed * delta)
	var size: Vector2i = get_viewport().get_visible_rect().size
	_info.text = "Il Ciclo del Big Bang  v%s\n%d FPS · %s · %s\n%d×%d · tocchi: %d\nTrascina per ruotare, tocca per cambiare colore" % [
		ProjectSettings.get_setting("application/config/version"),
		Engine.get_frames_per_second(),
		OS.get_name(),
		RenderingServer.get_current_rendering_method(),
		size.x, size.y, _taps,
	]


func _unhandled_input(event: InputEvent) -> void:
	# Con emulate_mouse_from_touch il tocco arriva anche come mouse: un solo percorso di input.
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		if button.pressed:
			_taps += 1
			_sphere_material.albedo_color = Color.from_hsv(randf(), 0.6, 0.95)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		_sphere.rotate_y(motion.relative.x * drag_sensitivity)
		_sphere.rotate_x(motion.relative.y * drag_sensitivity)
