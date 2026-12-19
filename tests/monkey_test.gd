extends SceneTree
## La scimmia: al posto della persona tocca a caso pulsanti, angoli, lati e caselle, passando dallo stesso ingresso
## dei tocchi veri (_gui_input). Cerca due cose: errori di script (si leggono nel registro: SCRIPT ERROR) e vicoli
## ciechi, cioè momenti in cui tocca alla persona e nessun tocco fa più andare avanti la partita.
## godot --headless --fixed-fps 60 --path . --script res://tests/monkey_test.gd -- [espansione 0..3] [semi] [giocatori]
const STUCK_TAPS: int = 6000
const MAX_FRAMES: int = 90000

var passed: int = 0
var failed: int = 0
var view: TableView
var rng := RandomNumberGenerator.new()
var _kinds: Dictionary = {}


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var expansion: int = int(args[0]) if args.size() > 0 else 0
	var seeds: int = int(args[1]) if args.size() > 1 else 4
	var seats: int = int(args[2]) if args.size() > 2 else 4
	# «ricca»: alla scimmia arrivano risorse dalla riserva, così prova anche le azioni costose (niente replay).
	var rich: bool = args.has("ricca")
	await process_frame
	view = TableView.new()
	view.size = Vector2(390, 844)
	root.add_child(view)
	view.bot_delay = 0.0
	var names := PackedStringArray(["Tu", "Vael", "Orin", "Sita", "Kaan", "Mira"]).slice(0, seats)
	for game_seed: int in range(1, seeds + 1):
		rng.seed = 7000 + game_seed * 13 + expansion
		view.start(game_seed, names, 0, {"expansion": expansion, "points": 0, "events": expansion < 2 and game_seed % 2 == 0})
		var g: TableGame = view.game
		var last_size: int = g.record.size()
		var idle: int = 0
		var frames: int = 0
		var acted: int = 0
		var stuck: bool = false
		while g.phase != TableGame.Phase.OVER and frames < MAX_FRAMES:
			await process_frame
			frames += 1
			if g.phase == TableGame.Phase.OVER:
				break
			var what: StringName = view.need()
			if what == &"wait":
				idle = 0
				last_size = g.record.size()
				continue
			_kinds[what] = int(_kinds.get(what, 0)) + 1
			if rich and what == &"" and g.phase == TableGame.Phase.MAIN:
				_gift(g)
			_tap(what)
			if view.game != g:
				# Un tocco ha ricominciato la partita (non dovrebbe, prima della fine).
				check(false, "un tocco ha ricominciato la partita a metà (seme %d)" % game_seed)
				break
			if g.record.size() != last_size:
				last_size = g.record.size()
				idle = 0
				acted += 1
			else:
				idle += 1
			if idle > STUCK_TAPS:
				stuck = true
				print("  BLOCCATA seme %d: serve «%s», modo «%s», pannello «%s», fase %d, turno %d, in sospeso %s, carta %s, nota «%s»" % [
					game_seed, what, view._mode, view._panel, g.phase, g.turn, g.pending, view._card, view._note])
				break
		check(not stuck, "espansione %d seme %d: nessun vicolo cieco" % [expansion, game_seed])
		check(g.phase == TableGame.Phase.OVER or stuck, "espansione %d seme %d: la partita finisce (turno %d dopo %d fotogrammi)" % [expansion, game_seed, g.turn, frames])
		if not rich:
			var again: TableGame = TableGame.replay(g.seed_used, g.record, g.names)
			check(again.digest() == g.digest(), "espansione %d seme %d: il registro ridà la stessa partita" % [expansion, game_seed])
		# Dopo la fine: qualche tocco sulla schermata finale non deve dare errori.
		for extra: int in 40:
			await process_frame
			if view.game.phase != TableGame.Phase.OVER:
				break
			_tap_point(Vector2(rng.randf_range(0, view.size.x), rng.randf_range(0, view.size.y)))
		print("  seme %d: turno %d, %d mosse della scimmia, vince %s" % [game_seed, g.turn, acted, g.names[g.winner] if g.winner >= 0 else "nessuno"])
	var seen: Array = _kinds.keys()
	seen.sort()
	print("Richieste incontrate: ", seen)
	print("Results: %d passed, %d failed" % [passed, failed])
	view.queue_free()
	await process_frame
	quit(1 if failed > 0 else 0)


func _tap_point(at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	view._gui_input(click)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at
	view._gui_input(up)


## Un tocco: per lo più su un pulsante o su un bersaglio valido, ogni tanto del tutto a caso.
func _tap(what: StringName) -> void:
	var g: TableGame = view.game
	var b: TableBoard = g.board
	var roll: float = rng.randf()
	var spots: PackedInt32Array = view._spots(what)
	var edges: PackedInt32Array = view._open_edges(what)
	if roll < 0.30 and not spots.is_empty():
		_tap_point(view._point(b.vertex_pos[spots[rng.randi() % spots.size()]]))
	elif roll < 0.50 and not edges.is_empty():
		_tap_point(view._point(b.edge_mid(edges[rng.randi() % edges.size()])))
	elif roll < 0.62 and b != null and not b.hexes.is_empty():
		var h: int = rng.randi() % b.hexes.size()
		_tap_point(view._origin + HexGrid.to_point(b.hexes[h], view._side))
	elif roll < 0.70 and b != null and b.edge_a.size() > 0:
		_tap_point(view._point(b.edge_mid(rng.randi() % b.edge_a.size())))
	elif roll < 0.76 and b != null and b.vertex_pos.size() > 0:
		_tap_point(view._point(b.vertex_pos[rng.randi() % b.vertex_pos.size()]))
	elif roll < 0.97 and not view._hits.is_empty():
		var rect: Rect2 = view._hits[rng.randi() % view._hits.size()]["rect"]
		_tap_point(rect.get_center())
	else:
		_tap_point(Vector2(rng.randf_range(0, view.size.x), rng.randf_range(0, view.size.y)))


## Risorse (e merci, e Crediti) dalla riserva alla mano della scimmia, senza crearne di nuove.
func _gift(g: TableGame) -> void:
	for r: int in TableBoard.RES_COUNT:
		if g.hand[0][r] < 2 and g.bank[r] > 0:
			g.hand[0][r] += 1
			g.bank[r] -= 1
	if g.expansion == 2:
		for i: int in g.goods[0].size():
			if g.goods[0][i] < 3 and g.goods_bank[i] > 0:
				g.goods[0][i] += 1
				g.goods_bank[i] -= 1
	if g.expansion == 3 and g.credits[0] < 4:
		g.credits[0] += 1
