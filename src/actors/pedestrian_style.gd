extends RefCounted
## Per-instance clothing and umbrella colours for the authored pedestrian GLB.
## Shared by fare passengers and ambient sidewalk pedestrians so both read as
## the same population.

const COATS := [
	Color(0.55, 0.12, 0.16),
	Color(0.13, 0.28, 0.45),
	Color(0.55, 0.38, 0.10),
	Color(0.15, 0.36, 0.22),
	Color(0.32, 0.18, 0.42),
	Color(0.62, 0.60, 0.56),
	Color(0.20, 0.20, 0.22),
	Color(0.42, 0.16, 0.30),
]

const UMBRELLAS := [
	Color(0.045, 0.05, 0.065),
	Color(0.35, 0.06, 0.08),
	Color(0.06, 0.12, 0.22),
	Color(0.30, 0.25, 0.10),
	Color(0.18, 0.05, 0.28),
]

const SCARVES := [
	Color(0.28, 0.06, 0.05),
	Color(0.06, 0.16, 0.22),
	Color(0.32, 0.22, 0.08),
	Color(0.12, 0.12, 0.14),
]


static func random_look() -> Dictionary:
	return {
		"coat": COATS[randi() % COATS.size()],
		"umbrella": UMBRELLAS[randi() % UMBRELLAS.size()],
		"scarf": SCARVES[randi() % SCARVES.size()],
	}


static func apply(model: Node, look: Dictionary) -> void:
	var coat: Color = look.get("coat", COATS[0])
	var umbrella: Color = look.get("umbrella", UMBRELLAS[0])
	var scarf: Color = look.get("scarf", SCARVES[0])
	for mesh in meshes(model):
		if mesh.mesh == null:
			continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in mesh.mesh.get_surface_count():
			var mat: Material = mesh.get_active_material(surface)
			if not (mat is StandardMaterial3D):
				continue
			var mat_name: String = mat.resource_name
			if "Coat" in mat_name:
				mesh.set_surface_override_material(surface, _tint(mat, coat))
			elif "Umbrella" in mat_name:
				mesh.set_surface_override_material(surface, _tint(mat, umbrella))
			elif "Scarf" in mat_name:
				mesh.set_surface_override_material(surface, _tint(mat, scarf))


static func _tint(mat: Material, color: Color) -> StandardMaterial3D:
	var copy := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	copy.albedo_color = color
	return copy


static func meshes(root: Node) -> Array:
	var out := []
	if root is MeshInstance3D:
		out.append(root)
	for child in root.get_children():
		out.append_array(meshes(child))
	return out
