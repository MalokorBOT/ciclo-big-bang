extends Node3D
## Scena principale: il sistema solare che il giocatore sta guardando (stella + pianeti a placche).
## Legge la simulazione (autoload Cosmos) e la disegna; inoltra i comandi del giocatore.
## La galassia attorno si vede dalla mappa dell'HUD.
##
## Albero:
##   SolarSystem (Node3D)
##   ├── WorldEnvironment
##   ├── CameraRig (Node3D, camera_rig.gd) > Camera3D
##   ├── Star (Node3D, star_view.gd)
##   ├── Orbits (Node3D)  > un MeshInstance3D per orbita
##   ├── Planets (Node3D) > un PlanetView per pianeta
##   ├── HazardFx (Node3D, world/effects/hazard_fx.gd) scene dei pericoli e degli interventi, creato da codice
##   ├── Hud (CanvasLayer, hud.gd)
##   └── Sfx (Node, sfx.gd)

## Le orbite reali durano circa un anno: a 1000 anni al secondo sarebbero invisibili.
## Sullo schermo il moto orbitale è rallentato di questo fattore (un'orbita di 1 anno = 20 s a x1).
const VISUAL_YEARS_PER_SIM_YEAR: float = 1.0 / 20000.0
## In single player accelerare il tempo accelera le orbite solo un po' (x4 = doppio, x16 = triplo),
## altrimenti a x16 i pianeti girerebbero troppo in fretta per guardarli.
const PLANET_LIFT: float = 0.24
## Distanze sullo schermo: le orbite vere vanno da 0,01 a 100 UA, quindi si usa una scala logaritmica.
## Ogni raddoppio della distanza dalla stella sposta l'orbita di ORBIT_STEP unità.
const ORBIT_STEP: float = 4.2
## Le lune girano attorno al loro pianeta a questa distanza (in raggi del pianeta) più MOON_STEP per ogni luna.
const MOON_FIRST: float = 2.9
const MOON_STEP: float = 1.0
const REFRESH_INTERVAL: float = 0.1
const ORBIT_SEGMENTS: int = 96
const SYSTEM_VIEW_DISTANCE: float = 15.0
const PLANET_VIEW_DISTANCE: float = 3.0
## Distanza minima della camera dal centro di un pianeta, in raggi: è la vista dall'alto sulla superficie.
const SURFACE_VIEW_RADII: float = 1.6
const SYSTEM_MIN_DISTANCE: float = 1.6

var _planet_views: Array[PlanetView] = []
var _orbit_meshes: Array[MeshInstance3D] = []
var _refresh_timer: float = 0.0
var _selected: int = -1
var _visual_years: float = 0.0
## Scala delle orbite del sistema che si sta guardando.
var _inner_au: float = 1.0
var _orbit_base: float = 2.0
## Per ogni corpo: il numero d'ordine tra le lune del suo pianeta (0 per i pianeti).
var _moon_rank := PackedInt32Array()

@onready var _rig: CameraRig = $CameraRig
@onready var _star: StarView = $Star
@onready var _orbits_root: Node3D = $Orbits
@onready var _planets_root: Node3D = $Planets
@onready var _hud: Hud = $Hud
@onready var _sfx: Sfx = $Sfx
var _surface: SurfaceView
var _fx: HazardFx
var _surface_planet: int = -1


