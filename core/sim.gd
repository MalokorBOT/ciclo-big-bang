extends Node
## Autoload "Sim": unico punto in cui la simulazione avanza.
## Possiede l'orologio e avvisa gli altri moduli con i segnali qui sotto.
## I sistemi in systems/ si collegano a `stepped`; le scene leggono `clock.time_years`.

## Un passo fisso della simulazione è stato eseguito.
signal stepped(step_index: int, time_years: float)
## La velocità è cambiata (solo modalità LOCAL). 0 = pausa.
signal speed_changed(speed: float)
## Passaggio tra single player (LOCAL) e universo condiviso (UNIVERSAL).
signal mode_changed(mode: SimClock.Mode)
## Il tempo è saltato senza eseguire i passi intermedi (cambio modalità, scheda riaperta).
signal time_jumped(time_years: float)

## Seme dell'universo: stesso seme = stesso universo.
var universe_seed: int = 20261218
var clock: SimClock = SimClock.new()


func _process(delta: float) -> void:
	var first_step: int = clock.step_index
	var steps: int = clock.advance(delta, Time.get_unix_time_from_system())
	if clock.jumped:
		time_jumped.emit(clock.time_years)
	for i: int in steps:
		var step: int = first_step + i + 1
		stepped.emit(step, SimClock.time_of_step(step))


func set_speed(speed: float) -> void:
	clock.set_speed(speed)
	speed_changed.emit(clock.speed)


func set_mode(mode: SimClock.Mode) -> void:
	clock.set_mode(mode)
	mode_changed.emit(clock.mode)
	speed_changed.emit(clock.speed)


## Generatore casuale ripetibile per un sistema (es. "abiogenesi", "genoma").
func rng_for(stream: String) -> RandomNumberGenerator:
	return SimRandom.make(universe_seed, stream)
