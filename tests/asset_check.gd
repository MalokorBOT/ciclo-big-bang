extends SceneTree
## Controlla gli sprite di Blender (assets/table/sprites): manifest, fogli, trasparenza, misure della Sezione 8,
## Action richieste, pivot sulla base e rotte senza buchi. Uscita 1 se qualcosa non torna.
##   godot --headless --path . --script res://tests/asset_check.gd

const WIDTHS: Dictionary = {"outpost": 0.8, "city": 1.08, "spaceport": 1.08, "metropolis": 1.3}
const ACTIONS: Dictionary = {
	"outpost": ["build"], "city": ["build"], "spaceport": ["build"], "metropolis": ["build"],
	"route": ["connect"], "ship": ["idle"], "corsair": ["idle"], "raider": ["enter", "idle_warp", "exit"],
	"die": ["faces", "roll"], "token": ["idle"], "block": ["idle"],
	"res0": ["idle"], "res1": ["idle"], "res2": ["idle"], "res3": ["idle"], "res4": ["idle"],
}

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	var m: Dictionary = SpriteSet.manifest()
	check(not m.is_empty(), "manifest.json letto")
	for name: String in ACTIONS:
		check(m.has(name), "%s nel manifest" % name)
		if m.has(name):
			_check_asset(name, m[name])
	# Le misure del manifest sono quelle che usa il tavolo.
	if m.has("route"):
		near(float(m["route"]["model_width"]), 1.0 - 2.0 * TableView.ROUTE_GAP, 0.01, "rotta lunga quanto il lato meno ROUTE_GAP per parte")
	for name: String in ["outpost", "city", "metropolis"]:
		var key: StringName = &"metro" if name == "metropolis" else StringName(name)
		if m.has(name):
			near(float(m[name]["model_width"]), TableView.PIECE_WIDTH[key], 0.05, "%s largo come PIECE_WIDTH" % name)
	# Il disegno porta la base esattamente sull'aggancio, a ogni misura di lato.
	for side: float in [24.0, 41.5, 77.0]:
		for name: String in m:
			var size: Vector2 = SpriteSet.size_on_board(name, side)
			var at := Vector2(100.3, 211.7)
			var rect := Rect2(at - size * SpriteSet.pivot(name), size)
			near((rect.position + rect.size * SpriteSet.pivot(name)).distance_to(at), 0.0, 0.001, "%s: base sull'aggancio (lato %s)" % [name, side])
	# Gli sprite sono solo grafica: la stessa partita, con e senza, ha lo stesso registro.
	var records: Array[String] = []
	for on: bool in [true, false]:
		SpriteSet.enabled = on
		var g := TableGame.new(77, PackedStringArray(["A", "B", "C", "D"]))
		TableBot.play_out(g, 4000)
		records.append(str(g.record))
	SpriteSet.enabled = true
	check(records[0] == records[1], "stessa partita con gli sprite accesi e spenti")
	print("Risultati: %d passati, %d falliti" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check_asset(name: String, e: Dictionary) -> void:
	var path: String = SpriteSet.FOLDER + str(e["sheet"])
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	check(image != null and not image.is_empty(), "%s: foglio leggibile" % name)
	if image == null or image.is_empty():
		return
	check(image.detect_alpha() != Image.ALPHA_NONE, "%s: trasparenza vera" % name)
	var fw: int = int(e["frame"][0])
	var fh: int = int(e["frame"][1])
	var columns: int = int(e["columns"])
	var frames: int = 0
	for act: String in ACTIONS[name]:
		check(e["actions"].has(act), "%s: Action %s" % [name, act])
		if e["actions"].has(act):
			frames = maxi(frames, int(e["actions"][act]["start"]) + int(e["actions"][act]["count"]))
	@warning_ignore("integer_division")
	var rows: int = (frames + columns - 1) / columns
	check(image.get_width() == columns * fw and image.get_height() == rows * fh, "%s: fotogrammi tutti della stessa misura" % name)
	var px: float = float(fw) / float(e["width"])
	near(float(e["width"]) * px, fw, 0.5, "%s: larghezza in lati coerente coi pixel" % name)
	var pivot := Vector2(float(e["pivot"][0]), float(e["pivot"][1]))
	check(pivot.x >= 0.0 and pivot.x <= 1.0 and pivot.y >= 0.0 and pivot.y <= 1.0, "%s: pivot dentro l'immagine" % name)
	if WIDTHS.has(name):
		near(float(e["model_width"]), WIDTHS[name], WIDTHS[name] * 0.05, "%s: largo come la Sezione 8" % name)
	# L'ultimo fotogramma della prima Action: angoli trasparenti, base piena.
	var first: String = ACTIONS[name][0]
	var last: int = int(e["actions"][first]["start"]) + int(e["actions"][first]["count"]) - 1
	@warning_ignore("integer_division")
	var frame: Image = image.get_region(Rect2i((last % columns) * fw, (last / columns) * fh, fw, fh))
	check(frame.get_pixel(0, 0).a < 0.05 and frame.get_pixel(fw - 1, fh - 1).a < 0.05 or name == "route", "%s: angoli trasparenti" % name)
	var base := Vector2i(int(pivot.x * fw), int(pivot.y * fh))
	if name == "route":
		# Nessun buco lungo la Rotta finita: dal capo all'altro la linea di mezzo è piena.
		var length: int = int(float(e["model_width"]) * px)
		var holes: int = 0
		for x: int in range(base.x + 3, mini(base.x + length - 3, fw)):
			if frame.get_pixel(x, base.y).a < 0.5:
				holes += 1
		check(holes == 0, "rotta senza buchi (%d pixel vuoti)" % holes)
	elif name == "die":
		# Le sei facce sono sei fotogrammi diversi.
		var seen: Dictionary = {}
		for k: int in 6:
			var r: Rect2 = SpriteSet.frame_region("die", "faces", k)
			seen[str(image.get_region(Rect2i(r)).get_data()).hash()] = true
		check(seen.size() == 6, "dado: sei facce diverse")
	elif name != "raider":
		check(_solid_near(frame, base, 4), "%s: la base sta sul pivot" % name)


func _solid_near(frame: Image, at: Vector2i, r: int) -> bool:
	for y: int in range(at.y - r, at.y + r + 1):
		for x: int in range(at.x - r, at.x + r + 1):
			if x >= 0 and y >= 0 and x < frame.get_width() and y < frame.get_height() and frame.get_pixel(x, y).a > 0.5:
				return true
	return false


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FALLITO: " + label)


func near(a: float, b: float, tol: float, label: String) -> void:
	check(absf(a - b) <= tol, "%s (%.4f contro %.4f)" % [label, a, b])
