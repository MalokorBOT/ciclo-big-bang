class_name SimClock
extends RefCounted
## Orologio della simulazione. Matematica pura: nessun nodo, gira in headless.
##
## Unità di tempo: ANNI di gioco. 1 secondo reale = 1000 anni di gioco = 10 milioni di anni veri (REAL_YEARS_PER_YEAR).
## - time_years: tempo continuo. Serve a ciò che si calcola direttamente dal tempo
##   (evoluzione della stella, variazioni lente delle orbite).
## - step_index: numero di passi fissi già eseguiti. Serve ai sistemi "a passi"
##   (stress delle placche, vita, AI), così il risultato non dipende dagli FPS.
##
## Due modalità:
## - LOCAL: single player contro i bot. Il giocatore controlla Pausa, x1, x4, x16.
## - UNIVERSAL: partita online. Il tempo deriva dall'ora reale, uguale per tutti:
##   niente pausa, niente accelerazione.

enum Mode { LOCAL, UNIVERSAL }

## Velocità base per tutti: 1 secondo reale = 1000 anni di gioco (10 milioni di anni veri).
const BASE_YEARS_PER_SECOND: float = 1000.0
## Scala cosmica: un "anno" interno del gioco vale 10.000 anni veri, così 1 secondo reale = 10 milioni di anni
## e un ciclo intero dura 9,6 miliardi di anni, quanto vive una stella come il Sole. Sullo schermo si mostrano gli anni veri.
const REAL_YEARS_PER_YEAR: float = 10000.0
## Durata di un passo fisso della simulazione: 100 anni (10 passi al secondo a x1).
const STEP_YEARS: float = 100.0
## Velocità disponibili in modalità LOCAL (0 = pausa).
const SPEEDS: Array[float] = [0.0, 1.0, 4.0, 16.0]
## Un frame più lungo di così viene accorciato (LOCAL), per non far saltare il tempo dopo uno scatto.
const MAX_FRAME_DELTA: float = 0.25
## Passi eseguiti al massimo in una chiamata: il resto si recupera nei frame successivi.
const MAX_STEPS_PER_ADVANCE: int = 200
## Oltre questo arretrato non si recupera passo per passo: il tempo "salta" (es. scheda rimasta chiusa).
const MAX_BACKLOG_STEPS: int = 2000
## Istante del Big Bang dell'universo condiviso: 2026-12-18 00:00:00 UTC.
const UNIVERSE_EPOCH_UNIX: float = 1797552000.0

var mode: Mode = Mode.LOCAL
var speed: float = 1.0
var time_years: float = 0.0
var step_index: int = 0
## Vero se l'ultima advance() ha saltato dei passi invece di eseguirli.
var jumped: bool = false


## Tempo simulato dell'universo condiviso a un dato istante reale.
static func universal_time_at(unix_seconds: float) -> float:
	return maxf(0.0, (unix_seconds - UNIVERSE_EPOCH_UNIX) * BASE_YEARS_PER_SECOND)


## Fa avanzare l'orologio. Restituisce quanti passi fissi vanno eseguiti ora.
## real_delta: secondi reali dall'ultima chiamata. unix_now: ora reale (usata solo in UNIVERSAL).
func advance(real_delta: float, unix_now: float) -> int:
	jumped = false
	if mode == Mode.UNIVERSAL:
		time_years = universal_time_at(unix_now)
	else:
		time_years += minf(maxf(real_delta, 0.0), MAX_FRAME_DELTA) * speed * BASE_YEARS_PER_SECOND

	var target_step: int = floori(time_years / STEP_YEARS)
	var backlog: int = target_step - step_index
	if backlog < 0 or backlog > MAX_BACKLOG_STEPS:
		step_index = target_step
		jumped = true
		return 0
	var steps: int = mini(backlog, MAX_STEPS_PER_ADVANCE)
	step_index += steps
	return steps


func set_speed(new_speed: float) -> void:
	if mode == Mode.LOCAL:
		speed = maxf(new_speed, 0.0)


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	if mode == Mode.UNIVERSAL:
		speed = 1.0


func is_paused() -> bool:
	return mode == Mode.LOCAL and speed == 0.0


## Tempo simulato corrispondente a un passo.
static func time_of_step(step: int) -> float:
	return step * STEP_YEARS


## Testo leggibile per una durata, in anni veri: "12.300 anni", "4,56 milioni di anni", "1,38 miliardi di anni".
static func format_years(game_years: float) -> String:
	var years: float = game_years * REAL_YEARS_PER_YEAR
	if years < 1.0e6:
		return "%s anni" % _thousands(floori(years))
	if years < 1.0e9:
		return ("%.1f milioni di anni" % (years / 1.0e6)).replace(".", ",")
	return ("%.2f miliardi di anni" % (years / 1.0e9)).replace(".", ",")


static func _thousands(value: int) -> String:
	var text: String = str(value)
	var out: String = ""
	for i: int in text.length():
		if i > 0 and (text.length() - i) % 3 == 0:
			out += "."
		out += text[i]
	return out
