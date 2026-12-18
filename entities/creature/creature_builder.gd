class_name CreatureBuilder
extends RefCounted
## Costruisce il corpo in cubetti di un essere a partire dal suo genoma. Nessuna forma pre-scritta:
## - diffusione alta = corpo mobile con più zampe; bassa = essere fisso, simile a una pianta;
## - crescita = taglia; assorbimento = pannelli larghi (prende luce); emissione = punte luminose;
## - quiescenza = guscio; preferenza di temperatura = corpo tozzo e chiaro (freddo) o snello e scuro (caldo).
## Stesso genoma = stessa forma; quando il genoma muta, la forma cambia.

const BIAS: int = Genome.SENSOR_COUNT * Genome.RESPONSE_COUNT


static func bias(g: Genome, response: Genome.Response) -> float:
	return g.genes[BIAS + response]


## Gli esseri con poca spinta a diffondersi restano fermi.
static func is_sessile(g: Genome) -> bool:
	# Chi vive dentro il cristallo non si muove mai.
	return bias(g, Genome.Response.SPREAD) < -0.25 or LifeChemistry.medium_of(g) == LifeChemistry.Medium.CRYSTAL


## Numero che cambia solo quando la forma cambia in modo visibile.
static func signature(g: Genome) -> int:
	var s: int = 0
	for i: int in Genome.RESPONSE_COUNT + Genome.TRAIT_COUNT:
		s = s * 7 + int(floor((g.trait_value(i - Genome.RESPONSE_COUNT) if i >= Genome.RESPONSE_COUNT else g.genes[BIAS + i]) * 3.0 + 3.0))
	return s


static func build(g: Genome) -> ArrayMesh:
	var boxes: Array[Array] = []
	var growth: float = bias(g, Genome.Response.GROWTH)
	var spread: float = bias(g, Genome.Response.SPREAD)
	var absorb: float = bias(g, Genome.Response.ABSORB)
	var emit: float = bias(g, Genome.Response.EMIT)
	var dormancy: float = bias(g, Genome.Response.DORMANCY)
	var cold: float = -g.trait_value(Genome.Trait.TEMPERATURE_PREFERENCE)
	var main: Color = g.color()
	main = main.lerp(Color.WHITE, clampf(cold, 0.0, 1.0) * 0.35).darkened(clampf(-cold, 0.0, 1.0) * 0.25)
	# Più chiari del tappeto di vita su cui camminano, così si distinguono.
	main = main.lightened(0.35)
	var dark: Color = main.darkened(0.45)
	var accent: Color = Color.from_hsv(fposmod(main.h + 0.45, 1.0), 0.7, 1.0)
	var glow: Color = Color(1.0, 0.9, 0.5)
	# La materia del corpo si vede: silicio opaco e sabbioso, metallo grigio, diamante chiaro e a punte.
	var material: int = LifeChemistry.material_of(g)
	var medium: int = LifeChemistry.medium_of(g)
	match material:
		LifeChemistry.Matter.SILICON:
			main = main.lerp(Color(0.78, 0.72, 0.6), 0.55)
			dark = main.darkened(0.35)
		LifeChemistry.Matter.METAL:
			main = main.lerp(Color(0.72, 0.76, 0.82), 0.7)
			dark = Color(0.3, 0.32, 0.36)
		LifeChemistry.Matter.DIAMOND:
			main = main.lerp(Color(0.85, 0.97, 1.0), 0.7)
			dark = main.darkened(0.2)
			accent = Color(0.7, 1.0, 1.0)
	if medium == LifeChemistry.Medium.LAVA:
		dark = Color(0.14, 0.09, 0.08)
		glow = Color(1.0, 0.45, 0.1)
		accent = glow
	elif medium == LifeChemistry.Medium.METHANE:
		main = main.lerp(Color(0.5, 0.7, 1.0), 0.3)
	if is_sessile(g):
		# Essere fisso: fusto, chioma, a volte un bulbo luminoso.
		var tall: float = 0.5 + 0.45 * (growth * 0.5 + 0.5)
		var thick: float = 0.22 + 0.12 * clampf(dormancy, 0.0, 1.0)
		boxes.append([Vector3(0, tall * 0.5, 0), Vector3(thick, tall, thick), dark])
		var crown: float = 0.45 + 0.3 * (absorb * 0.5 + 0.5)
		boxes.append([Vector3(0, tall + crown * 0.3, 0), Vector3(crown, crown * 0.6, crown), main])
		if absorb > 0.0:
			boxes.append([Vector3(0, tall * 0.7, 0), Vector3(crown * 1.5, 0.1, 0.25), main.lightened(0.15)])
			boxes.append([Vector3(0, tall * 0.55, 0), Vector3(0.25, 0.1, crown * 1.5), main.lightened(0.15)])
		if emit > 0.0 or medium == LifeChemistry.Medium.LAVA:
			boxes.append([Vector3(0, tall + crown * 0.75, 0), Vector3(0.2, 0.2, 0.2), glow])
		if material == LifeChemistry.Matter.DIAMOND or medium == LifeChemistry.Medium.CRYSTAL:
			# Punte di cristallo attorno al fusto.
			for k: int in 4:
				var angle: float = k * TAU / 4.0 + 0.4
				var lean := Vector3(cos(angle), 0.0, sin(angle)) * 0.28
				boxes.append([lean + Vector3(0, 0.3 + 0.12 * k, 0), Vector3(0.14, 0.6 + 0.24 * k, 0.14), accent])
		return _mesh(boxes)
	# Essere mobile.
	var bulk: float = 1.0 + 0.25 * clampf(cold, -1.0, 1.0)
	var length: float = 0.75 + 0.3 * growth
	var width: float = (0.42 + 0.14 * absorb) * bulk
	var body_h: float = (0.34 + 0.1 * growth) * bulk
	var leg_h: float = 0.16 + 0.16 * (spread * 0.5 + 0.5)
	var pairs: int = 1 if spread < 0.15 else (2 if spread < 0.6 else 3)
	var body_y: float = leg_h + body_h * 0.5
	boxes.append([Vector3(0, body_y, 0), Vector3(width, body_h, length), main])
	for i: int in pairs:
		var z: float = 0.0 if pairs == 1 else lerpf(-length * 0.35, length * 0.35, float(i) / (pairs - 1))
		for side: float in [-1.0, 1.0]:
			boxes.append([Vector3(side * width * 0.4, leg_h * 0.5, z), Vector3(0.12, leg_h, 0.12), dark])
	var head: float = 0.3 + 0.08 * g.trait_value(Genome.Trait.TOLERANCE)
	var head_pos := Vector3(0, body_y + body_h * 0.25, length * 0.5 + head * 0.35)
	boxes.append([head_pos, Vector3(head, head, head), main.lightened(0.1)])
	for side: float in [-1.0, 1.0]:
		boxes.append([head_pos + Vector3(side * head * 0.28, head * 0.12, head * 0.5), Vector3(0.08, 0.08, 0.04), Color(0.05, 0.05, 0.08)])
	if spread > -0.05:
		boxes.append([Vector3(0, body_y, -length * 0.5 - 0.15), Vector3(0.1, 0.1, 0.3), dark])
	if dormancy > 0.25:
		boxes.append([Vector3(0, body_y + body_h * 0.5, -0.03), Vector3(width * 1.2, body_h * 0.5, length * 0.85), dark.darkened(0.2)])
	if absorb > 0.2:
		for side: float in [-1.0, 1.0]:
			boxes.append([Vector3(side * (width * 0.5 + 0.2), body_y + body_h * 0.4, 0), Vector3(0.4, 0.06, length * 0.6), accent])
	if material == LifeChemistry.Matter.DIAMOND:
		for i: int in 2:
			boxes.append([Vector3(0, body_y + body_h * 0.5 + 0.18, lerpf(-length * 0.25, length * 0.2, i)), Vector3(0.12, 0.36, 0.12), accent])
	if material == LifeChemistry.Matter.METAL:
		boxes.append([Vector3(0, body_y + body_h * 0.52, 0), Vector3(width * 0.9, 0.06, length * 0.9), dark])
	if medium == LifeChemistry.Medium.AIR:
		# Sacca di gas che lo tiene sollevato.
		boxes.append([Vector3(0, body_y + body_h * 0.5 + 0.3, 0), Vector3(width * 1.3, 0.5, length * 0.9), main.lightened(0.3)])
	if emit > 0.1 or medium == LifeChemistry.Medium.LAVA:
		for i: int in 3:
			boxes.append([Vector3(0, body_y + body_h * 0.5 + 0.1, lerpf(-length * 0.3, length * 0.3, i / 2.0)), Vector3(0.1, 0.2, 0.1), glow])
	return _mesh(boxes)


