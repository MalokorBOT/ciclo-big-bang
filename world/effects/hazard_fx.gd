class_name HazardFx
extends Node3D
## Scene brevi per i pericoli dallo spazio e per gli interventi del giocatore, nella vista del sistema.
## Legge soltanto la simulazione (pericoli annunciati, scudi, campo magnetico) e i suoi segnali: non calcola niente.
## Le animazioni vanno in tempo reale (1-3 secondi), così reggono in pausa e a x16.
## Pochi oggetti e shader senza texture: ogni scena è una o due mesh.
##
## Albero (tutto costruito da codice):
##   HazardFx (Node3D)
##   ├── Sky (MeshInstance3D)      lampo della supernova, sfera attorno alla camera
##   ├── Arc, Jet (MeshInstance3D) vampata del brillamento, sulla stella
##   ├── corpi in arrivo (Node3D)  asteroidi e comete
##   ├── onde piatte (MeshInstance3D)
##   └── AudioStreamPlayer, uno per suono
## Scudi, onde d'urto e scie d'aria sono figli dei PlanetView, così li seguono e spariscono con loro.

const TAIL_SHADER: Shader = preload("res://shaders/fx_tail.gdshader")
const SHOCK_SHADER: Shader = preload("res://shaders/fx_shock.gdshader")
const WAVE_SHADER: Shader = preload("res://shaders/fx_wave.gdshader")
const SHIELD_SHADER: Shader = preload("res://shaders/fx_shield.gdshader")
const SKY_SHADER: Shader = preload("res://shaders/fx_sky_flash.gdshader")
## Suoni generati con Ludo (createSoundEffect).
const STREAMS: Dictionary[StringName, AudioStream] = {
	&"impact": preload("res://assets/audio/fx_impact.mp3"),
	&"flare": preload("res://assets/audio/fx_flare.mp3"),
	&"supernova": preload("res://assets/audio/fx_supernova.mp3"),
	&"shield": preload("res://assets/audio/fx_shield.mp3"),
	&"comet": preload("res://assets/audio/fx_comet.mp3"),
}
const VOLUME_DB: Dictionary[StringName, float] = {
	&"impact": -5.0, &"flare": -8.0, &"supernova": -5.0, &"shield": -9.0, &"comet": -9.0,
}
const MIN_GAP: float = 0.6

enum Mode { APPROACH, DIVE, DEFLECT, GUIDED }

## Distanza dal pianeta (oltre il raggio) a cui compare un corpo in arrivo.
const APPROACH_FAR: float = 5.0
const APPROACH_NEAR: float = 0.5
const DIVE_TIME: float = 0.3
const DEFLECT_TIME: float = 2.6
const GUIDED_TIME: float = 1.7
const SHOCK_TIME: float = 1.9
const FLARE_TIME: float = 2.4
const NOVA_TIME: float = 3.2
const SKY_RADIUS: float = 150.0
const SHAKE_DECAY: float = 1.6
const ROCK_COLOR := Color(0.8, 0.6, 0.45)
const ICE_COLOR := Color(0.85, 0.95, 1.0)

## Pianeta inquadrato (-1 = vista d'insieme): decide quanto trema la camera.
var selected: int = -1

var _sim: SolarSystemSim
var _views: Array[PlanetView] = []
var _star: StarView
var _rig: CameraRig
var _environment: Environment
var _ambient_energy: float = 0.35
var _ambient_color := Color.WHITE
var _reach: float = 20.0
var _bodies: Array[Dictionary] = []
var _shocks: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _shields: Dictionary[int, Dictionary] = {}
var _winds: Dictionary[int, Dictionary] = {}
var _fresh: bool = true
var _cube: BoxMesh
var _cone: CylinderMesh
var _shell: SphereMesh
var _ring: ArrayMesh
var _arc: MeshInstance3D
var _arc_material: StandardMaterial3D
var _jet: Node3D
var _jet_material: ShaderMaterial
var _flare_age: float = -1.0
var _flare_dir := Vector3.RIGHT
var _flare_power: float = 1.0
var _sky: MeshInstance3D
var _sky_material: ShaderMaterial
var _nova_age: float = -1.0
var _nova_power: float = 1.0
var _nova_event: Dictionary = {}
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _clock: float = 0.0
var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _last_played: Dictionary[StringName, float] = {}


