extends SceneTree
## Test della simulazione senza grafica.
## Avvio: godot --headless --path . -s tests/run_tests.gd
## Esce con codice 0 se tutto passa, 1 altrimenti.

var _failures: int = 0
var _checks: int = 0


func _init() -> void:
	_test_local_speeds()
	_test_pause()
	_test_frame_rate_independence()
	_test_hitch_is_clamped()
	_test_universal_is_shared()
	_test_universal_jump()
	_test_seeded_random()
	print("\n%d controlli, %d falliti" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func _run(clock: SimClock, seconds: float, fps: float) -> int:
	var steps: int = 0
	var frames: int = roundi(seconds * fps)
	for i: int in frames:
		steps += clock.advance(1.0 / fps, 0.0)
	return steps


func _test_local_speeds() -> void:
	for speed: float in [1.0, 4.0, 16.0]:
		var clock := SimClock.new()
		clock.set_speed(speed)
		var steps: int = _run(clock, 10.0, 60.0)
		_check(is_equal_approx(clock.time_days, 10.0 * speed), "x%d: 10 s reali = %.1f giorni (atteso %.1f)" % [speed, clock.time_days, 10.0 * speed])
		_check(absi(steps - roundi(100.0 * speed)) <= 1, "x%d: %d passi (attesi %d)" % [speed, steps, roundi(100.0 * speed)])


func _test_pause() -> void:
	var clock := SimClock.new()
	clock.set_speed(0.0)
	var steps: int = _run(clock, 5.0, 60.0)
	_check(clock.time_days == 0.0 and steps == 0 and clock.is_paused(), "pausa: tempo fermo, 0 passi")


func _test_frame_rate_independence() -> void:
	var results: Array[int] = []
	for fps: float in [30.0, 60.0, 144.0]:
		var clock := SimClock.new()
		clock.set_speed(16.0)
		results.append(_run(clock, 20.0, fps))
	_check(absi(results[0] - results[1]) <= 1 and absi(results[1] - results[2]) <= 1, "stessi passi a 30, 60 e 144 FPS: %s" % str(results))


func _test_hitch_is_clamped() -> void:
	var clock := SimClock.new()
	clock.set_speed(16.0)
	clock.advance(30.0, 0.0)  # uno scatto di 30 secondi
	_check(clock.time_days <= SimClock.MAX_FRAME_DELTA * 16.0 + 0.001, "uno scatto di 30 s non fa saltare il tempo (%.1f giorni)" % clock.time_days)


func _test_universal_is_shared() -> void:
	var now: float = SimClock.UNIVERSE_EPOCH_UNIX + 12345.5
	var a := SimClock.new()
	var b := SimClock.new()
	a.set_mode(SimClock.Mode.UNIVERSAL)
	b.set_mode(SimClock.Mode.UNIVERSAL)
	b.set_speed(16.0)  # in UNIVERSAL la velocità non si può cambiare
	a.advance(0.016, now)
	b.advance(0.5, now)
	_check(a.time_days == b.time_days and is_equal_approx(a.time_days, 12345.5), "universale: due dispositivi leggono lo stesso tempo (%.1f)" % a.time_days)
	_check(a.step_index == b.step_index, "universale: stesso passo (%d)" % a.step_index)
	_check(SimClock.universal_time_at(SimClock.UNIVERSE_EPOCH_UNIX - 50.0) == 0.0, "universale: prima del Big Bang il tempo è 0")


func _test_universal_jump() -> void:
	var clock := SimClock.new()
	clock.set_mode(SimClock.Mode.UNIVERSAL)
	var t0: float = SimClock.UNIVERSE_EPOCH_UNIX + 1000.0
	clock.advance(0.016, t0)
	_check(clock.jumped, "universale: all'ingresso il tempo salta all'istante corrente")
	var steps: int = clock.advance(0.016, t0 + 1.0)
	_check(steps == 10 and not clock.jumped, "universale: 1 s reale = 10 passi (%d)" % steps)
	clock.advance(0.016, t0 + 3600.0)
	_check(clock.jumped, "universale: dopo un'ora di assenza salta invece di recuperare 36000 passi")


func _test_seeded_random() -> void:
	var a: RandomNumberGenerator = SimRandom.make(42, "genoma")
	var b: RandomNumberGenerator = SimRandom.make(42, "genoma")
	var c: RandomNumberGenerator = SimRandom.make(42, "abiogenesi")
	var d: RandomNumberGenerator = SimRandom.make(43, "genoma")
	var same: bool = true
	var differs_stream: bool = false
	var differs_seed: bool = false
	for i: int in 20:
		var va: int = a.randi()
		same = same and va == b.randi()
		differs_stream = differs_stream or va != c.randi()
		differs_seed = differs_seed or va != d.randi()
	_check(same, "seme: stesso seme e stesso flusso = stessa sequenza")
	_check(differs_stream and differs_seed, "seme: flusso o seme diverso = sequenza diversa")
	_check(SimRandom.make(42, "genoma").randi() == 3251436266, "seme: primo valore fisso su ogni piattaforma (%d)" % SimRandom.make(42, "genoma").randi())
