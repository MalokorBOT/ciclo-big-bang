extends SceneTree
## Gioca partite del gioco da tavolo tra soli bot e stampa quanto durano e chi vince.
## Avvio: godot --headless --path . --script res://tests/table_report.gd -- 40 1   (partite, primo seme; un terzo argomento "eventi" accende gli eventi cosmici sul 7)


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var games: int = int(args[0]) if args.size() > 0 else 20
	var first: int = int(args[1]) if args.size() > 1 else 1
	var with_events: bool = args.size() > 2 and args[2] == "eventi"
	var fired: int = 0
	var wins := PackedInt32Array([0, 0, 0, 0])
	var turns: Array[int] = []
	var stuck: int = 0
	var replay_bad: int = 0
	var started: int = Time.get_ticks_msec()
	for k: int in games:
		var g := TableGame.new(first + k)
		if with_events:
			g.command({"p": 0, "verb": "events", "on": true})
		if TableBot.play_out(g) < 0:
			stuck += 1
			continue
		wins[g.winner] += 1
		fired += 0 if g.last_event.is_empty() else 1
		turns.append(g.turn)
		if TableGame.replay(first + k, g.record).digest() != g.digest():
			replay_bad += 1
	turns.sort()
	print("Partite: %d, bloccate: %d, registro che non torna: %d, tempo %.1f s" % [games, stuck, replay_bad, (Time.get_ticks_msec() - started) / 1000.0])
	if not turns.is_empty():
		print("Turni: minimo %d, mediano %d, massimo %d (un giro = 4 turni)" % [turns[0], turns[turns.size() / 2], turns[turns.size() - 1]])
	print("Vittorie per posto: %s" % [wins])
	if with_events:
		print("Eventi cosmici accesi: partite con almeno un evento %d" % fired)
	quit(1 if stuck > 0 or replay_bad > 0 else 0)