func _ready() -> void:
	# Dopo la camera, così la scossa si somma alla sua posizione del fotogramma.
	process_priority = 10
	_cube = BoxMesh.new()
	_cone = CylinderMesh.new()
	_cone.top_radius = 0.5
	_cone.bottom_radius = 0.1
	_cone.height = 1.0
	_cone.radial_segments = 10
	_cone.rings = 1
	_cone.cap_top = false
	_cone.cap_bottom = false
	_shell = SphereMesh.new()
	_shell.radius = 1.0
	_shell.height = 2.0
	_shell.radial_segments = 32
	_shell.rings = 16
	_ring = PlanetView._ring_mesh(0.8, 1.0)

	_sky = MeshInstance3D.new()
	_sky.name = "Sky"
	_sky.mesh = _shell
	_sky.scale = Vector3.ONE * SKY_RADIUS
	_sky_material = ShaderMaterial.new()
	_sky_material.shader = SKY_SHADER
	_sky.material_override = _sky_material
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.visible = false
	add_child(_sky)

	_arc = MeshInstance3D.new()
	_arc.name = "Arc"
	var loop := TorusMesh.new()
	loop.inner_radius = 0.8
	loop.outer_radius = 1.0
	loop.rings = 32
	loop.ring_segments = 6
	_arc.mesh = loop
	_arc_material = StandardMaterial3D.new()
	_arc_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arc_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_arc.material_override = _arc_material
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc.visible = false
	add_child(_arc)
	_jet_material = _tail_material(Color(1.0, 0.7, 0.3), 3.0)
	_jet = _tail(_jet_material)
	_jet.name = "Jet"
	_jet.visible = false
	add_child(_jet)

	for key: StringName in STREAMS:
		var player := AudioStreamPlayer.new()
		player.stream = STREAMS[key]
		player.volume_db = VOLUME_DB[key]
		add_child(player)
		_players[key] = player


## Chi serve per disegnare: la stella, la camera e l'ambiente (per la luce della supernova).
func setup(star: StarView, rig: CameraRig, environment: Environment) -> void:
	_star = star
	_rig = rig
	_environment = environment
	if environment != null:
		_ambient_energy = environment.ambient_light_energy
		_ambient_color = environment.ambient_light_color


## Si guarda un altro sistema: via tutto quello che era in corso, e si seguono i segnali del nuovo.
## reach = distanza sullo schermo dell'orbita più esterna (fin dove arriva l'onda del brillamento).
func bind(sim: SolarSystemSim, views: Array[PlanetView], reach: float) -> void:
	_unbind()
	_sim = sim
	_views = views
	_reach = maxf(reach, 8.0)
	_fresh = true
	if sim == null:
		return
	sim.hazard_struck.connect(_on_struck)
	sim.hazard_averted.connect(_on_averted)
	sim.comet_sent.connect(_on_comet_sent)


func _unbind() -> void:
	if _sim != null:
		if _sim.hazard_struck.is_connected(_on_struck):
			_sim.hazard_struck.disconnect(_on_struck)
		if _sim.hazard_averted.is_connected(_on_averted):
			_sim.hazard_averted.disconnect(_on_averted)
		if _sim.comet_sent.is_connected(_on_comet_sent):
			_sim.comet_sent.disconnect(_on_comet_sent)
	_sim = null
	for body: Dictionary in _bodies:
		(body["node"] as Node).queue_free()
	_bodies.clear()
	for list: Array[Dictionary] in [_shocks, _waves]:
		for item: Dictionary in list:
			if is_instance_valid(item["node"]):
				(item["node"] as Node).queue_free()
		list.clear()
	for store: Dictionary[int, Dictionary] in [_shields, _winds]:
		for key: int in store:
			if is_instance_valid(store[key]["node"]):
				(store[key]["node"] as Node).queue_free()
		store.clear()
	_views = []
	_flare_age = -1.0
	_nova_age = -1.0
	_nova_event = {}
	_trauma = 0.0
	_rest()


## Riporta a riposo tutto ciò che questo nodo ha toccato fuori da sé.
func _rest() -> void:
	if _arc != null:
		_arc.visible = false
		_jet.visible = false
		_sky.visible = false
	if _star != null and is_instance_valid(_star):
		_star.set_flare(0.0)
	if _environment != null:
		_environment.ambient_light_energy = _ambient_energy
		_environment.ambient_light_color = _ambient_color
	if _rig != null and is_instance_valid(_rig) and _rig.camera() != null:
		_rig.camera().h_offset = 0.0


