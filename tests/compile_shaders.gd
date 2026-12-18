extends SceneTree
## Compila ogni .gdshader del progetto. Avvio:
## godot --headless --path . --script res://tests/compile_shaders.gd
## Poi cercare "SHADER ERROR" nel log: nessuna riga = tutto compila.

func _initialize() -> void:
	var paths: PackedStringArray = _find("res://", "gdshader")
	for path: String in paths:
		print("compiling ", path)
		var shader := load(path) as Shader
		shader.get_shader_uniform_list()
	print("Compiled %d shaders" % paths.size())
	quit(0)


func _find(dir: String, ext: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == ext:
			found.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub != "build":
			found.append_array(_find(dir.path_join(sub), ext))
	return found
