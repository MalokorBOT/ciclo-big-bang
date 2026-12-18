class_name Sfx
extends Node
## Effetti sonori del sistema solare (file generati con Ludo, in assets/audio).
## Su Web l'audio parte solo dopo il primo tocco dell'utente: è una regola del browser.

const STREAMS: Dictionary[StringName, AudioStream] = {
	&"big_bang": preload("res://assets/audio/big_bang.mp3"),
	&"plate_break": preload("res://assets/audio/plate_break.mp3"),
	&"life_born": preload("res://assets/audio/life_born.mp3"),
	&"raider_strike": preload("res://assets/audio/raider_strike.mp3"),
}
const VOLUME_DB: Dictionary[StringName, float] = {
	&"big_bang": -4.0, &"plate_break": -8.0, &"life_born": -6.0, &"raider_strike": -9.0,
}
## Tempo minimo tra due riproduzioni dello stesso suono (secondi), per non sovrapporli a x16.
const MIN_GAP: float = 0.6

var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _last_played: Dictionary[StringName, float] = {}


func _ready() -> void:
	for key: StringName in STREAMS:
		var player := AudioStreamPlayer.new()
		player.stream = STREAMS[key]
		player.volume_db = VOLUME_DB[key]
		player.max_polyphony = 2
		add_child(player)
		_players[key] = player


func play(key: StringName) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(key, -10.0)) < MIN_GAP:
		return
	_last_played[key] = now
	_players[key].pitch_scale = randf_range(0.96, 1.04)
	_players[key].play()