func _ready() -> void:
	Cosmos.big_bang.connect(_on_big_bang)
	Cosmos.system_entered.connect(_on_system_entered)
	Cosmos.system_ready.connect(_on_system_ready)
	Cosmos.system_lost.connect(_on_system_lost)
	Cosmos.colonists_arrived.connect(_on_colonists_arrived)
	Cosmos.cycle_finished.connect(_hud.show_summary)
	_hud.focus_requested.connect(_focus)
	_hud.nudge_requested.connect(_on_nudge_requested)
	_hud.purify_requested.connect(_on_purify_requested)
	_hud.deflect_requested.connect(func() -> void:
		if Cosmos.sim.deflect():
			_sfx.play(&"travel")
			_hud.toast("Deviato: non colpirà nessuno.", 3.0))
	_hud.comet_requested.connect(func() -> void:
		if _selected >= 0 and Cosmos.sim.send_comet(_selected):
			_hud.toast("Una cometa porta acqua su %s." % Cosmos.sim.planets[_selected].data.display_name, 3.0))
	_hud.surface_requested.connect(_on_surface_requested)
	_hud.region_requested.connect(_on_region_requested)
	_surface = SurfaceView.new()
	add_child(_surface)
	_fx = HazardFx.new()
	_fx.name = "HazardFx"
	add_child(_fx)
	_fx.setup(_star, _rig, ($WorldEnvironment as WorldEnvironment).environment)
	_hud.travel_requested.connect(_on_travel_requested)
	_hud.approach_chosen.connect(_on_approach_chosen)
	_hud.reset_requested.connect(Cosmos.reset_everything)
	_hud.started.connect(func() -> void:
		_sfx.play(&"big_bang")
		_sfx.start_ambient())
	_rig.tapped.connect(_on_tapped)
	_on_big_bang(Cosmos.cycle_index)
	_on_system_entered(Cosmos.view_index)


## Nuovo ciclo: galassia nuova, quindi si ricollegano i suoi segnali.
func _on_big_bang(cycle_index: int) -> void:
	var g: GalaxySim = Cosmos.galaxy
	g.life_born.connect(_on_galaxy_life_born)
	g.star_collapsed.connect(_on_galaxy_star_collapsed)
	g.colonized.connect(_on_galaxy_colonized)
	g.contact_made.connect(_on_galaxy_contact_made)
	g.contact_pending.connect(_on_galaxy_contact_pending)
	g.conquered.connect(_on_galaxy_conquered)
	g.probe_sent.connect(_on_galaxy_probe_sent)
	g.hybrid_created.connect(_on_galaxy_hybrid_created)
	g.raider_acted.connect(_on_galaxy_raider_acted)
	g.bound_changed.connect(_on_galaxy_bound_changed)
	_hud.set_map_open(false)
	_hud.play_big_bang()
	# Dal secondo ciclo in poi la scelta del sistema di partenza arriva qui (al primo, dopo la schermata iniziale).
	if cycle_index > 0 and not Cosmos.is_quiet():
		_hud.begin_start_choice.call_deferred()
	_sfx.play(&"big_bang")
	_hud.toast("Ciclo %d · Fai nascere la vita e portala tra le stelle prima del collasso." % (cycle_index + 1), 7.0)


