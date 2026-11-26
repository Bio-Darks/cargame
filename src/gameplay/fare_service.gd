extends Node3D
## Owns waiting fares, the active ride and the destination marker. It has no
## knowledge of HUD/audio/camera; the orchestrator reacts to its signals.

signal fare_started(fare: Dictionary)
signal fare_completed(result: Dictionary)
signal hint_requested(title: String, subtitle: String, color: Color, duration: float)

const AMBER := Color(1.0, 0.73, 0.25)
const CYAN := Color(0.28, 0.88, 1.0)

const DESTINATION_NAMES := [
	"Estación Central",
	"Aeropuerto",
	"Plaza Mayor",
	"Barrio Chino",
	"Puerto Viejo",
	"Hotel Aurora",
	"Hospital Norte",
	"Museo Municipal",
	"Mercado de la Luz",
	"Terminal de Autobuses",
	"Distrito Financiero",
	"Jardines del Este",
	"Calle del Cine",
	"Estadio",
	"Universidad",
	"Torre Mirador",
]

var taxi: Node3D
var city
var economy
var profile
var passenger_scene: PackedScene
var marker_scene: PackedScene

var waiting: Array = []
var current_fare: Dictionary = {}
var destination_marker: Node3D
var nearest_waiting: Node3D
var active := false

var _pickup_cooldown := 0.0
var _hint_cooldown := 0.0
var _boarding_passenger: Node3D
var _boarding_timer := 0.0
var _boarding_wait := 1.2
var _boarding_home := Vector3.ZERO
var _boarding_start := Vector3.ZERO
var _dropoff_active := false
var _dropoff_timer := 0.0
var _dropoff_result := {}


func setup(taxi_ref: Node3D, city_ref, economy_ref, profile_ref, p_scene: PackedScene, m_scene: PackedScene) -> void:
	taxi = taxi_ref
	city = city_ref
	economy = economy_ref
	profile = profile_ref
	passenger_scene = p_scene
	marker_scene = m_scene


func start() -> void:
	active = true
	_pickup_cooldown = 0.6
	spawn_waiting()


func clear() -> void:
	active = false
	if _boarding_passenger != null and is_instance_valid(_boarding_passenger):
		_boarding_passenger.queue_free()
	_boarding_passenger = null
	if not current_fare.is_empty():
		var rider = current_fare.get("passenger_node", null)
		if rider != null and is_instance_valid(rider):
			rider.queue_free()
	current_fare = {}
	nearest_waiting = null
	_boarding_timer = 0.0
	_dropoff_active = false
	_dropoff_timer = 0.0
	_dropoff_result = {}
	if destination_marker != null and is_instance_valid(destination_marker):
		destination_marker.queue_free()
		destination_marker = null
	for p in waiting:
		if p != null and is_instance_valid(p):
			p.queue_free()
	waiting.clear()


func spawn_waiting() -> void:
	var desired: int = profile.waiting_count if profile != null else 3
	var attempts := 0
	while waiting.size() < desired and attempts < 120:
		attempts += 1
		var point: Vector3 = city.random_curb_point()
		if point.distance_to(taxi.global_position) < 22.0:
			continue
		var too_close := false
		for other in waiting:
			if other != null and is_instance_valid(other) and point.distance_to(other.global_position) < 45.0:
				too_close = true
				break
		if too_close:
			continue

		var destination: Vector3 = city.pick_destination(point)
		var estimate: float = economy.estimate(point.distance_to(destination))

		var passenger = passenger_scene.instantiate()
		passenger.position = point
		passenger.taxi = taxi
		passenger.destination = destination
		add_child(passenger)
		passenger.configure(estimate, destination)
		waiting.append(passenger)


func register_crash() -> void:
	if not current_fare.is_empty():
		current_fare["crashes"] = int(current_fare["crashes"]) + 1


func tick(delta: float) -> void:
	if not active:
		return
	_pickup_cooldown = maxf(0.0, _pickup_cooldown - delta)
	_hint_cooldown = maxf(0.0, _hint_cooldown - delta)

	_prune_waiting()

	if _boarding_passenger != null:
		_tick_boarding(delta)
		return
	if _dropoff_active:
		_tick_dropoff(delta)
		return

	nearest_waiting = _find_nearest_waiting()

	if current_fare.is_empty():
		_try_pickup()
	else:
		_update_fare(delta)


