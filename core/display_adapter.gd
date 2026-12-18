extends Node
## Autoload "DisplayAdapter": adatta interfaccia e camere a schermo orizzontale (PC)
## e verticale (telefono). Non contiene logica di gioco.

signal orientation_changed(portrait: bool)

## Ingrandimento dell'interfaccia quando lo schermo è verticale.
const PORTRAIT_UI_SCALE: float = 2.2

var is_portrait: bool = false


func _ready() -> void:
	get_window().size_changed.connect(_update)
	_update()


## Le camere 3D chiamano questa funzione per restare inquadrate in entrambi gli orientamenti.
func apply_to_camera(camera: Camera3D) -> void:
	camera.keep_aspect = Camera3D.KEEP_WIDTH if is_portrait else Camera3D.KEEP_HEIGHT


func _update() -> void:
	var size: Vector2i = get_window().size
	var portrait: bool = size.y > size.x
	get_window().content_scale_factor = PORTRAIT_UI_SCALE if portrait else 1.0
	if portrait != is_portrait:
		is_portrait = portrait
		orientation_changed.emit(portrait)
