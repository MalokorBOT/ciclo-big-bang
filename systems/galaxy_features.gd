class_name GalaxyFeatures
extends RefCounted
## I corpi della galassia che non sono sistemi: nebulose, ammassi di stelle, il buco nero centrale e le stelle di fondo.
## Solo matematica, ripetibile dal seme. Quasi tutto viene dal Big Bang simulato:
## - nebulose: il gas e la polvere che non sono finiti in nessuna stella. Vicino a una stella calda il gas brilla
##   (nebulosa a emissione); lontano resta una nube fredda e buia; se è fatta di elementi pesanti è una nube di polvere;
## - ammassi aperti: dove il collasso ha raccolto molta materia non nasce una stella sola ma una famiglia di sorelle;
## - stelle di fondo: una per frammento, lungo la stessa struttura della galassia;
## - buco nero centrale: nel baricentro di tutta la materia.
## Gli ammassi globulari (sfere di stelle vecchissime nell'alone) sono l'unica cosa messa a caso: la simulazione
## del Big Bang qui è troppo piccola per farli nascere da sola.

enum Kind { EMISSION_NEBULA, DARK_NEBULA, DUST_CLOUD, OPEN_CLUSTER, GLOBULAR_CLUSTER, CORE }

const KIND_NAMES: Array[String] = ["Nebulosa a emissione", "Nube fredda", "Nube di polvere", "Ammasso aperto", "Ammasso globulare", "Buco nero centrale"]
const NEBULA_CELL: float = 18.0
const MAX_NEBULAE: int = 14
const HOT_STAR_REACH: float = 36.0
const CLUSTER_MASS: float = 1.4

## Ogni corpo: {"kind", "position", "radius", "name", "text", "color", "stars": PackedVector2Array, "mass"}.
var objects: Array[Dictionary] = []
var field_stars: PackedVector2Array = PackedVector2Array()
var field_colors: PackedColorArray = PackedColorArray()


func _init(birth: BigBangSim, systems: Array[StarSystemState], rng: RandomNumberGenerator) -> void:
	_nebulae(birth, systems)
	_clusters(birth, systems, rng)
	_core(birth)
	_field(birth, rng)


func count_of(kind: int) -> int:
	var n: int = 0
	for o: Dictionary in objects:
		if o["kind"] == kind:
			n += 1
	return n


func _nebulae(birth: BigBangSim, systems: Array[StarSystemState]) -> void:
	# Si raggruppano i frammenti rimasti liberi: dove ce ne sono almeno due vicini c'è una nube.
	var cells: Dictionary[Vector2i, PackedInt32Array] = {}
	for i: int in BigBangSim.FRAGMENTS:
		if birth.system_of[i] >= 0:
			continue
		var cell := Vector2i((birth.free_position[i] / NEBULA_CELL).floor())
		if not cells.has(cell):
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	var keys: Array[Vector2i] = cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return cells[a].size() > cells[b].size() if cells[a].size() != cells[b].size() else (a.x < b.x if a.x != b.x else a.y < b.y))
	var number: int = 1
	for cell: Vector2i in keys:
		var members: PackedInt32Array = cells[cell]
		if members.size() < 2 or number > MAX_NEBULAE:
			break
		var centre := Vector2.ZERO
		var mass: float = 0.0
		var by_element := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
		for i: int in members:
			centre += birth.free_position[i] * birth.mass[i]
			mass += birth.mass[i]
			by_element[birth.element[i]] += birth.mass[i]
		centre /= mass
		var gas: float = by_element[BigBangSim.Element.GAS] / mass
		var heavy: int = BigBangSim.Element.ICE
		for e: int in range(1, 5):
			if by_element[e] > by_element[heavy]:
				heavy = e
		var lit_by: StarSystemState = null
		var nearest: float = HOT_STAR_REACH
		for s: StarSystemState in systems:
			if s.star_kind == StarCatalog.Kind.WHITE_STAR or s.star_kind == StarCatalog.Kind.BLUE_GIANT:
				var d: float = s.position.distance_to(centre)
				if d < nearest:
					nearest = d
					lit_by = s
		var kind: int = Kind.DUST_CLOUD
		var color: Color = BigBangSim.ELEMENT_COLORS[heavy].darkened(0.35)
		var text: String = "Polvere di %s lasciata dalle prime stelle esplose e mai raccolta da nessuna stella." % BigBangSim.ELEMENT_NAMES[heavy]
		if gas >= 0.5 and lit_by != null:
			kind = Kind.EMISSION_NEBULA
			color = Color(1.0, 0.35, 0.5)
			text = "Gas del Big Bang mai finito in una stella. La luce di %s lo accende e lo fa brillare di rosso." % lit_by.display_name
		elif gas >= 0.5:
			kind = Kind.DARK_NEBULA
			color = Color(0.4, 0.45, 0.7)
			text = "Idrogeno ed elio freddi, lontani da ogni stella calda: una nube buia che nasconde quello che ha dietro."
		objects.append({"kind": kind, "position": centre, "radius": 5.0 + 3.0 * sqrt(mass), "name": "%s %d" % [KIND_NAMES[kind], number],
			"text": text,
			"color": color, "stars": PackedVector2Array(), "mass": mass / birth.mean_mass})
		number += 1