func _exit_tree() -> void:
	_unbind()


## Quante scene sono in corso (per i controlli).
func active_count() -> int:
	return _bodies.size() + _shocks.size() + _waves.size() + (1 if _flare_age >= 0.0 else 0) + (1 if _nova_age >= 0.0 else 0)


func _process(delta: float) -> void:
	if _sim == null or _rig == null or _views.size() != _sim.planets.size():
		return
	for view: PlanetView in _views:
		if not is_instance_valid(view):
			return
	_clock += delta
	var camera: Camera3D = _rig.camera()
	_sync_bodies()
	_move_bodies(delta, camera.global_position)
	_update_shocks(delta)
	_update_waves(delta)
	_update_planets(delta)
	_update_flare(delta)
	_update_nova(delta, camera)
	_shake(delta, camera)
	_fresh = false


# ---------------- Segnali della simulazione ----------------

func _on_struck(event: Dictionary, _lost: float) -> void:
	var quiet: bool = Cosmos.is_quiet()
	match event["kind"] as int:
		HazardSystem.Kind.IMPACT:
			var index: int = _body_of(event)
			if quiet or not _planet_ok(event["planet"]):
				if index >= 0:
					(_bodies[index]["node"] as Node).queue_free()
					_bodies.remove_at(index)
				return
			if index < 0:
				# A x16 il colpo può arrivare prima che il corpo si sia visto: lo si fa comparire vicino.
				index = _add_body(event, event["planet"], event["icy"], event["power"])
				_bodies[index]["shown"] = 0.8
				_place_approach(_bodies[index])
			var body: Dictionary = _bodies[index]
			body["mode"] = Mode.DIVE
			body["t"] = 0.0
			body["from"] = body["offset"]
		HazardSystem.Kind.FLARE:
			if not quiet:
				_start_flare(event["power"])
		HazardSystem.Kind.SUPERNOVA:
			if not quiet:
				_start_nova(event)
		HazardSystem.Kind.FIELD_COLLAPSE:
			# La scia d'aria la accende _update_planets leggendo lo stato; qui solo il lampo del campo che cede.
			if not quiet and _planet_ok(event["planet"]):
				var view: PlanetView = _views[event["planet"]]
				_add_shock(view, -view.global_position.normalized(), 0.6, Color(0.6, 1.0, 0.9), Color(0.3, 0.9, 0.8), 1.4, 1.5)


func _on_averted(event: Dictionary) -> void:
	var index: int = _body_of(event)
	if index >= 0 and (_bodies[index]["mode"] as int) == Mode.APPROACH:
		_deflect(_bodies[index])


func _on_comet_sent(planet: int) -> void:
	if Cosmos.is_quiet() or not _planet_ok(planet):
		return
	var index: int = _add_body({}, planet, true, 0.3)
	var body: Dictionary = _bodies[index]
	body["mode"] = Mode.GUIDED
	body["offset"] = (body["dir"] as Vector3) * (_views[planet].world_radius() + _far(planet))
	body["from"] = body["offset"]
	_play(&"comet")


# ---------------- Corpi in arrivo ----------------

func _planet_ok(planet: int) -> bool:
	return planet >= 0 and planet < _views.size() and is_instance_valid(_views[planet])


func _body_of(event: Dictionary) -> int:
	for i: int in _bodies.size():
		if is_same(_bodies[i]["event"], event):
			return i
	return -1


## Ogni impatto annunciato ha il suo corpo in avvicinamento; quelli deviati cambiano rotta.
func _sync_bodies() -> void:
	if Cosmos.is_quiet():
		return
	for event: Dictionary in _sim.hazards:
		if (event["kind"] as int) != HazardSystem.Kind.IMPACT or not _planet_ok(event["planet"]):
			continue
		var index: int = _body_of(event)
		if index < 0 and not event["averted"]:
			index = _add_body(event, event["planet"], event["icy"], event["power"])
			# Appena entrati nel sistema il corpo è già dove deve essere, senza scivolare da lontano.
			if _fresh:
				_bodies[index]["shown"] = _approach_target(event)
		elif index >= 0 and event["averted"] and (_bodies[index]["mode"] as int) == Mode.APPROACH:
			_deflect(_bodies[index])


func _approach_target(event: Dictionary) -> float:
	var lead: float = HazardSystem.LEAD[HazardSystem.Kind.IMPACT]
	return clampf(1.0 - ((event["at"] as int) - _sim.steps_done) / lead, 0.0, 1.0)


