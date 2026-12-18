class_name Sfx
extends Node
## Effetti sonori del sistema solare (file generati con Ludo, in assets/audio).
## Su Web l'audio parte solo dopo il primo tocco dell'utente: è una regola del browser.

const STREAMS: Dictionary[StringName, AudioStream] = {
	&"big_bang": preload("res://assets/audio/big_bang.mp3"),
	&"plate_break": preload("res://assets/audio/plate_break.mp3"),
	&"life_born": preload("res://assets/audio/life_born.mp3"),
	&"raider_strike": preload("res://assets/audio/raider_strike.mp3"),
	&"star_collapse": preload("res://assets/audio/star_collapse.mp3"),
	&"contact": preload("res://assets/audio/contact.mp3"),
	&"probe": preload("res://assets/audio/probe.mp3"),
	&"travel": preload("res://assets/audio/travel.mp3"),
}
## Sottofondo continuo (il ciclo è impostato nell'importazione del file).
const AMBIENT: AudioStream = preload("res://assets/audio/ambient.wav")
const AMBIENT_VOLUME_DB: float = -16.0
const VOLUME_DB: Dictionary[StringName, float] = {
	&"big_bang": -4.0, &"plate_break": -8.0, &"life_born": -6.0, &"raider_strike": -9.0,
	&"star_collapse": -5.0, &"contact": -7.0, &"probe": -10.0, &"travel": -9.0,
}
## Tempo minimo tra due riproduzioni dello stesso suono (secondi), per non sovrapporli a x16.
const MIN_GAP: float = 0.6

var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _last_played: Dictionary[StringName, float] = {}
var _ambient: AudioStreamPlayer


func _ready() -> void:
	for key: StringName in STREAMS:
		var player := AudioStreamPlayer.new()
		player.stream = STREAMS[key]
		player.volume_db = VOLUME_DB[key]
		player.max_polyphony = 2
		add_child(player)
		_players[key] = player
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = AMBIENT
	_ambient.volume_db = AMBIENT_VOLUME_DB
	add_child(_ambient)


## Avvia il sottofondo (dopo il primo tocco: prima il browser non lascia suonare).
func start_ambient() -> void:
	if not _ambient.playing:
		_ambient.play()


func play(key: StringName) -> void:
	if not _players.has(key):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(key, -10.0)) < MIN_GAP:
		return
	_last_played[key] = now
	_players[key].pitch_scale = randf_range(0.96, 1.04)
	_players[key].play()
