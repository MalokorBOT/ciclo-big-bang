class_name RaiderAISystem
extends RefCounted
## AI "Razziatore": Osservazione -> Domanda/Soglia -> Risposta -> Azione.
## Regole leggibili, nessuna scatola nera. La memoria (RaiderMemory) sopravvive ai cicli.

enum Action { OBSERVE, TOLERATE, CONTAIN, REAP }

const ACTION_NAMES: Array[String] = ["Osserva", "Tollera", "Contiene", "Miete"]
## Oltre questo eccesso l'AI miete (colpisce più placche) invece di contenere.
const REAP_EXCESS: float = 1.6
const REAP_TARGETS: int = 3

## Interruttore generale. Il Razziatore è in pausa per decisione di design (2026-12-18):
## colpiva senza una logica leggibile. Finché è falso non osserva, non colpisce, non pianta ibridi
## e non impara, né nel sistema né nella galassia. Il codice resta per quando verrà ridefinito.
static var enabled: bool = false

var memory: RaiderMemory
var last_action: Action = Action.OBSERVE
## Frase leggibile sull'ultimo ragionamento, per l'HUD.
var last_thought: String = "Osserva la galassia."
## Quanto la vita osservata supera la tolleranza (1 = al limite).
var last_excess: float = 0.0
var strikes_this_cycle: int = 0
## Colpi respinti dalla protezione del giocatore.
var blocked_this_cycle: int = 0
var _steps_since_eval: int = 0


func _init(p_memory: RaiderMemory) -> void:
	memory = p_memory


## Un passo. Restituisce i colpi inferti: array di Vector2i(pianeta, placca).
func step(planets: Array[PlanetState]) -> Array[Vector2i]:
	if not enabled:
		last_excess = 0.0
		return []
	var hits: Array[Vector2i] = []
	_steps_since_eval += 1
	if _steps_since_eval < int(memory.patience_steps):
		return hits
	_steps_since_eval = 0

	# 1. Osservazione: dati reali del sistema.
	var biomass: float = 0.0
	var colonized: int = 0
	for p: PlanetState in planets:
		biomass += p.total_biomass()
		colonized += p.colonized_plates()
	if colonized == 0:
		last_action = Action.OBSERVE
		last_excess = 0.0
		last_thought = "Nessuna vita: osserva."
		return hits

	# 2. Domanda e soglia di tolleranza.
	last_excess = maxf(biomass / memory.tolerance_biomass, float(colonized) / memory.tolerance_spread)
	if last_excess < 1.0:
		last_action = Action.TOLERATE
		last_thought = "Tollera: biomassa %.1f su %.1f, placche %d su %d." % [
			biomass, memory.tolerance_biomass, colonized, int(memory.tolerance_spread)]
		return hits

	# 3. Risposta: la memoria dei cicli passati decide quanto duramente agire.
	var targets: int = REAP_TARGETS if last_excess >= REAP_EXCESS else 1
	last_action = Action.REAP if targets > 1 else Action.CONTAIN

	# 4. Azione: corrompe le placche più vive.
	for k: int in targets:
		var hit: Vector2i = _richest_plate(planets, hits)
		if hit.x < 0:
			break
		var planet: PlanetState = planets[hit.x]
		if planet.shield_steps > 0:
			blocked_this_cycle += 1
		else:
			planet.corruption[hit.y] = minf(1.0, planet.corruption[hit.y] + memory.aggression)
		hits.append(hit)
		strikes_this_cycle += 1
	last_thought = "%s: la vita supera la tolleranza di %.1f volte." % [ACTION_NAMES[last_action], last_excess]
	return hits


## Fine ciclo: aggiorna la memoria in base a com'è andata. Regole fisse, parametri con limiti.
func learn(summary: Dictionary) -> void:
	if not enabled:
		return
	var peak: float = summary.get("peak_biomass", 0.0)
	var survived: bool = summary.get("life_at_collapse", false)
	var born: int = summary.get("species_born", 0)
	if born == 0:
		# Nessuna vita: guarda più spesso, pronta a intervenire.
		memory.patience_steps *= 0.92
	elif survived and peak > memory.tolerance_biomass:
		# La vita le è sfuggita di mano: tollera meno, colpisce più forte e prima.
		memory.tolerance_biomass *= 0.85
		memory.tolerance_spread *= 0.9
		memory.aggression += 0.08
		memory.patience_steps *= 0.9
	elif not survived and strikes_this_cycle > 0:
		# Ha spento tutto troppo presto: lascia crescere un po' di più prima di mietere.
		memory.tolerance_biomass *= 1.1
		memory.tolerance_spread *= 1.05
		memory.aggression -= 0.03
	else:
		# Vita modesta entro le soglie: stringe piano.
		memory.tolerance_biomass *= 0.96
	memory.cycles_seen += 1
	memory.clamp_all()
	var record: Dictionary = summary.duplicate()
	record["strikes"] = strikes_this_cycle
	memory.remember(record)


func _richest_plate(planets: Array[PlanetState], already: Array[Vector2i]) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_biomass: float = 0.0
	for pi: int in planets.size():
		for plate: int in PlanetState.PLATES:
			var c: Colony = planets[pi].colonies[plate]
			if c == null or already.has(Vector2i(pi, plate)):
				continue
			if c.biomass > best_biomass:
				best_biomass = c.biomass
				best = Vector2i(pi, plate)
	return best
