class_name PlanetState
extends RefCounted
## Stato vivo di un pianeta durante un ciclo. Solo dati: lo aggiornano i sistemi.

const PLATES: int = PlateTopology.PLATE_COUNT

var data: PlanetData
## Spostamento dell'orbita deciso dal giocatore (UA).
var axis_offset_au: float = 0.0

# --- Orbita e clima, ricalcolati a ogni passo ---
var semi_major_axis_au: float = 1.0
var eccentricity: float = 0.0
var obliquity_rad: float = 0.0
var mean_flux: float = 1.0
var mean_temperature_k: float = 288.0
## Escursione termica tra perielio e afelio (K).
var seasonal_swing_k: float = 0.0
## Forza della finestra di vita, 0..1 (massimo tra le placche).
var window_strength: float = 0.0

# --- Stato per placca ---
var integrity: PackedFloat32Array = PackedFloat32Array()
var temperature_k: PackedFloat32Array = PackedFloat32Array()
var corruption: PackedFloat32Array = PackedFloat32Array()
var suitability: PackedFloat32Array = PackedFloat32Array()
var detached: PackedByteArray = PackedByteArray()
## Calore aggiunto dalle colonie (emissione), in kelvin.
var life_heat_k: PackedFloat32Array = PackedFloat32Array()
var colonies: Array[Colony] = []
## Superficie (vedi SurfaceSystem): acqua liquida, ghiaccio e lava su ogni placca, 0..1.
var liquid: PackedFloat32Array = PackedFloat32Array()
var ice: PackedFloat32Array = PackedFloat32Array()
var lava: PackedFloat32Array = PackedFloat32Array()

# --- Superficie, valori dell'intero pianeta ---
## Acqua totale del pianeta, 0..1.
var water: float = 0.5
## Medie sulle placche: oceani, ghiacci. Pioggia 0..1.
var ocean: float = 0.0
var ice_cover: float = 0.0
var rain: float = 0.0

# --- Storia della vita su questo pianeta ---
## Spessore dell'atmosfera, 0..1 (vedi AtmosphereSystem).
var atmosphere: float = 0.5
## Passi di protezione rimasti: finché è > 0 i colpi del Razziatore vengono respinti.
var shield_steps: int = 0
## Passi in cui il campo magnetico resta spento (vedi HazardSystem).
var field_weak_steps: int = 0
var life_ever_born: bool = false
## Come è nata la vita qui: anni, mezzo, energia, materia (vuoto finché non nasce).
var origin: Dictionary = {}
## Radiazione della stella che arriva qui e forza delle maree, 0..1 (le calcola la simulazione).
var radiation: float = 0.0
var tide: float = 0.0
## Mezzo più adatto alla vita sulla placca migliore (LifeChemistry.Medium).
var window_medium: int = LifeChemistry.Medium.WATER
## Mente collettiva: placche collegate in rete e se la rete ha superato la soglia.
var linked: PackedByteArray = PackedByteArray()
var mind_links: int = 0
var collective: bool = false
var life_alive: bool = false
## Calore di marea totale adesso (W/m²): dal pianeta attorno a cui gira, più quello della stella.
var tidal_flux: float = 0.0
## Oceano sotto il ghiaccio, 0..1.
var subsurface: float = 0.0
## Spessore ottico dell'atmosfera di riferimento adesso: lo muove il termostato del carbonio.
var tau_ref: float = 0.0


func _init(p_data: PlanetData) -> void:
	data = p_data
	integrity.resize(PLATES)
	temperature_k.resize(PLATES)
	corruption.resize(PLATES)
	suitability.resize(PLATES)
	detached.resize(PLATES)
	life_heat_k.resize(PLATES)
	colonies.resize(PLATES)
	linked.resize(PLATES)
	liquid.resize(PLATES)
	ice.resize(PLATES)
	lava.resize(PLATES)
	liquid.fill(0.0)
	ice.fill(0.0)
	lava.fill(0.0)
	water = data.water_start
	subsurface = data.subsurface_ocean
	tau_ref = data.greenhouse_tau
	if data.is_giant():
		integrity.fill(1.0)
	integrity.fill(0.3)
	atmosphere = data.atmosphere_start
	semi_major_axis_au = data.semi_major_axis_au
	eccentricity = data.eccentricity
	obliquity_rad = deg_to_rad(data.obliquity_deg)


## Spessore ottico attuale dell'atmosfera: cresce con il suo spessore.
func greenhouse_tau_now() -> float:
	return tau_ref * atmosphere / 0.5


## Quanta luce riflette adesso: i ghiacci la alzano (e raffreddano ancora: è così che un mondo si congela del tutto).
func albedo_now() -> float:
	if data.ice_albedo <= data.albedo:
		return data.albedo
	return lerpf(data.albedo, data.ice_albedo, smoothstep(0.03, 0.3, ice_cover))


## Quanti kelvin aggiunge l'effetto serra alla temperatura media.
func greenhouse_now_k() -> float:
	var factor: float = Astro.greenhouse_factor(greenhouse_tau_now())
	return mean_temperature_k * (1.0 - 1.0 / factor)


## Frazione della superficie coperta di lava, 0..1.
func lava_cover() -> float:
	var total: float = 0.0
	var count: int = 0
	for i: int in PLATES:
		if detached[i] == 0:
			total += lava[i]
			count += 1
	return total / count if count > 0 else 0.0


## Genoma della colonia più grande, o null se non c'è vita.
func dominant_genome() -> Genome:
	var best: Colony = null
	for c: Colony in colonies:
		if c != null and (best == null or c.biomass > best.biomass):
			best = c
	return best.genome if best != null else null


func total_biomass() -> float:
	var total: float = 0.0
	for c: Colony in colonies:
		if c != null:
			total += c.biomass
	return total


func colonized_plates() -> int:
	var count: int = 0
	for c: Colony in colonies:
		if c != null:
			count += 1
	return count


func attached_plates() -> int:
	var count: int = 0
	for i: int in PLATES:
		if detached[i] == 0:
			count += 1
	return count
