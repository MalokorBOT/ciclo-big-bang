class_name BigBangSim
extends RefCounted
## Il Big Bang e la nascita della galassia, con la fisica vera in piccolo. Solo matematica, ripetibile dal seme.
##
## 1. All'inizio c'è solo gas: idrogeno ed elio (tre quarti e un quarto), quasi uniforme. "Quasi": piccole
##    irregolarità tirate a caso, più fitte qui e più rade là.
## 2. Lo spazio si espande (la distanza cresce come il tempo elevato a 2/3, come in un universo di sola materia)
##    e intanto la gravità lavora: ogni zona più fitta attira il gas vicino e diventa ancora più fitta.
##    La gravità si calcola come nelle simulazioni cosmologiche vere (metodo "particle-mesh"): si sparge la
##    massa su una griglia, si risolve l'equazione di Poisson per il potenziale, e ogni frammento scende lungo la pendenza.
## 3. Nei grumi più fitti si accendono le prime stelle, enormi e brevi. Sono loro a fabbricare gli elementi pesanti:
##    - una stella massiccia che esplode (supernova) sparge soprattutto ossigeno (che diventa acqua e ghiaccio),
##      poi silicio, carbonio e ferro;
##    - una stella media che muore gonfiandosi sparge carbonio;
##    - una nana bianca che esplode sparge ferro e silicio.
##    Solo il gas vicino a un'esplosione si arricchisce: il resto resta idrogeno ed elio.
## 4. Dove la materia è più fitta nascono le stelle di oggi con i loro pianeti: la massa raccolta decide la stella,
##    gli elementi raccolti decidono di cosa sono fatti i pianeti (senza polvere di stelle, niente mondi di roccia).

enum Element { GAS, ICE, CARBON, SILICON, METAL }
enum Blast { SUPERNOVA, DYING_STAR, WHITE_DWARF }

const ELEMENT_NAMES: Array[String] = ["gas", "ghiaccio", "carbonio", "silicio", "metallo"]
const ELEMENT_COLORS: Array[Color] = [
	Color(0.75, 0.8, 1.0), Color(0.55, 0.85, 1.0), Color(0.45, 0.9, 0.5), Color(0.95, 0.8, 0.5), Color(1.0, 0.55, 0.4)]
const BLAST_NAMES: Array[String] = ["supernova", "stella morente", "nana bianca che esplode"]
## Che cosa sparge ogni tipo di esplosione: ghiaccio (ossigeno), carbonio, silicio, metallo.
const YIELDS: Array[Array] = [[0.5, 0.14, 0.2, 0.16], [0.22, 0.7, 0.06, 0.02], [0.04, 0.04, 0.3, 0.62]]
const FRAGMENTS: int = 520
const FLUCTUATIONS: int = 36
const BLASTS: int = 20
## Griglia della gravità, passi di tempo e fotogrammi tenuti per l'animazione.
const GRID: int = 20
const HALF_BOX: float = 1.3
const STEPS: int = 28
const FRAME_EVERY: int = 4
const JACOBI_ROUNDS: int = 8
const GRAVITY: float = 0.13
const DRAG: float = 0.12
## Quanto il gas della galassia si rimescola prima che nascano le stelle di oggi (0 = per niente, 1 = tutto uguale).
const MIXING: float = 0.45
## Raggio della galassia in unità della mappa, e distanze di cattura e di separazione tra le stelle.
const GALAXY_RADIUS: float = 96.0
const CAPTURE_RADIUS: float = 11.0
const MIN_SEPARATION: float = 15.0
const MAX_GAP: float = 42.0

## Per frammento: dove si trova alla fine, elemento, massa, sistema che lo cattura (-1 = polvere).
var free_position: PackedVector2Array = PackedVector2Array()
var element: PackedByteArray = PackedByteArray()
var mass: PackedFloat32Array = PackedFloat32Array()
var system_of: PackedInt32Array = PackedInt32Array()
## Storia per l'animazione: posizioni a intervalli regolari (già in unità della mappa, senza l'espansione),
## e per ogni frammento il momento (0..1) in cui un'esplosione lo ha arricchito (-1 = è rimasto gas).
var frames: Array[PackedVector2Array] = []
var enriched_at: PackedFloat32Array = PackedFloat32Array()
## Le esplosioni delle prime stelle: {"at": Vector2 (mappa), "time": 0..1, "kind": Blast, "radius": mappa}.
var blasts: Array[Dictionary] = []
## Per sistema nato: posizione, massa raccolta, abbondanza di ogni elemento rispetto alla media (1 = nella media).
var system_position: PackedVector2Array = PackedVector2Array()
var system_mass: PackedFloat32Array = PackedFloat32Array()
var system_matter: Array[PackedFloat32Array] = []
var mean_mass: float = 1.0


func _init(rng: RandomNumberGenerator, system_count: int) -> void:
	_evolve(rng)
	_collapse(system_count)


## Quanto è grande l'universo al tempo t (0..1) rispetto alla fine: cresce come t^(2/3).
static func expansion(t: float) -> float:
	return pow(clampf(t, 0.0, 1.0), 2.0 / 3.0)


