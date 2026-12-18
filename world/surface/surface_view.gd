class_name SurfaceView
extends Node3D
## Una regione di un pianeta vista da vicino: terreno, mari, ghiacci, lava e il suo ecosistema.
## Solo grafica: legge lo stato della regione (PlanetState) e lo disegna, non calcola nulla.
##
## Il terreno è una mappa di altezze generata dal seme del pianeta e della regione (sempre uguale per lo stesso mondo).
## Quanta parte è sommersa, ghiacciata o coperta di lava viene dalla simulazione: se la regione è per il 60% mare,
## il 60% più basso del terreno sta sott'acqua. La vita sta dove il suo mezzo esiste: in mare, sulla terra,
## nella lava o nell'aria. Produttori fermi, pascolatori che vagano, predatori che li inseguono.

const CELLS: int = 112
const CELL: float = 1.6
const RELIEF: float = 38.0
const LAYER: int = 2
const ORIGIN := Vector3(0.0, -4000.0, 0.0)
const MAX_PRODUCERS: int = 220
const MAX_GRAZERS: int = 40
const MAX_HUNTERS: int = 16
const MIN_DISTANCE: float = 14.0
const MAX_DISTANCE: float = 80.0
const PITCH: float = 0.8

enum Fluid { NONE, WATER, METHANE, LAVA }

var planet: PlanetState
var plate: int = -1

var _camera: Camera3D
var _light: DirectionalLight3D
var _environment: Environment
var _terrain: MeshInstance3D
var _sea: MeshInstance3D
var _sea_material: StandardMaterial3D
var _swarms: Array[MultiMeshInstance3D] = []
var _heights := PackedFloat32Array()
var _rank := PackedFloat32Array()
var _patch := PackedFloat32Array()
var _signature: String = ""
var _fluid: int = Fluid.NONE
var _sea_height: float = 0.0
var _covered: float = 0.0
var _giant: bool = false
var _spots: Array[Vector2] = []
var _animals: Array[Array] = [[], []]
var _animal_genomes: Array = [null, null, null]
var _rng := RandomNumberGenerator.new()
var _target := Vector2.ZERO
var _distance: float = 58.0
var _yaw: float = 0.6
var _touches: Dictionary[int, Vector2] = {}
var _pinch_span: float = 0.0
var _pinch_distance: float = 0.0
var _mouse_down: bool = false
var _previous_camera: Camera3D
var _clock: float = 0.0


func _ready() -> void:
	position = ORIGIN
	visible = false
	set_process(false)
	set_process_unhandled_input(false)
	_camera = Camera3D.new()
	_camera.cull_mask = LAYER
	_camera.fov = 50.0
	_camera.far = 400.0
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.fog_enabled = true
	_camera.environment = _environment
	add_child(_camera)
	_light = DirectionalLight3D.new()
	_light.light_cull_mask = LAYER
	_light.rotation = Vector3(-0.5, 0.7, 0.0)
	_light.visible = false
	add_child(_light)
	_terrain = MeshInstance3D.new()
	_terrain.layers = LAYER
	var ground := StandardMaterial3D.new()
	ground.vertex_color_use_as_albedo = true
	ground.vertex_color_is_srgb = true
	ground.roughness = 0.95
	_terrain.material_override = ground
	add_child(_terrain)
	_sea = MeshInstance3D.new()
	_sea.layers = LAYER
	var plane := PlaneMesh.new()
	plane.size = Vector2(CELLS * CELL, CELLS * CELL) * 1.5
	_sea.mesh = plane
	_sea_material = StandardMaterial3D.new()
	_sea_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sea_material.roughness = 0.25
	_sea.material_override = _sea_material
	add_child(_sea)
	for k: int in 3:
		var swarm := MultiMeshInstance3D.new()
		swarm.layers = LAYER
		swarm.material_override = CreatureBuilder.material()
		swarm.multimesh = MultiMesh.new()
		swarm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		add_child(swarm)
		_swarms.append(swarm)


func is_open() -> bool:
	return visible


