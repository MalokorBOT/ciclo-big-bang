extends Node
## Cattura da vicino dei pianeti senza interfaccia, per giudicare modelli e shader.
## Avvio (con finestra): godot --path . res://tests/planet_shot.tscn -- cartella_di_uscita

var _frame: int = 0
var _world: Node
var _out: String = "user://"


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	Cosmos.persistent = false
	Cosmos.reset_everything()
	_world = (load("res://world/solar_system.tscn") as PackedScene).instantiate()
	add_child(_world)
	var hud := _world.get_node("Hud") as Hud
	hud.close_intro()
	hud.visible = false
	Sim.set_speed(16.0)


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		10: _world.call("_focus", 0)
		200: _shot("pianeta_interno")
		210: _world.call("_focus", 1)
		420: _shot("pianeta_esterno")
		1500: _world.call("_focus", 0)
		1700: _shot("pianeta_interno_piu_tardi")
		1710: get_tree().quit()


func _shot(name_: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name_])
