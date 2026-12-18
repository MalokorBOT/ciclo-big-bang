class_name AtmosphereSystem
extends RefCounted
## Atmosfera di un pianeta come un solo numero, 0..1 (0,5 = quella di partenza).
## La alimentano il vulcanismo delle placche integre e le colonie che emettono gas;
## la consumano le placche perse, il calore eccessivo e i colpi del Razziatore.
## Effetti: più atmosfera = più effetto serra e stagioni meno estreme.

## Spessore a cui tende un pianeta intatto e senza vita.
const BASE_LEVEL: float = 0.5
## Velocità con cui il vulcanismo riporta l'atmosfera verso il suo equilibrio (per passo).
const OUTGAS_RATE: float = 0.0005
## Contributo della vita per unità di (emissione × biomassa) media per placca.
const LIFE_RATE: float = 0.002
## Sopra questa temperatura media l'atmosfera di un corpo come la Terra sfugge nello spazio (K).
## Per gli altri la soglia scala con il quadrato della velocità di fuga (criterio di Jeans).
const ESCAPE_FROM_K: float = 500.0
const ESCAPE_RATE: float = 0.002
## Atmosfera strappata da ogni colpo del Razziatore andato a segno.
const STRIKE_LOSS: float = 0.04


## Moltiplicatore dell'effetto serra: 1 con l'atmosfera di partenza, da 0,5 (assente) a 1,5 (densa).
static func greenhouse_factor(atmosphere: float) -> float:
	return 0.5 + atmosphere


## Moltiplicatore dell'escursione stagionale: 1 con l'atmosfera di partenza.
static func swing_factor(atmosphere: float) -> float:
	return 1.3 - 0.6 * atmosphere


static func update(planet: PlanetState) -> void:
	if planet.data.is_giant():
		return
	var attached: float = float(planet.attached_plates()) / PlanetState.PLATES
	var breath: float = 0.0
	for c: Colony in planet.colonies:
		if c != null:
			breath += c.responses[Genome.Response.EMIT] * c.biomass
	breath /= PlanetState.PLATES
	var a: float = planet.atmosphere
	# Il vulcanismo riporta l'aria verso quella che il corpo riesce a trattenere (calcolata alla formazione).
	a += (planet.data.atmosphere_start * attached - a) * OUTGAS_RATE
	a += breath * LIFE_RATE
	var d: PlanetData = planet.data
	var escape_from: float = ESCAPE_FROM_K * d.mass_earth / d.radius_earth
	a -= maxf(0.0, planet.mean_temperature_k - escape_from) / 100.0 * ESCAPE_RATE
	planet.atmosphere = clampf(a, 0.0, 1.0)
	_carbon_thermostat(planet)


## Ciclo carbonati-silicati, il termostato dei mondi con acqua e vulcani:
## - con mari liquidi, più fa caldo più piove, e la pioggia porta l'anidride carbonica nelle rocce: l'effetto serra cala;
## - se fa freddo piove meno e i vulcani la riaccumulano: l'effetto serra sale;
## - su un mondo tutto gelato non piove affatto: la CO2 dei vulcani si accumula finché il ghiaccio si scioglie
##   (è così che la Terra è uscita dalle sue glaciazioni totali);
## - senza più acqua liquida al caldo, tutta la CO2 resta nell'aria (Venere).
## Un passo dura un milione di anni: il tempo che il ciclo vero impiega a reagire.
const THERMOSTAT_TARGET_K: float = 288.0
const THERMOSTAT_RATE: float = 0.06

static func _carbon_thermostat(planet: PlanetState) -> void:
	var d: PlanetData = planet.data
	if d.greenhouse_tau_max <= d.greenhouse_tau_min:
		return
	var t: float = planet.mean_temperature_k
	var push: float
	var top: float = d.greenhouse_tau_max
	if planet.ocean > 0.02:
		push = clampf((THERMOSTAT_TARGET_K - t) / 25.0, -1.0, 1.0)
		if t < 330.0:
			top = maxf(d.greenhouse_tau_snow, minf(planet.tau_ref, top))
	elif t < 273.0:
		push = 0.5 * d.volcanism
		top = d.greenhouse_tau_snow
	else:
		push = 0.5
	planet.tau_ref = clampf(maxf(planet.tau_ref, 0.01) * exp(push * THERMOSTAT_RATE), d.greenhouse_tau_min, maxf(top, d.greenhouse_tau_min))


static func strike(planet: PlanetState) -> void:
	planet.atmosphere = maxf(0.0, planet.atmosphere - STRIKE_LOSS)
