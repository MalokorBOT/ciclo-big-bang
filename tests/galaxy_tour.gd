extends Node
## Giro di prova con catture: gioca da solo a x16 e salva alcune immagini (sistema, mappa, viaggio).
## Avvio (con finestra): godot --path . res://tests/galaxy_tour.tscn -- cartella_di_uscita

const SHOTS: Dictionary[int, String] = {
	20: "01_intro", 200: "02_sistema", 420: "03_pianeta", 700: "04_mappa", 1500: "05_mappa_piu_tardi",
	1900: "06_dopo_viaggio", 2600: "07_mappa_fine", 3300: "08_sistema_fine",
}

var _frame: int = 0
var _world: Node
var _hud: Hud
var _out: String = "user://tour"


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	Cosmos.persistent = false
	Cosmos.reset_everything()
	_world = (load("res://world/solar_system.tscn") as PackedScene).instantiate()
	add_child(_world)
	_hud = _world.get_node("Hud") as Hud


func _process(_delta: float) -> void:
	_frame += 1
	if _frame > 30 and _frame % 30 == 0 and Sim.clock.speed < 16.0:
		Sim.set_speed(16.0)
	match _frame:
		30: _hud.close_intro()
		300: _world.call("_focus", 1)
		600: _hud.set_map_open(true)
		1700:
			# Prova un viaggio verso il primo sistema raggiungibile.
			for s: StarSystemState in Cosmos.galaxy.systems:
				if s.index != Cosmos.view_index and Cosmos.galaxy.can_travel_to(s.index):
					_world.call("_on_travel_requested", s.index)
					break
			_hud.set_map_open(false)
		2500: _hud.set_map_open(true)
		3200: _hud.set_map_open(false)
	if SHOTS.has(_frame):
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, SHOTS[_frame]])
	if _frame > 3320:
		get_tree().quit()