## Un insediamento: compare quando la specie del sistema è abbastanza avanzata.
static func build_settlement(color: Color, big: bool) -> ArrayMesh:
	var boxes: Array[Array] = []
	var wall := Color(0.85, 0.82, 0.74)
	boxes.append([Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.6), wall])
	boxes.append([Vector3(0, 0.58, 0), Vector3(0.72, 0.16, 0.72), color])
	boxes.append([Vector3(0.45, 0.18, 0.3), Vector3(0.4, 0.36, 0.4), wall.darkened(0.1)])
	boxes.append([Vector3(0.45, 0.42, 0.3), Vector3(0.48, 0.12, 0.48), color.darkened(0.2)])
	if big:
		boxes.append([Vector3(-0.35, 0.7, -0.3), Vector3(0.3, 1.4, 0.3), wall.lightened(0.1)])
		boxes.append([Vector3(-0.35, 1.47, -0.3), Vector3(0.16, 0.14, 0.16), Color(1.0, 0.9, 0.5)])
	return _mesh(boxes)


static func material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.8
	mat.emission_enabled = true
	mat.emission = Color(0.16, 0.16, 0.16)
	return mat


static func _mesh(boxes: Array[Array]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in boxes:
		var center: Vector3 = b[0]
		var half: Vector3 = (b[1] as Vector3) * 0.5
		st.set_color(b[2])
		for axis: int in 3:
			for sign: float in [-1.0, 1.0]:
				var normal := Vector3.ZERO
				normal[axis] = sign
				var u := Vector3.ZERO
				var v := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				v[(axis + 2) % 3] = 1.0
				if sign < 0.0:
					var t: Vector3 = u
					u = v
					v = t
				var base: Vector3 = center + normal * half
				var corners: Array[Vector3] = [
					base - u * half - v * half, base + u * half - v * half,
					base + u * half + v * half, base - u * half + v * half]
				st.set_normal(normal)
				for index: int in [0, 2, 1, 0, 3, 2]:
					st.add_vertex(corners[index])
	return st.commit()
