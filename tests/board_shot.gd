extends Node
## Gioca una partita intera dalla plancia, come una persona che tocca i pulsanti, e fa le catture.
## Avvio (con finestra): godot --path . --resolution 390x844 res://tests/board_shot.tscn -- cartella_di_uscita

var _world: Node
var _hud: Hud
var _board: BoardView
var _out: String = "user://"
var _wait: int = 0
var _shots: Dictionary[String, bool] = {}
var _cycle_done: bool = false
var _was_running: bool = false
var _cards: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(390, 844)
	Cosmos.persistent = false
	Cosmos.reset_everything()
	_world = (load("res://world/solar_system.tscn") as PackedScene).instantiate()
	add_child(_world)
	_hud = _world.get_node("Hud") as Hud
	_board = _hud.get("_board") as BoardView
	Cosmos.cycle_finished.connect(func(_s: Dictionary, _b: Dictionary, _a: Dictionary) -> void: _cycle_done = true)
	# Come premere "Gioca".
	_hud.ask_start = true
	Cosmos.tutorial = args.size() > 1 and args[1] == "tutorial"
	Cosmos.take_seat()
	_hud.close_intro()
	_hud.begin_start_choice()


func _process(_delta: float) -> void:
	(_hud.get("_big_bang") as BigBangView).skip()
	if _cycle_done:
		_wait += 1
		if _wait == 20:
			_shot("8_fine")
		if _wait > 30:
			get_tree().quit()
		return
	var m: MatchSim = Cosmos.card_match
	if _hud.get("_peek"):
		_wait += 1
		if _wait == 60:
			_once("9_sistema")
			(_hud.get("_back_button") as Button).pressed.emit()
			_wait = 0
		return
	if m == null or m.epoch < 0 or not _board.visible:
		return
	_wait += 1
	if _board.picking_start:
		if _wait == 30:
			_once("1_scelta_casella")
			_board.confirm_start()
			_wait = 0
		return
	if Cosmos.epoch_running != _was_running:
		_was_running = Cosmos.epoch_running
		_wait = 0
		if not _was_running:
			print("Turno %d: risorse %s, firma %.1f, IA %s, vita %d" % [m.epoch + 1, m.seats[0].resources, m.seats[0].signature,
				MatchSim.ALERT_NAMES[m.alert], roundi(m.score_of(0))])
	if Cosmos.epoch_running:
		if _wait == 40:
			_once("4_il_tempo_scorre")
		return
	var seat: MatchSeat = m.seats[0]
	if not seat.loot.is_empty():
		if _wait == 15:
			(_board.get("_loot_views") as Array)[0].pressed.emit()
		if _wait == 30:
			_once("6_premio")
			_board.take_loot(0)
			_wait = 0
		return
	if m.ended:
		return
	if _board.coach_modal():
		if _wait == 25:
			_shot("0_guida_%d" % _cards)
			_cards += 1
			_board.coach_next()
			_wait = 0
		return
	var pick: StringName = _board.suggested_move()
	if not seat.specials.is_empty() and m.move_refusal(0, seat.specials[0]) == "" and not MatchSim.MOVES.has(seat.specials[0]):
		pick = seat.specials[0]
	if _wait == 5 and m.epoch == 2 and not _shots.has("9_sistema"):
		_board.peek_requested.emit()
		_wait = 0
		return
	if _wait == 20:
		_once("2_turno")
		_board.tap_move(pick)
	if _wait == 35:
		if pick == &"rotta":
			_once("5_espandi")
			var routes: PackedInt32Array = m.route_targets(0)
			print("Turno %d: Espandi verso %s" % [m.epoch + 1, Cosmos.galaxy.systems[routes[routes.size() - 1]].display_name])
			_board.tap_tile(routes[routes.size() - 1])
		else:
			_once("3_conferma")
			if m.epoch == 5:
				_once("7_turno_avanzato")
			print("Turno %d: %s" % [m.epoch + 1, pick])
			_board.tap_move(pick)
		_wait = 0


func _once(shot_name: String) -> void:
	if not _shots.has(shot_name):
		_shots[shot_name] = true
		_shot(shot_name)


func _shot(shot_name: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(_out.path_join(shot_name + ".png"))
