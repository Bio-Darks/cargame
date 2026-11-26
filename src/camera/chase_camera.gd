extends Node3D
## Cinematic chase camera with speed FOV, camera collision, shake and a
## slow orbit used for the main menu / results screen.

var target
var attract_mode := false

var camera: Camera3D

var _distance := 11.6
var _height := 4.6
var _look_ahead := 7.2
var _base_fov := 63.0
var _cam_pos := Vector3.ZERO
var _look_pos := Vector3.ZERO
var _initialized := false
var _shake := 0.0
var _kick := 0.0
var _ray_fraction := 1.0
var _intro_t := 1.0
var _intro_from_pos := Vector3.ZERO
var _intro_from_look := Vector3.ZERO
var _intro_duration := 2.6
var _orbit_time := 0.0
var _fov := 63.0
var _last_target := Vector3.ZERO


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "ChaseCamera"
	camera.fov = _base_fov
	camera.near = 0.08
	camera.far = 520.0
	camera.current = true
	add_child(camera)


func play_intro() -> void:
	attract_mode = false
	_distance = 11.6
	_intro_t = 0.0
	_intro_from_pos = global_position
	_intro_from_look = _look_pos
	_shake = 0.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func celebrate() -> void:
	_kick = minf(_kick + 1.0, 1.6)
	_shake = maxf(_shake, 0.25)


func _physics_process(_delta: float) -> void:
	if target == null or attract_mode:
		return

	var tp: Vector3 = target.global_position
	var yaw: float = target.global_rotation.y
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var desired_pos: Vector3 = tp + back * _distance + Vector3.UP * _height
	var from: Vector3 = tp + Vector3.UP * 1.45
	var to: Vector3 = desired_pos

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var result := space.intersect_ray(query)
	var fraction := 1.0
	if not result.is_empty():
		var hit_pos: Vector3 = result["position"]
		var total := from.distance_to(to)
		if total > 0.001:
			fraction = clampf(from.distance_to(hit_pos) / total - 0.06, 0.18, 1.0)
	if fraction < _ray_fraction:
		_ray_fraction = fraction
	_ray_fraction = lerpf(_ray_fraction, fraction, 0.12)


func _process(delta: float) -> void:
	if target == null:
		return
	_orbit_time += delta

	var tp: Vector3 = target.global_position
	var yaw: float = target.global_rotation.y
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var forward := -back

	var speed_ratio := 0.0
	if target.has_method("get_speed_ratio"):
		speed_ratio = target.get_speed_ratio()

	var desired_pos: Vector3
	var look_target: Vector3
	var target_fov: float

	if attract_mode:
		var orbit := _orbit_time * 0.16 + 2.4
		desired_pos = tp + Vector3(sin(orbit) * 6.6, 2.9, cos(orbit) * 11.0)
		look_target = tp + Vector3.UP * 3.25
		target_fov = 54.0
	else:
		desired_pos = tp + back * _distance + Vector3.UP * _height
		look_target = tp + forward * _look_ahead + Vector3.UP * 1.15
		target_fov = _base_fov + speed_ratio * 17.0

	if not _initialized:
		_cam_pos = desired_pos
		_look_pos = look_target
		_initialized = true

	# Never interpolate across a teleport/respawn: it would fly through facades.
	if _last_target != Vector3.ZERO and tp.distance_to(_last_target) > 18.0:
		_cam_pos = desired_pos
		_look_pos = look_target
		_ray_fraction = 1.0
	_last_target = tp

	var pos_speed := 4.0 if attract_mode else 6.2
	_cam_pos = _cam_pos.lerp(desired_pos, 1.0 - exp(-pos_speed * delta))
	_look_pos = _look_pos.lerp(look_target, 1.0 - exp(-8.0 * delta))

	# Keep the camera out of buildings.
	if not attract_mode:
		var anchor: Vector3 = tp + Vector3.UP * 1.6
		var clipped: Vector3 = anchor.lerp(_cam_pos, _ray_fraction)
		_cam_pos = clipped

	var final_pos := _cam_pos
	if _intro_t < 1.0:
		_intro_t = minf(1.0, _intro_t + delta / _intro_duration)
		var t := smoothstep(0.0, 1.0, _intro_t)
		final_pos = _intro_from_pos.lerp(_cam_pos, t)
		_look_pos = _intro_from_look.lerp(_look_pos, t)
		target_fov = lerpf(50.0, target_fov, t)

	global_position = final_pos
	if global_position.distance_to(_look_pos) > 0.15:
		look_at(_look_pos, Vector3.UP)

	_fov = lerpf(_fov, target_fov + _kick * 7.0, 1.0 - exp(-4.0 * delta))
	camera.fov = _fov

	_shake = move_toward(_shake, 0.0, delta * 1.6)
	_kick = move_toward(_kick, 0.0, delta * 2.0)
	var shake_amount := _shake * _shake * 0.42
	var sway := Vector3(sin(_orbit_time * 0.7) * 0.018, cos(_orbit_time * 0.9) * 0.014, 0.0)
	camera.position = sway + Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		randf_range(-0.4, 0.4)
	) * shake_amount
	if _shake > 0.001:
		global_position += Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			0.0
		) * shake_amount * 0.35