func open(p_planet: PlanetState, p_plate: int, star_color: Color, seed_value: int) -> void:
	planet = p_planet
	plate = p_plate
	_giant = planet.data.is_giant()
	_rng.seed = seed_value
	_build_heights(seed_value)
	_signature = ""
	_animals = [[], []]
	_animal_genomes = [null, null, null]
	_target = Vector2.ZERO
	_distance = 58.0
	# Si parte guardando una riva, se c'è: è lì che si capisce il mondo.
	_light.light_color = star_color.lerp(Color.WHITE, 0.5)
	_light.visible = true
	if not visible:
		_previous_camera = get_viewport().get_camera_3d()
	visible = true
	set_process(true)
	set_process_unhandled_input(true)
	refresh()
	_place_camera()
	_camera.make_current()


func close() -> void:
	if not visible:
		return
	visible = false
	_light.visible = false
	set_process(false)
	set_process_unhandled_input(false)
	_touches.clear()
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()


## Riallinea il disegno allo stato della regione. Il terreno si ricostruisce solo se mari, ghiacci, lava o vita cambiano.
func refresh() -> void:
	if planet == null or plate < 0:
		return
	var colony: Colony = planet.colonies[plate]
	var liquid: float = 0.0 if _giant else planet.liquid[plate]
	var lava: float = 0.0 if _giant else planet.lava[plate]
	var ice: float = 0.0 if _giant else planet.ice[plate]
	var green: float = colony.biomass if colony != null else 0.0
	var signature: String = "%d %d %d %d %s" % [roundi(liquid * 40.0), roundi(lava * 40.0), roundi(ice * 40.0), roundi(green * 20.0),
		str(colony.genome.color().to_html()) if colony != null else "-"]
	if signature != _signature:
		_signature = signature
		_build_terrain(liquid, lava, ice, colony)
		_build_spots(colony)
	_sync_life(colony)
	_paint_sky()


## Il liquido di questa regione, a parole ("" se è asciutta).
func fluid_name() -> String:
	return ["", "acqua", "metano liquido", "lava"][_fluid]


func _build_heights(seed_value: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_octaves = 5
	noise.frequency = 0.016 if not _giant else 0.02
	var detail := FastNoiseLite.new()
	detail.seed = seed_value + 77
	detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail.frequency = 0.05
	var side: int = CELLS + 1
	_heights.resize(side * side)
	_patch.resize(side * side)
	var order: Array[int] = []
	for z: int in side:
		for x: int in side:
			var i: int = z * side + x
			var ridge: float = 1.0 - absf(noise.get_noise_2d(x * 1.7 + 300.0, z * 1.7 - 200.0))
			_heights[i] = noise.get_noise_2d(x, z) * 0.75 + ridge * ridge * 0.3
			_patch[i] = detail.get_noise_2d(x, z) * 0.5 + 0.5
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _heights[a] < _heights[b] if _heights[a] != _heights[b] else a < b)
	_rank.resize(side * side)
	for k: int in order.size():
		_rank[order[k]] = float(k) / order.size()
	# Altezze riportate tra 0 e 1 in base alla posizione in classifica: la quota del mare diventa una percentuale.
	var low: float = _heights[order[0]]
	var high: float = _heights[order[order.size() - 1]]
	for i: int in _heights.size():
		_heights[i] = (_heights[i] - low) / maxf(high - low, 0.001)


func _height_at_quantile(q: float) -> float:
	# Altezza sotto la quale sta una frazione q del terreno.
	var best: float = 0.0
	var gap: float = 2.0
	for i: int in range(0, _rank.size(), 7):
		var d: float = absf(_rank[i] - q)
		if d < gap:
			gap = d
			best = _heights[i]
	return best


