extends SceneTree
## Gioca partite del gioco da tavolo tra soli bot e stampa quanto durano e chi vince.
## Avvio: godot --headless --path . --script res://tests/table_report.gd -- 40 1   (partite, primo seme)


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var games: int = int(args[0]) if args.size() > 0 else 20
	var first: int = int(args[1]) if args.size() > 1 else 1
	var wins := PackedInt32Array([0, 0, 0, 0])
	var turns: Array[int] = []
	var stuck: int = 0
	var replay_bad: int = 0
	var started: int = Time.get_ticks_msec()
	for k: int in games:
		var g := TableGame.new(first + k)
		if TableBot.play_out(g) < 0:
			stuck += 1
			continue
		wins[g.winner] += 1
		turns.append(g.turn)
		if TableGame.replay(first + k, g.record).digest() != g.digest():
			replay_bad += 1
	turns.sort()
	print("Partite: %d, bloccate: %d, registro che non torna: %d, tempo %.1f s" % [games, stuck, replay_bad, (Time.get_ticks_msec() - started) / 1000.0])
	if not turns.is_empty():
		print("Turni: minimo %d, mediano %d, massimo %d (un giro = 4 turni)" % [turns[0], turns[turns.size() / 2], turns[turns.size() - 1]])
	print("Vittorie per posto: %s" % [wins])
	quit(1 if stuck > 0 or replay_bad > 0 else 0)
