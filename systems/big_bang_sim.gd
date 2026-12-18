class_name BigBangSim
extends RefCounted
## Il Big Bang come esplosione di frammenti di materia. Solo matematica, ripetibile dal seme.
##
## 1. Tutta la materia parte da un punto. L'esplosione non è perfettamente uniforme: poche "irregolarità"
##    tirate a caso spingono più frammenti in certe direzioni e a certe velocità, e cambiano la miscela di elementi.
## 2. I frammenti volano via, ruotando un po' attorno al centro (da qui la forma a disco).
## 3. Dove i frammenti sono più fitti la materia collassa: lì nasce una stella con i suoi pianeti.
##    La massa raccolta decide il tipo di stella; gli elementi raccolti decidono di cosa sono fatti i pianeti.
## I frammenti che restano soli sono polvere tra le stelle.

enum Element { GAS, ICE, CARBON, SILICON, METAL }

const ELEMENT_NAMES: Array[String] = ["gas", "ghiaccio", "carbonio", "silicio", "metallo"]
const ELEMENT_COLORS: Array[Color] = [
	Color(0.75, 0.8, 1.0), Color(0.55, 0.85, 1.0), Color(0.45, 0.9, 0.5), Color(0.95, 0.8, 0.5), Color(1.0, 0.55, 0.4)]
const FRAGMENTS: int = 520
const FLUCTUATIONS: int = 22
## Raggio della galassia in unità della mappa, e distanze di cattura e di separazione tra le stelle.
const GALAXY_RADIUS: float = 96.0
const CAPTURE_RADIUS: float = 13.0
const MIN_SEPARATION: float = 21.0
const MAX_GAP: float = 42.0

## Per frammento: dove arriva volando libero, elemento, massa, sistema che lo cattura (-1 = polvere).
var free_position: PackedVector2Array = PackedVector2Array()
var element: PackedByteArray = PackedByteArray()
var mass: PackedFloat32Array = PackedFloat32Array()
var system_of: PackedInt32Array = PackedInt32Array()
## Per sistema nato: posizione, massa raccolta, abbondanza di ogni elemento rispetto alla media (1 = nella media).
var system_position: PackedVector2Array = PackedVector2Array()
var system_mass: PackedFloat32Array = PackedFloat32Array()
var system_matter: Array[PackedFloat32Array] = []
var mean_mass: float = 1.0


func _init(rng: RandomNumberGenerator, system_count: int) -> void:
	_explode(rng)
	_collapse(system_count)


func _explode(rng: RandomNumberGenerator) -> void:
	# Le irregolarità: direzione, distanza, e una miscela di elementi tutta loro.
	var f_angle := PackedFloat32Array()
	var f_reach := PackedFloat32Array()
	var f_mix: Array[PackedFloat32Array] = []
	for k: int in FLUCTUATIONS:
		f_angle.append(rng.randf_range(0.0, TAU))
		f_reach.append(GALAXY_RADIUS * sqrt(rng.randf_range(0.02, 1.0)))
		var mix := PackedFloat32Array()
		for e: int in Element.size():
			mix.append(rng.randf_range(0.2, 1.0) * (2.2 if e == Element.GAS else 1.0))
		f_mix.append(mix)
	free_position.resize(FRAGMENTS)
	element.resize(FRAGMENTS)
	mass.resize(FRAGMENTS)
	for i: int in FRAGMENTS:
		var angle: float
		var reach: float
		var mix: PackedFloat32Array
		if rng.randf() < 0.72:
			var k: int = rng.randi_range(0, FLUCTUATIONS - 1)
			reach = maxf(2.0, f_reach[k] + rng.randfn(0.0, 6.0))
			angle = f_angle[k] + rng.randfn(0.0, 6.0) / maxf(reach, 8.0)
			mix = f_mix[k]
		else:
			reach = GALAXY_RADIUS * 1.1 * sqrt(rng.randf())
			angle = rng.randf_range(0.0, TAU)
			mix = f_mix[rng.randi_range(0, FLUCTUATIONS - 1)]
		# Rotazione: chi va più lontano resta indietro, e il disco prende i suoi bracci.
		angle += reach / GALAXY_RADIUS * 1.6
		free_position[i] = Vector2(cos(angle), sin(angle)) * reach
		var total: float = 0.0
		for w: float in mix:
			total += w
		var roll: float = rng.randf() * total
		var chosen: int = 0
		for e: int in Element.size():
			roll -= mix[e]
			if roll <= 0.0:
				chosen = e
				break
		element[i] = chosen
		mass[i] = rng.randf_range(0.5, 1.5)


