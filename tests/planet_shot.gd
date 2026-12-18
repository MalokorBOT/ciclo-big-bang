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
	var count: int = Cosmos.sim.planets.size()
	match _frame:
		5:
			# Cerca il sistema con più pianeti tra quelli raggiungibili.
			var best: int = Cosmos.view_index
			var most: int = count
			for s: StarSystemState in Cosmos.galaxy.systems:
				var n: int = Cosmos.galaxy.build_system_data(s.index).planets.size()
				if n > most:
					most = n
					best = s.index
			Cosmos.travel_to(best)
		120: _shot("sistema")
		130: _world.call("_focus", 0)
		330: _shot("pianeta_1")
		340: _world.call("_focus", count / 2)
		540: _shot("pianeta_di_mezzo")
		550: _world.call("_on_surface_requested")
		760:
			_shot("superficie")
			var views: Array = _world.get("_planet_views")
			print("cubetti fini sotto la camera: ", (views[count / 2] as PlanetView).patch_voxels(), " · triangoli del terreno ", (views[count / 2] as PlanetView).triangle_count(), " · fps ", Engine.get_frames_per_second())
		770: _world.call("_focus", count - 1)
		970: _shot("pianeta_esterno")
		980: _find_life()
		2400: _shot("pianeta_con_vita")
		2410: _world.call("_on_surface_requested")
		2640: _shot("superficie_con_vita")
		2650: get_tree().quit()


## Semina la vita sul pianeta più adatto e lo inquadra, per vedere gli esseri.
func _find_life() -> void:
	var best: int = 0
	for i: int in Cosmos.sim.planets.size():
		if Cosmos.sim.planets[i].window_strength > Cosmos.sim.planets[best].window_strength:
			best = i
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var p: PlanetState = Cosmos.sim.planets[best]
	for plate: int in PlanetState.PLATES:
		if p.suitability[plate] > 0.3 and p.colonies[plate] == null:
			p.colonies[plate] = Colony.new(Genome.random(rng), 0.6, 1.0)
	p.life_alive = true
	Sim.set_speed(1.0)
	_world.call("_focus", best)


func _shot(name_: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name_])