func _add_body(event: Dictionary, planet: int, icy: bool, power: float) -> int:
	var view: PlanetView = _views[planet]
	# Arriva dalla parte alta dello schermo (così si vede anche con il telefono in verticale),
	# da un lato che dipende dall'evento. È solo aspetto: dove colpisce lo decide la simulazione.
	var frame: Basis = _rig.camera().global_basis
	var turn: float = fmod(float(int(event.get("at", planet * 37)) * 53 + planet * 17), 100.0) / 100.0 * 2.0 - 1.0
	var dir: Vector3 = (frame.y * 0.85 + frame.x * turn * 0.4 + frame.z * 0.25).normalized()
	# Se viene deviato sfila di lato, davanti al pianeta, restando nello schermo per un paio di secondi.
	var side: Vector3 = (frame.x * (1.0 if turn >= 0.0 else -1.0) - frame.y * 0.3 + frame.z * 0.3).normalized()
	var root := Node3D.new()
	var color: Color = ICE_COLOR if icy else ROCK_COLOR
	var rock_material := StandardMaterial3D.new()
	rock_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rock_material.albedo_color = color
	var rock := Node3D.new()
	root.add_child(rock)
	for part: Array in [[Vector3.ZERO, 1.0], [Vector3(0.45, 0.3, -0.2), 0.6], [Vector3(-0.35, -0.3, 0.3), 0.5]]:
		var cube := MeshInstance3D.new()
		cube.mesh = _cube
		cube.material_override = rock_material
		cube.position = part[0]
		cube.scale = Vector3.ONE * (part[1] as float)
		cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.add_child(cube)
	var tail_material: ShaderMaterial = _tail_material(Color(0.55, 0.85, 1.0) if icy else Color(1.0, 0.55, 0.25), float(planet))
	var tail: Node3D = _tail(tail_material)
	root.add_child(tail)
	add_child(root)
	_bodies.append({
		"event": event, "node": root, "rock": rock, "tail": tail, "tail_material": tail_material,
		"planet": planet, "icy": icy, "power": power, "dir": dir, "mode": Mode.APPROACH,
		"t": 0.0, "shown": 0.0, "offset": dir * (view.world_radius() + _far(planet)), "from": Vector3.ZERO,
		"velocity": Vector3.ZERO, "trail": dir, "fade": 1.0, "side": side, "size": 0.1, "far": _far(planet),
	})
	_place_approach(_bodies[-1])
	return _bodies.size() - 1


## Da che distanza (oltre il raggio) compare un corpo: più vicino se il pianeta è inquadrato, per restare nello schermo.
func _far(planet: int) -> float:
	return _views[planet].world_radius() * 2.2 + 0.3 if planet == selected else APPROACH_FAR


func _place_approach(body: Dictionary) -> void:
	var view: PlanetView = _views[body["planet"]]
	var shown: float = body["shown"]
	var dir: Vector3 = body["dir"]
	# Nell'ultimo tratto piega verso la regione che colpirà.
	var event: Dictionary = body["event"]
	if not event.is_empty() and (event["plate"] as int) >= 0:
		dir = dir.slerp(view.plate_direction(event["plate"]), smoothstep(0.6, 1.0, shown) * 0.85).normalized()
	var eased: float = 1.0 - pow(1.0 - shown, 1.6)
	body["offset"] = dir * (view.world_radius() + lerpf(body["far"], APPROACH_NEAR, eased))


func _deflect(body: Dictionary) -> void:
	body["mode"] = Mode.DEFLECT
	body["t"] = 0.0
	var offset: Vector3 = body["offset"]
	# Stava cadendo verso il pianeta: la spinta lo manda di lato e verso l'esterno.
	body["velocity"] = -offset.normalized() * 1.5
	body["from"] = body["side"]
	# La scia cambia colore: è la spinta del giocatore.
	(body["tail_material"] as ShaderMaterial).set_shader_parameter("tint", Color(0.45, 1.0, 0.85))
	var size: float = body["size"]
	_add_wave((body["node"] as Node3D).global_position, size, size * 9.0, 0.7, Color(0.5, 1.0, 0.9))


