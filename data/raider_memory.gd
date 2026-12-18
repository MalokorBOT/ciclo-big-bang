class_name RaiderMemory
extends Resource
## Memoria evolutiva dell'AI "Razziatore": sopravvive al Big Bang.
## Tutti i parametri hanno limiti fissi (clamp) per evitare derive incontrollate.

const LIMITS: Dictionary = {
	"tolerance_biomass": Vector2(1.0, 15.0),
	"tolerance_spread": Vector2(3.0, 30.0),
	"aggression": Vector2(0.15, 1.0),
	"patience_steps": Vector2(60.0, 400.0),
	"tolerance_systems": Vector2(2.0, 10.0),
	"tolerance_region": Vector2(2.0, 8.0),
	"hybrid_knowledge": Vector2(0.0, 3.0),
}
const HISTORY_MAX: int = 8

## Biomassa totale del sistema che l'AI tollera prima di reagire.
@export var tolerance_biomass: float = 2.5
## Numero di placche colonizzate che l'AI tollera.
@export var tolerance_spread: float = 8.0
## Forza di ogni colpo (corruzione inflitta).
@export var aggression: float = 0.3
## Passi di simulazione tra due valutazioni.
@export var patience_steps: float = 240.0
## Sistemi abitati che l'AI tollera nella galassia.
@export var tolerance_systems: float = 5.0
## Grandezza massima (in sistemi) che l'AI tollera per la regione di una sola specie.
@export var tolerance_region: float = 4.0
## Quanto l'AI ha imparato sugli ibridi osservando le specie. Da 1 in su li crea lei stessa.
@export var hybrid_knowledge: float = 0.0
@export var cycles_seen: int = 0
## Riassunti degli ultimi cicli (dizionari piccoli).
@export var history: Array[Dictionary] = []


func clamp_all() -> void:
	for key: String in LIMITS:
		var range: Vector2 = LIMITS[key]
		set(key, clampf(get(key), range.x, range.y))


func remember(summary: Dictionary) -> void:
	history.append(summary)
	while history.size() > HISTORY_MAX:
		history.pop_front()


func to_dict() -> Dictionary:
	return {
		"tolerance_biomass": tolerance_biomass,
		"tolerance_spread": tolerance_spread,
		"aggression": aggression,
		"patience_steps": patience_steps,
		"tolerance_systems": tolerance_systems,
		"tolerance_region": tolerance_region,
		"hybrid_knowledge": hybrid_knowledge,
		"cycles_seen": cycles_seen,
		"history": history,
	}


static func from_dict(d: Dictionary) -> RaiderMemory:
	var m := RaiderMemory.new()
	m.tolerance_biomass = float(d.get("tolerance_biomass", m.tolerance_biomass))
	m.tolerance_spread = float(d.get("tolerance_spread", m.tolerance_spread))
	m.aggression = float(d.get("aggression", m.aggression))
	m.patience_steps = float(d.get("patience_steps", m.patience_steps))
	m.tolerance_systems = float(d.get("tolerance_systems", m.tolerance_systems))
	m.tolerance_region = float(d.get("tolerance_region", m.tolerance_region))
	m.hybrid_knowledge = float(d.get("hybrid_knowledge", m.hybrid_knowledge))
	m.cycles_seen = int(d.get("cycles_seen", 0))
	var raw: Array = d.get("history", [])
	for item: Variant in raw:
		if item is Dictionary:
			m.history.append(item)
	m.clamp_all()
	return m
