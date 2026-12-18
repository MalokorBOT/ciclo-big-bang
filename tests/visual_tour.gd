extends Node
## Giro di prova per le catture video: fa scorrere un ciclo intero a x16 e inquadra i pianeti.
## Avvio: godot --path . --write-movie cartella/f.png --fixed-fps 30 --quit-after 1100 res://tests/visual_tour.tscn

var _frame: int = 0
var _world: Node


func _ready() -> void:
	Cosmos.persistent = false
	_world = (load("res://world/solar_system.tscn") as PackedScene).instantiate()
	add_child(_world)
	(_world.get_node("Hud") as Hud).close_intro()
	Sim.set_speed(16.0)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame % 30 == 0 and Sim.clock.speed < 16.0:
		Sim.set_speed(16.0)
	match _frame:
		150: _world.call("_focus", 0)
		420: _world.call("_focus", 1)
		760: _world.call("_focus", -1)
