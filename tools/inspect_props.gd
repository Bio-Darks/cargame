extends SceneTree
## Dev helper: reports bounds, triangle counts and material names of prop GLBs.

const PATHS := [
	"res://assets/models/props/street_lamp_02/street_lamp_02_1k.gltf",
	"res://assets/models/props/modular_street_seating/modular_street_seating_1k.gltf",
	"res://assets/models/props/metal_trash_can/metal_trash_can_1k.gltf",
	"res://assets/models/props/fire_hydrant/fire_hydrant_1k.gltf",
	"res://assets/models/props/planter_box_03/planter_box_03_1k.gltf",
	"res://assets/models/props/shrub_02/shrub_02_1k.gltf",
	"res://assets/models/actors/pedestrian.glb",
]


func _initialize() -> void:
	for path in PATHS:
		if not ResourceLoader.exists(path):
			print("MISSING ", path)
			continue
		var packed: PackedScene = load(path)
		var inst := packed.instantiate()
		if inst is Node3D:
			print("ROOT ", path.get_file(), " xf=", (inst as Node3D).transform)
		var total_tris := 0
		var bounds := AABB()
		var first := true
		var mats := {}
		_scan(inst, Transform3D.IDENTITY, bounds, mats)
		# Recompute properly while accumulating transforms.
		var data := {"tris": 0, "bounds": AABB(), "first": true, "mats": {}}
		_scan2(inst, Transform3D.IDENTITY, data)
		print("MODEL ", path.get_file(), " tris=", data["tris"], " aabb=", data["bounds"], " mats=", data["mats"].keys())
		inst.free()
	quit()


func _scan(_node: Node, _xf: Transform3D, _bounds: AABB, _mats: Dictionary) -> void:
	pass


func _scan2(node: Node, parent_xf: Transform3D, data: Dictionary) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			data["tris"] = int(data["tris"]) + mi.mesh.get_faces().size() / 3
			var box: AABB = xf * mi.get_aabb()
			if data["first"]:
				data["bounds"] = box
				data["first"] = false
			else:
				data["bounds"] = (data["bounds"] as AABB).merge(box)
			for s in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(s)
				if mat != null:
					data["mats"][mat.resource_name] = true
	for child in node.get_children():
		_scan2(child, xf, data)
