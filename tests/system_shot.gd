extends Node
## Catture di un sistema con giganti gassosi e lune, con e senza interfaccia.
## Avvio (con finestra): godot --path . --resolution 390x844 res://tests/system_shot.tscn -- cartella_di_uscita [seme]

var _frame: int = 0
var _world: Node
var _hud: Hud
var _out: String = "user://"
var _giant: int = -1
var _moon: int = -1


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	Cosmos.persistent = false
	Cosmos.reset_everything()
	_world = (load("res://world/solar_system.tscn") as PackedScene).instantiate()
	add_child(_world)
	_hud = _world.get_node("Hud") as Hud
	_hud.close_intro()
	_hud.visible = false
	Sim.set_speed(1.0)


func _process(_delta: float) -> void:
	_frame += 1
	(_hud.get("_big_bang") as BigBangView).skip()
	match _frame:
		5:
			# Cerca il sistema raggiungibile con un gigante gassoso e più lune.
			var best: int = Cosmos.view_index
			var most: int = -1
			for s: StarSystemState in Cosmos.galaxy.systems:
				if not Cosmos.galaxy.can_travel_to(s.index) and s.index != Cosmos.view_index:
					continue
				var score: int = 0
				for p: PlanetData in Cosmos.galaxy.build_system_data(s.index).planets:
					score += 10 if p.kind == PlanetData.Kind.GAS_GIANT else (4 if p.is_giant() else 0)
					score += 3 if p.rings else 0
					score += 2 if p.parent >= 0 else 0
				if score > most:
					most = score
					best = s.index
			if best != Cosmos.view_index:
				Cosmos.travel_to(best)
		60:
			var planets: Array[PlanetState] = Cosmos.sim.planets
			for i: int in planets.size():
				if planets[i].data.is_giant() and (_giant < 0 or planets[i].data.rings):
					_giant = i
			for i: int in planets.size():
				if planets[i].data.parent == _giant and _moon < 0:
					_moon = i
			print("sistema ", Cosmos.current_system().display_name, " corpi ", planets.size(), " gigante ", _giant, " luna ", _moon)
		150: _shot("1_sistema")
		160: _world.call("_focus", maxi(_giant, 0))
		360: _shot("2_gigante")
		370: _world.call("_on_surface_requested")
		560: _shot("3_gigante_da_vicino")
		570: _world.call("_focus", maxi(_moon, 0))
		770: _shot("4_luna")
		780:
			_hud.visible = true
			_world.call("_focus", maxi(_giant, 0))
		980: _shot("5_gigante_hud")
		990: _world.call("_focus", maxi(_moon, 0))
		1190: _shot("6_luna_hud")
		1200: _world.call("_focus", -1)
		1400: _shot("7_sistema_hud")
		1410: get_tree().quit()


func _shot(label: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, label])
