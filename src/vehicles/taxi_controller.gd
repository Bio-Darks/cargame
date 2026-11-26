extends CharacterBody3D
## Semi-simulated taxi controller: longitudinal engine/brake model, lateral
## grip that can break into a drift, and normal-aware collisions. The visual
## layer lives in `TaxiVisuals`, so the model can be swapped independently.

signal crashed(strength: float)

const TaxiVisuals := preload("res://src/vehicles/taxi_visuals.gd")

const MAX_SPEED := 30.0
const REVERSE_MAX := 7.5
const ENGINE_ACCEL := 6.6
const BRAKE_DECEL := 11.5
const REVERSE_ACCEL := 3.2
const ROLLING_RESISTANCE := 0.5
const DRAG := 0.0024
const HANDBRAKE_DECEL := 4.5

const GRIP := 9.5
const HANDBRAKE_GRIP := 2.5
const WHEELBASE := 2.9

var speed := 0.0
var steer := 0.0
var steer_target := 0.0
var throttle := 0.0
var brake := 0.0
var handbrake := 0.0
var controls_enabled := true
var input_steer := 0.0
var input_throttle := 0.0
var input_brake := 0.0
var input_handbrake := 0.0

var visuals: Node3D

var _lateral_speed := 0.0
var _throttle_smooth := 0.0
var _brake_smooth := 0.0
var _impact_cooldown := 0.0
var _spark_cooldown := 0.0
var _engine_speed := 0.0
var _damage := 0.0
var _stopping := false
var _drifting := false

var _sparks: CPUParticles3D
var _smoke: CPUParticles3D


func _ready() -> void:
	name = "Taxi"
	add_to_group("player_taxi")
	collision_layer = 2
	collision_mask = 5
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	safe_margin = 0.02
	up_direction = Vector3.UP

	var shape := BoxShape3D.new()
	shape.size = Vector3(1.95, 1.35, 4.4)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(0, 0.7, 0)
	add_child(collider)

	visuals = TaxiVisuals.new()
	visuals.name = "Visuals"
	add_child(visuals)

	_build_particles()


func _physics_process(delta: float) -> void:
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	_spark_cooldown = maxf(0.0, _spark_cooldown - delta)

	if controls_enabled:
		_read_input()
	else:
		throttle = 0.0
		brake = 0.0
		handbrake = 0.0
		steer_target = 0.0

	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	var v_long := planar.dot(forward)
	var v_lat := planar.dot(right)

	if _stopping:
		v_long = move_toward(v_long, 0.0, 14.0 * delta)
		v_lat = move_toward(v_lat, 0.0, 10.0 * delta)
	else:
		_throttle_smooth = move_toward(_throttle_smooth, throttle, 4.5 * delta)
		_brake_smooth = move_toward(_brake_smooth, brake, 8.0 * delta)
		v_long = _apply_engine(v_long, delta)
		v_lat = _apply_lateral_grip(v_lat, v_long, delta)

	var speed_ratio := clampf(absf(v_long) / MAX_SPEED, 0.0, 1.0)
	steer = move_toward(steer, steer_target, 7.5 * delta)
	var low_speed_grip := clampf(absf(v_long) / 2.2, 0.0, 1.0)
	var direction_sign := -1.0 if v_long < -0.15 else 1.0
	var yaw_authority := lerpf(1.55, 0.6, speed_ratio)
	if handbrake > 0.1 and absf(v_long) > 4.0:
		yaw_authority *= 1.3
	var yaw_delta := -steer * yaw_authority * low_speed_grip * direction_sign * delta
	var old_forward := forward
	var old_right := right
	rotation.y += yaw_delta

	# Re-project the world velocity on the new heading using the *old* basis:
	# the car rotates, the velocity keeps its world direction, and the resulting
	# slip is what fills the drift.
	forward = -global_transform.basis.z
	right = global_transform.basis.x
	var world_vel := old_forward * v_long + old_right * v_lat
	v_long = world_vel.dot(forward)
	v_lat = world_vel.dot(right)
	v_lat = _apply_lateral_grip(v_lat, v_long, delta)
	v_long = clampf(v_long, -REVERSE_MAX, MAX_SPEED * (1.0 - 0.16 * _damage))
	if absf(v_long) < 0.05 and _throttle_smooth < 0.02:
		v_long = 0.0

	velocity = forward * v_long + right * v_lat
	velocity.y = 0.0

	var pre_velocity := velocity
	move_and_slide()
	_handle_collisions(pre_velocity)

	forward = -global_transform.basis.z
	right = global_transform.basis.x
	var resolved := Vector3(velocity.x, 0.0, velocity.z)
	speed = forward.dot(resolved)
	_lateral_speed = right.dot(resolved)
	_drifting = absf(_lateral_speed) > 2.3 and absf(speed) > 5.5

	_engine_speed = lerpf(_engine_speed, _engine_target(), 1.0 - exp(-7.0 * delta))
	if visuals != null:
		visuals.update_visuals(delta, speed, steer, brake)
	_update_effects(delta)