## Il giocatore guarda un altro sistema: si ricostruiscono stella, orbite e pianeti.
func _on_system_entered(_system: int) -> void:
	_close_surface()
	for view: PlanetView in _planet_views:
		view.queue_free()
	for mesh: MeshInstance3D in _orbit_meshes:
		mesh.queue_free()
	_planet_views.clear()
	_orbit_meshes.clear()

	var sim: SolarSystemSim = Cosmos.sim
	_star.configure(sim.data.star)
	_inner_au = 1000.0 if not sim.planets.is_empty() else maxf(sim.data.debris_belt_au * 0.4, 0.05)
	for p: PlanetState in sim.planets:
		_inner_au = minf(_inner_au, p.data.semi_major_axis_au * (1.0 - p.data.eccentricity) * 0.7)
	_orbit_base = StarView.BASE_RADIUS * sim.data.star.display_size + 1.0 - ORBIT_STEP * 0.6
	_moon_rank.resize(sim.planets.size())
	var moons_of: Dictionary[int, int] = {}
	var names := PackedStringArray()
	var parents := PackedInt32Array()
	for i: int in sim.planets.size():
		var parent: int = sim.planets[i].data.parent
		parents.append(parent)
		_moon_rank[i] = moons_of.get(parent, 0) if parent >= 0 else 0
		if parent >= 0:
			moons_of[parent] = _moon_rank[i] + 1
		var view := PlanetView.new()
		view.name = "Planet_%d" % i
		_planets_root.add_child(view)
		view.setup(sim.planets[i], i * 31.0 + (Cosmos.current_system().seed_value % 1000))
		_planet_views.append(view)
		names.append(sim.planets[i].data.display_name)
		var orbit := MeshInstance3D.new()
		orbit.mesh = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.45, 0.55, 0.7)
		orbit.material_override = mat
		_orbits_root.add_child(orbit)
		_orbit_meshes.append(orbit)

	sim.life_born.connect(_on_life_born)
	sim.life_extinct.connect(func(planet: int) -> void:
		if not Cosmos.is_quiet():
			_hud.toast("La vita su %s si è estinta." % sim.planets[planet].data.display_name))
	sim.raider_struck.connect(_on_raider_struck)
	sim.plate_detached.connect(func(planet: int, _plate: int) -> void:
		if Cosmos.is_quiet():
			return
		_sfx.play(&"plate_break")
		if sim.phase != SolarSystemSim.Phase.COLLAPSE:
			_hud.toast("Un pezzo di %s si è sgretolato." % sim.planets[planet].data.display_name))
	sim.phase_changed.connect(_on_phase_changed)
	sim.mind_awakened.connect(func(planet: int) -> void:
		if Cosmos.is_quiet():
			return
		_sfx.play(&"contact")
		_hud.toast("Su %s le colonie si sono unite: è nata una mente collettiva." % sim.planets[planet].data.display_name, 6.0))
	sim.erupted.connect(func(planet: int, _plate: int) -> void:
		if Cosmos.is_quiet():
			return
		_sfx.play(&"plate_break")
		_hud.toast("Eruzione su %s: lava, gas e acqua in superficie." % sim.planets[planet].data.display_name, 3.0))

	# Sistema senza pianeti: a volte resta una fascia di detriti che non si è mai unita.
	if sim.data.debris_belt_au > 0.0:
		var middle: float = _to_display(Vector2(sim.data.debris_belt_au, 0.0)).length()
		var belt := MeshInstance3D.new()
		belt.mesh = PlanetView._ring_mesh(middle * 0.82, middle * 1.18)
		var belt_material := ShaderMaterial.new()
		belt_material.shader = PlanetView.RING_SHADER
		belt_material.set_shader_parameter("tint", Color(0.62, 0.56, 0.5))
		belt_material.set_shader_parameter("seed", float(Cosmos.current_system().seed_value % 17))
		belt.material_override = belt_material
		belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orbits_root.add_child(belt)
		_orbit_meshes.append(belt)
	sim.hazard_warned.connect(func(event: Dictionary) -> void:
		# Si avvisa solo quando c'è qualcosa da perdere, o quando arriva un sasso grosso.
		if Cosmos.is_quiet() or (sim.total_biomass() <= 0.0 and (event["power"] as float) < 0.7):
			return
		if (event["kind"] as int) != HazardSystem.Kind.FIELD_COLLAPSE:
			_hud.toast("%s: tra %s." % [HazardSystem.describe(sim, event),
				SimClock.format_years(HazardSystem.LEAD[event["kind"]] * SimClock.STEP_YEARS)], 5.0))
	sim.hazard_struck.connect(func(event: Dictionary, lost: float) -> void:
		if Cosmos.is_quiet() or (lost <= 0.05 and (event["kind"] as int) != HazardSystem.Kind.IMPACT):
			return
		# Lampo, onda e suono li fa HazardFx.
		_hud.toast("%s. %s" % [HazardSystem.describe(sim, event),
			"Persa molta vita." if lost > 1.0 else ("Qualche danno." if lost > 0.05 else "Nessuna vittima.")], 4.0))
	_hud.set_planets(names, parents)
	_focus(-1)
	_update_positions()
	var reach: float = 0.0
	for view: PlanetView in _planet_views:
		reach = maxf(reach, view.position.length())
	_fx.bind(sim, _planet_views, reach)
	_refresh()


