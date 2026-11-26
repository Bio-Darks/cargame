extends Node3D
## A waiting fare: a small stylised pedestrian with a holographic pickup
## beacon and a fare estimate hovering above their head.

const MatLib := preload("res://src/gfx/material_library.gd")
const AssetRegistry := preload("res://src/gfx/asset_registry.gd")
const PedestrianStyle := preload("res://src/actors/pedestrian_style.gd")

var taxi: Node3D
var destination: Vector3
var estimated_fare := 10.0
var highlight := false
var _t := 0.0
var _visual: Node3D
var _beacon: Node3D
var _ring: Node3D
var _diamond: Node3D
var _label: Label3D
var _ring_mat: StandardMaterial3D
var _walking := false
var _walk_tween: Tween


func _ready() -> void:
	_t = randf() * 10.0
	_build_person()
	_build_beacon()


func configure(fare_amount: float, dest: Vector3) -> void:
	estimated_fare = fare_amount
	destination = dest
	if _label != null:
		_label.text = "$%d" % int(round(fare_amount))


func _build_person() -> void:
	var jacket_colors := [
		Color(0.55, 0.12, 0.16),
		Color(0.13, 0.28, 0.45),
		Color(0.55, 0.38, 0.10),
		Color(0.15, 0.36, 0.22),
		Color(0.32, 0.18, 0.42),
		Color(0.62, 0.60, 0.56),
	]
	var skin_colors := [
		Color(0.82, 0.64, 0.50),
		Color(0.62, 0.44, 0.32),
		Color(0.92, 0.76, 0.62),
		Color(0.45, 0.31, 0.22),
	]
	var jacket: Color = jacket_colors[randi() % jacket_colors.size()]
	var skin: Color = skin_colors[randi() % skin_colors.size()]

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var model := AssetRegistry.instantiate(AssetRegistry.PEDESTRIAN_GLB)
	if model != null:
		model.name = "PedestrianModel"
		_visual.add_child(model)
		PedestrianStyle.apply(model, PedestrianStyle.random_look())
		return

	var pants := MatLib.plastic(Color(0.07, 0.075, 0.095), 0.75)
	var shoes := MatLib.plastic(Color(0.02, 0.02, 0.025), 0.5)
	var coat := MatLib.plastic(jacket, 0.6)
	var skin_mat := MatLib.plastic(skin, 0.65)
	var hair_mat := MatLib.plastic(Color(0.06, 0.045, 0.035), 0.8)

	for side in [-1.0, 1.0]:
		var leg := MatLib.mesh_box(Vector3(0.16, 0.72, 0.19), pants)
		leg.position = Vector3(side * 0.11, 0.42, 0)
		_visual.add_child(leg)

		var shoe := MatLib.mesh_box(Vector3(0.19, 0.1, 0.3), shoes)
		shoe.position = Vector3(side * 0.11, 0.05, -0.04)
		_visual.add_child(shoe)

		var arm := MatLib.mesh_box(Vector3(0.13, 0.58, 0.15), coat)
		arm.position = Vector3(side * 0.31, 1.03, 0)
		arm.rotation.z = side * 0.06
		_visual.add_child(arm)

	var torso := MatLib.mesh_box(Vector3(0.48, 0.62, 0.28), coat)
	torso.position = Vector3(0, 1.02, 0)
	_visual.add_child(torso)

	var collar := MatLib.mesh_box(Vector3(0.3, 0.12, 0.3), MatLib.plastic(jacket.darkened(0.35), 0.65))
	collar.position = Vector3(0, 1.33, 0)
	_visual.add_child(collar)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.17
	head_mesh.height = 0.34
	head_mesh.radial_segments = 12
	head_mesh.rings = 6
	head.mesh = head_mesh
	head.material_override = skin_mat
	head.position = Vector3(0, 1.51, 0)
	_visual.add_child(head)

	var hair := MatLib.mesh_box(Vector3(0.32, 0.14, 0.3), hair_mat)
	hair.position = Vector3(0, 1.63, 0.015)
	_visual.add_child(hair)

	# A little bag for some fares.
	if randf() < 0.45:
		var bag := MatLib.mesh_box(Vector3(0.26, 0.3, 0.12), MatLib.plastic(Color(0.10, 0.09, 0.08), 0.7))
		bag.position = Vector3(0.4, 0.66, 0.04)
		_visual.add_child(bag)


