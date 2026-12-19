extends Node
## Gioca una partita al tavolo dal posto della persona (le scelte le fa un bot, i tocchi passano dallo schermo vero)
## e fa le catture. Avvio: godot --path . --resolution 390x844 res://tests/table_shot.tscn -- cartella [seme]

var _hud: Hud
var _table: TableView
var _out: String = "user://"
var _wait: int = 0
var _shots: Dictionary[String, bool] = {}
var _end: int = 0
var _frames: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(390, 844)
	Cosmos.persistent = false
	Cosmos.reset_everything()
	var world: Node = (load("res://world/solar_system.tscn") as PackedScene).instantiate()
	add_child(world)
	_hud = world.get_node("Hud") as Hud
	_table = _hud.get("_table") as TableView
	# Come premere "Nuova partita, da solo".
	_hud.call("_start_match")
	if args.size() > 3:
		TableView.match_expansion = int(args[3])
	if args.size() > 1:
		_table.start(int(args[1]))
	_table.bot_delay = 0.03
	if args.size() > 2:
		TableView.tile_style = int(args[2])


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 40:
		_shot("00_big_bang")
	if _frames < 46:
		return
	_table.set("_bang_time", -10.0)
	# Il montaggio della mappa: si aspetta che sia a metà, si cattura, poi si salta.
	var built: float = float(_table.get("_time")) - float(_table.get("_build_time"))
	if built < 1.5:
		return
	if built < 2.6:
		if _once("0b_montaggio"): return
		_table.set("_build_time", -10.0)
	var g: TableGame = _table.game
	var what: StringName = _table.need()
	if what == &"start_roll" and _once("0a_chi_comincia"): return
	if what == &"over":
		_end += 1
		if _end == 15:
			_shot("9_fine")
			print("Vince %s in %d turni, punti %s" % [g.names[g.winner], g.turn, [g.points(0), g.points(1), g.points(2), g.points(3)]])
		if _end > 25:
			get_tree().quit()
		return
	if what == &"wait":
		_wait = 0
		return
	_wait += 1
	if _wait < 6:
		return
	_wait = 0
	if String(what).begins_with("p_") and _once("k6_" + String(what).substr(2)): return
	match what:
		&"system":
			if _once("0_sistema"): return
		&"spot":
			if _once("1_fondazione"): return
		&"first_trail":
			if _once("2_primo_sentiero"): return
		&"roll":
			if _once("3_tira"): return
		&"answer":
			if _once("5b_proposta"): return
		&"raider":
			if _once("6_razziatore"): return
		&"discard":
			if _once("7_scarta"): return
		&"":
			if _once("4_turno"): return
			if g.turn > 12 and not _shots.has("5_scambia"):
				_table.set("_panel", &"trade")
				_table.set("_give", [0, 0, 0, 0, 0])
				if _once("5_scambia"): return
			_table.set("_panel", &"")
			if g.dev_total(0) > 0 and not _shots.has("8_carte"):
				_table.set("_panel", &"cards")
				if _once("8_carte"): return
			_table.set("_panel", &"")
			if g.expansion == 2:
				# Città e Cavalieri: i tre pannelli e una carta progresso che chiede un bersaglio.
				if g.turn > 16 and not _shots.has("k1_sviluppi"):
					_table.set("_panel", &"improve")
					if _once("k1_sviluppi"): return
				if not g.progress[0].is_empty() and not _shots.has("k2_carte"):
					_table.set("_panel", &"progress")
					if _once("k2_carte"): return
				if not TableKnights.knights_of(g, 0).is_empty() and not _shots.has("k3_truppe"):
					_table.set("_panel", &"troops")
					if _once("k3_truppe"): return
				_table.set("_panel", &"")
				if not TableKnights.knight_spots(g, 0).is_empty() and not _shots.has("k4_sentinella"):
					_table.set("_mode", &"knight")
					if _once("k4_sentinella"): return
				_table.set("_mode", &"")
				if g.attacks > 0 and _once("k5_dopo_attacco"): return
			if g.expansion == TableExplorers.ID:
				# Pirati ed Esploratori: i due pannelli, una Navetta scelta, una con il carico.
				if g.turn > 8 and not _shots.has("x1_missioni"):
					_table.set("_panel", &"missions")
					if _once("x1_missioni"): return
				if g.credits[0] >= 2 and not _shots.has("x2_crediti"):
					_table.set("_panel", &"credits")
					if _once("x2_crediti"): return
				_table.set("_panel", &"")
				for k: int in TableExplorers.ships_of(g, 0):
					var acts: Dictionary = TableExplorers.ship_actions(g, 0, k)
					var reach: PackedInt32Array = acts["reach"]
					var cargo: PackedInt32Array = acts["cargo"]
					if not reach.is_empty() and not _shots.has("x3_navetta"):
						_table.set("_ship_sel", k)
						if _once("x3_navetta"): return
					if not cargo.is_empty() and not _shots.has("x4_carico"):
						_table.set("_ship_sel", k)
						if _once("x4_carico"): return
				_table.set("_ship_sel", -1)
				if g.reveal_serial >= 6 and _once("x5_scoperte"): return
				if TableExplorers.spaceport_spots(g, 0).size() > 0 and not _shots.has("x6_spazioporto"):
					_table.set("_mode", &"port")
					if _once("x6_spazioporto"): return
					_table.set("_mode", &"")
			if g.public_points(0) >= 5 and _once("4b_meta_partita"): return
	var cmd: Dictionary = TableBot.next_command(g, 0)
	var why: String = _table.send(cmd)
	if why != "":
		print("Rifiutato: %s (%s)" % [why, cmd])
		_table.send({"p": 0, "verb": "end"})


## Fa la cattura una volta sola; restituisce vero se l'ha appena chiesta (la mossa aspetta un fotogramma).
func _once(shot_name: String) -> bool:
	if _shots.has(shot_name):
		return false
	_shots[shot_name] = true
	_shot(shot_name)
	return true


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))