func _on_system_ready(system: int) -> void:
	var state: StarSystemState = Cosmos.galaxy.systems[system]
	if state.has_life():
		_hud.toast("%s: qui vivono i %s." % [state.display_name, Cosmos.galaxy.species[state.species_id].display_name], 5.0)
	elif state.planet_count == 0:
		_hud.toast("Attorno a %s non c'è nessun pianeta%s. Qui non può nascere niente: guarda altrove dalla Galassia." % [
			state.display_name, ": solo una fascia di detriti" if Cosmos.sim.data.debris_belt_au > 0.0 else ""], 9.0)
	elif not Cosmos.is_universal():
		_hud.toast("%s: sistema sterile. Se qui nasce una specie, resti vincolato a lei." % state.display_name, 6.0)


func _on_system_lost(system: int) -> void:
	if Cosmos.is_quiet():
		return
	_sfx.play(&"star_collapse")
	_hud.toast("La stella %s è collassata. Scegli un altro sistema dalla Galassia." % Cosmos.galaxy.systems[system].display_name, 8.0)
	_hud.set_map_open(true)


func _on_colonists_arrived(_system: int, species: int) -> void:
	_sfx.play(&"probe")
	_hud.toast("Sono arrivati i coloni dei %s." % Cosmos.galaxy.species[species].display_name, 5.0)
	_spawn_ufo(species)


func _process(delta: float) -> void:
	if Cosmos.sim == null or _planet_views.size() != Cosmos.sim.planets.size():
		return
	if Sim.clock.mode == SimClock.Mode.UNIVERSAL:
		# Universo condiviso: la posizione dipende solo dall'ora, uguale su ogni dispositivo.
		_visual_years = Sim.clock.time_years * VISUAL_YEARS_PER_SIM_YEAR
	elif Sim.clock.speed > 0.0:
		var pace: float = 1.0 + 0.5 * log(Sim.clock.speed) / log(2.0)
		_visual_years += delta * SimClock.BASE_YEARS_PER_SECOND * VISUAL_YEARS_PER_SIM_YEAR * pace
	_update_positions()
	var tech: float = 0.0
	var here: StarSystemState = Cosmos.current_system()
	if here != null and here.species_id >= 0:
		tech = here.tech
	for i: int in _planet_views.size():
		_planet_views[i].civilization = tech
		_planet_views[i].set_camera_distance(_rig.distance if i == _selected else 99.0, _rig.camera().global_position)
	_fx.selected = _selected
	_hud.set_surface_view(_surface.is_open())
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = REFRESH_INTERVAL
		_refresh()


func _update_positions() -> void:
	var sim: SolarSystemSim = Cosmos.sim
	var visual_years: float = _visual_years
	for i: int in _planet_views.size():
		var p: PlanetState = sim.planets[i]
		if p.data.parent >= 0:
			continue
		# Il moto sullo schermo segue la terza legge di Keplero in proporzione, rallentato per le orbite più strette.
		var period: float = OrbitMath.period_years(p.semi_major_axis_au, sim.data.star.mass_solar)
		var shown_period: float = clampf(pow(maxf(period, 0.0001), 0.6), 0.6, 40.0)
		var anomaly: float = OrbitMath.mean_anomaly(visual_years, shown_period, p.data.phase_at_epoch)
		_planet_views[i].position = _orbit_basis(p) * _to_display(OrbitMath.position_au(p.semi_major_axis_au, p.eccentricity, anomaly))
	for i: int in _planet_views.size():
		var p: PlanetState = sim.planets[i]
		if p.data.parent < 0 or p.data.parent >= _planet_views.size():
			continue
		var parent_view: PlanetView = _planet_views[p.data.parent]
		var r: float = _moon_distance(i)
		# Le lune più vicine girano più in fretta (Keplero: periodo ∝ distanza^1,5).
		var angle: float = p.data.phase_at_epoch + visual_years * 9.0 / pow(r / parent_view.world_radius(), 1.5)
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(p.data.inclination_deg * 2.0))
		_planet_views[i].position = parent_view.position + tilt * Vector3(cos(angle) * r, 0.0, sin(angle) * r)
		_orbit_meshes[i].position = parent_view.position


