extends Node
## Developer smoke-test driver. Runs only when the game is launched with
## `-- --autostart --demo`. Exercises pickup -> destination -> payment.

const Layout := preload("res://src/world/city_layout.gd")
const ROAD_LINES := Layout.ROAD_LINES

var main


func _ready() -> void:
	main = get_parent()
	_run()


func _run() -> void:
	await get_tree().create_timer(4.0).timeout
	var hud = main.hud
	hud.gas_pressed = true
	await get_tree().create_timer(2.0).timeout
	print("DEMO accel 2s speed_kmh=", main.taxi.get_speed_kmh(),
		" engine=", snappedf(main.taxi.get_engine_speed(), 0.01))
	hud.gas_pressed = false
	hud.brake_pressed = true
	await get_tree().create_timer(1.4).timeout
	print("DEMO brake 1.4s speed_kmh=", main.taxi.get_speed_kmh())
	hud.brake_pressed = false
	await get_tree().create_timer(0.8).timeout

	var passenger = main.fares.nearest_waiting
	print("DEMO state=", main.state, " fares_active=", main.fares.active,
		" shift_left=", snappedf(main.shift.time_left, 0.1))
	if passenger != null and is_instance_valid(passenger):
		main.taxi.global_position = _nearest_road_point(passenger.global_position)
		main.taxi.stop_now()
		main.taxi.rotation.y = _face_angle(passenger.global_position)
		await get_tree().process_frame
		print("DEMO target=", passenger.global_position,
			" taxi=", main.taxi.global_position,
			" dist=", main.taxi.global_position.distance_to(passenger.global_position),
			" speed=", main.taxi.speed)
		await get_tree().create_timer(2.6).timeout

	print("DEMO pickup -> fare_active=", not main.fares.current_fare.is_empty(),
		" waiting=", main.fares.waiting.size())

	await get_tree().create_timer(1.0).timeout
	var marker = main.fares.destination_marker
	if marker != null and is_instance_valid(marker):
		main.taxi.global_position = _nearest_road_point(marker.global_position)
		main.taxi.stop_now()
		main.taxi.rotation.y = _face_angle(marker.global_position)
		await get_tree().create_timer(3.2).timeout

	print("DEMO RESULT money=", main.economy.money,
		" fares=", main.economy.fares_completed,
		" crashes=", main.economy.crashes,
		" waiting=", main.fares.waiting.size())

	await get_tree().create_timer(1.0).timeout
	main._end_shift()
	await get_tree().create_timer(0.5).timeout
	print("DEMO results screen shown")


func _nearest_road_point(target: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_dist := INF
	var best_axis := 0
	var best_line := 0.0
	for line in ROAD_LINES:
		var d1 := absf(target.x - line)
		if d1 < best_dist:
			best_dist = d1
			best_axis = 0
			best_line = line
		var d2 := absf(target.z - line)
		if d2 < best_dist:
			best_dist = d2
			best_axis = 1
			best_line = line
	if best_axis == 0:
		var side: float = signf(target.x - best_line)
		if side == 0.0:
			side = 1.0
		best = Vector3(best_line + side * 3.6, 0.0, target.z)
	else:
		var side: float = signf(target.z - best_line)
		if side == 0.0:
			side = 1.0
		best = Vector3(target.x, 0.0, best_line + side * 3.6)
	return best


func _face_angle(target: Vector3) -> float:
	var to: Vector3 = target - main.taxi.global_position
	return atan2(-to.x, -to.z)
