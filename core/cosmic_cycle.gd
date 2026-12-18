extends Node
## Autoload "Cosmos": il ciclo cosmico. Big Bang -> sistema solare -> collasso -> nuovo Big Bang.
## Possiede la simulazione del sistema corrente e ciò che sopravvive ai cicli
## (memoria dell'AI, eredità del giocatore).

## Un nuovo ciclo è iniziato. La scena ricostruisce pianeti e placche da `sim`.
signal big_bang(cycle_index: int)
## Il ciclo è finito: riassunto e stato della memoria AI prima/dopo l'apprendimento.
signal cycle_finished(summary: Dictionary, memory_before: Dictionary, memory_after: Dictionary)

const DEFAULT_SYSTEM: String = "res://data/systems/sistema_m1.tres"

var system_data: SystemData
var sim: SolarSystemSim
var memory: RaiderMemory
var legacy: Dictionary = {}
var cycle_index: int = 0
## Se falso non scrive su disco (test).
var persistent: bool = true


func _ready() -> void:
	system_data = load(DEFAULT_SYSTEM)
	var saved: Dictionary = SaveManager.load_or_new()
	memory = saved["memory"]
	legacy = saved["legacy"]
	cycle_index = int(legacy.get("cycles_completed", 0))
	Sim.stepped.connect(_on_stepped)
	Sim.time_jumped.connect(func(_time: float) -> void: pass)
	_start_cycle()


func _on_stepped(_step: int, _time_years: float) -> void:
	if sim != null:
		sim.step()


func _start_cycle() -> void:
	sim = SolarSystemSim.new(system_data, Sim.universe_seed, cycle_index, memory)
	sim.cycle_ended.connect(_on_cycle_ended, CONNECT_DEFERRED)
	sim.orbit_nudged.connect(func(_planet: int) -> void: legacy["orbit_nudges"] = int(legacy.get("orbit_nudges", 0)) + 1)
	big_bang.emit(cycle_index)


func _on_cycle_ended(summary: Dictionary) -> void:
	var before: Dictionary = memory.to_dict()
	sim.raider.learn(summary)
	legacy["cycles_completed"] = int(legacy.get("cycles_completed", 0)) + 1
	legacy["species_witnessed"] = int(legacy.get("species_witnessed", 0)) + int(summary.get("species_born", 0))
	legacy["best_peak_biomass"] = maxf(float(legacy.get("best_peak_biomass", 0.0)), float(summary.get("peak_biomass", 0.0)))
	if persistent:
		SaveManager.save(memory, legacy)
	cycle_finished.emit(summary, before, memory.to_dict())
	cycle_index += 1
	_start_cycle()


## Cancella memoria ed eredità e riparte dal ciclo 0.
func reset_everything() -> void:
	SaveManager.erase()
	memory = RaiderMemory.new()
	legacy = SaveManager.new_legacy()
	cycle_index = 0
	_start_cycle()
