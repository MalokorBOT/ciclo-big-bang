class_name SurfaceSystem
extends RefCounted
## Superficie viva di un pianeta: acqua (liquida, ghiaccio, vapore), piogge e lava.
## Ingressi: temperatura di ogni placca, atmosfera, acqua totale, vulcanismo.
## Uscite: campi "superficie" di PlanetState. Restituisce le placche dove c'è stata un'eruzione.
##
## Regole:
## - sotto 263-278 K l'acqua è ghiaccio; sopra il punto di ebollizione (che sale con la pressione) è vapore e piano piano si perde;
## - sotto i 6 millibar (punto triplo) l'acqua liquida non esiste: il ghiaccio passa direttamente a vapore;
## - piove dove c'è acqua liquida, aria e tepore;
## - la roccia fonde tra 1200 e 1500 K; i vulcani eruttano a caso, più spesso sui corpi giovani, grossi o scaldati dalle maree:
##   la lava brucia la vita ma porta gas e acqua in superficie.

const FREEZE_FROM_K: float = 263.0
const FREEZE_TO_K: float = 278.0
const BOIL_K: float = 373.0
## Spessore che corrisponde a 6 millibar (pressione = spessore / (1 − spessore) bar).
const MIN_ATMOSPHERE: float = 0.006
const MELT_FROM_K: float = 1200.0
const MELT_TO_K: float = 1500.0
## Quanto resta della lava a ogni passo, quando non è più alimentata.
const LAVA_COOLING: float = 0.985
## Probabilità di eruzione per placca e per passo con vulcanismo 1 su un pianeta giovane.
const ERUPTION_CHANCE: float = 0.0005
const ERUPTION_GAS: float = 0.015
const ERUPTION_WATER: float = 0.004
const VAPOR_LOSS: float = 0.0002
## Biomassa bruciata per passo da una placca coperta di lava.
const LAVA_DAMAGE: float = 0.03


static func update(planet: PlanetState, rng: RandomNumberGenerator, youth: float) -> PackedInt32Array:
	var erupted := PackedInt32Array()
	if planet.data.is_giant():
		# Un gigante non ha suolo: solo nubi e tempeste.
		planet.ocean = 0.0
		planet.ice_cover = 0.0
		planet.rain = 0.6
		return erupted
	var pressure: float = planet.atmosphere / maxf(1.0 - planet.atmosphere, 0.01)
	var boil: float = clampf(BOIL_K + 80.0 * log(maxf(pressure, 0.006)) / log(10.0), 275.0, 640.0)
	var has_air: bool = planet.atmosphere >= MIN_ATMOSPHERE
	var liquid_sum: float = 0.0
	var ice_sum: float = 0.0
	var vapor_sum: float = 0.0
	var count: int = 0
	for i: int in PlanetState.PLATES:
		if planet.detached[i] != 0:
			planet.liquid[i] = 0.0
			planet.ice[i] = 0.0
			planet.lava[i] = 0.0
			continue
		count += 1
		var t: float = planet.temperature_k[i]
		var frozen: float = 1.0 - smoothstep(FREEZE_FROM_K, FREEZE_TO_K, t)
		var vapor: float = smoothstep(boil - 25.0, boil + 10.0, t) if has_air else 1.0 - frozen
		var liquid: float = (1.0 - frozen) * (1.0 - vapor)
		planet.liquid[i] = planet.water * liquid
		planet.ice[i] = planet.water * frozen
		liquid_sum += planet.liquid[i]
		ice_sum += planet.ice[i]
		vapor_sum += vapor
		# Lava: roccia che fonde per il calore, più le eruzioni.
		var molten: float = smoothstep(MELT_FROM_K, MELT_TO_K, t)
		planet.lava[i] = maxf(planet.lava[i] * LAVA_COOLING, molten)
		if rng.randf() < ERUPTION_CHANCE * planet.data.volcanism * youth:
			planet.lava[i] = 1.0
			planet.atmosphere = minf(1.0, planet.atmosphere + ERUPTION_GAS)
			planet.water = minf(1.0, planet.water + ERUPTION_WATER)
			erupted.append(i)
		var colony: Colony = planet.colonies[i]
		# La lava brucia la vita, tranne quella che nella lava ci vive.
		if colony != null and planet.lava[i] > 0.3 and LifeChemistry.medium_of(colony.genome) != LifeChemistry.Medium.LAVA:
			colony.biomass -= LAVA_DAMAGE * planet.lava[i]
	if count == 0:
		planet.ocean = 0.0
		planet.ice_cover = 0.0
		planet.rain = 0.0
		return erupted
	planet.ocean = liquid_sum / count
	planet.ice_cover = ice_sum / count
	# L'oceano nascosto esiste solo finché sopra c'è la crosta di ghiaccio.
	planet.subsurface = planet.data.subsurface_ocean if planet.ice_cover > 0.5 * planet.water and planet.water > 0.05 else 0.0
	# Il vapore sfugge nello spazio: un pianeta troppo caldo si asciuga.
	planet.water = maxf(0.0, planet.water - VAPOR_LOSS * vapor_sum / count * planet.water)
	var warm: float = smoothstep(268.0, 295.0, planet.mean_temperature_k)
	planet.rain = clampf(planet.ocean * planet.atmosphere * warm * 2.5, 0.0, 1.0)
	return erupted


## Quanto la superficie di una placca aiuta la nascita della vita, 0..1: serve acqua liquida, niente lava.
static func wetness(planet: PlanetState, plate: int) -> float:
	return (0.15 + 0.85 * smoothstep(0.02, 0.2, planet.liquid[plate])) * (1.0 - planet.lava[plate])


## Nome del tipo di mondo, dal suo stato attuale.
static func world_type(planet: PlanetState) -> String:
	var d: PlanetData = planet.data
	if d.kind == PlanetData.Kind.GAS_GIANT:
		return "Gigante gassoso rovente" if planet.mean_temperature_k > 700.0 else "Gigante gassoso"
	if d.kind == PlanetData.Kind.ICE_GIANT:
		return "Gigante di ghiaccio"
	if planet.attached_plates() == 0:
		return "Mondo distrutto"
	if planet.subsurface > 0.3 and planet.ice_cover > planet.ocean:
		return "Ghiaccio con oceano nascosto"
	if planet.lava_cover() > 0.4:
		return "Mondo di lava"
	if planet.ice_cover > 0.25 and planet.ice_cover > planet.ocean:
		return "Mondo ghiacciato"
	if planet.ocean > 0.45:
		return "Mondo oceanico"
	if planet.ocean > 0.12:
		return "Mondo temperato"
	if planet.atmosphere < MIN_ATMOSPHERE:
		return "Roccia senz'aria"
	return "Deserto"
