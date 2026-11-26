extends SceneTree
## Dev helper: prints the imported GLB hierarchy and bounding box.

func _initialize() -> void:
	var path := "res://assets/models/vehicles/taxi/taxi.glb"
	if not ResourceLoader.exists(path):
		print("MISSING ", path)
		quit()
		return
	var packed: PackedScene = load(path)
	print("PACKED ", packed)
	var root := packed.instantiate()
	_dump(root, 0)
	root.free()
	quit()


func _dump(node: Node, depth: int) -> void:
	var pad := "  ".repeat(depth)
	var extra := ""
	if node is Node3D:
		var n := node as Node3D
		extra = " pos=%s" % str(n.position)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		extra += " tris=%d" % (mi.mesh.get_faces().size() / 3 if mi.mesh else 0)
	print(pad, node.name, " [", node.get_class(), "]", extra)
	for child in node.get_children():
		_dump(child, depth + 1)
