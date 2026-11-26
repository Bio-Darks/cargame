extends Node3D
## Taxi GPS: plans a route over the real street grid, paints it on the road and
## exposes the next manoeuvre for the HUD/minimap.

const RoutePlanner := preload("res://src/navigation/route_planner.gd")
const RouteLine := preload("res://src/navigation/route_line.gd")

const AMBER := Color(1.0, 0.62, 0.16)
const CYAN := Color(0.18, 0.9, 1.0)

var taxi: Node3D
var fares

var planner
var line
var route := PackedVector3Array()
var next_instruction := ""
var route_remaining := 0.0

var _target := Vector3(1e9, 0.0, 1e9)
var _kind := ""
var _timer := 0.0
var _last_taxi := Vector3.ZERO


func setup(taxi_ref: Node3D, fares_ref) -> void:
	taxi = taxi_ref
	fares = fares_ref
	planner = RoutePlanner.new()
	line = RouteLine.new()
	line.name = "RouteLine"
	add_child(line)
	_last_taxi = taxi.global_position


func _process(delta: float) -> void:
	if taxi == null or not is_instance_valid(taxi) or fares == null or line == null:
		return
	_timer -= delta

	var objective: Dictionary = fares.objective()
	if objective.is_empty():
		if route.size() > 0:
			route.clear()
			line.set_route(route)
		next_instruction = ""
		route_remaining = 0.0
		return

	var target: Vector3 = objective.get("pos", Vector3.ZERO)
	var kind: String = str(objective.get("kind", ""))
	if not bool(objective.get("route", true)):
		if route.size() > 0:
			route.clear()
			line.set_route(route)
		next_instruction = str(objective.get("gps", "PASAJERO A BORDO"))
		route_remaining = 0.0
		return
	var target_changed: bool = target.distance_to(_target) > 1.5 or kind != _kind
	var moved: bool = taxi.global_position.distance_to(_last_taxi) > 18.0
	var off_route: bool = route.size() > 1 and _distance_to_route(taxi.global_position) > 13.0

	if target_changed or moved or off_route or _timer <= 0.0:
		_target = target
		_kind = kind
		_last_taxi = taxi.global_position
		_timer = 1.1
		route = planner.find_route(taxi.global_position, target)
		line.set_route(route)
		line.set_color(CYAN if kind == "dropoff" else AMBER)
		if "--gpsdebug" in OS.get_cmdline_user_args():
			print("GPS kind=", kind, " target=", target, " points=", route.size(),
				" length=", snappedf(_route_length(), 0.1), " instr=", next_instruction)

	_update_instructions()


func _update_instructions() -> void:
	var count := route.size()
	if count < 2:
		next_instruction = ""
		route_remaining = 0.0
		return

	var closest_seg := 0
	var closest_t := 0.0
	var closest_dist := INF
	for s in range(count - 1):
		var a := Vector2(route[s].x, route[s].z)
		var b := Vector2(route[s + 1].x, route[s + 1].z)
		var p := Vector2(taxi.global_position.x, taxi.global_position.z)
		var ab := b - a
		var len_sq := ab.length_squared()
		var t := 0.0 if len_sq < 0.0001 else clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var d := (a + ab * t).distance_to(p)
		if d < closest_dist:
			closest_dist = d
			closest_seg = s
			closest_t = t

	var remaining := 0.0
	for s in range(closest_seg, count - 1):
		var seg_len := _flat_length(route[s], route[s + 1])
		if s == closest_seg:
			remaining += seg_len * (1.0 - closest_t)
		else:
			remaining += seg_len
	route_remaining = remaining

	if remaining < 11.0:
		next_instruction = "LLEGADA · DETENTE"
		return

	var turn_index := -1
	var turn_distance := 0.0
	var turn_angle := 0.0
	var acc := _flat_length(route[closest_seg], route[closest_seg + 1]) * (1.0 - closest_t)
	for i in range(closest_seg + 1, count - 1):
		var d1 := _flat_dir(route[i - 1], route[i])
		var d2 := _flat_dir(route[i], route[i + 1])
		if d1.length_squared() > 0.001 and d2.length_squared() > 0.001:
			var angle := atan2(d1.x * d2.y - d1.y * d2.x, d1.dot(d2))
			if absf(angle) > 0.52:
				turn_index = i
				turn_distance = acc
				turn_angle = angle
				break
		acc += _flat_length(route[i], route[i + 1])

	if turn_index < 0:
		next_instruction = "CONTINÚA %d m" % int(round(remaining))
		return

	var side := "DERECHA" if turn_angle > 0.0 else "IZQUIERDA"
	if absf(turn_angle) > 2.7:
		side = "VUELTA"
	if turn_distance < 7.0:
		next_instruction = "GIRA A LA %s AHORA" % side
	else:
		next_instruction = "GIRA A LA %s EN %d m" % [side, int(round(turn_distance))]


func _distance_to_route(p: Vector3) -> float:
	var best := INF
	for i in range(route.size() - 1):
		var a := Vector2(route[i].x, route[i].z)
		var b := Vector2(route[i + 1].x, route[i + 1].z)
		var q := Vector2(p.x, p.z)
		var ab := b - a
		var len_sq := ab.length_squared()
		var t := 0.0 if len_sq < 0.0001 else clampf((q - a).dot(ab) / len_sq, 0.0, 1.0)
		best = minf(best, (a + ab * t).distance_to(q))
	return best


func _flat_length(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()


func _route_length() -> float:
	var total := 0.0
	for i in range(route.size() - 1):
		total += _flat_length(route[i], route[i + 1])
	return total


func _flat_dir(a: Vector3, b: Vector3) -> Vector2:
	return Vector2(b.x - a.x, b.z - a.z).normalized()
