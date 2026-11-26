extends Node3D
## Visual layer for the player taxi. Loads the authored GLB when available and
## falls back to a compact placeholder otherwise. The controller never creates
## car geometry itself.

const VehicleAsset := preload("res://src/gfx/vehicle_asset.gd")
const MatLib := preload("res://src/gfx/material_library.gd")

const PAINT := Color(0.93, 0.62, 0.02)
const HEADLIGHT_ENERGY := 10.5

var _tilt: Node3D
var _wheel_meshes: Array = []
var _front_pivots: Array = []
var _brake_material: StandardMaterial3D
var _wheel_angle := 0.0
var _pitch := 0.0
var _roll := 0.0


func _ready() -> void:
	_tilt = Node3D.new()
	_tilt.name = "Tilt"
	add_child(_tilt)

	var vehicle := VehicleAsset.spawn(_tilt, PAINT, false, true, true)
	if vehicle.is_empty():
		_build_fallback()
	else:
		_wheel_meshes = vehicle["wheels"]
		_front_pivots = vehicle["front_pivots"]
		_brake_material = vehicle["taillight"]

	_add_sign_text()
	_add_lights()


func _add_sign_text() -> void:
	var material := MatLib.emissive(Color(1.0, 0.74, 0.22), 2.2)
	for side in [-1.0, 1.0]:
		var text := TextMesh.new()
		text.text = "TAXI"
		text.font = MatLib.ui_font(true)
		text.font_size = 58
		text.pixel_size = 0.0048
		text.depth = 0.012
		text.curve_step = 1.5
		var letters := MeshInstance3D.new()
		letters.mesh = text
		letters.material_override = material
		letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		letters.position = Vector3(0.0, 1.555, 0.205 if side > 0.0 else -0.165)
		if side < 0.0:
			letters.rotation.y = PI
		_tilt.add_child(letters)


func _add_lights() -> void:
	var left := SpotLight3D.new()
	left.position = Vector3(-0.6, 0.78, -2.18)
	left.rotation_degrees = Vector3(-2.5, 4.0, 0.0)
	left.light_color = Color(1.0, 0.93, 0.8)
	left.light_energy = 14.0
	left.spot_range = 60.0
	left.spot_angle = 30.0
	left.spot_attenuation = 1.1
	left.spot_angle_attenuation = 1.6
	left.shadow_enabled = false
	_tilt.add_child(left)

	var right := SpotLight3D.new()
	right.position = Vector3(0.6, 0.78, -2.18)
	right.rotation_degrees = Vector3(-2.5, -4.0, 0.0)
	right.light_color = Color(1.0, 0.93, 0.8)
	right.light_energy = 14.0
	right.spot_range = 60.0
	right.spot_angle = 30.0
	right.spot_attenuation = 1.1
	right.spot_angle_attenuation = 1.6
	right.shadow_enabled = false
	_tilt.add_child(right)

	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.4, 0.2)
	fill.light_color = Color(1.0, 0.72, 0.42)
	fill.light_energy = 1.15
	fill.omni_range = 10.0
	fill.omni_attenuation = 1.2
	fill.shadow_enabled = false
	_tilt.add_child(fill)

	# Soft cool rim so the cab silhouette reads against the night.
	var rim := OmniLight3D.new()
	rim.position = Vector3(0, 1.8, 3.2)
	rim.light_color = Color(0.35, 0.55, 1.0)
	rim.light_energy = 0.7
	rim.omni_range = 7.0
	rim.omni_attenuation = 1.4
	rim.shadow_enabled = false
	_tilt.add_child(rim)

	# Hero key light so the cab reads in the menu and at night.
	var key := OmniLight3D.new()
	key.position = Vector3(0.0, 3.4, -3.4)
	key.light_color = Color(1.0, 0.82, 0.58)
	key.light_energy = 1.7
	key.omni_range = 11.0
	key.omni_attenuation = 1.3
	key.shadow_enabled = false
	_tilt.add_child(key)

	var spill := OmniLight3D.new()
	spill.position = Vector3(0, 1.1, -7.5)
	spill.light_color = Color(1.0, 0.9, 0.72)
	spill.light_energy = 1.6
	spill.omni_range = 18.0
	spill.omni_attenuation = 1.6
	spill.shadow_enabled = false
	_tilt.add_child(spill)


func update_visuals(delta: float, speed: float, steer: float, brake: float) -> void:
	var speed_ratio := clampf(absf(speed) / 27.5, 0.0, 1.0)
	var accel := speed - _last_speed
	_last_speed = speed
	var target_pitch := clampf(accel * 0.15, -0.05, 0.05)
	_pitch = lerpf(_pitch, target_pitch, 1.0 - exp(-7.0 * delta))
	var target_roll := -steer * speed_ratio * 0.06
	_roll = lerpf(_roll, target_roll, 1.0 - exp(-7.0 * delta))
	_tilt.rotation.x = _pitch
	_tilt.rotation.z = _roll
	_tilt.position.y = sin(Time.get_ticks_msec() * 0.006) * 0.005 * speed_ratio

	_wheel_angle += speed * delta / 0.37
	for wheel in _wheel_meshes:
		if wheel != null and is_instance_valid(wheel):
			wheel.rotation.x = -_wheel_angle
	for pivot in _front_pivots:
		if pivot != null and is_instance_valid(pivot):
			pivot.rotation.y = -steer * 0.4

	if _brake_material != null:
		var braking := brake > 0.05 and speed > -0.2
		_brake_material.emission_energy_multiplier = 4.4 if braking else 1.5


var _last_speed := 0.0


func _build_fallback() -> void:
	var paint := MatLib.plastic(PAINT, 0.25, 0.4)
	var dark := MatLib.plastic(Color(0.02, 0.02, 0.025), 0.4)
	var glass := MatLib.glass()
	var body := MatLib.mesh_box(Vector3(1.9, 0.6, 4.3), paint)
	body.position.y = 0.62
	_tilt.add_child(body)
	var cabin := MatLib.mesh_box(Vector3(1.65, 0.55, 1.9), glass)
	cabin.position = Vector3(0, 1.13, 0.1)
	_tilt.add_child(cabin)
	for z in [-1.4, 1.4]:
		for x in [-0.95, 0.95]:
			var wheel := MatLib.mesh_instance(_make_wheel_mesh(), dark)
			wheel.position = Vector3(x, 0.36, z)
			wheel.rotation.z = PI * 0.5
			_tilt.add_child(wheel)
			_wheel_meshes.append(wheel)


func _make_wheel_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.36
	mesh.bottom_radius = 0.36
	mesh.height = 0.26
	mesh.radial_segments = 14
	return mesh
