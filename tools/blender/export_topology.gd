extends SceneTree
## Scrive vertici e facce dell'icosaedro delle placche in JSON, per lo script di Blender.
## Avvio: godot --headless --path . --script res://tools/blender/export_topology.gd

func _initialize() -> void:
	var verts: Array = []
	for v: Vector3 in PlateTopology.vertices():
		verts.append([v.x, v.y, v.z])
	var faces: Array = []
	for f: Vector3i in PlateTopology.FACES:
		faces.append([f.x, f.y, f.z])
	var file: FileAccess = FileAccess.open("res://tools/blender/plate_topology.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"vertices": verts, "faces": faces}))
	file.close()
	print("ok %d %d" % [verts.size(), faces.size()])
	quit(0)