## Distanza sullo schermo di una luna dal centro del suo pianeta.
func _moon_distance(index: int) -> float:
	var parent_view: PlanetView = _planet_views[Cosmos.sim.planets[index].data.parent]
	return parent_view.world_radius() * (MOON_FIRST + MOON_STEP * _moon_rank[index]) + _planet_views[index].world_radius()


func _refresh() -> void:
	var sim: SolarSystemSim = Cosmos.sim
	_star.refresh(sim.luminosity, sim.star_radius_factor)
	for i: int in _planet_views.size():
		_planet_views[i].refresh()
		_draw_orbit(i, sim.planets[i])
	_refresh_surface()
	_hud.refresh()


func _draw_orbit(index: int, p: PlanetState) -> void:
	var mesh := _orbit_meshes[index].mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	if p.data.parent >= 0:
		var r: float = _moon_distance(index)
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(p.data.inclination_deg * 2.0))
		for k: int in 49:
			mesh.surface_add_vertex(tilt * Vector3(cos(TAU * k / 48.0) * r, 0.0, sin(TAU * k / 48.0) * r))
	else:
		var basis: Basis = _orbit_basis(p)
		for k: int in ORBIT_SEGMENTS + 1:
			mesh.surface_add_vertex(basis * _to_display(OrbitMath.position_au(p.semi_major_axis_au, p.eccentricity, TAU * k / ORBIT_SEGMENTS)))
	mesh.surface_end()
	# Il colore dell'orbita dice lo stato del pianeta anche da lontano.
	var color := Color(0.4, 0.48, 0.62)
	if p.shield_steps > 0:
		color = Color(1.0, 0.85, 0.35)
	elif Cosmos.sim.max_corruption(index) >= 0.25:
		color = Color(0.75, 0.3, 1.0)
	elif p.life_alive:
		color = Color(0.45, 1.0, 0.55)
	elif p.window_strength > AbiogenesisSystem.WINDOW_THRESHOLD:
		color = Color(0.3, 0.85, 0.8)
	(_orbit_meshes[index].material_override as StandardMaterial3D).albedo_color = color


## Orientamento dell'ellisse nello spazio: il perielio gira lentamente (precessione) e il piano è un po' inclinato.
## È solo aspetto: il clima dipende da distanza media ed eccentricità, non dalla direzione dell'ellisse.
func _orbit_basis(p: PlanetState) -> Basis:
	var turn: float = deg_to_rad(p.data.periapsis_deg) + TAU * Cosmos.sim.time_years() / p.data.precession_period_years
	return Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, deg_to_rad(p.data.inclination_deg))


## Posizione sullo schermo di un punto del piano orbitale (UA), con le distanze compresse.
func _to_display(au: Vector2) -> Vector3:
	var r: float = au.length()
	if r < 0.000001:
		return Vector3.ZERO
	var d: float = _orbit_base + ORBIT_STEP * log(1.0 + r / _inner_au) / log(2.0)
	return Vector3(au.x / r * d, 0.0, au.y / r * d)


# ---------------- Comandi del giocatore ----------------

func _focus(planet: int) -> void:
	_close_surface()
	_selected = planet
	_hud.select(planet)
	if planet < 0 or planet >= _planet_views.size():
		# La vista d'insieme si allarga quanto serve per l'orbita più esterna.
		var widest: float = 0.0
		for p: PlanetState in Cosmos.sim.planets:
			widest = maxf(widest, _to_display(Vector2(OrbitMath.apoapsis_au(p.semi_major_axis_au, p.eccentricity), 0.0)).length())
		_rig.min_distance = SYSTEM_MIN_DISTANCE
		_rig.max_distance = 140.0
		_rig.surface_radius = 0.0
		_rig.focus_on(_star, clampf(widest * 1.9, SYSTEM_VIEW_DISTANCE, 130.0))
	else:
		var radius: float = _planet_views[planet].world_radius()
		_rig.min_distance = radius * SURFACE_VIEW_RADII
		_rig.surface_radius = radius
		_rig.focus_on(_planet_views[planet], maxf(PLANET_VIEW_DISTANCE, radius * 4.2), PLANET_LIFT)
		# Si arriva dal lato illuminato, un po' di fianco: si vedono il giorno e il confine con la notte.
		var to_star: Vector3 = -_planet_views[planet].global_position.normalized()
		if to_star.length() > 0.5:
			_rig.look_from((to_star + to_star.cross(Vector3.UP) * 0.7 + Vector3.UP * 0.45).normalized())


