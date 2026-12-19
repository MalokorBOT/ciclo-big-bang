class_name MenuScreen
extends Control
## Lo schermo del menu: una cornice di metallo con dentro MenuBackground (il sistema solare animato; ogni tocco è un
## Big Bang). Solo grafica.

var background: MenuBackground


func _init() -> void:
	background = MenuBackground.new()
	background.framed = true
	background.clip_contents = true
	add_child(background)
	custom_minimum_size = Vector2(0, 208)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and background != null:
		background.position = Vector2(16, 14)
		background.size = size - Vector2(32, 28)


func _draw() -> void:
	MenuPlate.plate(self, Rect2(Vector2.ZERO, size), Color(0.72, 0.76, 0.8), Color(1, 1, 1, 0.12), 16.0)
	# Il bordo scuro dello schermo dentro la cornice.
	var inner := Rect2(Vector2(11, 9), size - Vector2(22, 18))
	draw_colored_polygon(MenuPlate.round_points(inner, 14.0), Color(0.02, 0.03, 0.04))
