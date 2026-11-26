extends RefCounted
## Street furniture and park props from authored CC0 GLBs: benches, planters,
## park lamps, dumpsters and hydrants.

const AssetRegistry := preload("res://src/gfx/asset_registry.gd")
const MatLib := preload("res://src/gfx/material_library.gd")
const Layout := preload("res://src/world/city_layout.gd")

const SCALE_BENCH := 0.68
const SCALE_PLANTER := 1.0
const SCALE_DUMPSTER := 0.62
const SCALE_LAMP := 1.35
const SCALE_HYDRANT := 1.0


static func build(parent: Node3D, parks: Array, curbs: Array, rng: RandomNumberGenerator, is_mobile: bool) -> void:
	var scenes := {}
	for key in ["bench", "planter", "dumpster", "street_lamp", "hydrant"]:
		var path: String = AssetRegistry.PROP_SCENES.get(key, "")
		if path != "":
			scenes[key] = AssetRegistry.load_scene(path)

	# Park furniture.
	for center in parks:
		var pos: Vector3 = center
		if scenes.has("bench"):
			_place(parent, scenes["bench"], pos + Vector3(6.4, 0.02, 7.4), PI, SCALE_BENCH, 0.0)
			if not is_mobile:
				_place(parent, scenes["bench"], pos + Vector3(-6.4, 0.02, -7.4), 0.0, SCALE_BENCH, 0.0)
		if scenes.has("planter") and not is_mobile:
			_place(parent, scenes["planter"], pos + Vector3(8.6, 0.02, -2.0), 0.0, SCALE_PLANTER, 0.0)
			_place(parent, scenes["planter"], pos + Vector3(-8.6, 0.02, 2.0), PI, SCALE_PLANTER, 0.0)
		if scenes.has("dumpster") and not is_mobile:
			_place(parent, scenes["dumpster"], pos + Vector3(-14.0, 0.02, -14.0), rng.randf_range(0.0, TAU), SCALE_DUMPSTER, 0.0)
		if scenes.has("street_lamp"):
			_add_park_lamp(parent, scenes["street_lamp"], pos + Vector3(4.8, 0.02, -4.8), rng)
			if not is_mobile:
				_add_park_lamp(parent, scenes["street_lamp"], pos + Vector3(-4.8, 0.02, 4.8), rng)

	# A few sidewalk props around the starting park.
	if not curbs.is_empty():
		var start_center := Vector3(31.0, 0.24, 31.0)
		var sidewalk_props := [
			{"key": "planter", "pos": Vector3(8.7, 0.19, 51.0), "yaw": 0.0, "scale": SCALE_PLANTER},
			{"key": "planter", "pos": Vector3(8.7, 0.19, 9.0), "yaw": 0.0, "scale": SCALE_PLANTER},
			{"key": "bench", "pos": Vector3(8.7, 0.19, 27.0), "yaw": PI * 0.5, "scale": SCALE_BENCH},
			{"key": "hydrant", "pos": Vector3(8.6, 0.19, 44.0), "yaw": 0.0, "scale": SCALE_HYDRANT},
		]
		for p in sidewalk_props:
			if not scenes.has(p["key"]):
				continue
			if p["key"] == "hydrant" and is_mobile:
				continue
			if _near_curb(p["pos"], curbs, 3.2):
				continue
			_place(parent, scenes[p["key"]], p["pos"], p["yaw"], p["scale"], 0.0)

	# A couple more planters deeper in the city, away from the spawn.
	if not is_mobile and scenes.has("planter"):
		for i in 4:
			var p: Vector3 = curbs[rng.randi_range(0, curbs.size() - 1)]
			var center := Vector3(31.0 * signf(p.x), 0.19, 31.0 * signf(p.z))
			var c := p + (center - p).normalized() * 2.8
			if _near_curb(c, curbs, 3.0):
				continue
			_place(parent, scenes["planter"], c, rng.randf_range(0.0, TAU), SCALE_PLANTER, 0.0)


static func _add_park_lamp(parent: Node3D, scene: PackedScene, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var inst := _place(parent, scene, pos, rng.randf_range(0.0, TAU), SCALE_LAMP, 0.394)
	if inst == null:
		return
	# The Poly Haven lamp is a model; make its bulb glow and add a small light.
	_tint_bulb(inst)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.22, 0)
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 2.6
	light.omni_range = 13.0
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	inst.add_child(light)

	var pool_quad := QuadMesh.new()
	pool_quad.size = Vector2(10.0, 10.0)
	var pool := MeshInstance3D.new()
	pool.mesh = pool_quad
	pool.material_override = MatLib.light_pool_material()
	pool.rotation.x = -PI * 0.5
	pool.position = pos + Vector3(0, 0.025, 0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pool)


static func _place(parent: Node3D, scene: PackedScene, pos: Vector3, yaw: float, scale: float, lift: float) -> Node3D:
	var inst := scene.instantiate()
	parent.add_child(inst)
	inst.position = pos + Vector3(0, lift * scale, 0)
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * scale
	return inst


static func _near_curb(p: Vector3, curbs: Array, min_dist: float) -> bool:
	for c in curbs:
		if p.distance_to(c) < min_dist:
			return true
	return false


static func _tint_bulb(root: Node) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D and "bulb" in mat.resource_name:
					var copy := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					copy.emission_enabled = true
					copy.emission = Color(1.0, 0.72, 0.38)
					copy.emission_energy_multiplier = 2.6
					mi.set_surface_override_material(s, copy)
	for child in root.get_children():
		_tint_bulb(child)