func _apply_engine(v_long: float, delta: float) -> float:
	if _throttle_smooth > 0.01:
		if v_long >= -0.2:
			var headroom := clampf(1.0 - v_long / MAX_SPEED, 0.0, 1.0)
			v_long += ENGINE_ACCEL * _throttle_smooth * (0.55 + 0.45 * headroom) * delta
		else:
			v_long += BRAKE_DECEL * _throttle_smooth * delta

	if _brake_smooth > 0.01:
		if v_long > 0.35:
			v_long = maxf(0.0, v_long - BRAKE_DECEL * _brake_smooth * delta)
		else:
			v_long = maxf(-REVERSE_MAX, v_long - REVERSE_ACCEL * _brake_smooth * delta)

	if handbrake > 0.01:
		v_long = move_toward(v_long, 0.0, HANDBRAKE_DECEL * handbrake * delta)

	if _throttle_smooth < 0.02 and _brake_smooth < 0.02:
		var coast := ROLLING_RESISTANCE + DRAG * v_long * v_long + absf(v_long) * 0.22
		v_long = move_toward(v_long, 0.0, coast * delta)

	return v_long


func _apply_lateral_grip(v_lat: float, v_long: float, delta: float) -> float:
	var grip := GRIP
	if handbrake > 0.01:
		grip = lerpf(GRIP, HANDBRAKE_GRIP, clampf(handbrake, 0.0, 1.0))
	# Hard cornering at speed saturates the tyres a little.
	var saturation := clampf(absf(steer) * clampf(absf(v_long) / MAX_SPEED, 0.0, 1.0) * 0.5, 0.0, 0.5)
	grip *= 1.0 - saturation
	var target := 0.0
	return move_toward(v_lat, target, grip * delta)


func _handle_collisions(pre_velocity: Vector3) -> void:
	var strongest := 0.0
	var strongest_normal := Vector3.UP
	var strongest_pos := global_position
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var normal := collision.get_normal()
		var approach := -pre_velocity.dot(normal)
		if approach > strongest:
			strongest = approach
			strongest_normal = normal
			strongest_pos = collision.get_position()

	if strongest < 0.9:
		return

	var hard := strongest > 3.0
	if hard:
		var strength := clampf((strongest - 2.2) / 12.0, 0.08, 1.0)
		_damage = minf(1.0, _damage + strength * 0.24)
		velocity = velocity.bounce(strongest_normal) * (0.16 + 0.1 * (1.0 - strength))
		velocity += strongest_normal * strongest * 0.16
		var right := global_transform.basis.x
		rotation.y += clampf(strongest_normal.dot(right), -1.0, 1.0) * strength * 0.4
		if _spark_cooldown <= 0.0:
			_spark_cooldown = 0.2
			_burst_sparks(strongest_pos)
		if _impact_cooldown <= 0.0:
			_impact_cooldown = 0.55
			crashed.emit(strength)
	else:
		velocity *= 0.9
		if _spark_cooldown <= 0.0:
			_spark_cooldown = 0.35
			_burst_sparks(strongest_pos)


