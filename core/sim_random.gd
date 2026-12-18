class_name SimRandom
extends RefCounted
## Numeri casuali ripetibili. Ogni sistema chiede il proprio "flusso" con un nome:
## stesso seme dell'universo + stesso nome = stessa sequenza, su ogni dispositivo.
## Così aggiungere un sistema non cambia i numeri estratti dagli altri.


static func make(universe_seed: int, stream: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = _mix(universe_seed, stream)
	return rng


## Hash FNV-1a a 64 bit, scritto a mano per essere identico su PC, Web e telefono.
static func _mix(universe_seed: int, stream: String) -> int:
	var h: int = -3750763034362895579  # 0xcbf29ce484222325 come intero con segno
	for byte: int in ("%d|%s" % [universe_seed, stream]).to_utf8_buffer():
		h = h ^ byte
		h = h * 0x100000001b3
	return h