func _clusters(birth: BigBangSim, systems: Array[StarSystemState], rng: RandomNumberGenerator) -> void:
	# Ammassi aperti: dove il collasso ha raccolto tanta materia sono nate più stelle insieme.
	for s: StarSystemState in systems:
		var relative: float = birth.system_mass[s.index] / birth.mean_mass
		if relative < CLUSTER_MASS:
			continue
		var stars := PackedVector2Array()
		for k: int in clampi(roundi(relative * 9.0), 10, 40):
			stars.append(Vector2(rng.randfn(0.0, 4.5), rng.randfn(0.0, 4.5)))
		objects.append({"kind": Kind.OPEN_CLUSTER, "position": s.position, "radius": 9.0, "name": "Ammasso di %s" % s.display_name,
			"text": "%d stelle sorelle nate dalla stessa nube di %s. Sono giovani e si disperderanno col tempo." % [stars.size(), s.display_name],
			"color": Color(0.75, 0.85, 1.0), "stars": stars, "mass": relative})
	# Ammassi globulari nell'alone, fuori dal disco.
	for k: int in rng.randi_range(4, 7):
		var angle: float = rng.randf_range(0.0, TAU)
		var centre: Vector2 = Vector2(cos(angle), sin(angle)) * BigBangSim.GALAXY_RADIUS * rng.randf_range(1.28, 1.5)
		var stars := PackedVector2Array()
		for n: int in 46:
			stars.append(Vector2(rng.randfn(0.0, 2.6), rng.randfn(0.0, 2.6)))
		objects.append({"kind": Kind.GLOBULAR_CLUSTER, "position": centre, "radius": 7.0, "name": "Ammasso globulare %d" % (k + 1),
			"text": "Una sfera fitta di stelle vecchissime, nate poco dopo il Big Bang, che gira fuori dal disco della galassia. Quasi niente elementi pesanti: quasi niente pianeti.",
			"color": Color(1.0, 0.8, 0.55), "stars": stars, "mass": 3.0})


func _core(birth: BigBangSim) -> void:
	var centre := Vector2.ZERO
	var total: float = 0.0
	for i: int in BigBangSim.FRAGMENTS:
		centre += birth.free_position[i] * birth.mass[i]
		total += birth.mass[i]
	centre /= total
	objects.append({"kind": Kind.CORE, "position": centre, "radius": 8.0, "name": "Buco nero centrale",
		"text": "Nel baricentro della galassia la materia è caduta su se stessa: un buco nero milioni di volte più pesante di una stella. Il gas che gli gira attorno brilla; tutto il resto della galassia gli orbita intorno.",
		"color": Color(1.0, 0.75, 0.4), "stars": PackedVector2Array(), "mass": total / birth.mean_mass})


func _field(birth: BigBangSim, rng: RandomNumberGenerator) -> void:
	# Una stella di fondo per frammento, più il rigonfiamento di stelle vecchie attorno al centro.
	var centre: Vector2 = objects[objects.size() - 1]["position"]
	for i: int in BigBangSim.FRAGMENTS + 140:
		var p: Vector2
		var old: bool = i >= BigBangSim.FRAGMENTS
		if old:
			p = centre + Vector2(rng.randfn(0.0, 13.0), rng.randfn(0.0, 13.0))
		else:
			p = birth.free_position[i] + Vector2(rng.randfn(0.0, 6.0), rng.randfn(0.0, 6.0))
		field_stars.append(p)
		# Come nella realtà, quasi tutte le stelle sono nane rosse.
		var roll: float = rng.randf()
		var color := Color(1.0, 0.55, 0.4)
		if old:
			color = Color(1.0, 0.82, 0.6)
		elif roll > 0.97:
			color = Color(0.7, 0.8, 1.0)
		elif roll > 0.92:
			color = Color(0.95, 0.97, 1.0)
		elif roll > 0.84:
			color = Color(1.0, 0.95, 0.75)
		elif roll > 0.7:
			color = Color(1.0, 0.75, 0.5)
		field_colors.append(Color(color, rng.randf_range(0.25, 0.6)))
