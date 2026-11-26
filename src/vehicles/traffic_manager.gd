extends Node3D
## Spawns and owns ambient traffic plus a few parked cars.

const Layout := preload("res://src/world/city_layout.gd")
const CAR_SCENE := preload("res://scenes/vehicles/TrafficCar.tscn")
const ROAD_LINES := Layout.ROAD_LINES
const CAR_COLORS := [
	Color(0.12, 0.14, 0.18),
	Color(0.35, 0.36, 0.38),
	Color(0.30, 0.08, 0.08),
	Color(0.10, 0.18, 0.28),
	Color(0.42, 0.40, 0.35),
	Color(0.16, 0.22, 0.16),
	Color(0.50, 0.38, 0.08),
]

var taxi: Node3D
var cars: Array[Node3D] = []


func _ready() -> void:
	var traffic_count := 14
	var parked_count := 6
	var quality := get_node_or_null("/root/Quality")
	if quality != null:
		traffic_count = quality.traffic_count
		parked_count = quality.parked_count
	for i in traffic_count:
		_spawn_moving_car()
	for i in parked_count:
		_spawn_parked_car()
	_spawn_showcase_cars()


func _spawn_showcase_cars() -> void:
	var color: Color = CAR_COLORS[randi() % CAR_COLORS.size()]
	var ahead = CAR_SCENE.instantiate()
	ahead.taxi = taxi
	add_child(ahead)
	ahead.setup(0, 0.0, -1, color, 14.0)

	var oncoming = CAR_SCENE.instantiate()
	oncoming.taxi = taxi
	add_child(oncoming)
	oncoming.setup(0, 0.0, 1, CAR_COLORS[randi() % CAR_COLORS.size()], -18.0)

	var parked_right = CAR_SCENE.instantiate()
	parked_right.taxi = taxi
	add_child(parked_right)
	parked_right.setup(0, 0.0, -1, CAR_COLORS[randi() % CAR_COLORS.size()], 76.0, 5.35, true)

	var parked_left = CAR_SCENE.instantiate()
	parked_left.taxi = taxi
	add_child(parked_left)
	parked_left.setup(0, 0.0, 1, CAR_COLORS[randi() % CAR_COLORS.size()], 22.0, 5.35, true)


func _spawn_moving_car() -> void:
	var car = CAR_SCENE.instantiate()
	car.taxi = taxi
	add_child(car)
	var axis := randi() % 2
	var road: float = ROAD_LINES[randi() % ROAD_LINES.size()]
	var direction := 1 if randf() > 0.5 else -1
	var start := randf_range(-180.0, 180.0)
	for attempt in 8:
		var probe := Vector3(road, 0, start) if axis == 0 else Vector3(start, 0, road)
		if taxi == null or probe.distance_to(taxi.global_position) > 45.0:
			break
		start = randf_range(-180.0, 180.0)
	car.setup(axis, road, direction, CAR_COLORS[randi() % CAR_COLORS.size()], start)
	cars.append(car)


func _spawn_parked_car() -> void:
	var axis := randi() % 2
	var road: float = ROAD_LINES[randi() % ROAD_LINES.size()]
	var direction := 1 if randf() > 0.5 else -1
	var start := randf_range(-180.0, 180.0)
	for attempt in 20:
		if absf(start) > 180.0 or _near_crossing(start):
			start = randf_range(-180.0, 180.0)
			continue
		var probe := Vector3(road, 0, start) if axis == 0 else Vector3(start, 0, road)
		if taxi == null or probe.distance_to(taxi.global_position) > 30.0:
			break
		start = randf_range(-180.0, 180.0)

	var car = CAR_SCENE.instantiate()
	car.taxi = taxi
	add_child(car)
	car.setup(axis, road, direction, CAR_COLORS[randi() % CAR_COLORS.size()], start, 5.35, true)
	cars.append(car)


func _near_crossing(value: float) -> bool:
	for line in ROAD_LINES:
		if absf(value - line) < 12.0:
			return true
	return false