## Apre la vista di una regione del pianeta scelto (la più viva), o la chiude.
func _on_surface_requested() -> void:
	if _surface.is_open():
		_close_surface()
		return
	if _selected < 0 or _selected >= Cosmos.sim.planets.size():
		return
	var p: PlanetState = Cosmos.sim.planets[_selected]
	var best: int = -1
	var most: float = -1.0
	for i: int in PlanetState.PLATES:
		if p.detached[i] != 0:
			continue
		# Si sceglie la regione con più vita; senza vita, quella con più mare (o lava).
		var value: float = (10.0 + p.colonies[i].biomass + p.colonies[i].grazers + p.colonies[i].hunters) if p.colonies[i] != null else maxf(p.liquid[i], p.lava[i])
		if value > most:
			most = value
			best = i
	if best < 0:
		_hud.toast("Questo mondo è andato in pezzi: non c'è più una superficie da guardare.", 4.0)
		return
	_open_region(best)


func _open_region(plate: int) -> void:
	_surface_planet = _selected
	_rig.set_process_unhandled_input(false)
	var here: StarSystemState = Cosmos.current_system()
	_surface.open(Cosmos.sim.planets[_selected], plate, Cosmos.sim.data.star.color, (here.seed_value if here != null else 1) + _selected * 7919 + plate * 131)
	_refresh_surface()


func _on_region_requested(step: int) -> void:
	if not _surface.is_open():
		return
	var p: PlanetState = Cosmos.sim.planets[_surface_planet]
	var plate: int = _surface.plate
	for attempt: int in PlanetState.PLATES:
		plate = posmod(plate + step, PlanetState.PLATES)
		if p.detached[plate] == 0:
			break
	_open_region(plate)


func _close_surface() -> void:
	if _surface == null or not _surface.is_open():
		return
	_surface.close()
	_surface_planet = -1
	_rig.set_process_unhandled_input(true)
	_hud.set_surface_info("", "")


func _refresh_surface() -> void:
	if not _surface.is_open():
		return
	if _surface_planet < 0 or _surface_planet >= Cosmos.sim.planets.size() or Cosmos.sim.planets[_surface_planet] != _surface.planet \
			or _surface.planet.detached[_surface.plate] != 0:
		_close_surface()
		return
	_surface.refresh()
	var info: Array[String] = _surface.describe(_surface.planet.data.display_name)
	_hud.set_surface_info(info[0], info[1])


func _on_tapped(screen_position: Vector2) -> void:
	var camera: Camera3D = _rig.camera()
	var best: int = -1
	var best_distance: float = 70.0
	for i: int in _planet_views.size():
		var world: Vector3 = _planet_views[i].global_position
		if camera.is_position_behind(world):
			continue
		var d: float = camera.unproject_position(world).distance_to(screen_position)
		if d < best_distance:
			best_distance = d
			best = i
	if best >= 0:
		_focus(best)


func _on_nudge_requested(direction: float) -> void:
	if _selected < 0:
		return
	if Cosmos.sim.nudge_orbit(_selected, direction):
		var moved: PlanetState = Cosmos.sim.planets[_selected]
		if moved.data.parent >= 0:
			moved = Cosmos.sim.planets[moved.data.parent]
		_hud.toast("Orbita di %s %s." % [
			moved.data.display_name,
			"allontanata" if direction > 0.0 else "avvicinata"], 2.0)