func _evolve(rng: RandomNumberGenerator) -> void:
	# Stato iniziale: gas quasi uniforme in un disco, in coordinate che si espandono con lo spazio.
	var pos := PackedVector2Array()
	var vel := PackedVector2Array()
	pos.resize(FRAGMENTS)
	vel.resize(FRAGMENTS)
	element.resize(FRAGMENTS)
	mass.resize(FRAGMENTS)
	enriched_at.resize(FRAGMENTS)
	var seeds := PackedVector2Array()
	var widths := PackedFloat32Array()
	var pulls := PackedFloat32Array()
	for k: int in FLUCTUATIONS:
		var a: float = rng.randf_range(0.0, TAU)
		seeds.append(Vector2(cos(a), sin(a)) * sqrt(rng.randf_range(0.02, 1.0)))
		widths.append(rng.randf_range(0.1, 0.24))
		pulls.append(rng.randf_range(-0.1, 0.34))
	for i: int in FRAGMENTS:
		var a: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = Vector2(cos(a), sin(a)) * sqrt(rng.randf())
		# Le irregolarità: un po' di gas in più attorno ad alcuni punti, un po' in meno attorno ad altri.
		var shift := Vector2.ZERO
		for k: int in FLUCTUATIONS:
			var d: Vector2 = seeds[k] - p
			shift += d * pulls[k] * exp(-d.length_squared() / (widths[k] * widths[k]))
		pos[i] = p + shift
		element[i] = Element.GAS
		mass[i] = rng.randf_range(0.5, 1.5)
		enriched_at[i] = -1.0
	# Le esplosioni delle prime stelle: quando, di che tipo, quanto lontano arrivano. Il dove si decide al momento.
	var plan: Array[Dictionary] = []
	for k: int in BLASTS:
		var roll: float = rng.randf()
		var kind: int = Blast.SUPERNOVA if roll < 0.55 else (Blast.DYING_STAR if roll < 0.8 else Blast.WHITE_DWARF)
		# Le stelle massicce muoiono subito; le altre hanno bisogno di più tempo.
		var time: float = rng.randf_range(0.28, 0.7) if kind == Blast.SUPERNOVA else rng.randf_range(0.5, 0.92)
		plan.append({"time": time, "kind": kind, "radius": rng.randf_range(0.12, 0.24), "pick": rng.randf(), "roll": rng.randi()})
	plan.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["time"] < y["time"])
	var next_blast: int = 0

	var cells: int = GRID * GRID
	var density := PackedFloat32Array()
	var phi := PackedFloat32Array()
	var phi_next := PackedFloat32Array()
	# Fondo: il gas uniforme di partenza. Conta solo quanto una zona è più fitta o più rada del fondo
	# (un universo perfettamente uniforme non collassa da nessuna parte: si espande e basta).
	var background := PackedFloat32Array()
	density.resize(cells)
	phi.resize(cells)
	phi_next.resize(cells)
	var to_cell: float = GRID / (2.0 * HALF_BOX)
	var dt: float = 1.0 / STEPS
	frames.append(pos.duplicate())
	for step: int in STEPS:
		# 1. Massa sulla griglia (ogni frammento si divide tra le quattro celle vicine).
		density.fill(0.0)
		var total: float = 0.0
		for i: int in FRAGMENTS:
			var gx: float = clampf((pos[i].x + HALF_BOX) * to_cell - 0.5, 0.0, GRID - 1.001)
			var gy: float = clampf((pos[i].y + HALF_BOX) * to_cell - 0.5, 0.0, GRID - 1.001)
			var ix: int = int(gx)
			var iy: int = int(gy)
			var fx: float = gx - ix
			var fy: float = gy - iy
			var m: float = mass[i]
			var c: int = iy * GRID + ix
			density[c] += m * (1.0 - fx) * (1.0 - fy)
			density[c + 1] += m * fx * (1.0 - fy)
			density[c + GRID] += m * (1.0 - fx) * fy
			density[c + GRID + 1] += m * fx * fy
			total += m
		if step == 0:
			# Disco uniforme di raggio 1 con la stessa massa totale.
			background.resize(cells)
			var cell: float = 1.0 / to_cell
			var per_cell: float = total / (PI * to_cell * to_cell)
			for y: int in GRID:
				for x: int in GRID:
					var r: float = Vector2((x + 0.5) * cell - HALF_BOX, (y + 0.5) * cell - HALF_BOX).length()
					background[y * GRID + x] = per_cell * clampf((1.0 + cell * 0.5 - r) / cell, 0.0, 1.0)
		# 2. Equazione di Poisson: il potenziale è più basso dove c'è più massa della media.
		for round_index: int in JACOBI_ROUNDS:
			for y: int in range(1, GRID - 1):
				var row: int = y * GRID
				for x: int in range(1, GRID - 1):
					var c: int = row + x
					phi_next[c] = 0.25 * (phi[c - 1] + phi[c + 1] + phi[c - GRID] + phi[c + GRID] - (density[c] - background[c]))
			var swap: PackedFloat32Array = phi
			phi = phi_next
			phi_next = swap
		# 3. Ogni frammento scende lungo la pendenza del potenziale; l'espansione frena i moti.
		for i: int in FRAGMENTS:
			var ix: int = clampi(int((pos[i].x + HALF_BOX) * to_cell), 1, GRID - 2)
			var iy: int = clampi(int((pos[i].y + HALF_BOX) * to_cell), 1, GRID - 2)
			var c: int = iy * GRID + ix
			var pull := Vector2(phi[c - 1] - phi[c + 1], phi[c - GRID] - phi[c + GRID]) * (0.5 * to_cell)
			vel[i] = vel[i] * (1.0 - DRAG) + pull * GRAVITY * dt
			pos[i] += vel[i] * dt
		var now: float = float(step + 1) / STEPS
		# 4. Le prime stelle esplodono nei punti più fitti e arricchiscono il gas vicino.
		while next_blast < plan.size() and (plan[next_blast]["time"] as float) <= now:
			_blast(plan[next_blast], pos, density, to_cell, total)
			next_blast += 1
		if (step + 1) % FRAME_EVERY == 0:
			frames.append(pos.duplicate())
	# La galassia ruota: chi è più lontano dal centro resta indietro e i grumi si stirano in bracci.
	# Poi tutto si riporta alla scala della mappa.
	var radii: Array[float] = []
	for i: int in FRAGMENTS:
		radii.append(pos[i].length())
	radii.sort()
	var reach: float = maxf(radii[int(FRAGMENTS * 0.92)], 0.001)
	var count: int = frames.size()
	for f: int in count:
		var twist: float = 1.6 * float(f) / (count - 1)
		for i: int in FRAGMENTS:
			var q: Vector2 = frames[f][i]
			frames[f][i] = (q.rotated(minf(q.length() / reach, 1.3) * twist) * (GALAXY_RADIUS / reach)).limit_length(GALAXY_RADIUS * 1.22)
	free_position = frames[count - 1].duplicate()
	for b: Dictionary in blasts:
		var q: Vector2 = b["at"]
		b["at"] = q.rotated(minf(q.length() / reach, 1.3) * 1.6 * (b["time"] as float)) * (GALAXY_RADIUS / reach)
		b["radius"] = (b["radius"] as float) * GALAXY_RADIUS / reach