func _burst_sparks(pos: Vector3) -> void:
	if _sparks == null:
		return
	_sparks.global_position = pos
	_sparks.restart()


func _update_effects(_delta: float) -> void:
	if _smoke != null:
		var sliding := (absf(_lateral_speed) > 2.0 and absf(speed) > 5.0) or (handbrake > 0.5 and absf(speed) > 4.0)
		_smoke.emitting = sliding


func _read_input() -> void:
	var keyboard_steer := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		keyboard_steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		keyboard_steer += 1.0
	var keyboard_throttle := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		keyboard_throttle = 1.0
	var keyboard_brake := 0.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		keyboard_brake = 1.0
	var keyboard_handbrake := 0.0
	if Input.is_key_pressed(KEY_SPACE):
		keyboard_handbrake = 1.0

	steer_target = clampf(keyboard_steer + input_steer, -1.0, 1.0)
	throttle = maxf(keyboard_throttle, input_throttle)
	brake = maxf(keyboard_brake, input_brake)
	handbrake = maxf(keyboard_handbrake, input_handbrake)


func _engine_target() -> float:
	var kmh := absf(speed) * 3.6
	var starts := [0.0, 18.0, 34.0, 52.0, 74.0, 100.0, 130.0]
	var gear := 0
	while gear < 5 and kmh >= starts[gear + 1]:
		gear += 1
	var lo: float = starts[gear]
	var hi: float = starts[gear + 1]
	var rpm := clampf((kmh - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)
	if _throttle_smooth < 0.05:
		return 0.14 + rpm * 0.55
	return 0.18 + rpm * 0.82


func _build_particles() -> void:
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.09, 0.09)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_mat.albedo_color = Color(1.0, 0.62, 0.22)
	spark_mesh.material = spark_mat

	_sparks = CPUParticles3D.new()
	_sparks.name = "ImpactSparks"
	_sparks.amount = 16
	_sparks.lifetime = 0.45
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.local_coords = false
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 75.0
	_sparks.gravity = Vector3(0, -9.0, 0)
	_sparks.initial_velocity_min = 3.0
	_sparks.initial_velocity_max = 8.0
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.3
	_sparks.mesh = spark_mesh
	_sparks.emitting = false
	add_child(_sparks)

	var smoke_mesh := QuadMesh.new()
	smoke_mesh.size = Vector2(0.6, 0.6)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.albedo_color = Color(0.62, 0.66, 0.72, 0.22)
	smoke_mesh.material = smoke_mat

	_smoke = CPUParticles3D.new()
	_smoke.name = "TyreSmoke"
	_smoke.position = Vector3(0, 0.28, 1.4)
	_smoke.amount = 24
	_smoke.lifetime = 1.0
	_smoke.local_coords = false
	_smoke.direction = Vector3(0, 1, 0)
	_smoke.spread = 180.0
	_smoke.gravity = Vector3(0, 0.5, 0)
	_smoke.initial_velocity_min = 0.3
	_smoke.initial_velocity_max = 1.1
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.4
	_smoke.mesh = smoke_mesh
	_smoke.emitting = false
	add_child(_smoke)


func get_speed_ratio() -> float:
	return clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)


func get_speed_kmh() -> int:
	return int(round(absf(speed) * 3.6))


func get_engine_speed() -> float:
	return _engine_speed


func get_slip_ratio() -> float:
	return clampf(absf(_lateral_speed) / 8.0, 0.0, 1.0)


func is_drifting() -> bool:
	return _drifting


func get_damage() -> float:
	return _damage


func stop_now() -> void:
	speed = 0.0
	velocity = Vector3.ZERO
	_lateral_speed = 0.0


func stop_controls() -> void:
	controls_enabled = false
	_stopping = true
	input_steer = 0.0
	input_throttle = 0.0
	input_brake = 0.0
	input_handbrake = 0.0
	handbrake = 0.0
	throttle = 0.0
	brake = 0.0