func _collapse(system_count: int) -> void:
	# Densità attorno a ogni frammento: quanta massa ha vicino.
	var density := PackedFloat32Array()
	density.resize(FRAGMENTS)
	var r2: float = CAPTURE_RADIUS * CAPTURE_RADIUS
	for i: int in FRAGMENTS:
		var p: Vector2 = free_position[i]
		for j: int in range(i + 1, FRAGMENTS):
			if p.distance_squared_to(free_position[j]) < r2:
				density[i] += mass[j]
				density[j] += mass[i]
	var order: Array[int] = []
	for i: int in FRAGMENTS:
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return density[a] > density[b] if density[a] != density[b] else a < b)
	# Le stelle nascono nei punti più densi, non troppo vicine tra loro.
	var separation: float = MIN_SEPARATION
	while system_position.size() < system_count and separation > 4.0:
		for i: int in order:
			if system_position.size() >= system_count:
				break
			var ok: bool = true
			for c: Vector2 in system_position:
				if c.distance_to(free_position[i]) < separation:
					ok = false
					break
			if ok:
				system_position.append(free_position[i])
		separation *= 0.8
	# Una stella troppo isolata viene tirata verso le altre: la gravità tiene insieme la galassia.
	for pass_index: int in 4:
		for a: int in system_position.size():
			var nearest: float = INF
			var toward := Vector2.ZERO
			for b: int in system_position.size():
				if a != b and system_position[a].distance_to(system_position[b]) < nearest:
					nearest = system_position[a].distance_to(system_position[b])
					toward = system_position[b]
			if nearest > MAX_GAP:
				system_position[a] = toward + (system_position[a] - toward).normalized() * MAX_GAP * 0.9
	# Ogni frammento va alla stella più vicina, se è a portata; altrimenti resta polvere.
	system_of.resize(FRAGMENTS)
	system_mass.resize(system_position.size())
	var totals: Array[PackedFloat32Array] = []
	for s: int in system_position.size():
		var row := PackedFloat32Array()
		row.resize(Element.size())
		totals.append(row)
	for i: int in FRAGMENTS:
		var best: int = -1
		var best_d: float = CAPTURE_RADIUS * 1.6
		for s: int in system_position.size():
			var d: float = free_position[i].distance_to(system_position[s])
			if d < best_d:
				best_d = d
				best = s
		system_of[i] = best
		if best >= 0:
			system_mass[best] += mass[i]
			totals[best][element[i]] += mass[i]
	var sum: float = 0.0
	var average := PackedFloat32Array()
	average.resize(Element.size())
	for s: int in system_position.size():
		sum += system_mass[s]
		for e: int in Element.size():
			average[e] += totals[s][e]
	mean_mass = maxf(sum / maxi(system_position.size(), 1), 0.001)
	for s: int in system_position.size():
		var row := PackedFloat32Array()
		for e: int in Element.size():
			var share: float = totals[s][e] / maxf(system_mass[s], 0.001)
			var usual: float = average[e] / maxf(sum, 0.001)
			row.append(clampf(share / maxf(usual, 0.001), 0.25, 2.5))
		system_matter.append(row)


## Tipo di stella dalla massa raccolta: tanta materia fa giganti e buchi neri, poca fa nane.
func star_kind(system: int, rng: RandomNumberGenerator) -> int:
	var m: float = system_mass[system] / mean_mass
	var roll: float = rng.randf()
	if m > 1.7:
		return StarCatalog.Kind.BLACK_HOLE if roll < 0.4 else (StarCatalog.Kind.BLUE_GIANT if roll < 0.75 else StarCatalog.Kind.NEUTRON_STAR)
	if m > 1.3:
		return StarCatalog.Kind.WHITE_STAR if roll < 0.45 else (StarCatalog.Kind.RED_GIANT if roll < 0.8 else StarCatalog.Kind.NEUTRON_STAR)
	if m > 0.85:
		return StarCatalog.Kind.YELLOW_DWARF if roll < 0.55 else StarCatalog.Kind.ORANGE_DWARF
	if m > 0.55:
		return StarCatalog.Kind.ORANGE_DWARF if roll < 0.4 else (StarCatalog.Kind.RED_DWARF if roll < 0.85 else StarCatalog.Kind.WHITE_DWARF)
	return StarCatalog.Kind.RED_DWARF if roll < 0.75 else StarCatalog.Kind.WHITE_DWARF


## Frase breve sulla materia di un sistema: "ricco di ghiaccio e carbonio, povero di metallo".
static func describe_matter(matter: PackedFloat32Array) -> String:
	var rich := PackedStringArray()
	var poor := PackedStringArray()
	for e: int in mini(matter.size(), Element.size()):
		if matter[e] >= 1.25:
			rich.append(ELEMENT_NAMES[e])
		elif matter[e] <= 0.75:
			poor.append(ELEMENT_NAMES[e])
	if rich.is_empty() and poor.is_empty():
		return "Materia nella media."
	var parts := PackedStringArray()
	if not rich.is_empty():
		parts.append("ricco di " + " e ".join(rich))
	if not poor.is_empty():
		parts.append("povero di " + " e ".join(poor))
	return "Nato da una nube " + ", ".join(parts) + "."