func objective() -> Dictionary:
	if not active:
		return {}
	if _boarding_passenger != null and is_instance_valid(_boarding_passenger):
		var db: float = taxi.global_position.distance_to(_boarding_passenger.global_position)
		return {
			"title": "PASAJERO SUBIENDO",
			"hint": "Espera junto al taxi",
			"pos": _boarding_passenger.global_position,
			"distance": db,
			"color": AMBER,
			"kind": "pickup",
			"route": false,
			"gps": "PASAJERO SUBIENDO",
		}
	if _dropoff_active:
		return {
			"title": "PASAJERO BAJANDO",
			"hint": "Cobrando la carrera",
			"pos": taxi.global_position,
			"distance": 0.0,
			"color": CYAN,
			"kind": "dropoff",
			"route": false,
			"no_distance": true,
			"gps": "COBRANDO CARRERA",
		}
	if not current_fare.is_empty() and destination_marker != null and is_instance_valid(destination_marker):
		var d: float = taxi.global_position.distance_to(destination_marker.global_position)
		var distance: float = float(current_fare["distance"])
		var time: float = float(current_fare["time"])
		var crashes: int = int(current_fare["crashes"])
		var quote: Dictionary = economy.quote(distance, time, crashes)
		var dest_name: String = str(current_fare.get("destination_name", "Destino"))
		return {
			"title": "PASAJERO A BORDO",
			"hint": "Llega a %s" % dest_name,
			"destination_name": dest_name,
			"pos": destination_marker.global_position,
			"distance": d,
			"color": CYAN,
			"kind": "dropoff",
			"fare_running": float(quote["base"]) + float(quote["distance_pay"]),
		}
	if nearest_waiting != null and is_instance_valid(nearest_waiting):
		var d2: float = taxi.global_position.distance_to(nearest_waiting.global_position)
		return {
			"title": "RECOGE AL PASAJERO",
			"hint": "Detente a su lado",
			"pos": nearest_waiting.global_position,
			"distance": d2,
			"color": AMBER,
			"kind": "pickup",
		}
	return {}


func _prune_waiting() -> void:
	for i in range(waiting.size() - 1, -1, -1):
		var p: Node3D = waiting[i]
		if p == null or not is_instance_valid(p) or not p.visible:
			waiting.remove_at(i)


func _find_nearest_waiting() -> Node3D:
	var best: Node3D = null
	var best_dist := INF
	for p in waiting:
		if p == null or not is_instance_valid(p) or not p.visible:
			continue
		var d: float = taxi.global_position.distance_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best


func _try_pickup() -> void:
	if nearest_waiting == null or not is_instance_valid(nearest_waiting):
		return
	if _pickup_cooldown > 0.0:
		return
	var radius: float = profile.pickup_radius if profile != null else 9.5
	var max_speed: float = profile.pickup_speed if profile != null else 2.9
	max_speed = minf(max_speed, 1.8)
	var dist: float = taxi.global_position.distance_to(nearest_waiting.global_position)
	if dist > radius:
		return
	if absf(taxi.speed) > max_speed:
		if _hint_cooldown <= 0.0:
			_hint_cooldown = 2.5
			hint_requested.emit("FRENA DEL TODO", "Detente junto al pasajero", AMBER, 1.2)
		return
	_begin_boarding(nearest_waiting)


func _begin_boarding(passenger) -> void:
	waiting.erase(passenger)
	nearest_waiting = null
	_boarding_passenger = passenger
	_boarding_timer = 0.0
	_boarding_home = passenger.global_position
	_boarding_start = taxi.global_position
	_pickup_cooldown = 0.5

	passenger.set_beacon_visible(false)
	var door := _door_position(passenger.global_position, passenger.global_position.y)
	var dist: float = passenger.global_position.distance_to(taxi.global_position)
	var duration := clampf(dist / 4.0, 0.45, 1.3)
	_boarding_wait = duration + 0.45
	passenger.walk_to(door, duration)


func _tick_boarding(delta: float) -> void:
	if _boarding_passenger == null or not is_instance_valid(_boarding_passenger):
		_boarding_passenger = null
		return
	_boarding_timer += delta
	if absf(taxi.speed) > 2.6 or taxi.global_position.distance_to(_boarding_start) > 3.2:
		_cancel_boarding()
		return
	if _boarding_timer >= _boarding_wait:
		_start_ride(_boarding_passenger)


