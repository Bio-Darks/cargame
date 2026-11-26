extends RefCounted
## Spawns authored vehicle models and applies per-vehicle variations.
## The gameplay code only knows the dictionary returned here, so an artist can
## replace the GLB without touching driving, traffic or fare logic.

const AssetRegistry := preload("res://src/gfx/asset_registry.gd")
const MatLib := preload("res://src/gfx/material_library.gd")

const MODEL_YAW := PI  # Blender front is +Z after glTF import; game forward is -Z.


static func spawn(parent: Node3D, paint_color: Color, hide_sign: bool, lights_on: bool, cast_shadows := false) -> Dictionary:
	var packed := AssetRegistry.load_scene(AssetRegistry.TAXI_GLB)
	if packed == null:
		return {}
	var model: Node3D = packed.instantiate()
	model.name = "VehicleModel"
	model.rotation.y = MODEL_YAW
	parent.add_child(model)

	if hide_sign:
		hide_nodes(model, ["SignBase", "SignGlow"])
	_paint(model, paint_color)
	if not lights_on:
		_darken_lamps(model)
	if not cast_shadows:
		for mesh in _meshes(model):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Contact shadow keeps every car grounded now that the moon casts no shadows.
	var blob_quad := QuadMesh.new()
	blob_quad.size = Vector2(4.9, 2.3)
	var blob := MeshInstance3D.new()
	blob.name = "ContactShadow"
	blob.mesh = blob_quad
	blob.material_override = MatLib.blob_shadow_material()
	blob.rotation.x = -PI * 0.5
	blob.position.y = 0.03
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(blob)

	var result := {
		"model": model,
		"wheels": [
			model.find_child("Wheel_FL", true, false),
			model.find_child("Wheel_FR", true, false),
			model.find_child("Wheel_RL", true, false),
			model.find_child("Wheel_RR", true, false),
		],
		"front_pivots": [
			model.find_child("Wheel_FL_Pivot", true, false),
			model.find_child("Wheel_FR_Pivot", true, false),
		],
		"taillight": _find_lamp_material(model, "Taillight"),
	}
	return result


static func hide_nodes(root: Node, prefixes: Array) -> void:
	if root is Node3D:
		for prefix in prefixes:
			if str(root.name).begins_with(prefix):
				root.visible = false
	for child in root.get_children():
		hide_nodes(child, prefixes)


static func _paint(model: Node, color: Color) -> void:
	for mesh in _meshes(model):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(surface)
			if not (mat is StandardMaterial3D):
				continue
			if not _is_paint(mat):
				continue
			var painted := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			painted.albedo_color = color
			painted.metallic = 0.4
			painted.roughness = 0.24
			painted.clearcoat_enabled = true
			painted.clearcoat = 1.0
			painted.clearcoat_roughness = 0.06
			mesh.set_surface_override_material(surface, painted)


static func _is_paint(mat: Material) -> bool:
	if "Paint" in mat.resource_name or "TaxiPaint" in mat.resource_name:
		return true
	if mat is StandardMaterial3D:
		var c := (mat as StandardMaterial3D).albedo_color
		if c.r > 0.35 and c.g > 0.12 and c.b < 0.12:
			return true
	return false


static func _darken_lamps(model: Node) -> void:
	for mesh in _meshes(model):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(surface)
			if not (mat is StandardMaterial3D):
				continue
			var std := mat as StandardMaterial3D
			if "Headlight" in std.resource_name or "Taillight" in std.resource_name:
				var dark := std.duplicate() as StandardMaterial3D
				dark.emission_enabled = false
				dark.albedo_color = Color(0.06, 0.06, 0.065)
				mesh.set_surface_override_material(surface, dark)


static func _find_lamp_material(model: Node, needle: String) -> StandardMaterial3D:
	for mesh in _meshes(model):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(surface)
			if mat is StandardMaterial3D and needle in mat.resource_name:
				var copy := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				mesh.set_surface_override_material(surface, copy)
				return copy
	return null


static func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	_collect_meshes(root, out)
	return out


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)
