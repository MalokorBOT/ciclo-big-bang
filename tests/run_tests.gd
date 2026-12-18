extends SceneTree
## Test della simulazione senza grafica.
## Avvio: godot --headless --path . --script res://tests/run_tests.gd
## Esce con codice 0 se tutto passa, 1 altrimenti. L'ultima riga è "Results: N passed, M failed".

const TESTS: Array[String] = [
	"test_local_speeds",
	"test_pause",
	"test_frame_rate_independence",
	"test_hitch_is_clamped",
	"test_universal_is_shared",
	"test_universal_jump",
	"test_seeded_random",
]

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	for t: String in TESTS:
		if call(t) != true:  # un errore a runtime interrompe il test e restituisce false
			failed += 1
			push_error("FAIL %s: non è arrivato alla fine (errore a runtime?)" % t)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  %s" % what)
	else:
		failed += 1
		push_error("FAIL  %s" % what)


func _run(clock: SimClock, seconds: float, fps: float) -> int:
	var steps: int = 0
	var frames: int = roundi(seconds * fps)
	for i: int in frames:
		steps += clock.advance(1.0 / fps, 0.0)
	return steps


func test_local_speeds() -> bool:
	for speed: float in [1.0, 4.0, 16.0]:
		var clock := SimClock.new()
		clock.set_speed(speed)
		var steps: int = _run(clock, 10.0, 60.0)
		var expected_years: float = 10.0 * speed * 1000.0
		check(absf(clock.time_years - expected_years) < 0.01, "x%d: 10 s reali = %.0f anni (attesi %.0f)" % [speed, clock.time_years, expected_years])
		check(absi(steps - roundi(100.0 * speed)) <= 1, "x%d: %d passi (attesi %d)" % [speed, steps, roundi(100.0 * speed)])
	return true


func test_pause() -> bool:
	var clock := SimClock.new()
	clock.set_speed(0.0)
	var steps: int = _run(clock, 5.0, 60.0)
	check(clock.time_years == 0.0 and steps == 0 and clock.is_paused(), "pausa: tempo fermo, 0 passi")
	return true


func test_frame_rate_independence() -> bool:
	var results: Array[int] = []
	for fps: float in [30.0, 60.0, 144.0]:
		var clock := SimClock.new()
		clock.set_speed(16.0)
		results.append(_run(clock, 20.0, fps))
	check(absi(results[0] - results[1]) <= 1 and absi(results[1] - results[2]) <= 1, "stessi passi a 30, 60 e 144 FPS: %s" % str(results))
	return true


func test_hitch_is_clamped() -> bool:
	var clock := SimClock.new()
	clock.set_speed(16.0)
	clock.advance(30.0, 0.0)  # uno scatto di 30 secondi
	var limit: float = SimClock.MAX_FRAME_DELTA * 16.0 * SimClock.BASE_YEARS_PER_SECOND
	check(clock.time_years <= limit + 0.001, "uno scatto di 30 s non fa saltare il tempo (%.0f anni)" % clock.time_years)
	return true


func test_universal_is_shared() -> bool:
	var now: float = SimClock.UNIVERSE_EPOCH_UNIX + 12345.5
	var a := SimClock.new()
	var b := SimClock.new()
	a.set_mode(SimClock.Mode.UNIVERSAL)
	b.set_mode(SimClock.Mode.UNIVERSAL)
	b.set_speed(16.0)  # in UNIVERSAL la velocità non si può cambiare
	a.advance(0.016, now)
	b.advance(0.5, now)
	check(a.time_years == b.time_years and absf(a.time_years - 12345500.0) < 0.01, "universale: due dispositivi leggono lo stesso tempo (%.0f anni)" % a.time_years)
	check(a.step_index == b.step_index, "universale: stesso passo (%d)" % a.step_index)
	check(SimClock.universal_time_at(SimClock.UNIVERSE_EPOCH_UNIX - 50.0) == 0.0, "universale: prima del Big Bang il tempo è 0")
	return true


func test_universal_jump() -> bool:
	var clock := SimClock.new()
	clock.set_mode(SimClock.Mode.UNIVERSAL)
	var t0: float = SimClock.UNIVERSE_EPOCH_UNIX + 1000.0
	clock.advance(0.016, t0)
	check(clock.jumped, "universale: all'ingresso il tempo salta all'istante corrente")
	var steps: int = clock.advance(0.016, t0 + 1.0)
	check(steps == 10 and not clock.jumped, "universale: 1 s reale = 1000 anni = 10 passi (%d)" % steps)
	clock.advance(0.016, t0 + 3600.0)
	check(clock.jumped, "universale: dopo un'ora di assenza salta invece di recuperare 36000 passi")
	return true


func test_seeded_random() -> bool:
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
	check(same, "seme: stesso seme e stesso flusso = stessa sequenza")
	check(differs_stream and differs_seed, "seme: flusso o seme diverso = sequenza diversa")
	var first: int = SimRandom.make(42, "genoma").randi()
	check(first == 3251436266, "seme: primo valore fisso su ogni piattaforma (%d)" % first)
	return true
