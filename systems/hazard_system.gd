class_name HazardSystem
extends RefCounted
## Pericoli che arrivano da fuori: brillamenti della stella, impatti, supernove vicine, crollo del campo magnetico.
## Solo matematica. Ogni pericolo è annunciato con anticipo (LEAD passi): in quel tempo il giocatore può intervenire.
## Un evento: {"kind", "planet" (-1 = tutto il sistema), "plate", "at" (passo), "power" 0..1, "icy", "averted"}.
## - Brillamenti: le nane rosse ne fanno molti di più (è il vero problema dei loro pianeti).
## - Impatti: più frequenti dove c'è una fascia di detriti. Una cometa porta anche acqua.
## - Supernove: le stelle del gioco sono troppo lontane tra loro per farsi male (migliaia di anni luce contro i
##   30-50 che servono); il pericolo viene dalle stelle di fondo, e capita in media ogni 2-3 miliardi di anni.
## - Campo magnetico: le inversioni vere durano troppo poco per vedersi qui (un passo = un milione di anni);
##   conta il crollo lungo, quando la dinamo si ferma e il vento della stella porta via l'aria.

enum Kind { FLARE, IMPACT, SUPERNOVA, FIELD_COLLAPSE }

const KIND_NAMES: Array[String] = ["Brillamento", "Impatto", "Supernova vicina", "Crollo del campo magnetico"]
## Anticipo dell'annuncio, in passi (milioni di anni).
const LEAD: Array[int] = [60, 120, 20, 0]
## Probabilità per passo.
const FLARE_RATE: float = 0.0012
const IMPACT_RATE: float = 0.0008
const SUPERNOVA_RATE: float = 0.0004
const FIELD_RATE: float = 0.0005
const FIELD_STEPS: int = 80


## Quanto è irrequieta una stella: le piccole hanno brillamenti molto più spesso.
static func flare_factor(star: StarData) -> float:
	if star.remnant:
		return 0.0
	if star.mass_solar < 0.5:
		return 3.0
	if star.mass_solar < 0.8:
		return 1.5
	return 1.0 if star.mass_solar < 1.5 else 0.5