func _cancel_boarding() -> void:
	var passenger := _boarding_passenger
	_boarding_passenger = null
	if passenger != null and is_instance_valid(passenger):
		passenger.set_beacon_visible(true)
		passenger.scale = Vector3.ONE
		passenger.visible = true
		passenger.walk_to(_boarding_home, 0.6)
		if not waiting.has(passenger):
			waiting.append(passenger)
		hint_requested.emit("PASAJERO ESPERANDO", "Se ha quedado en la acera", AMBER, 2.0)


func _start_ride(passenger) -> void:
	_boarding_passenger = null
	nearest_waiting = null
	if passenger == null or not is_instance_valid(passenger):
		return

	var destination: Vector3 = passenger.destination
	var destination_name: String = DESTINATION_NAMES[randi() % DESTINATION_NAMES.size()]
	destination_marker = marker_scene.instantiate()
	destination_marker.position = destination
	add_child(destination_marker)
	destination_marker.configure(destination_name)

	passenger.board_at(taxi.global_position)
	current_fare = {
		"passenger_node": passenger,
		"destination": destination,
		"destination_name": destination_name,
		"distance": 0.0,
		"time": 0.0,
		"crashes": 0,
		"last_pos": taxi.global_position,
		"estimate": economy.estimate(passenger.global_position.distance_to(destination)),
	}
	fare_started.emit(current_fare)


func _door_position(toward: Vector3, height := 0.19) -> Vector3:
	var right := taxi.global_transform.basis.x
	var side := signf((toward - taxi.global_position).dot(right))
	if is_zero_approx(side):
		side = 1.0
	var p := taxi.global_position + right * side * 1.55 + taxi.global_transform.basis.z * 0.15
	p.y = height
	return p


func _update_fare(delta: float) -> void:
	if _dropoff_active:
		return
	var last_pos: Vector3 = current_fare["last_pos"]
	var current: Vector3 = taxi.global_position
	var a := Vector3(current.x, 0.0, current.z)
	var b := Vector3(last_pos.x, 0.0, last_pos.z)
	current_fare["distance"] = float(current_fare["distance"]) + a.distance_to(b)
	current_fare["last_pos"] = current
	current_fare["time"] = float(current_fare["time"]) + delta

	if destination_marker == null or not is_instance_valid(destination_marker):
		return

	var radius: float = profile.pickup_radius if profile != null else 9.5
	var extra: float = profile.dropoff_radius_extra if profile != null else 1.5
	var max_speed: float = profile.pickup_speed if profile != null else 2.9
	max_speed = minf(max_speed, 1.8)
	var dist: float = a.distance_to(Vector3(
		destination_marker.global_position.x, 0.0, destination_marker.global_position.z
	))
	if dist > radius + extra:
		return
	if absf(taxi.speed) > max_speed:
		if _hint_cooldown <= 0.0:
			_hint_cooldown = 2.5
			hint_requested.emit("FRENA DEL TODO", "Detente en el destino", CYAN, 1.2)
		return
	_begin_dropoff()


func _begin_dropoff() -> void:
	if _dropoff_active or current_fare.is_empty():
		return
	_dropoff_active = true
	_dropoff_timer = 0.0
	var distance: float = float(current_fare["distance"])
	var ride_time: float = float(current_fare["time"])
	var crashes: int = int(current_fare["crashes"])
	_dropoff_result = economy.quote(distance, ride_time, crashes)

	var marker_pos: Vector3 = destination_marker.global_position if destination_marker != null else taxi.global_position
	var rider = current_fare.get("passenger_node", null)
	if rider != null and is_instance_valid(rider):
		rider.exit_at(_door_position(marker_pos, taxi.global_position.y + 0.05), marker_pos)


func _tick_dropoff(delta: float) -> void:
	_dropoff_timer += delta
	if _dropoff_timer >= 1.7:
		_finish_dropoff()


func _finish_dropoff() -> void:
	if not _dropoff_active:
		return
	_dropoff_active = false
	_dropoff_timer = 0.0
	var result := _dropoff_result
	_dropoff_result = {}

	if destination_marker != null and is_instance_valid(destination_marker):
		destination_marker.complete()
		destination_marker = null

	current_fare = {}
	_pickup_cooldown = 2.2
	spawn_waiting()
	fare_completed.emit(result)