func _build_terrain(liquid: float, lava: float, ice: float, colony: Colony) -> void:
	var d: PlanetData = planet.data
	var temp: float = planet.temperature_k[plate] if not _giant else planet.mean_temperature_k
	_fluid = Fluid.NONE
	_covered = 0.0
	if lava > 0.02 and lava >= liquid:
		_fluid = Fluid.LAVA
		_covered = lava
	elif liquid > 0.02:
		_fluid = Fluid.METHANE if temp < 150.0 else Fluid.WATER
		_covered = liquid
	# Il ghiaccio copre prima il mare (se fa freddo) e poi le terre più alte.
	var frozen_sea: bool = _fluid == Fluid.WATER and ice > 0.5 and temp < 273.0
	_sea_height = _height_at_quantile(_covered) if _covered > 0.0 else -1.0
	var rock: Color = d.base_color
	var life_color: Color = colony.genome.color() if colony != null else Color.BLACK
	var medium: int = LifeChemistry.medium_of(colony.genome) if colony != null else -1
	var green: float = colony.biomass if colony != null else 0.0
	var on_land: bool = medium == LifeChemistry.Medium.CRYSTAL or medium == LifeChemistry.Medium.AIR
	var side: int = CELLS + 1
	var half: float = CELLS * CELL * 0.5
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	for z: int in side:
		for x: int in side:
			var i: int = z * side + x
			var h: float = _heights[i]
			var y: float = (h - maxf(_sea_height, 0.0)) * RELIEF * (0.25 if _giant else 1.0)
			vertices[i] = Vector3(x * CELL - half, y, z * CELL - half)
			var left: float = _heights[i - 1] if x > 0 else h
			var right: float = _heights[i + 1] if x < CELLS else h
			var up: float = _heights[i - side] if z > 0 else h
			var down: float = _heights[i + side] if z < CELLS else h
			# Pendenze un po' esagerate nell'ombreggiatura: da così in alto il rilievo vero si leggerebbe poco.
			normals[i] = Vector3((left - right) * RELIEF * 2.2, 2.0 * CELL, (up - down) * RELIEF * 2.2).normalized()
			var c: Color
			var q: float = _rank[i]
			if _giant:
				# Nubi a fasce, come viste dall'alto.
				c = rock.darkened(0.3).lerp(rock.lightened(0.4), 0.5 + 0.5 * sin(z * 0.2 + _patch[i] * 3.0 + h * 5.0)).lerp(Color.WHITE, h * 0.2)
			elif q < _covered:
				# Fondale: più scuro dove è più profondo.
				var depth: float = clampf((_covered - q) / maxf(_covered, 0.01), 0.0, 1.0)
				c = rock.darkened(0.25 + 0.4 * depth)
				if _fluid == Fluid.LAVA:
					c = Color(0.3, 0.1, 0.05).lerp(Color(0.05, 0.03, 0.03), _patch[i] * (1.0 - depth))
			else:
				var above: float = clampf((q - _covered) / maxf(1.0 - _covered, 0.01), 0.0, 1.0)
				c = rock.darkened(0.3).lerp(rock.lightened(0.35), above)
				# Curve di livello appena accennate: aiutano a leggere il rilievo.
				c = c.darkened(0.07 * (int(above * 14.0) % 2))
				c = c.lerp(c.darkened(0.3), (1.0 - normals[i].y) * 1.6)
				if _covered > 0.0 and above < 0.06 and _fluid != Fluid.LAVA:
					c = c.lerp(Color(0.86, 0.8, 0.62), 0.6)
				# Il tappeto di vita a chiazze, più fitto in basso e dove c'è più vita.
				if on_land and green > 0.0:
					var cover: float = smoothstep(1.0 - green * 1.1, 1.05 - green * 0.6, _patch[i] * (1.0 - above * 0.5))
					c = c.lerp(life_color.darkened(0.15), cover * 0.85)
				if ice > 0.0 and above > 1.0 - ice * 1.15 - _patch[i] * 0.1:
					c = Color(0.93, 0.96, 1.0).darkened((1.0 - normals[i].y) * 0.3)
			colors[i] = c
	var indices := PackedInt32Array()
	indices.resize(CELLS * CELLS * 6)
	var n: int = 0
	for z: int in CELLS:
		for x: int in CELLS:
			var a: int = z * side + x
			indices[n] = a
			indices[n + 1] = a + 1
			indices[n + 2] = a + side
			indices[n + 3] = a + 1
			indices[n + 4] = a + side + 1
			indices[n + 5] = a + side
			n += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_terrain.mesh = mesh
	_sea.visible = _fluid != Fluid.NONE
	_sea_material.emission_enabled = _fluid == Fluid.LAVA
	match _fluid:
		Fluid.WATER:
			_sea_material.albedo_color = Color(0.9, 0.95, 1.0, 0.92) if frozen_sea else Color(0.1, 0.36, 0.62, 0.72)
			if colony != null and medium == LifeChemistry.Medium.WATER and not frozen_sea:
				_sea_material.albedo_color = _sea_material.albedo_color.lerp(Color(life_color, 0.8), green * 0.35)
		Fluid.METHANE:
			_sea_material.albedo_color = Color(0.55, 0.36, 0.14, 0.8)
		Fluid.LAVA:
			_sea_material.albedo_color = Color(0.9, 0.3, 0.06, 0.8)
			_sea_material.emission = Color(1.0, 0.3, 0.04)
			_sea_material.emission_energy_multiplier = 0.55


