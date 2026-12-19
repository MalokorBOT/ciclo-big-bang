extends Node
## Catture del menu principale: casa, Big Bang al tocco, nuova partita, come si gioca, opzioni.
## Avvio (con finestra): godot --path . --resolution 390x844 res://tests/menu_shot.tscn -- cartella_di_uscita

var _frame: int = 0
var _menu: MainMenu
var _out: String = "user://"


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	Cosmos.persistent = false
	Cosmos.reset_everything()
	var world: Node = (load("res://world/solar_system.tscn") as PackedScene).instantiate()
	add_child(world)
	_menu = (world.get_node("Hud") as Hud).get("_intro") as MainMenu


func _process(_delta: float) -> void:
	_frame += 1
	match _frame:
		40: _save("1_menu")
		41: _menu.background.bang(Vector2(160, 80), 3)
		55: _save("2_big_bang")
		150: _save("3_galassia_nuova")
		151: _menu.call("_show", &"config")
		156: _save("4_nuova_partita")
		157: _menu.call("_show", &"how")
		162: _save("5_come_si_gioca")
		163: _menu.call("_show", &"options")
		168: _save("6_opzioni")
		169: _menu.call("_show", &"friends")
		174: _save("7_con_gli_amici")
		175: _menu.net.create_room("Prova")
		200: _menu.net.set_color(2)
		215: _save("8_stanza")
		220: get_tree().quit()


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, shot])
