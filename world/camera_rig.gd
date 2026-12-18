class_name CameraRig
extends Node3D
## Camera orbitale: ruota attorno a un bersaglio, zoom con rotella o pinch.
## Mouse: trascina per ruotare, rotella per lo zoom. Touch: un dito ruota, due dita zoom.
## Albero: CameraRig (Node3D) > Camera3D.

signal tapped(screen_position: Vector2)

const SURFACE_FOV: float = 34.0

@export var min_distance: float = 1.6
@export var max_distance: float = 30.0
@export var rotate_speed: float = 0.006
@export var follow_smoothing: float = 6.0

var target: Node3D = null
var distance: float = 15.0
var yaw: float = 0.5
var pitch: float = -0.75

var _camera: Camera3D
var _touches: Dictionary = {}  # indice -> posizione
var _mouse_down: bool = false
var _drag_travel: float = 0.0
var _pinch_start_span: float = 0.0
var _pinch_start_distance: float = 0.0
var _wanted_distance: float = 15.0
## 1 = bersaglio appena cambiato (la camera ci arriva con dolcezza), 0 = agganciata.
var _catch_up: float = 0.0
## Sposta l'inquadratura verso l'alto (frazione della distanza) per lasciare spazio al pannello in basso.
var _wanted_lift: float = 0.0
var _lift: float = 0.0
## Raggio del corpo inquadrato: vicino alla superficie la rotazione rallenta, così si esplora con calma.
var surface_radius: float = 0.0


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = 55.0
	_camera.near = 0.01
	_camera.far = 200.0
	add_child(_camera)
	_camera.make_current()
	DisplayAdapter.orientation_changed.connect(func(_portrait: bool) -> void: DisplayAdapter.apply_to_camera(_camera))
	DisplayAdapter.apply_to_camera(_camera)
	_wanted_distance = distance
	_apply()


func camera() -> Camera3D:
	return _camera


func focus_on(node: Node3D, new_distance: float, lift: float = 0.0) -> void:
	if node != target:
		_catch_up = 1.0
	target = node
	_wanted_lift = lift
	_wanted_distance = clampf(new_distance, min_distance, max_distance)


## Porta la camera a una distanza, dentro i limiti attuali.
func zoom_to(new_distance: float) -> void:
	_wanted_distance = clampf(new_distance, min_distance, max_distance)


## Gira la camera per guardare il bersaglio da una direzione (dal centro del bersaglio verso la camera).
func look_from(direction: Vector3) -> void:
	if direction.length() < 0.01:
		return
	var d: Vector3 = direction.normalized()
	pitch = -asin(clampf(d.y, -1.0, 1.0))
	yaw = atan2(d.x, d.z)


func wanted_distance() -> float:
	return _wanted_distance


func _process(delta: float) -> void:
	var t: float = 1.0 - exp(-follow_smoothing * delta)
	if target != null and is_instance_valid(target):
		# Il bersaglio si muove: dopo l'avvicinamento la camera resta agganciata, senza ritardo.
		_catch_up = maxf(0.0, _catch_up - delta * 1.5)
		if _catch_up > 0.0:
			global_position = global_position.lerp(target.global_position, 1.0 - _catch_up * (1.0 - t))
		else:
			global_position = target.global_position
	distance = lerpf(distance, _wanted_distance, t)
	# Vicino alla superficie l'inquadratura si stringe: si guarda dall'alto, senza deformazioni.
	var wide: float = 1.0 if surface_radius <= 0.0 else smoothstep(2.0, 4.5, distance / surface_radius)
	_camera.fov = lerpf(SURFACE_FOV, 55.0, wide)
	_lift = lerpf(_lift, _wanted_lift, t)
	_apply()


func _apply() -> void:
	pitch = clampf(pitch, -1.45, 1.3 if surface_radius > 0.0 else -0.08)
	var offset := Vector3(0.0, 0.0, distance).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	_camera.position = offset
	_camera.look_at(global_position, Vector3.UP)
	_camera.v_offset = -_lift * distance


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = touch.position
			_drag_travel = 0.0
			if _touches.size() == 2:
				_pinch_start_span = _touch_span()
				_pinch_start_distance = _wanted_distance
		else:
			if _touches.size() == 1 and _drag_travel < 12.0:
				tapped.emit(touch.position)
			_touches.erase(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_touches[drag.index] = drag.position
		if _touches.size() == 1:
			_rotate_by(drag.relative)
		elif _touches.size() >= 2 and _pinch_start_span > 1.0:
			_wanted_distance = clampf(_pinch_start_distance * _pinch_start_span / maxf(_touch_span(), 1.0), min_distance, max_distance)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		var button := event as InputEventMouseButton
		if button != null:
			if button.button_index == MOUSE_BUTTON_LEFT:
				_mouse_down = button.pressed
				if button.pressed:
					_drag_travel = 0.0
				elif _drag_travel < 6.0:
					tapped.emit(button.position)
			elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
				_wanted_distance = clampf(_wanted_distance * 0.88, min_distance, max_distance)
			elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
				_wanted_distance = clampf(_wanted_distance * 1.14, min_distance, max_distance)
			return
		var motion := event as InputEventMouseMotion
		if motion != null and _mouse_down:
			_rotate_by(motion.relative)


func _rotate_by(relative: Vector2) -> void:
	_drag_travel += relative.length()
	var slow: float = 1.0
	if surface_radius > 0.0:
		slow = clampf((distance - surface_radius) / (2.0 * surface_radius), 0.06, 1.0)
	yaw -= relative.x * rotate_speed * slow
	pitch -= relative.y * rotate_speed * slow


func _touch_span() -> float:
	var points: Array = _touches.values()
	if points.size() < 2:
		return 0.0
	return (points[0] as Vector2).distance_to(points[1])