## Tira a sorte i pericoli che si annunciano in questo passo.
static func schedule(sim: SolarSystemSim, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var step: int = sim.steps_done
	if rng.randf() < FLARE_RATE * flare_factor(sim.data.star):
		found.append(_event(Kind.FLARE, -1, -1, step, rng.randf_range(0.3, 1.0)))
	var rocky := PackedInt32Array()
	for pi: int in sim.planets.size():
		if not sim.planets[pi].data.is_giant():
			rocky.append(pi)
	if rng.randf() < IMPACT_RATE * (2.5 if sim.data.debris_belt_au > 0.0 else 1.0) and not rocky.is_empty():
		# Quasi tutti i sassi sono piccoli; quelli che cambiano un mondo sono rari.
		var hit: Dictionary = _event(Kind.IMPACT, rocky[rng.randi() % rocky.size()], rng.randi() % PlanetState.PLATES, step, 0.1 + 0.9 * pow(rng.randf(), 2.0))
		hit["icy"] = rng.randf() < 0.4
		found.append(hit)
	if rng.randf() < SUPERNOVA_RATE:
		found.append(_event(Kind.SUPERNOVA, -1, -1, step, rng.randf_range(0.4, 1.0)))
	if rng.randf() < FIELD_RATE and not rocky.is_empty():
		found.append(_event(Kind.FIELD_COLLAPSE, rocky[rng.randi() % rocky.size()], -1, step, 1.0))
	return found


static func _event(kind: int, planet: int, plate: int, step: int, power: float) -> Dictionary:
	return {"kind": kind, "planet": planet, "plate": plate, "at": step + LEAD[kind], "power": power, "icy": false, "averted": false}


## Quanta parte del danno arriva a chi vive lì (1 = tutto). Sotto il ghiaccio, dentro la roccia o nella lava si è al riparo.
static func exposure(planet: PlanetState, plate: int, genome: Genome) -> float:
	var shelter: float = 1.0
	match LifeChemistry.medium_of(genome):
		LifeChemistry.Medium.WATER:
			if planet.liquid[plate] < 0.02 and planet.subsurface > 0.05:
				shelter = 0.1
			else:
				shelter = 0.6
		LifeChemistry.Medium.CRYSTAL:
			shelter = 0.25
		LifeChemistry.Medium.LAVA:
			shelter = 0.4
		LifeChemistry.Medium.AIR:
			shelter = 0.5 if planet.data.is_giant() else 1.0
	# Chi si nutre di radiazioni ne soffre molto meno.
	if LifeChemistry.energy_of(genome) == LifeChemistry.Energy.RADIATION:
		shelter *= 0.3
	return shelter * LifeChemistry.MATERIAL_DAMAGE[LifeChemistry.material_of(genome)]


static func _hurt(c: Colony, fraction: float) -> float:
	var keep: float = 1.0 - clampf(fraction, 0.0, 0.97)
	var lost: float = c.biomass * (1.0 - keep)
	c.biomass *= keep
	c.grazers *= keep
	c.hunters *= keep
	return lost


## Radiazione su un pianeta intero. Restituisce la biomassa persa.
static func _irradiate(planet: PlanetState, dose: float, air_loss: float, mutate: float, rng: RandomNumberGenerator) -> float:
	if planet.shield_steps > 0:
		return 0.0
	var lost: float = 0.0
	for plate: int in PlanetState.PLATES:
		var c: Colony = planet.colonies[plate]
		if c == null:
			continue
		lost += _hurt(c, dose * exposure(planet, plate, c.genome))
		# Chi sopravvive a tanta radiazione esce cambiato.
		if mutate > 0.0:
			c.genome = c.genome.mutated(rng, mutate)
	if not planet.data.is_giant():
		planet.atmosphere = maxf(0.0, planet.atmosphere - air_loss)
	return lost


## Il pericolo arriva. Restituisce la biomassa persa in tutto il sistema.
static func strike(sim: SolarSystemSim, event: Dictionary, rng: RandomNumberGenerator) -> float:
	var power: float = event["power"]
	var lost: float = 0.0
	match event["kind"] as int:
		Kind.FLARE:
			for p: PlanetState in sim.planets:
				var dose: float = power * p.radiation * (1.0 - 0.7 * p.atmosphere)
				lost += _irradiate(p, 0.6 * dose, 0.006 * power * p.radiation, 0.0, rng)
		Kind.SUPERNOVA:
			for p: PlanetState in sim.planets:
				lost += _irradiate(p, 0.6 * power * (1.0 - 0.5 * p.atmosphere), 0.03 * power, 0.06, rng)
		Kind.IMPACT:
			var p: PlanetState = sim.planets[event["planet"]]
			var plate: int = event["plate"]
			if p.detached[plate] != 0:
				return 0.0
			if p.colonies[plate] != null:
				lost += _hurt(p.colonies[plate], power)
			for n: int in PlateTopology.neighbors(plate):
				if p.colonies[n] != null:
					lost += _hurt(p.colonies[n], 0.5 * power)
			p.lava[plate] = minf(1.0, p.lava[plate] + 0.8 * power)
			p.integrity[plate] = maxf(0.05, p.integrity[plate] - 0.3 * power)
			if power > 0.7:
				# Inverno da impatto: la polvere oscura il cielo di tutto il pianeta.
				for c: Colony in p.colonies:
					if c != null:
						lost += _hurt(c, 0.3)
			if event["icy"]:
				p.water = minf(1.0, p.water + 0.04 * power)
		Kind.FIELD_COLLAPSE:
			sim.planets[event["planet"]].field_weak_steps = FIELD_STEPS
	return lost


## Finché il campo magnetico è spento il vento della stella porta via aria e colpisce chi vive in superficie.
static func field_tick(planet: PlanetState) -> void:
	if planet.field_weak_steps <= 0:
		return
	planet.field_weak_steps -= 1
	if planet.shield_steps > 0:
		return
	planet.atmosphere = maxf(0.0, planet.atmosphere - 0.0006 * planet.radiation)
	for plate: int in PlanetState.PLATES:
		var c: Colony = planet.colonies[plate]
		if c != null:
			_hurt(c, 0.004 * planet.radiation * exposure(planet, plate, c.genome))


## Frase per il giocatore: cosa sta per succedere e dove.
static func describe(sim: SolarSystemSim, event: Dictionary) -> String:
	var kind: int = event["kind"]
	var where: String = sim.planets[event["planet"]].data.display_name if (event["planet"] as int) >= 0 else sim.data.star.display_name
	match kind:
		Kind.FLARE:
			return "%s si agita: brillamento %s" % [where, _size(event["power"])]
		Kind.IMPACT:
			return "%s %s in rotta verso %s" % ["Cometa" if event["icy"] else "Asteroide", _size(event["power"]), where]
		Kind.SUPERNOVA:
			return "Una stella vicina sta per esplodere"
	return "Il campo magnetico di %s si è spento" % where


static func _size(power: float) -> String:
	return "enorme" if power > 0.7 else ("grande" if power > 0.4 else "piccolo")


## La stessa frase da mettere in mezzo a un'altra: minuscola solo la prima lettera (i nomi restano maiuscoli).
static func describe_inline(sim: SolarSystemSim, event: Dictionary) -> String:
	var text: String = describe(sim, event)
	# Se comincia con il nome di un corpo celeste resta com'è.
	if (event["kind"] as int) == Kind.FLARE:
		return text
	return text.left(1).to_lower() + text.substr(1)