func _cell_of(p: Vector2) -> int:
	var half: float = CELLS * CELL * 0.5
	var x: int = clampi(roundi((p.x + half) / CELL), 0, CELLS)
	var z: int = clampi(roundi((p.y + half) / CELL), 0, CELLS)
	return z * (CELLS + 1) + x


func _ground_y(p: Vector2) -> float:
	return (_heights[_cell_of(p)] - maxf(_sea_height, 0.0)) * RELIEF * (0.25 if _giant else 1.0)


## La vita sta dove esiste il suo mezzo: in mare, nella lava, sulla terra o in aria.
func _fits(p: Vector2, medium: int) -> bool:
	var wet: bool = _rank[_cell_of(p)] < _covered
	match medium:
		LifeChemistry.Medium.WATER:
			return wet and _fluid == Fluid.WATER
		LifeChemistry.Medium.METHANE:
			return wet and _fluid == Fluid.METHANE
		LifeChemistry.Medium.LAVA:
			return wet and _fluid == Fluid.LAVA
		LifeChemistry.Medium.AIR:
			return true
	return not wet


func _y_for(p: Vector2, medium: int) -> float:
	if medium == LifeChemistry.Medium.AIR:
		return maxf(_ground_y(p), 0.0) + 5.0
	if medium == LifeChemistry.Medium.CRYSTAL:
		return _ground_y(p)
	return maxf(_ground_y(p), -1.2) if _rank[_cell_of(p)] < _covered else _ground_y(p)


func _random_spot(medium: int) -> Vector2:
	var reach: float = CELLS * CELL * 0.3
	var p := Vector2.ZERO
	for attempt: int in 40:
		p = Vector2(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach))
		if _fits(p, medium):
			return p
	return p


func _build_spots(colony: Colony) -> void:
	_spots.clear()
	if colony == null:
		return
	var medium: int = LifeChemistry.medium_of(colony.genome)
	for k: int in MAX_PRODUCERS:
		_spots.append(_random_spot(medium))


func _set_mesh(slot: int, genome: Genome) -> void:
	if genome == null:
		return
	if _animal_genomes[slot] == null or CreatureBuilder.signature(_animal_genomes[slot]) != CreatureBuilder.signature(genome):
		_animal_genomes[slot] = genome
		_swarms[slot].multimesh.instance_count = 0
		_swarms[slot].multimesh.mesh = CreatureBuilder.build(genome)


func _sync_life(colony: Colony) -> void:
	if colony == null:
		for swarm: MultiMeshInstance3D in _swarms:
			swarm.multimesh.instance_count = 0
		_animals = [[], []]
		return
	var medium: int = LifeChemistry.medium_of(colony.genome)
	_set_mesh(0, colony.genome)
	var producers: int = clampi(roundi(colony.biomass * MAX_PRODUCERS), 4, mini(MAX_PRODUCERS, _spots.size()))
	var mm: MultiMesh = _swarms[0].multimesh
	if mm.instance_count != producers:
		mm.instance_count = producers
		var size: float = _fit_size(mm.mesh, 2.2)
		for k: int in producers:
			var p: Vector2 = _spots[k]
			var s: float = size * (0.7 + 0.6 * fposmod(k * 0.618, 1.0))
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, k * 2.4).scaled(Vector3(s, s, s)), Vector3(p.x, _y_for(p, medium), p.y)))
	_set_mesh(1, colony.grazer_genome)
	_set_mesh(2, colony.hunter_genome)
	var wanted: Array[int] = [
		clampi(ceili(colony.grazers * 70.0), 0, MAX_GRAZERS) if colony.grazer_genome != null else 0,
		clampi(ceili(colony.hunters * 50.0), 0, MAX_HUNTERS) if colony.hunter_genome != null else 0]
	for slot: int in 2:
		var list: Array = _animals[slot]
		while list.size() > wanted[slot]:
			list.pop_back()
		while list.size() < wanted[slot]:
			list.append({"at": _random_spot(medium), "heading": _rng.randf_range(0.0, TAU), "turn": 0.0})
		_swarms[slot + 1].multimesh.instance_count = list.size()