## Un'esplosione: sceglie un punto fitto (in proporzione alla massa che c'è) e cambia il gas vicino in elementi pesanti.
func _blast(event: Dictionary, pos: PackedVector2Array, density: PackedFloat32Array, to_cell: float, total: float) -> void:
	# Punto scelto in proporzione al quadrato della densità: le stelle nascono dove il gas è fitto.
	var weight_sum: float = 0.0
	for i: int in FRAGMENTS:
		weight_sum += _density_at(pos[i], density, to_cell)
	var target: float = (event["pick"] as float) * weight_sum
	var chosen: int = 0
	for i: int in FRAGMENTS:
		target -= _density_at(pos[i], density, to_cell)
		if target <= 0.0:
			chosen = i
			break
	var at: Vector2 = pos[chosen]
	var radius: float = event["radius"]
	var kind: int = event["kind"]
	var shares: Array = YIELDS[kind]
	var local := RandomNumberGenerator.new()
	local.seed = event["roll"]
	for i: int in FRAGMENTS:
		if element[i] != Element.GAS:
			continue
		var d: float = pos[i].distance_to(at)
		if d >= radius or local.randf() > 0.55 * (1.0 - d / radius):
			continue
		var roll: float = local.randf()
		var made: int = Element.METAL
		for e: int in 4:
			roll -= shares[e]
			if roll <= 0.0:
				made = e + 1
				break
		element[i] = made
		enriched_at[i] = event["time"]
	blasts.append({"at": at, "time": event["time"], "kind": kind, "radius": radius})


static func _density_at(p: Vector2, density: PackedFloat32Array, to_cell: float) -> float:
	var ix: int = clampi(int((p.x + HALF_BOX) * to_cell), 0, GRID - 1)
	var iy: int = clampi(int((p.y + HALF_BOX) * to_cell), 0, GRID - 1)
	var v: float = density[iy * GRID + ix]
	return v * v


## Posizione di un frammento al tempo t (0..1), senza l'espansione: interpolata tra i fotogrammi.
func position_at(fragment: int, t: float) -> Vector2:
	var f: float = clampf(t, 0.0, 1.0) * (frames.size() - 1)
	var a: int = mini(int(f), frames.size() - 2)
	return frames[a][fragment].lerp(frames[a + 1][fragment], f - a)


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
		var best_d: float = CAPTURE_RADIUS * 1.25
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
			# In miliardi di anni il gas della galassia si rimescola: ogni nube ha la sua impronta locale,
			# ma un po' della polvere di tutte le esplosioni arriva ovunque.
			row.append(clampf(lerpf(share / maxf(usual, 0.001), 1.0, MIXING), 0.25, 2.5))
		system_matter.append(row)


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