func _on_purify_requested() -> void:
	if _selected >= 0 and Cosmos.sim.purify(_selected):
		_hud.toast("%s protetto." % Cosmos.sim.planets[_selected].data.display_name, 2.0)


# ---------------- Eventi della simulazione ----------------

func _on_life_born(planet: int, _plate: int) -> void:
	if Cosmos.is_quiet():
		return
	_sfx.play(&"life_born")
	var newborn: PlanetState = Cosmos.sim.planets[planet]
	var genome: Genome = newborn.dominant_genome()
	_hud.toast("È nata la vita su %s%s" % [newborn.data.display_name,
		": %s." % LifeChemistry.describe(genome) if genome != null else "!"], 8.0)
	# Solo la prima nascita del sistema ferma il gioco: le successive sono la stessa specie che riparte.
	if Cosmos.sim.species_born <= 1:
		_slow_down()
		# Chi sta guardando una regione da vicino non viene strappato via: basta l'avviso.
		if not _surface.is_open():
			_focus(planet)


func _on_raider_struck(planet: int, _plate: int) -> void:
	if Cosmos.is_quiet():
		return
	_sfx.play(&"raider_strike")
	if Cosmos.sim.planets[planet].shield_steps > 0:
		_hud.toast("Colpo del Razziatore respinto su %s." % Cosmos.sim.planets[planet].data.display_name, 4.0)
		return
	_hud.toast("Il Razziatore colpisce %s." % Cosmos.sim.planets[planet].data.display_name, 4.0)


func _on_phase_changed(phase: SolarSystemSim.Phase) -> void:
	if not Cosmos.is_quiet() and phase == SolarSystemSim.Phase.COLLAPSE:
		_sfx.play(&"star_collapse")
		_hud.toast("La stella si gonfia: il sistema sta collassando.", 6.0)
		_slow_down()
		_focus(-1)


## Agli eventi critici il tempo torna a x1 (solo single player).
func _slow_down() -> void:
	if Sim.clock.mode == SimClock.Mode.LOCAL and Sim.clock.speed > 1.0:
		Sim.set_speed(1.0)


# ---------------- Galassia ----------------

func _on_travel_requested(system: int) -> void:
	if Cosmos.travel_to(system):
		_sfx.play(&"travel")
		_hud.set_map_open(false)
		_hud.toast("Viaggio verso %s..." % Cosmos.galaxy.systems[system].display_name, 3.0)


func _on_approach_chosen(approach: GalaxySim.Approach) -> void:
	var g: GalaxySim = Cosmos.galaxy
	if g.pending_contact.x < 0:
		return
	var other: String = g.species[g.pending_contact.y].display_name
	var result: float = g.answer_contact(approach)
	var outcome: String = "si osservano a distanza"
	if result >= GalaxySim.TRADE_FROM:
		outcome = "nasce una rotta di scambio"
	elif result <= GalaxySim.WAR_FROM:
		outcome = "è guerra"
	_hud.toast("%s con i %s: %s." % [GalaxySim.APPROACH_NAMES[approach], other, outcome], 6.0)


func _species_name(id: int) -> String:
	return Cosmos.galaxy.species[id].display_name


func _system_name(index: int) -> String:
	return Cosmos.galaxy.systems[index].display_name


func _on_galaxy_life_born(system: int, species: int) -> void:
	if Cosmos.is_quiet() or system == Cosmos.view_index:
		return
	_hud.map_flash(system, system, Color(0.45, 1.0, 0.55))
	_hud.toast("Su %s è nata una specie: i %s." % [_system_name(system), _species_name(species)], 4.0)


func _on_galaxy_star_collapsed(system: int) -> void:
	if Cosmos.is_quiet() or system == Cosmos.view_index:
		return
	_hud.map_flash(system, system, Color(1.0, 0.6, 0.3))
	_hud.toast("La stella %s è collassata." % _system_name(system), 4.0)


