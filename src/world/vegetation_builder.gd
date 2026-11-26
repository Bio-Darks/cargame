extends RefCounted
## Foliage built from scanned leaf textures on alpha-tested cards plus modelled
## trunks. Far cheaper than high-poly trees and far better than spheres.

const MatLib := preload("res://src/gfx/material_library.gd")
const AssetRegistry := preload("res://src/gfx/asset_registry.gd")
const Layout := preload("res://src/world/city_layout.gd")


static func build(parent: Node3D, park_centers: Array, rng: RandomNumberGenerator, is_mobile: bool) -> void:
	var leaf_cards: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var bush_cards: Array[Transform3D] = []

	var park_tree_count := 6 if is_mobile else 8
	var park_bush_count := 7 if is_mobile else 12

	for center in park_centers:
		var park_center: Vector3 = center
		for i in park_tree_count:
			var attempt := 0
			while attempt < 24:
				attempt += 1
				var x := rng.randf_range(-17.0, 17.0)
				var z := rng.randf_range(-17.0, 17.0)
				if absf(x) < 2.8 or absf(z) < 2.8:
					continue  # keep the cross paths clear
				var pos: Vector3 = park_center + Vector3(x, 0.0, z)
				_add_tree(leaf_cards, trunks, pos, rng.randf_range(4.5, 7.5), rng)
				break
		for i in park_bush_count:
			var x := rng.randf_range(-19.0, 19.0)
			var z := rng.randf_range(-19.0, 19.0)
			if absf(x) < 2.2 or absf(z) < 2.2:
				continue
			_add_bush(bush_cards, park_center + Vector3(x, 0.0, z), rng, rng.randf_range(0.8, 1.5))

	# Street trees on both sides of the main grid.
	for line in Layout.ROAD_LINES:
		for axis in 2:
			for t in [-172.0, -110.0, -48.0, 14.0, 76.0, 138.0, 178.0]:
				if Layout.is_near_intersection(t, 18.0):
					continue
				for side in [-1.0, 1.0]:
					if rng.randf() > 0.42:
						continue
					var offset: float = side * 10.3
					var pos := Vector3(line + offset, 0.18, t) if axis == 0 else Vector3(t, 0.18, line + offset)
					_add_tree(leaf_cards, trunks, pos, rng.randf_range(3.8, 5.6), rng, 0.72)

	_create_cards(parent, "TreeLeaves", AssetRegistry.TEX_TREE_LEAVES, leaf_cards)
	_create_trunks(parent, trunks)
	_create_cards(parent, "Bushes", AssetRegistry.TEX_SHRUB, bush_cards, Color(0.8, 1.0, 0.8))


static func _add_tree(cards: Array[Transform3D], trunks: Array[Transform3D], base: Vector3, height: float, rng: RandomNumberGenerator, size_scale := 1.0) -> void:
	var trunk_h := height * 0.62
	var trunk_scale := Vector3(rng.randf_range(0.85, 1.15), trunk_h, rng.randf_range(0.85, 1.15))
	trunks.append(Transform3D(Basis().scaled(trunk_scale), base + Vector3(0, trunk_h * 0.5, 0)))

	var canopy := base + Vector3(0, trunk_h * 0.98, 0)
	var card_count := 12
	for j in card_count:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(0.3, 2.3)
		var offset := Vector3(cos(angle) * radius, rng.randf_range(-0.7, 1.6), sin(angle) * radius)
		var card_size := rng.randf_range(2.1, 3.2) * size_scale
		var yaw := rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(card_size, card_size, 1.0))
		cards.append(Transform3D(basis, canopy + offset))

	for j in 2:
		var card_size := rng.randf_range(1.5, 2.2) * size_scale
		var yaw := rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(card_size, card_size, 1.0))
		cards.append(Transform3D(basis, canopy + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(1.2, 2.1), rng.randf_range(-0.8, 0.8))))


static func _add_bush(cards: Array[Transform3D], base: Vector3, rng: RandomNumberGenerator, height: float) -> void:
	for j in 3:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(0.1, 0.55)
		var size := rng.randf_range(1.0, 1.7) * height
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(size, size, 1.0))
		var pos := base + Vector3(cos(angle) * radius, size * 0.45, sin(angle) * radius)
		cards.append(Transform3D(basis, pos))


static func _create_cards(parent: Node3D, name: String, texture_path: String, transforms: Array[Transform3D], tint := Color(0.9, 1.0, 0.85)) -> void:
	if transforms.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var material := MatLib.foliage_material(texture_path, tint)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = name
	inst.multimesh = mm
	inst.material_override = material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-260, 0, -260), Vector3(520, 80, 520))
	parent.add_child(inst)


static func _create_trunks(parent: Node3D, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.16
	mesh.bottom_radius = 0.3
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = "TreeTrunks"
	inst.multimesh = mm
	inst.material_override = MatLib.bark_material()
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-260, 0, -260), Vector3(520, 80, 520))
	parent.add_child(inst)
