extends SceneTree
## Catture dell'animazione del Big Bang. Avvio (con finestra): godot --path . --script res://tests/big_bang_shot.gd -- cartella

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else "user://"
	await process_frame
	var birth := BigBangSim.new(SimRandom.make(7, "galassia/0"), 14)
	var rng: RandomNumberGenerator = SimRandom.make(7, "tipi")
	var kinds := PackedInt32Array()
	for s: int in 14:
		kinds.append(birth.star_kind(s, rng))
	var view := BigBangView.new()
	root.add_child(view)
	view.play(birth, kinds)
	for moment: float in [0.06, 0.3, 0.55, 0.72, 0.86]:
		view.set("_time", BigBangView.DURATION * moment)
		view.queue_redraw()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/bigbang_%02d.png" % [folder, roundi(moment * 100.0)])
	quit(0)
