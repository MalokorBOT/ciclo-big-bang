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
## Vero mentre l'universo condiviso recupera i passi dall'inizio del ciclo in corso.
var catching_up: bool = false

## Passi al massimo per fotogramma durante il recupero (per non bloccare il telefono).
const CATCH_UP_STEPS_PER_FRAME: int = 240

var _local_memory: RaiderMemory


func _ready() -> void:
	system_data = load(DEFAULT_SYSTEM)
	var saved: Dictionary = SaveManager.load_or_new()
	memory = saved["memory"]
	legacy = saved["legacy"]
	cycle_index = int(legacy.get("cycles_completed", 0))
	Sim.stepped.connect(_on_stepped)
	Sim.mode_changed.connect(_on_mode_changed)
	_local_memory = memory
	_start_cycle()


func is_universal() -> bool:
	return Sim.clock.mode == SimClock.Mode.UNIVERSAL


## Universo condiviso: lo stato dipende solo dall'ora reale e dal seme, quindi è uguale per tutti.
## Il ciclo in corso si ricava dal tempo; i suoi passi si rieseguono dall'inizio (pochi fotogrammi).
## Qui il Razziatore non usa la memoria salvata sul dispositivo, che sarebbe diversa per ognuno.
func _process(_delta: float) -> void:
	if not is_universal():
		return
	var cycle_years: float = system_data.cycle.cycle_years
	var wanted_cycle: int = floori(Sim.clock.time_years / cycle_years)
	if sim == null or wanted_cycle != cycle_index:
		cycle_index = wanted_cycle
		memory = RaiderMemory.new()
		_start_cycle()
	var target: int = floori((Sim.clock.time_years - cycle_index * cycle_years) / SimClock.STEP_YEARS)
	var missing: int = target - sim.steps_done
	catching_up = missing > CATCH_UP_STEPS_PER_FRAME
	for i: int in mini(missing, CATCH_UP_STEPS_PER_FRAME):
		sim.step()


func _on_mode_changed(mode: SimClock.Mode) -> void:
	catching_up = false
	if mode == SimClock.Mode.UNIVERSAL:
		cycle_index = -1  # forza la ricostruzione in _process
	else:
		memory = _local_memory
		cycle_index = int(legacy.get("cycles_completed", 0))
		_start_cycle()


func _on_stepped(_step: int, _time_years: float) -> void:
	if sim != null and not is_universal():
		sim.step()


func _start_cycle() -> void:
	sim = SolarSystemSim.new(system_data, Sim.universe_seed, cycle_index, memory)
	sim.cycle_ended.connect(_on_cycle_ended, CONNECT_DEFERRED)
	sim.orbit_nudged.connect(func(_planet: int) -> void: legacy["orbit_nudges"] = int(legacy.get("orbit_nudges", 0)) + 1)
	big_bang.emit(cycle_index)


func _on_cycle_ended(summary: Dictionary) -> void:
	if is_universal():
		return  # il ciclo successivo parte da _process, in base all'ora
	var before: Dictionary = memory.to_dict()
	sim.raider.learn(summary)
	legacy["cycles_completed"] = int(legacy.get("cycles_completed", 0)) + 1
	legacy["species_witnessed"] = int(legacy.get("species_witnessed", 0)) + int(summary.get("species_born", 0))
	legacy["best_peak_biomass"] = maxf(float(legacy.get("best_peak_biomass", 0.0)), float(summary.get("peak_biomass", 0.0)))
	legacy["best_score"] = maxi(int(legacy.get("best_score", 0)), int(summary.get("score", 0)))
	if persistent:
		SaveManager.save(memory, legacy)
	cycle_finished.emit(summary, before, memory.to_dict())
	cycle_index += 1
	_start_cycle()


## Cancella memoria ed eredità e riparte dal ciclo 0.
func reset_everything() -> void:
	SaveManager.erase()
	memory = RaiderMemory.new()
	_local_memory = memory
	legacy = SaveManager.new_legacy()
	cycle_index = 0
	_start_cycle()
