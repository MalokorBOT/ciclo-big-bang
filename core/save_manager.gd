class_name SaveManager
extends RefCounted
## Salvataggio di ciò che sopravvive al Big Bang: memoria dell'AI ed eredità del giocatore.
## Un solo file JSON in user:// (su Web finisce nella memoria del browser).

const SAVE_PATH: String = "user://ciclo_big_bang.json"
const VERSION: int = 1


static func save(memory: RaiderMemory, legacy: Dictionary, path: String = SAVE_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Salvataggio non riuscito: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify({"version": VERSION, "raider": memory.to_dict(), "legacy": legacy}, "\t"))
	file.close()
	return true


## Restituisce {"memory": RaiderMemory, "legacy": Dictionary}. Se il file manca, valori iniziali.
static func load_or_new(path: String = SAVE_PATH) -> Dictionary:
	var result: Dictionary = {"memory": RaiderMemory.new(), "legacy": new_legacy()}
	if not FileAccess.file_exists(path):
		return result
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return result
	var d: Dictionary = parsed
	var raider: Variant = d.get("raider", {})
	if raider is Dictionary:
		result["memory"] = RaiderMemory.from_dict(raider)
	var legacy: Variant = d.get("legacy", {})
	if legacy is Dictionary:
		var merged: Dictionary = new_legacy()
		merged.merge(legacy, true)
		result["legacy"] = merged
	return result


static func new_legacy() -> Dictionary:
	return {"cycles_completed": 0, "species_witnessed": 0, "best_peak_biomass": 0.0, "best_score": 0, "orbit_nudges": 0}


static func erase(path: String = SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
