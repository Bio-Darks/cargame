extends Control
## Compact north-up minimap: street grid, taxi heading and the active objective.
## Drawn in code so it scales with the HUD and costs almost nothing.

const Layout := preload("res://src/world/city_layout.gd")

const AMBER := Color(1.0, 0.73, 0.25)
const CYAN := Color(0.28, 0.88, 1.0)
const BG := Color(0.014, 0.019, 0.030, 1.0)
const ROAD := Color(0.32, 0.37, 0.47, 0.9)
const BORDER := Color(0.55, 0.58, 0.66, 0.5)

const RANGE_M := 96.0

var taxi: Node3D
var fares
var gps

var _time := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(148, 148)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(p_taxi: Node3D, p_fares, p_gps = null) -> void:
	taxi = p_taxi
	fares = p_fares
	gps = p_gps


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var focus := _taxi_pos()
	var range := RANGE_M
	if gps != null and gps.route.size() > 1:
		var min_x := INF
		var max_x := -INF
		var min_z := INF
		var max_z := -INF
		for point in gps.route:
			min_x = minf(min_x, point.x)
			max_x = maxf(max_x, point.x)
			min_z = minf(min_z, point.z)
			max_z = maxf(max_z, point.z)
		var tp := _taxi_pos()
		min_x = minf(min_x, tp.x)
		max_x = maxf(max_x, tp.x)
		min_z = minf(min_z, tp.z)
		max_z = maxf(max_z, tp.z)
		focus = Vector3((min_x + max_x) * 0.5, 0.0, (min_z + max_z) * 0.5)
		var span := maxf(max_x - min_x, max_z - min_z) + 70.0
		range = clampf(span * 0.5, RANGE_M, 320.0)
	var scale := minf(size.x, size.y) / (range * 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	_draw_grid(center, scale, focus)

	var objective: Dictionary = {}
	if fares != null:
		objective = fares.objective()
	var route_color: Color = objective.get("color", CYAN) if not objective.is_empty() else CYAN

	if gps != null and gps.route.size() > 1:
		var poly := PackedVector2Array()
		for point in gps.route:
			poly.append(_to_map(point, center, scale, focus))
		draw_polyline(poly, Color(0.01, 0.02, 0.03, 0.85), 5.0, true)
		draw_polyline(poly, Color(route_color, 0.95), 3.0, true)

	if fares != null:
		for person in fares.waiting:
			if person != null and is_instance_valid(person) and person.visible:
				draw_circle(_to_map(person.global_position, center, scale, focus), 2.6, Color(AMBER, 0.75))

	var taxi_map := _to_map(_taxi_pos(), center, scale, focus)

	if not objective.is_empty():
		var dest: Vector3 = objective.get("pos", Vector3.ZERO)
		var color: Color = objective.get("color", CYAN)
		var p := _to_map(dest, center, scale, focus)
		var clamped := false
		if p.distance_to(center) > size.x * 0.46:
			p = center + (p - center).normalized() * size.x * 0.46
			clamped = true
		if gps == null or gps.route.size() < 2 or clamped:
			draw_line(taxi_map, p, Color(color, 0.28), 2.0)
		var pulse := 1.0 + sin(_time * 4.0) * 0.18
		draw_circle(p, 5.0 * pulse, Color(color, 0.9))
		draw_arc(p, 9.0 * pulse, 0.0, TAU, 20, Color(color, 0.45), 1.5)

	if taxi != null and is_instance_valid(taxi):
		var forward: Vector3 = -taxi.global_transform.basis.z
		var dir := Vector2(forward.x, forward.z).normalized()
		var right := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([
			taxi_map + dir * 8.0,
			taxi_map - dir * 5.0 + right * 4.5,
			taxi_map - dir * 2.5,
			taxi_map - dir * 5.0 - right * 4.5,
		])
		draw_colored_polygon(tri, AMBER)

	draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 2.0)
	# North marker.
	draw_line(Vector2(center.x, 4.0), Vector2(center.x, 12.0), Color(AMBER, 0.8), 2.0)


func _draw_grid(center: Vector2, scale: float, focus: Vector3) -> void:
	var half_road: float = Layout.ROAD_HALF * scale
	for line in Layout.ROAD_LINES:
		var offset: float = (line - focus.x) * scale
		var x := center.x + offset
		draw_rect(Rect2(x - half_road, 0.0, half_road * 2.0, size.y), ROAD)
	for line in Layout.ROAD_LINES:
		var offset: float = (line - focus.z) * scale
		var y := center.y + offset
		draw_rect(Rect2(0.0, y - half_road, size.x, half_road * 2.0), ROAD)


func _taxi_pos() -> Vector3:
	if taxi != null and is_instance_valid(taxi):
		return taxi.global_position
	return Vector3.ZERO


func _to_map(world: Vector3, center: Vector2, scale: float, focus: Vector3) -> Vector2:
	return center + Vector2(world.x - focus.x, world.z - focus.z) * scale