func _move_bodies(delta: float, camera_position: Vector3) -> void:
	for i: int in range(_bodies.size() - 1, -1, -1):
		var body: Dictionary = _bodies[i]
		var planet: int = body["planet"]
		if not _planet_ok(planet):
			(body["node"] as Node).queue_free()
			_bodies.remove_at(i)
			continue
		var view: PlanetView = _views[planet]
		var radius: float = view.world_radius()
		var before: Vector3 = body["offset"]
		var done: bool = false
		match body["mode"] as int:
			Mode.APPROACH:
				var event: Dictionary = body["event"]
				# In tempo reale: a x16 non scatta, in pausa si ferma.
				body["shown"] = move_toward(body["shown"], minf(_approach_target(event), 0.92), delta * 0.9)
				body["far"] = lerpf(body["far"], _far(planet), 1.0 - exp(-4.0 * delta))
				_place_approach(body)
				# Il pericolo è sparito senza colpire (sistema ripartito): via anche il corpo.
				done = _sim.steps_done > (event["at"] as int) + 20
			Mode.DIVE:
				body["t"] += delta / DIVE_TIME
				var t: float = minf(body["t"], 1.0)
				var event: Dictionary = body["event"]
				var hit: Vector3 = view.plate_direction(event["plate"]) if (event["plate"] as int) >= 0 else (body["from"] as Vector3).normalized()
				body["offset"] = (body["from"] as Vector3).lerp(hit * radius, t * t)
				if t >= 1.0:
					done = true
					_impact(view, hit, body["power"], body["icy"], planet)
			Mode.GUIDED:
				body["t"] += delta / GUIDED_TIME
				var t: float = minf(body["t"], 1.0)
				var from: Vector3 = body["from"]
				body["offset"] = from.lerp(from.normalized() * radius * 1.02, 1.0 - pow(1.0 - t, 2.0))
				# Si scioglie scendendo: negli ultimi istanti rimpicciolisce.
				body["fade"] = 1.0 - smoothstep(0.75, 1.0, t)
				if t >= 1.0:
					done = true
					_add_shock(view, from.normalized(), 0.3, Color(0.85, 0.95, 1.0), Color(0.35, 0.7, 1.0), 1.5, 1.24)
			Mode.DEFLECT:
				body["t"] += delta / DEFLECT_TIME
				var velocity: Vector3 = body["velocity"]
				velocity = velocity.lerp((body["from"] as Vector3) * (0.6 + 0.45 * (body["far"] as float)), 1.0 - exp(-3.5 * delta))
				body["velocity"] = velocity
				body["offset"] = before + velocity * delta
				body["fade"] = 1.0 - smoothstep(0.6, 1.0, body["t"])
				done = (body["t"] as float) >= 1.0
		if done:
			(body["node"] as Node).queue_free()
			_bodies.remove_at(i)
			continue
		var offset: Vector3 = body["offset"]
		var node: Node3D = body["node"]
		node.global_position = view.global_position + offset
		var moved: Vector3 = offset - before
		if moved.length() > 0.0005:
			body["trail"] = (body["trail"] as Vector3).lerp(-moved.normalized(), 0.3).normalized()
		# Da lontano resta grande abbastanza da vedersi.
		var fade: float = body["fade"]
		var size: float = maxf(0.05 + 0.05 * (body["power"] as float), camera_position.distance_to(node.global_position) * 0.012) * fade
		body["size"] = size
		var rock: Node3D = body["rock"]
		rock.scale = Vector3.ONE * maxf(size, 0.001)
		rock.rotate_object_local(Vector3(0.3, 0.8, 0.5).normalized(), delta * 2.0)
		# La coda di una cometa punta via dalla stella; la scia di un sasso resta dietro di lui.
		var icy: bool = body["icy"]
		var away: Vector3 = body["trail"]
		if icy and node.global_position.length() > 0.01:
			away = node.global_position.normalized().lerp(away, 0.35).normalized()
		var tail: Node3D = body["tail"]
		var length: float = size * (24.0 if icy else 9.0)
		tail.basis = _basis_along(away).scaled(Vector3(size * (2.6 if icy else 1.6), maxf(length, 0.001), size * (2.6 if icy else 1.6)))
		(body["tail_material"] as ShaderMaterial).set_shader_parameter("opacity", (0.95 if icy else 0.6) * fade)