## Scala che porta una forma all'altezza voluta, qualunque sia il genoma.
static func _fit_size(mesh: Mesh, wanted: float) -> float:
	if mesh == null:
		return 1.0
	var box: AABB = mesh.get_aabb()
	return wanted / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.001))


func _process(delta: float) -> void:
	_clock += delta
	_move_animals(delta * (0.0 if Sim.clock.speed <= 0.0 else 1.0))
	_place_camera()


func _move_animals(delta: float) -> void:
	if planet == null or plate < 0 or planet.colonies[plate] == null:
		return
	var colony: Colony = planet.colonies[plate]
	var medium: int = LifeChemistry.medium_of(colony.genome)
	var reach: float = CELLS * CELL * 0.32
	var grazers: Array = _animals[0]
	for slot: int in 2:
		var list: Array = _animals[slot]
		var mm: MultiMesh = _swarms[slot + 1].multimesh
		if mm.instance_count != list.size() or mm.mesh == null:
			continue
		var size: float = _fit_size(mm.mesh, 2.4 if slot == 0 else 3.6)
		var speed: float = 3.0 if slot == 0 else 4.4
		for k: int in list.size():
			var a: Dictionary = list[k]
			var at: Vector2 = a["at"]
			var heading: float = a["heading"]
			if slot == 1 and not grazers.is_empty():
				# I predatori puntano il pascolatore più vicino.
				var prey: Dictionary = grazers[0]
				var nearest: float = INF
				for g: Dictionary in grazers:
					var dist: float = at.distance_squared_to(g["at"])
					if dist < nearest:
						nearest = dist
						prey = g
				heading = lerp_angle(heading, ((prey["at"] as Vector2) - at).angle(), minf(1.0, delta * 2.0))
				if nearest < 2.5:
					# Preso: un altro pascolatore compare altrove (le quantità le decide la simulazione).
					prey["at"] = _random_spot(medium)
			else:
				a["turn"] = clampf((a["turn"] as float) + _rng.randf_range(-1.0, 1.0) * delta * 3.0, -1.2, 1.2)
				heading += (a["turn"] as float) * delta
			var next: Vector2 = at + Vector2(cos(heading), sin(heading)) * speed * delta
			if absf(next.x) > reach or absf(next.y) > reach or not _fits(next, medium):
				heading += PI * 0.6
			else:
				at = next
			a["at"] = at
			a["heading"] = heading
			var bob: float = 0.25 * absf(sin(_clock * 5.0 + k)) if medium != LifeChemistry.Medium.AIR else 0.6 * sin(_clock * 1.5 + k)
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -heading + PI * 0.5).scaled(Vector3(size, size, size)),
				Vector3(at.x, _y_for(at, medium) + bob, at.y)))


func _paint_sky() -> void:
	var air: float = clampf(planet.atmosphere * 2.2, 0.0, 1.0)
	var temp: float = planet.mean_temperature_k
	var tint := Color(0.42, 0.62, 0.95)
	if _giant:
		tint = planet.data.base_color.lightened(0.3)
	elif _fluid == Fluid.LAVA or temp > 600.0:
		tint = Color(0.62, 0.32, 0.2)
	elif _fluid == Fluid.METHANE or temp < 150.0:
		tint = Color(0.78, 0.58, 0.34)
	elif temp > 400.0:
		tint = Color(0.82, 0.7, 0.45)
	var sky: Color = Color(0.012, 0.012, 0.03).lerp(tint, air)
	_environment.background_color = sky
	_environment.ambient_light_color = Color(0.5, 0.55, 0.65).lerp(tint, air * 0.5)
	_environment.ambient_light_energy = 0.5 + 0.3 * air
	_environment.fog_light_color = sky
	_environment.fog_density = 0.0015 + 0.0035 * air
	_light.light_energy = 1.6


