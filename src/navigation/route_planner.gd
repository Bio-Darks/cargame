extends RefCounted
## Road-graph route planner built from the same grid the city uses. It returns
## a polyline that starts at the taxi and ends at the exact curb/passenger point.

const Layout := preload("res://src/world/city_layout.gd")

var _astar := AStar3D.new()
var _grid := 0


func _init() -> void:
	_grid = Layout.ROAD_LINES.size()
	for i in _grid:
		for j in _grid:
			var id := i * _grid + j
			_astar.add_point(id, Vector3(Layout.ROAD_LINES[i], 0.0, Layout.ROAD_LINES[j]))

	for i in _grid:
		for j in _grid:
			var id := i * _grid + j
			if i + 1 < _grid:
				_astar.connect_points(id, (i + 1) * _grid + j, true)
			if j + 1 < _grid:
				_astar.connect_points(id, i * _grid + (j + 1), true)


static func snap_to_road(p: Vector3) -> Vector3:
	var extent: float = Layout.CITY_EXTENT
	var best := p
	var best_dist := INF
	for line in Layout.ROAD_LINES:
		var dx := absf(p.x - line)
		if dx < best_dist:
			best_dist = dx
			best = Vector3(line, 0.0, clampf(p.z, -extent, extent))
	for line in Layout.ROAD_LINES:
		var dz := absf(p.z - line)
		if dz < best_dist:
			best_dist = dz
			best = Vector3(clampf(p.x, -extent, extent), 0.0, line)
	return best


func find_route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := snap_to_road(from)
	var finish := snap_to_road(to)

	# Same street: driving straight there is correct, no need to detour to an
	# intersection just to come back.
	if absf(start.x - finish.x) < 0.75 or absf(start.z - finish.z) < 0.75:
		return _clean(PackedVector3Array([from, finish, to]))

	var start_ids := _candidates(from, start)
	var end_ids := _candidates(to, finish)
	if start_ids.is_empty() or end_ids.is_empty():
		var start_id := _nearest_id(start)
		var end_id := _nearest_id(finish)
		var fallback := _astar.get_point_path(start_id, end_id)
		var out2 := PackedVector3Array([from])
		for p in fallback:
			out2.append(Vector3(p.x, 0.0, p.z))
		out2.append(finish)
		out2.append(Vector3(to.x, 0.0, to.z))
		return _clean(out2)

	# Try both intersections that bracket the taxi and the destination: the
	# nearest one can be behind us and produce silly U-turns.
	var best_path := PackedVector3Array()
	var best_total := INF
	for sid in start_ids:
		for eid in end_ids:
			var inter := _astar.get_point_path(sid, eid)
			if inter.is_empty():
				continue
			var total := from.distance_to(_astar.get_point_position(sid))
			total += _path_length(inter)
			total += _astar.get_point_position(eid).distance_to(to)
			if total < best_total:
				best_total = total
				best_path = inter

	if best_path.is_empty():
		return _clean(PackedVector3Array([from, finish, to]))

	var out := PackedVector3Array([from])
	for p in best_path:
		out.append(Vector3(p.x, 0.0, p.z))
	out.append(finish)
	out.append(Vector3(to.x, 0.0, to.z))
	return _clean(out)


func _candidates(point: Vector3, snapped: Vector3) -> Array:
	var axis := _snap_axis(point)
	var line := snapped.x if axis == 0 else snapped.z
	var found: Array = []
	for id in _astar.get_point_ids():
		var q := _astar.get_point_position(id)
		var value := q.x if axis == 0 else q.z
		if absf(value - line) < 0.5:
			found.append({"id": id, "d": Vector2(q.x - snapped.x, q.z - snapped.z).length()})
	found.sort_custom(func(a, b): return a["d"] < b["d"])
	var ids: Array = []
	for i in mini(2, found.size()):
		ids.append(found[i]["id"])
	return ids


func _snap_axis(p: Vector3) -> int:
	var best_axis := 0
	var best_dist := INF
	for line in Layout.ROAD_LINES:
		var dx := absf(p.x - line)
		if dx < best_dist:
			best_dist = dx
			best_axis = 0
	for line in Layout.ROAD_LINES:
		var dz := absf(p.z - line)
		if dz < best_dist:
			best_dist = dz
			best_axis = 1
	return best_axis


func _path_length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(path.size() - 1):
		total += Vector2(path[i + 1].x - path[i].x, path[i + 1].z - path[i].z).length()
	return total


func _nearest_id(p: Vector3) -> int:
	var best := 0
	var best_dist := INF
	for id in _astar.get_point_ids():
		var q := _astar.get_point_position(id)
		var d := Vector2(q.x - p.x, q.z - p.z).length_squared()
		if d < best_dist:
			best_dist = d
			best = id
	return best


func _clean(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in points:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.5:
			out.append(p)
	return out
