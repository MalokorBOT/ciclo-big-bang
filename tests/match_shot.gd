extends Node
## Gioca una partita a carte attraverso l'interfaccia vera e fa le catture: mano, carta scelta, Epoca che si svolge,
## bottino di fine Atto, fine partita. Stampa quanto dura ogni Epoca a schermo.
## Avvio (con finestra): godot --path . --resolution 390x844 res://tests/match_shot.tscn -- cartella_di_uscita

var _frame: int = 0
var _world: Node
var _hud: Hud
var _bar: MatchBar
var _out: String = "user://"
var _wait: int = 0
var _shots: Dictionary[String, bool] = {}
var _epoch_started_ms: int = 0
var _was_running: bool = false
var _cycle_done: bool = false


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
	_bar = _hud.get("_match_bar") as MatchBar
	Cosmos.cycle_finished.connect(func(_s: Dictionary, _b: Dictionary, _a: Dictionary) -> void: _cycle_done = true)
	# Come premere "Gioca".
	_hud.ask_start = true
	Cosmos.take_seat()
	_hud.close_intro()
	_hud.begin_start_choice()


func _process(_delta: float) -> void:
	_frame += 1
	(_hud.get("_big_bang") as BigBangView).skip()
	var map: GalaxyMap = _hud.get("_map") as GalaxyMap
	if map.choosing_start and _frame > 40:
		_once("0_scelta_sistema")
		_hud.call("_on_start_chosen", Cosmos.view_index)
		return
	if _cycle_done:
		_wait += 1
		if _wait == 20:
			_shot("6_fine")
		if _wait > 30:
			get_tree().quit()
		return
	var m: MatchSim = Cosmos.card_match
	if m == null or m.epoch < 0 or _bar.locked or Cosmos.catching_up:
		return
	if Cosmos.epoch_running != _was_running:
		_was_running = Cosmos.epoch_running
		_wait = 0
		if _was_running:
			_epoch_started_ms = Time.get_ticks_msec()
		else:
			print("Epoca %d svolta in %.1f s; ora evento %s, risorse %s firma %.1f IA %s" % [m.epoch, (Time.get_ticks_msec() - _epoch_started_ms) / 1000.0,
				m.event, m.seats[0].resources, m.seats[0].signature, MatchSim.ALERT_NAMES[m.alert]])
	if Cosmos.epoch_running:
		_wait += 1
		if _wait == 45:
			_once("3_epoca_si_svolge")
		return
	_wait += 1
	var seat: MatchSeat = m.seats[0]
	if not seat.loot.is_empty():
		if _wait == 10:
			_bar.set("_selected", 0)
			_bar.call("_refresh_selection")
		if _wait == 20:
			_once("4_bottino")
			Cosmos.take_loot(0)
			_wait = 0
		return
	# Sceglie la prima carta che si può giocare, come farebbe una persona con un tocco.
	var pick: int = -1
	for index: int in seat.hand.size():
		if m.refusal(0, index) == "":
			pick = index
			break
	# Se si può mandare una nave la manda: è la mossa che mostra la plancia.
	for index: int in seat.hand.size():
		if (seat.hand[index] == &"rotta" or seat.hand[index] == &"cicatrice_fuga") and m.refusal(0, index) == "":
			pick = index
	if _wait == 10:
		_once("1_mano")
		if m.act() == MatchSim.Act.CIVILIZATION:
			_once("5_atto_III")
		_bar.set("_selected", maxi(pick, 0))
		_bar.call("_refresh_selection")
		if _bar.is_picking_route():
			_bar.route_pick_requested.emit()
	if _wait == 14 and _bar.is_picking_route():
		# Tocca l'ultima delle caselle raggiungibili, non la più vicina: si deve vedere la scelta.
		var routes: PackedInt32Array = m.route_targets(0)
		map.selected = routes[routes.size() - 1]
	if _wait == 20:
		if _bar.is_picking_route():
			_once("7_rotta_scelta")
			print("Rotta verso %s (possibili: %s)" % [Cosmos.galaxy.systems[map.selected].display_name, m.route_targets(0)])
			Cosmos.play_card(pick, map.selected)
			_hud.set_map_open(false)
			_wait = 0
			return
		_once("2_carta_scelta")
		print("Epoca %d: mano %s, gioca %s" % [m.epoch + 1, seat.hand, seat.hand[pick] if pick >= 0 else "passa"])
		if pick >= 0:
			Cosmos.play_card(pick)
		else:
			Cosmos.pass_epoch()
		_wait = 0


func _once(shot_name: String) -> void:
	if not _shots.has(shot_name):
		_shots[shot_name] = true
		_shot(shot_name)


func _shot(shot_name: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(_out.path_join(shot_name + ".png"))
	print("salvata ", shot_name)