func _on_galaxy_colonized(system: int, species: int, from_system: int) -> void:
	if Cosmos.is_quiet():
		return
	_hud.map_flash(from_system, system, Cosmos.galaxy.species[species].color)
	if Cosmos.galaxy.species[species].witnessed:
		_sfx.play(&"travel")
		_hud.toast("La tua specie, i %s, colonizza %s!" % [_species_name(species), _system_name(system)], 6.0)
	elif system != Cosmos.view_index:
		_hud.toast("I %s colonizzano %s." % [_species_name(species), _system_name(system)], 4.0)


func _on_galaxy_contact_made(a: int, b: int, relation: float) -> void:
	if Cosmos.is_quiet():
		return
	if relation >= GalaxySim.TRADE_FROM:
		_sfx.play(&"contact")
		_hud.toast("I %s e i %s aprono una rotta di scambio." % [_species_name(a), _species_name(b)], 5.0)
	elif relation <= GalaxySim.WAR_FROM:
		_sfx.play(&"raider_strike")
		_hud.toast("Guerra tra i %s e i %s." % [_species_name(a), _species_name(b)], 5.0)


func _on_galaxy_contact_pending(own_species: int, other_species: int) -> void:
	if Cosmos.is_quiet():
		return
	_sfx.play(&"contact")
	_slow_down()
	_hud.toast("Primo contatto: i %s incontrano i %s. Scegli come si presentano." % [_species_name(own_species), _species_name(other_species)], 8.0)
	_hud.set_map_open(true)


func _on_galaxy_conquered(system: int, by_species: int) -> void:
	if not Cosmos.is_quiet():
		_hud.toast("I %s conquistano %s." % [_species_name(by_species), _system_name(system)], 5.0)


func _on_galaxy_probe_sent(from_system: int, to_system: int, species: int) -> void:
	if Cosmos.is_quiet():
		return
	_hud.map_flash(from_system, to_system, Cosmos.galaxy.species[species].color)
	if to_system == Cosmos.view_index:
		_sfx.play(&"probe")
		_hud.toast("Una sonda dei %s studia questo sistema." % _species_name(species), 5.0)
		_spawn_ufo(species)


func _on_galaxy_hybrid_created(system: int, by_species: int) -> void:
	if Cosmos.is_quiet():
		return
	_hud.toast("I %s hanno creato un ibrido su %s." % [_species_name(by_species), _system_name(system)], 5.0)
	if system == Cosmos.view_index:
		_spawn_ufo(by_species)


func _on_galaxy_raider_acted(action: GalaxySim.RaiderAction, system: int, _strength: float) -> void:
	if Cosmos.is_quiet():
		return
	_hud.map_flash(system, system, Color(0.75, 0.3, 1.0))
	if action == GalaxySim.RaiderAction.HYBRID:
		_hud.toast("Il Razziatore ha imparato: pianta un ibrido di studio su %s." % _system_name(system), 6.0)
	elif system != Cosmos.view_index:
		_sfx.play(&"raider_strike")
		_hud.toast("Il Razziatore colpisce %s." % _system_name(system), 4.0)


func _on_galaxy_bound_changed(bound: bool, system: int) -> void:
	if Cosmos.is_quiet():
		return
	if bound:
		_hud.toast("Una specie è nata sotto i tuoi occhi: resti vincolato a %s finché vive." % _system_name(system), 8.0)
	else:
		_hud.toast("Il vincolo con %s è sciolto: puoi viaggiare nella Galassia." % _system_name(system), 7.0)


## Una sonda visibile attorno al pianeta più vivo del sistema.
func _spawn_ufo(species: int) -> void:
	if _planet_views.is_empty():
		return
	var target: int = 0
	for i: int in _planet_views.size():
		if Cosmos.sim.planets[i].total_biomass() > Cosmos.sim.planets[target].total_biomass():
			target = i
	var ufo := UfoView.new()
	_planet_views[target].add_child(ufo)
	ufo.setup(Cosmos.galaxy.species[species].color, randf() * TAU)