func _build_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.position = Vector3(0, 0.02, 0)
	add_child(_beacon)

	_ring_mat = MatLib.glow_transparent(Color(1.0, 0.62, 0.14), 0.8)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.7
	ring_mesh.outer_radius = 0.95
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 8
	_ring = MeshInstance3D.new()
	_ring.mesh = ring_mesh
	_ring.material_override = _ring_mat
	_ring.rotation.x = PI * 0.5
	_ring.position.y = 0.05
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(_ring)

	# Soft contact shadow so the NPC sits on the pavement without hard moon shadows.
	var blob_mesh := QuadMesh.new()
	blob_mesh.size = Vector2(1.5, 1.5)
	var blob := MeshInstance3D.new()
	blob.mesh = blob_mesh
	blob.material_override = MatLib.blob_shadow_material()
	blob.rotation.x = -PI * 0.5
	blob.position.y = 0.015
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob)

	_diamond = Node3D.new()
	_diamond.position.y = 2.55
	_beacon.add_child(_diamond)
	var diamond := MatLib.mesh_box(
		Vector3(0.3, 0.3, 0.3),
		MatLib.emissive(Color(1.0, 0.62, 0.12), 5.0)
	)
	diamond.rotation = Vector3(0.6, 0.6, 0.0)
	_diamond.add_child(diamond)

	_label = Label3D.new()
	_label.text = "$10"
	_label.font = MatLib.ui_font(true)
	_label.font_size = 56
	_label.pixel_size = 0.0058
	_label.modulate = Color(1.0, 0.82, 0.42)
	_label.outline_size = 16
	_label.outline_modulate = Color(0.02, 0.01, 0.0, 0.9)
	_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_label.no_depth_test = false
	_label.position = Vector3(0, 3.1, 0)
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	if _walking:
		_visual.position.y = absf(sin(_t * 8.5)) * 0.032
		_visual.rotation.z = sin(_t * 8.5) * 0.03
	else:
		_visual.position.y = sin(_t * 2.2) * 0.025
		_visual.rotation.z = sin(_t * 1.3) * 0.02
	_diamond.rotation.y += delta * 1.7
	_diamond.position.y = 2.55 + sin(_t * 2.4) * 0.09
	var pulse := 1.0 + sin(_t * 3.0) * 0.1
	_ring.scale = Vector3(pulse, 1.0, pulse)
	_label.position.y = 3.1 + sin(_t * 2.0) * 0.05

	if not _walking and taxi != null and is_instance_valid(taxi):
		var to_taxi := taxi.global_position - global_position
		if to_taxi.length() < 14.0:
			var target_yaw := atan2(to_taxi.x, to_taxi.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-4.0 * delta))


func set_beacon_visible(value: bool) -> void:
	if _beacon != null:
		_beacon.visible = value
	if _label != null:
		_label.visible = value


func walk_to(target: Vector3, duration := 0.9) -> void:
	if _walk_tween != null and _walk_tween.is_valid():
		_walk_tween.kill()
	var to := target - global_position
	if Vector2(to.x, to.z).length() < 0.15:
		return
	_walking = true
	var yaw := atan2(to.x, to.z)
	_walk_tween = create_tween()
	_walk_tween.set_parallel(true)
	_walk_tween.tween_property(self, "global_position", target, duration)
	_walk_tween.tween_property(self, "rotation:y", yaw, minf(duration, 0.45))
	await _walk_tween.finished
	_walking = false


func board_at(target: Vector3) -> void:
	_walking = false
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position", target, 0.22)
	tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	tween.set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void: visible = false)


func exit_at(pos: Vector3, walk_target: Vector3) -> void:
	_walking = false
	scale = Vector3.ONE
	global_position = pos
	visible = true
	set_beacon_visible(false)
	var to := walk_target - pos
	rotation.y = atan2(to.x, to.z)
	await walk_to(walk_target, 1.15)
	if not is_instance_valid(self):
		return
	var tween := create_tween()
	tween.tween_interval(1.0)
	tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.35)
	tween.tween_callback(queue_free)


func board() -> void:
	if taxi != null and is_instance_valid(taxi):
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(self, "global_position", taxi.global_position, 0.3)
		tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.32)
		tween.set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(func() -> void: visible = false)
	else:
		visible = false
