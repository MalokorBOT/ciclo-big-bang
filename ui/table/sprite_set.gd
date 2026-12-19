class_name SpriteSet
extends RefCounted
## Gli sprite renderizzati da Blender (scripts/blender/render_sprites.py): fogli di fotogrammi più manifest.json.
## Solo grafica: il fotogramma dipende dal tempo trascorso, mai dalla partita. Se il manifest o un foglio manca,
## `has()` dice falso e il tavolo disegna le immagini di prima.

const FOLDER: String = "res://assets/table/sprites/"

## Falso: si disegnano le immagini di prima (prove e telefoni deboli).
static var enabled: bool = true
static var _manifest: Dictionary = {}
static var _textures: Dictionary[String, Texture2D] = {}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var path: String = FOLDER + "manifest.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return
	var assets: Dictionary = (parsed as Dictionary).get("assets", {})
	for name: String in assets:
		var sheet: String = FOLDER + str(assets[name]["sheet"])
		if ResourceLoader.exists(sheet):
			_textures[name] = load(sheet) as Texture2D
	_manifest = assets


static func manifest() -> Dictionary:
	_load()
	return _manifest


static func has(name: String) -> bool:
	_load()
	return enabled and _textures.has(name)


static func entry(name: String) -> Dictionary:
	_load()
	return _manifest.get(name, {})


static func texture(name: String) -> Texture2D:
	_load()
	return _textures.get(name)


## Quanto dura un'Action, in secondi.
static func duration(name: String, action: String) -> float:
	var act: Dictionary = entry(name).get("actions", {}).get(action, {})
	if act.is_empty():
		return 0.0
	return float(act["count"]) / float(act["fps"])


## Il riquadro del foglio per l'Action dopo `elapsed` secondi: si ferma sull'ultimo fotogramma o ricomincia se è un ciclo.
static func region(name: String, action: String, elapsed: float) -> Rect2:
	var e: Dictionary = entry(name)
	var act: Dictionary = e.get("actions", {}).get(action, {})
	var count: int = int(act.get("count", 1))
	var index: int = int(floor(maxf(elapsed, 0.0) * float(act.get("fps", 24))))
	index = posmod(index, count) if bool(act.get("loop", false)) else mini(index, count - 1)
	index += int(act.get("start", 0))
	var w: float = float(e["frame"][0])
	var h: float = float(e["frame"][1])
	var columns: int = int(e["columns"])
	@warning_ignore("integer_division")
	return Rect2((index % columns) * w, (index / columns) * h, w, h)


## La misura dell'immagine sulla plancia, per un lato di esagono lungo `side` pixel.
static func size_on_board(name: String, side: float) -> Vector2:
	var e: Dictionary = entry(name)
	return Vector2(float(e["width"]), float(e["height"])) * side


## Il punto dell'immagine che va sull'aggancio (0..1 da sinistra e dall'alto).
static func pivot(name: String) -> Vector2:
	var p: Array = entry(name).get("pivot", [0.5, 0.5])
	return Vector2(float(p[0]), float(p[1]))


## Disegna l'asset con la sua base esattamente su `at`.
static func draw(canvas: CanvasItem, name: String, action: String, elapsed: float, at: Vector2, side: float,
		tint: Color = Color.WHITE) -> void:
	var size: Vector2 = size_on_board(name, side)
	canvas.draw_texture_rect_region(texture(name), Rect2(at - size * pivot(name), size), region(name, action, elapsed), tint)


## Il riquadro del fotogramma numero `index` dell'Action (0 = il primo).
static func frame_region(name: String, action: String, index: int) -> Rect2:
	var fps: float = float(entry(name).get("actions", {}).get(action, {}).get("fps", 24))
	return region(name, action, (float(index) + 0.5) / fps)


## Per l'HUD: l'asset centrato su `center`, grande quanto `box` pixel sul lato più lungo.
static func draw_fit(canvas: CanvasItem, name: String, rect_region: Rect2, center: Vector2, box: float,
		tint: Color = Color.WHITE) -> void:
	var fit: Vector2 = rect_region.size * (box / maxf(rect_region.size.x, rect_region.size.y))
	canvas.draw_texture_rect_region(texture(name), Rect2(center - fit * 0.5, fit), rect_region, tint)
