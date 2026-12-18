extends Node
## Catture della vista della superficie: mondi diversi, senza vita e con l'ecosistema.
## Avvio (con finestra): godot --path . --resolution 390x844 res://tests/surface_shot.tscn -- cartella_di_uscita
## Per avere subito l'ecosistema in vista, la vita viene seminata a mano sul pianeta più adatto (solo in questa prova).

var _frame: int = 0
var _world: Node
var _hud: Hud
var _out: String = "user://"
var _targets: Array[int] = []
var _next: int = 0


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
	Sim.set_speed(16.0)


func _process(_delta: float) -> void:
	_frame += 1
	(_hud.get("_big_bang") as BigBangView).skip()
	if _frame == 240:
		# Un mondo di ogni tipo: il più bagnato, il più caldo, il più freddo, un gigante.
		var sim: SolarSystemSim = Cosmos.sim
		var wet: int = 0
		var hot: int = 0
		var cold: int = 0
		var giant: int = -1
		for i: int in sim.planets.size():
			var p: PlanetState = sim.planets[i]
			if p.data.is_giant():
				giant = i
				continue
			if p.ocean > sim.planets[wet].ocean or sim.planets[wet].data.is_giant():
				wet = i
			if p.mean_temperature_k > sim.planets[hot].mean_temperature_k or sim.planets[hot].data.is_giant():
				hot = i
			if p.mean_temperature_k < sim.planets[cold].mean_temperature_k or sim.planets[cold].data.is_giant():
				cold = i
		_targets = [wet, hot, cold]
		if giant >= 0:
			_targets.append(giant)
		Sim.set_speed(1.0)
	if _frame >= 250 and _next < _targets.size():
		var phase: int = (_frame - 250) % 60
		if phase == 0:
			_world.call("_focus", _targets[_next])
			_world.call("_on_surface_requested")
		elif phase == 50:
			_shot("mondo_%d" % _next)
			_next += 1
			if _next == _targets.size():
				_seed_life()
				_frame = 1000
	match _frame:
		1700:
			var best: int = 0
			var most: float = -1.0
			for i: int in Cosmos.sim.planets.size():
				var total: float = 0.0
				for c: Colony in Cosmos.sim.planets[i].colonies:
					total += (c.biomass + c.grazers * 3.0 + c.hunters * 6.0) if c != null else 0.0
				if Cosmos.sim.planets[i].data.is_giant():
					total *= 0.05
				if total > most:
					most = total
					best = i
			Sim.set_speed(1.0)
			_world.call("_focus", best)
			_world.call("_on_surface_requested")
		1760: _shot("vita_1")
		1765: (_world.get("_surface") as SurfaceView).set("_distance", 20.0)
		1790: _shot("vita_da_vicino")
		1795:
			var surface := _world.get("_surface") as SurfaceView
			var c: Colony = surface.planet.colonies[surface.plate]
			print("regione ", surface.plate, " produttori ", c.biomass, " pascolatori ", c.grazers, " predatori ", c.hunters, " fps ", Engine.get_frames_per_second())
			_hud.visible = false
		1800: _shot("vita_senza_pannello")
		1810: get_tree().quit()


func _seed_life() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for p: PlanetState in Cosmos.sim.planets:
		for plate: int in PlanetState.PLATES:
			if p.colonies[plate] == null and p.detached[plate] == 0 and p.suitability[plate] > 0.2:
				var g: Genome = Genome.random(rng)
				LifeChemistry.adapt(g, p, plate, rng)
				p.colonies[plate] = Colony.new(g, 0.6, 1.0)
				p.life_alive = true
	Sim.set_speed(16.0)


func _shot(name_: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name_])