func _place_camera() -> void:
	var limit: float = CELLS * CELL * 0.3
	_target = _target.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
	var focus := Vector3(_target.x, maxf(_ground_y(_target), 0.0), _target.y)
	var offset := Vector3(0.0, 0.0, _distance).rotated(Vector3.RIGHT, -PITCH).rotated(Vector3.UP, _yaw)
	_camera.position = focus + offset
	# La camera non entra mai nelle montagne.
	var over := Vector2(_camera.position.x, _camera.position.z)
	if absf(over.x) < CELLS * CELL * 0.5 and absf(over.y) < CELLS * CELL * 0.5:
		_camera.position.y = maxf(_camera.position.y, _ground_y(over) + 6.0)
	_camera.look_at(to_global(focus), Vector3.UP)


func _pan(relative: Vector2) -> void:
	var scale_by: float = _distance * 0.0022
	_target -= (Vector2(relative.x, relative.y) * scale_by).rotated(-_yaw)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = touch.position
			if _touches.size() == 2:
				_pinch_span = _span()
				_pinch_distance = _distance
		else:
			_touches.erase(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_touches[drag.index] = drag.position
		if _touches.size() == 1:
			_pan(drag.relative)
		elif _touches.size() >= 2 and _pinch_span > 1.0:
			_distance = clampf(_pinch_distance * _pinch_span / maxf(_span(), 1.0), MIN_DISTANCE, MAX_DISTANCE)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		var button := event as InputEventMouseButton
		if button != null:
			if button.button_index == MOUSE_BUTTON_LEFT:
				_mouse_down = button.pressed
			elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
				_distance = clampf(_distance * 0.88, MIN_DISTANCE, MAX_DISTANCE)
			elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
				_distance = clampf(_distance * 1.14, MIN_DISTANCE, MAX_DISTANCE)
			return
		var motion := event as InputEventMouseMotion
		if motion != null and _mouse_down:
			_pan(motion.relative)


func _span() -> float:
	var points: Array = _touches.values()
	return (points[0] as Vector2).distance_to(points[1]) if points.size() >= 2 else 0.0


## Testo per il pannello: [titolo, righe].
func describe(planet_name: String) -> Array[String]:
	var colony: Colony = planet.colonies[plate]
	var temp: float = planet.temperature_k[plate] if not _giant else planet.mean_temperature_k
	var lines := PackedStringArray()
	var ground: String
	if _giant:
		ground = "Strato di nubi: sotto non c'è suolo"
	elif _fluid == Fluid.NONE:
		ground = "Terra asciutta"
	else:
		ground = "%s %d%%" % [["", "Mare d'acqua", "Mare di metano", "Lava"][_fluid], roundi(_covered * 100.0)]
	if not _giant and planet.ice[plate] > 0.02:
		ground += " · ghiaccio %d%%" % roundi(planet.ice[plate] * 100.0)
	lines.append("%s · %d °C" % [ground, roundi(temp - 273.15)])
	if colony == null:
		lines.append("Nessuna vita in questa regione.")
	else:
		lines.append("Vita %s." % LifeChemistry.describe(colony.genome))
		lines.append("Produttori %d%% · pascolatori %d%% · predatori %d%%" % [
			roundi(colony.biomass * 100.0), roundi(colony.grazers * 100.0), roundi(colony.hunters * 100.0)])
		var stage: int = EcosystemSystem.stage_of(colony)
		lines.append(["", "Per ora solo chi produce: nessuno li mangia ancora.",
			"Sono comparsi i pascolatori: mangiano i produttori.",
			"Catena completa: i predatori tengono a bada i pascolatori."][stage])
		lines.append("Età di questa colonia: %s." % SimClock.format_years(colony.age_steps * SimClock.STEP_YEARS))
	return ["%s · regione %d di %d" % [planet_name, plate + 1, PlanetState.PLATES], "\n".join(lines)]
