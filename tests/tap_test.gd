extends SceneTree
## Prova i tocchi della persona con Pirati ed Esploratori: sceglie e muove una Navetta, costruisce Spazioporto e
## Navetta dai pulsanti, compra con i Crediti, imbarca e fa scendere un Pioniere.
## godot --headless --path . --script res://tests/tap_test.gd
var passed: int = 0
var failed: int = 0
var view: TableView


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func _initialize() -> void:
	await process_frame
	view = TableView.new()
	view.size = Vector2(390, 844)
	root.add_child(view)
	view.bot_delay = 1000.0
	var done: Dictionary = {}
	for game_seed: int in [3, 5, 8, 11, 14, 17]:
		view.start(game_seed, PackedStringArray(["Tu", "Vael", "Orin", "Sita"]), 0, {"expansion": 3})
		var g: TableGame = view.game
		check(g.expansion == 3 and g.goal == 17, "la partita parte con l'espansione e la meta 17")
		for step: int in 6000:
			if g.phase == TableGame.Phase.OVER:
				break
			var p: int = g.actor()
			if p == 0 and view.need() == &"" and TableExplorers.my_main(g, 0):
				_try(g, done)
			var cmd: Dictionary = TableBot.next_command(g, p)
			var why: String = g.command(cmd)
			if why != "" and g.phase == TableGame.Phase.MAIN:
				g.command({"p": p, "verb": "end"})
		check(g.phase == TableGame.Phase.OVER, "la partita con seme %d finisce" % game_seed)
	# Punti di aggancio: ogni rotta parte e finisce sotto le pedine dei suoi due angoli, senza buchi.
	for expansion: int in [0, 1, 3]:
		view.start(21, PackedStringArray(["Tu", "Vael", "Orin", "Sita"]), 0, {"expansion": expansion})
		view._layout()
		var b: TableBoard = view.game.board
		var ok := true
		for e: int in b.edge_a.size():
			var slot: Transform2D = view.edge_anchor(e)
			var a2: Vector2 = view.vertex_anchor(b.edge_a[e])
			var c2: Vector2 = view.vertex_anchor(b.edge_b[e])
			var reach: float = slot.x.length() * TableView.ROUTE_GAP
			var under: float = view._side * TableView.PIECE_WIDTH[&"outpost"] * 0.5
			if slot.origin.distance_to((a2 + c2) * 0.5) > 0.01 or absf(slot.x.length() - a2.distance_to(c2)) > 0.01 or reach > under or reach <= 0.0:
				ok = false
		check(ok, "aggancio di rotte e pedine esatto (espansione %d)" % expansion)
	for key: String in ["select", "sail", "port", "xship", "credit", "settler", "land", "crew", "deselect"]:
		check(done.has(key), "provato almeno una volta: %s" % key)
	print("Results: %d passed, %d failed" % [passed, failed])
	view.queue_free()
	await process_frame
	quit(1 if failed > 0 else 0)


