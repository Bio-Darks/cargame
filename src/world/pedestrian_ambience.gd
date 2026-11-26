extends Node3D
## Ambient pedestrians walking the sidewalks. They give the city life without
## adding simulation cost: simple ping-pong paths, no collision bodies.

const AssetRegistry := preload("res://src/gfx/asset_registry.gd")
const PedestrianStyle := preload("res://src/actors/pedestrian_style.gd")
const MatLib := preload("res://src/gfx/material_library.gd")
const Layout := preload("res://src/world/city_layout.gd")

const WALK_OFFSET := 9.4
const WALK_Y := 0.18

var _walkers: Array[Dictionary] = []
var _time := 0.0


func _ready() -> void:
	var scene := AssetRegistry.load_scene(AssetRegistry.PEDESTRIAN_GLB)
	if scene == null:
		return
	var quality := get_node_or_null("/root/Quality")
	var is_mobile: bool = quality != null and quality.is_mobile
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var count := 7 if is_mobile else 18

	var paths := _paths(rng, count)
	for i in paths.size():
		var path: Dictionary = paths[i]
		var root := Node3D.new()
		root.name = "Walker%d" % i
		add_child(root)

		var model := scene.instantiate()
		root.add_child(model)
		PedestrianStyle.apply(model, PedestrianStyle.random_look())

		var blob_mesh := QuadMesh.new()
		blob_mesh.size = Vector2(1.4, 1.4)
		var blob := MeshInstance3D.new()
		blob.mesh = blob_mesh
		blob.material_override = MatLib.blob_shadow_material()
		blob.rotation.x = -PI * 0.5
		blob.position.y = 0.02
		blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(blob)

		var a: Vector3 = path["a"]
		var b: Vector3 = path["b"]
		_walkers.append({
			"node": root,
			"model": model,
			"a": a,
			"b": b,
			"length": a.distance_to(b),
			"t": rng.randf(),
			"dir": 1.0 if rng.randf() < 0.5 else -1.0,
			"speed": rng.randf_range(0.75, 1.15),
			"phase": rng.randf() * TAU,
			"bob": rng.randf_range(0.018, 0.034),
		})
		_place(_walkers[i])


func _process(delta: float) -> void:
	_time += delta
	for w in _walkers:
		var length: float = w["length"]
		if length < 0.5:
			continue
		var t: float = float(w["t"]) + float(w["dir"]) * float(w["speed"]) * delta / length
		if t > 1.0:
			t = 1.0
			w["dir"] = -1.0
		elif t < 0.0:
			t = 0.0
			w["dir"] = 1.0
		w["t"] = t
		_place(w)


func _place(w: Dictionary) -> void:
	var node: Node3D = w["node"]
	var a: Vector3 = w["a"]
	var b: Vector3 = w["b"]
	node.position = a.lerp(b, float(w["t"]))
	var dir_vec := b - a
	var sign_dir: float = w["dir"]
	node.rotation.y = atan2(dir_vec.x * sign_dir, dir_vec.z * sign_dir)
	var model: Node3D = w["model"]
	model.position.y = absf(sin(_time * 3.4 * float(w["speed"]) + float(w["phase"]))) * float(w["bob"])
	model.rotation.z = sin(_time * 3.4 * float(w["speed"]) + float(w["phase"])) * 0.012


func _paths(rng: RandomNumberGenerator, count: int) -> Array:
	var paths: Array = []
	# Guaranteed pedestrians close to the opening taxi position.
	paths.append({"a": Vector3(WALK_OFFSET, WALK_Y, 12.0), "b": Vector3(WALK_OFFSET, WALK_Y, 51.0)})
	paths.append({"a": Vector3(-WALK_OFFSET, WALK_Y, 13.0), "b": Vector3(-WALK_OFFSET, WALK_Y, 50.0)})
	paths.append({"a": Vector3(8.5, WALK_Y, 53.2), "b": Vector3(53.0, WALK_Y, 53.2)})

	var guard := 0
	while paths.size() < count and guard < count * 8:
		guard += 1
		var axis := rng.randi() % 2
		var line: float = Layout.ROAD_LINES[rng.randi() % Layout.ROAD_LINES.size()]
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var segment := rng.randi() % (Layout.ROAD_LINES.size() - 1)
		var t0: float = Layout.ROAD_LINES[segment] + 12.0
		var t1: float = Layout.ROAD_LINES[segment + 1] - 12.0
		if t1 - t0 < 10.0:
			continue
		var start := rng.randf_range(t0, (t0 + t1) * 0.5)
		var end := rng.randf_range((t0 + t1) * 0.5, t1)
		var offset: float = line + side * WALK_OFFSET
		if axis == 0:
			paths.append({"a": Vector3(offset, WALK_Y, start), "b": Vector3(offset, WALK_Y, end)})
		else:
			paths.append({"a": Vector3(start, WALK_Y, offset), "b": Vector3(end, WALK_Y, offset)})
	return paths