func _impact(view: PlanetView, direction: Vector3, power: float, icy: bool, planet: int) -> void:
	var wave: Color = Color(0.55, 0.8, 1.0) if icy else Color(1.0, 0.5, 0.18)
	_add_shock(view, direction, power, Color(1.0, 0.96, 0.85), wave, SHOCK_TIME, 1.22)
	_play(&"impact")
	if planet == selected:
		_trauma = minf(1.0, _trauma + 0.35 + 0.5 * power)
	elif selected < 0:
		_trauma = minf(1.0, _trauma + 0.2 * power)


# ---------------- Onde ----------------

## Lampo e onda che si allarga su un pianeta, dal punto indicato (direzione nel mondo dal centro).
func _add_shock(view: PlanetView, direction: Vector3, power: float, flash: Color, wave: Color, life: float, shell: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _shell
	node.scale = Vector3.ONE * shell
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHOCK_SHADER
	material.set_shader_parameter("origin", direction.normalized())
	material.set_shader_parameter("power", clampf(power, 0.0, 1.0))
	material.set_shader_parameter("flash_color", flash)
	material.set_shader_parameter("wave_color", wave)
	material.set_shader_parameter("progress", 0.0)
	node.material_override = material
	view.add_child(node)
	_shocks.append({"node": node, "material": material, "age": 0.0, "life": life})


func _update_shocks(delta: float) -> void:
	for i: int in range(_shocks.size() - 1, -1, -1):
		var shock: Dictionary = _shocks[i]
		shock["age"] += delta
		var t: float = (shock["age"] as float) / (shock["life"] as float)
		if t >= 1.0 or not is_instance_valid(shock["node"]):
			if is_instance_valid(shock["node"]):
				(shock["node"] as Node).queue_free()
			_shocks.remove_at(i)
			continue
		(shock["material"] as ShaderMaterial).set_shader_parameter("progress", 1.0 - pow(1.0 - t, 1.7))


## Anello piatto di luce che si allarga nel piano delle orbite.
func _add_wave(centre: Vector3, from: float, to: float, life: float, tint: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _ring
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = WAVE_SHADER
	material.set_shader_parameter("tint", tint)
	node.material_override = material
	add_child(node)
	node.global_position = centre
	node.scale = Vector3.ONE * from
	_waves.append({"node": node, "material": material, "age": 0.0, "life": life, "from": from, "to": to})


func _update_waves(delta: float) -> void:
	for i: int in range(_waves.size() - 1, -1, -1):
		var wave: Dictionary = _waves[i]
		wave["age"] += delta
		var t: float = (wave["age"] as float) / (wave["life"] as float)
		var node: MeshInstance3D = wave["node"]
		if t >= 1.0:
			node.queue_free()
			_waves.remove_at(i)
			continue
		node.scale = Vector3.ONE * lerpf(wave["from"], wave["to"], 1.0 - pow(1.0 - t, 2.0))
		(wave["material"] as ShaderMaterial).set_shader_parameter("opacity", pow(1.0 - t, 1.5))


# ---------------- Scudo e campo magnetico ----------------

func _update_planets(delta: float) -> void:
	var quiet: bool = Cosmos.is_quiet()
	for i: int in _views.size():
		var view: PlanetView = _views[i]
		var state: PlanetState = _sim.planets[i]
		# Scudo: bolla finché dura la protezione.
		var shielded: bool = state.shield_steps > 0
		if shielded and not _shields.has(i):
			var bubble := MeshInstance3D.new()
			bubble.mesh = _shell
			bubble.scale = Vector3.ONE * 1.4
			bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var material := ShaderMaterial.new()
			material.shader = SHIELD_SHADER
			bubble.material_override = material
			view.add_child(bubble)
			var seen_before: bool = _fresh or quiet
			_shields[i] = {"node": bubble, "material": material, "strength": 1.0 if seen_before else 0.0, "pulse": 0.0 if seen_before else 1.0, "steps": state.shield_steps}
			if not seen_before:
				_play(&"shield")
		if _shields.has(i):
			var s: Dictionary = _shields[i]
			# Scudo rinnovato mentre era già acceso: lampeggia di nuovo.
			if state.shield_steps > (s["steps"] as int) + 5 and not quiet:
				s["pulse"] = 1.0
				_play(&"shield")
			s["steps"] = state.shield_steps
			var bubble: MeshInstance3D = s["node"]
			s["strength"] = move_toward(s["strength"], 1.0 if shielded else 0.0, delta * 2.0)
			s["pulse"] = move_toward(s["pulse"], 0.0, delta * 1.4)
			var strength: float = s["strength"]
			# Quando sta per finire lampeggia piano.
			if shielded and state.shield_steps < 30:
				strength *= 0.65 + 0.35 * sin(_clock * 7.0)
			var material: ShaderMaterial = s["material"]
			material.set_shader_parameter("strength", strength)
			material.set_shader_parameter("pulse", s["pulse"])
			bubble.scale = Vector3.ONE * (1.4 + 0.12 * (s["pulse"] as float))
			if not shielded and (s["strength"] as float) <= 0.0:
				bubble.queue_free()
				_shields.erase(i)
		# Campo magnetico spento: il vento della stella porta via l'aria in una scia.
		var weak: bool = state.field_weak_steps > 0
		if weak and not _winds.has(i) and not quiet:
			var material: ShaderMaterial = _tail_material(Color(0.5, 0.95, 0.9), float(i) * 1.7)
			material.set_shader_parameter("head_fade", 0.3)
			var tail: Node3D = _tail(material)
			view.add_child(tail)
			# A x16 il campo torna in mezzo secondo: la scia resta comunque abbastanza da vedersi.
			_winds[i] = {"node": tail, "material": material, "strength": 0.0, "hold": 0.0 if _fresh else 2.0}
		if _winds.has(i):
			var w: Dictionary = _winds[i]
			w["hold"] = maxf(0.0, (w["hold"] as float) - delta)
			var on: bool = weak or (w["hold"] as float) > 0.0
			w["strength"] = move_toward(w["strength"], 1.0 if on else 0.0, delta * 1.5)
			var tail: Node3D = w["node"]
			var away: Vector3 = view.global_position.normalized() if view.global_position.length() > 0.01 else Vector3.RIGHT
			var strength: float = w["strength"]
			tail.basis = _basis_along(away).scaled(Vector3(1.3, 4.5 * maxf(strength, 0.01), 1.3))
			tail.position = away * 0.2
			(w["material"] as ShaderMaterial).set_shader_parameter("opacity", 0.7 * strength * (0.85 + 0.15 * sin(_clock * 11.0)))
			if not on and strength <= 0.0:
				tail.queue_free()
				_winds.erase(i)


# ---------------- Brillamento ----------------

func _start_flare(power: float) -> void:
	_flare_age = 0.0
	_flare_power = clampf(power, 0.3, 1.0)
	# La vampata parte dal lato della stella rivolto alla camera, così si vede.
	var toward: Vector3 = _rig.camera().global_position - _star.global_position
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
	_flare_dir = (toward.rotated(Vector3.UP, 0.9) + Vector3.UP * 0.5).normalized()
	_add_wave(_star.global_position, _star.world_radius(), _reach * 1.15, FLARE_TIME, Color(1.0, 0.85, 0.55))
	_play(&"flare")


func _update_flare(delta: float) -> void:
	if _flare_age < 0.0:
		# Prima del brillamento la stella è irrequieta.
		var restless: float = 0.0
		if not Cosmos.is_quiet():
			for event: Dictionary in _sim.hazards:
				if (event["kind"] as int) == HazardSystem.Kind.FLARE:
					restless = 0.1 + 0.08 * sin(_clock * 9.0) + 0.05 * sin(_clock * 23.0)
		_star.set_flare(restless)
		return
	_flare_age += delta
	var t: float = _flare_age / FLARE_TIME
	if t >= 1.0:
		_flare_age = -1.0
		_arc.visible = false
		_jet.visible = false
		_star.set_flare(0.0)
		return
	var radius: float = _star.world_radius()
	var burst: float = minf(1.0, t * 8.0) * pow(1.0 - t, 1.5)
	_star.set_flare(burst * _flare_power)
	# Arco: un anello in piedi sulla superficie, mezzo dentro la stella, che cresce e si spegne.
	var axis: Vector3 = _flare_dir.cross(Vector3.UP).normalized()
	var grow: float = 1.0 - pow(1.0 - minf(t * 1.6, 1.0), 2.0)
	_arc.visible = true
	_arc.global_basis = Basis(_flare_dir, axis, _flare_dir.cross(axis)).scaled(Vector3.ONE * radius * (0.25 + 0.75 * grow * _flare_power))
	_arc.global_position = _star.global_position + _flare_dir * radius * 0.95
	_arc_material.albedo_color = Color(1.0, 0.6, 0.25, 0.9 * pow(1.0 - t, 1.2))
	# Vampata: un getto che si allunga.
	_jet.visible = true
	_jet.global_basis = _basis_along(_flare_dir).scaled(Vector3(radius * 1.3, radius * (0.5 + 3.5 * grow * _flare_power), radius * 1.3))
	_jet.global_position = _star.global_position + _flare_dir * radius * 0.8
	_jet_material.set_shader_parameter("opacity", pow(1.0 - t, 1.3))


# ---------------- Supernova ----------------

func _start_nova(event: Dictionary) -> void:
	_nova_direction(event)
	_nova_age = 0.0
	_nova_power = clampf(event["power"], 0.4, 1.0)
	_play(&"supernova")


## La direzione si sceglie una volta per evento, in un punto del cielo che la camera sta guardando.
func _nova_direction(event: Dictionary) -> void:
	if is_same(_nova_event, event) and not _nova_event.is_empty():
		return
	_nova_event = event
	var camera: Camera3D = _rig.camera()
	var size: Vector2 = get_viewport().get_visible_rect().size
	var side: float = 0.72 if (event["at"] as int) % 2 == 0 else 0.28
	_sky_material.set_shader_parameter("direction", camera.project_ray_normal(Vector2(size.x * side, size.y * 0.24)))


func _update_nova(delta: float, camera: Camera3D) -> void:
	var amount: float = 0.0
	var point: float = 0.0
	if _nova_age >= 0.0:
		_nova_age += delta
		var t: float = _nova_age / NOVA_TIME
		if t >= 1.0:
			_nova_age = -1.0
			_nova_event = {}
		else:
			amount = 0.8 * minf(1.0, _nova_age / 0.12) * pow(1.0 - t, 2.2) * _nova_power
			point = pow(1.0 - t, 0.8)
	elif not Cosmos.is_quiet():
		# Prima dell'esplosione: una stella del cielo si fa sempre più luminosa.
		for event: Dictionary in _sim.hazards:
			if (event["kind"] as int) == HazardSystem.Kind.SUPERNOVA:
				_nova_direction(event)
				var lead: float = HazardSystem.LEAD[HazardSystem.Kind.SUPERNOVA]
				point = maxf(point, 0.15 + 0.35 * clampf(1.0 - ((event["at"] as int) - _sim.steps_done) / lead, 0.0, 1.0))
	_sky.visible = amount > 0.002 or point > 0.002
	if _sky.visible:
		_sky.global_position = camera.global_position
		_sky_material.set_shader_parameter("amount", amount)
		_sky_material.set_shader_parameter("point", point)
	# La luce arriva anche sui pianeti: l'ambiente si schiarisce di azzurro per un attimo.
	if _environment != null:
		_environment.ambient_light_energy = _ambient_energy + 1.6 * amount
		_environment.ambient_light_color = _ambient_color.lerp(Color(0.7, 0.85, 1.0), minf(1.0, amount * 2.0))


# ---------------- Camera e suoni ----------------

## Scossa breve: si somma alla posizione della camera e torna a zero da sola, in tempo reale.
func _shake(delta: float, camera: Camera3D) -> void:
	if _trauma <= 0.0:
		return
	_trauma = maxf(0.0, _trauma - SHAKE_DECAY * delta)
	_shake_time += delta * 34.0
	var amplitude: float = _trauma * _trauma * _rig.distance * 0.035
	camera.h_offset = amplitude * sin(_shake_time * 1.7)
	camera.v_offset += amplitude * sin(_shake_time * 2.3)
	if _trauma <= 0.0:
		camera.h_offset = 0.0


func _play(key: StringName) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(key, -10.0)) < MIN_GAP:
		return
	_last_played[key] = now
	_players[key].pitch_scale = randf_range(0.96, 1.04)
	_players[key].play()


# ---------------- Pezzi comuni ----------------

func _tail_material(tint: Color, seed_value: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TAIL_SHADER
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("seed", seed_value)
	return material


## Cono con la testa nell'origine e il corpo lungo +Y: basta orientare e scalare il nodo restituito.
func _tail(material: ShaderMaterial) -> Node3D:
	var pivot := Node3D.new()
	var cone := MeshInstance3D.new()
	cone.mesh = _cone
	cone.position.y = 0.5
	cone.material_override = material
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(cone)
	return pivot


## Base con l'asse Y lungo una direzione.
func _basis_along(direction: Vector3) -> Basis:
	var y: Vector3 = direction.normalized()
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))