func _try(g: TableGame, done: Dictionary) -> void:
	var b: TableBoard = g.board
	# Spazioporto dal pulsante.
	var ports: PackedInt32Array = TableExplorers.spaceport_spots(g, 0)
	if not ports.is_empty() and g.can_pay(0, TableExplorers.COST_SPACEPORT) and not done.has("port"):
		view.arm(&"port")
		check(view.need() == &"port" and view._spots(&"port") == ports, "il modo Spazioporto mostra gli angoli giusti")
		view.tap_vertex(ports[0])
		check(g.vertex_level[ports[0]] == 2 and view.need() == &"", "lo Spazioporto nasce con un tocco")
		done["port"] = true
	# Navetta dal pulsante.
	var docks: PackedInt32Array = TableExplorers.ship_edges(g, 0)
	if not docks.is_empty() and g.can_pay(0, TableExplorers.COST_SHIP) and TableExplorers.ship_count(g, 0) < TableExplorers.SHIPS_MAX and not done.has("xship"):
		var before: int = TableExplorers.ship_count(g, 0)
		view.arm(&"xship")
		check(view._open_edges(&"xship") == docks, "il modo Navetta mostra i lati giusti")
		view.tap_edge(docks[0])
		check(TableExplorers.ship_count(g, 0) == before + 1, "la Navetta nasce con un tocco")
		done["xship"] = true
	# Crediti.
	if g.credits[0] >= 2 and not done.has("credit"):
		var had: int = g.hand[0][0]
		var money: int = g.credits[0]
		if g.bank[0] > 0:
			view.send({"p": 0, "verb": "credit_buy", "res": 0})
			check(g.hand[0][0] == had + 1 and g.credits[0] == money - 2, "2 Crediti comprano una risorsa")
			done["credit"] = true
	for k: int in TableExplorers.ships_of(g, 0):
		var edge: int = g.xship_edge[k]
		var mid: Vector2 = view._point(b.edge_mid(edge))
		# Scegliere una Navetta toccando il suo lato.
		view._ship_sel = -1
		view.tap_sea(mid, -1, edge)
		var picked: int = view._ship_sel
		check(picked >= 0 and g.xship_owner[picked] == 0 and g.xship_edge[picked] == edge, "un tocco sul lato sceglie una mia Navetta")
		done["select"] = true
		view._ship_sel = k
		var info: Dictionary = view._ship_info()
		check(not info.is_empty(), "la Navetta scelta dice che cosa può fare")
		# Imbarcare (per provarlo almeno una volta la prova si regala le risorse del Pioniere).
		if not done.has("settler") and TableExplorers.docked(g, k) and g.xship_cargo[k].size() < TableExplorers.CARGO_MAX and g.outposts_left[0] > 0:
			for r: int in TableBoard.RES_COUNT:
				g.hand[0][r] += TableExplorers.COST_SETTLER[r]
			info = view._ship_info()
		if bool(info["settler"]) and not done.has("settler"):
			view.ship_do("settler")
			check(g.xship_cargo[k].has(TableExplorers.Cargo.SETTLER) and view._ship_sel == k, "il Pioniere sale a bordo e la Navetta resta scelta")
			done["settler"] = true
			info = view._ship_info()
		elif bool(info["crew"]) and not done.has("crew"):
			view.ship_do("crew")
			check(g.xship_cargo[k].has(TableExplorers.Cargo.CREW), "l'Equipaggio sale a bordo")
			done["crew"] = true
			info = view._ship_info()
		_land(g, k, done)
		info = view._ship_info()
		# Muovere: un tocco su un lato raggiungibile, poi i passi uno alla volta.
		var reach: PackedInt32Array = info["reach"]
		if not reach.is_empty() and view._note == "":
			var goal: int = reach[reach.size() - 1]
			var hidden_before: int = g.reveal_serial
			view.tap_sea(view._point(b.edge_mid(goal)), -1, goal)
			for extra: int in 8:
				view._sail_next()
			var arrived: bool = g.xship_edge[k] == goal
			check(arrived or g.reveal_serial != hidden_before or g.xship_moves[k] == 0, "la Navetta arriva dove si è toccato (o si ferma a una scoperta)")
			check(view._sail_queue.is_empty() and view._note == "", "nessun passo resta in coda e nessun errore a schermo: %s" % view._note)
			if arrived:
				done["sail"] = true
			_land(g, k, done)
	# Un tocco nel nulla toglie la scelta.
	if view._ship_sel >= 0:
		view.tap_sea(Vector2(-500, -500), -1, -1)
		check(view._ship_sel == -1, "un tocco altrove toglie la scelta")
		done["deselect"] = true
	view._note = ""


## Se la Navetta scelta può far scendere un Pioniere, lo fa con un tocco sul cerchio.
func _land(g: TableGame, k: int, done: Dictionary) -> void:
	view._ship_sel = k
	var info: Dictionary = view._ship_info()
	if info.is_empty():
		return
	var land: PackedInt32Array = info["land"]
	if land.is_empty():
		return
	var count: int = g.xship_cargo[k].count(TableExplorers.Cargo.SETTLER)
	view.tap_sea(view._point(g.board.vertex_pos[land[0]]), land[0], g.xship_edge[k])
	check(g.vertex_owner[land[0]] == 0 and g.xship_cargo[k].count(TableExplorers.Cargo.SETTLER) == count - 1, "il Pioniere scende con un tocco sul cerchio")
	done["land"] = true
