extends Node3D
## Ambient traffic car. Uses the authored vehicle GLB (repainted, no roof sign)
## and a moving static collision shape. Brakes for the player and wraps around
## the city edges.

const VehicleAsset := preload("res://src/gfx/vehicle_asset.gd")
const MatLib := preload("res://src/gfx/material_library.gd")
const Layout := preload("res://src/world/city_layout.gd")

var travel_dir := Vector3(0, 0, 1)
var cruise_speed := 9.0
var speed := 9.0
var taxi: Node3D
var wrap_limit := Layout.WALL_LIMIT - 6.0
var parked := false

var _taillight: StandardMaterial3D
var _wheel_meshes: Array = []
var _wheel_angle := 0.0
var _time := 0.0
var _vehicle_root: Node3D


func setup(axis: int, road_value: float, direction: int, color: Color, start_offset: float, lane_offset := 1.8, is_parked := false) -> void:
	parked = is_parked
	cruise_speed = randf_range(7.0, 11.0) if not is_parked else 0.0
	speed = cruise_speed
	if axis == 0:
		var lane := -lane_offset if direction > 0 else lane_offset
		global_position = Vector3(road_value + lane, 0.0, start_offset)
		travel_dir = Vector3(0, 0, float(direction))
	else:
		var lane := lane_offset if direction > 0 else -lane_offset
		global_position = Vector3(start_offset, 0.0, road_value + lane)
		travel_dir = Vector3(float(direction), 0, 0)
	rotation.y = atan2(-travel_dir.x, -travel_dir.z)
	_build_vehicle(color)
	if is_parked:
		set_process(false)


func _build_vehicle(color: Color) -> void:
	_vehicle_root = Node3D.new()
	_vehicle_root.name = "Visuals"
	add_child(_vehicle_root)
	var vehicle := VehicleAsset.spawn(_vehicle_root, color, true, not parked, false)
	if vehicle.is_empty():
		_build_fallback(color)
	else:
		_wheel_meshes = vehicle["wheels"]
		_taillight = vehicle["taillight"]
	_build_collision()


func _build_collision() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.85, 1.25, 4.05)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(0, 0.68, 0)
	var body := StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.add_to_group("traffic")
	body.add_child(collider)
	add_child(body)


func _process(delta: float) -> void:
	_time += delta
	var target_speed := cruise_speed
	if taxi != null and is_instance_valid(taxi):
		var to_taxi := taxi.global_position - global_position
		var ahead := to_taxi.dot(travel_dir)
		var side := Vector3(travel_dir.z, 0.0, -travel_dir.x)
		var lateral := absf(to_taxi.dot(side))
		if ahead > 0.5 and ahead < 17.0 and lateral < 3.6:
			target_speed = 0.0

	speed = move_toward(speed, target_speed, 10.0 * delta)
	global_position += travel_dir * speed * delta

	_wheel_angle += speed * delta / 0.37
	for wheel in _wheel_meshes:
		if wheel != null and is_instance_valid(wheel):
			wheel.rotation.x = -_wheel_angle

	if _taillight != null:
		_taillight.emission_energy_multiplier = 4.0 if target_speed < cruise_speed * 0.8 else 1.5

	if absf(global_position.x) > wrap_limit or absf(global_position.z) > wrap_limit:
		if absf(travel_dir.z) > 0.5:
			global_position.z = -signf(travel_dir.z) * wrap_limit
		else:
			global_position.x = -signf(travel_dir.x) * wrap_limit


func _build_fallback(color: Color) -> void:
	var paint := MatLib.plastic(color, 0.3, 0.45)
	var dark := MatLib.plastic(Color(0.02, 0.022, 0.03), 0.45)
	var glass := MatLib.glass()
	var hull := MatLib.mesh_box(Vector3(1.82, 0.52, 3.95), paint)
	hull.position = Vector3(0, 0.58, 0)
	_vehicle_root.add_child(hull)
	var cabin := MatLib.mesh_box(Vector3(1.62, 0.45, 1.85), glass)
	cabin.position = Vector3(0, 1.02, 0.12)
	_vehicle_root.add_child(cabin)
	for side in [-1.0, 1.0]:
		for z in [-1.35, 1.35]:
			var wheel := MatLib.mesh_instance(_make_wheel_mesh(), dark)
			wheel.position = Vector3(side * 0.9, 0.28, z)
			wheel.rotation.z = PI * 0.5
			_vehicle_root.add_child(wheel)
			_wheel_meshes.append(wheel)


func _make_wheel_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.3
	mesh.bottom_radius = 0.3
	mesh.height = 0.22
	mesh.radial_segments = 12
	return mesh
