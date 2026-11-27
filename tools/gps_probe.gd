extends Node
## Developer route probe: checks that the GPS never starts with a U-turn on the
## taxi's current street. Run with `-- --gpsprobe`.

const RoutePlanner := preload("res://src/navigation/route_planner.gd")


func _ready() -> void:
	var planner := RoutePlanner.new()
	_check(planner, "behind same road", Vector3(0, 0, 31), Vector3(0, 0, 90), Vector3(0, 0, -1))
	_check(planner, "ahead same road", Vector3(0, 0, 31), Vector3(0, 0, -40), Vector3(0, 0, -1))
	_check(planner, "behind cross street", Vector3(0, 0, 31), Vector3(62, 0, 90), Vector3(0, 0, -1))
	get_tree().quit()


func _check(planner, label: String, from: Vector3, to: Vector3, heading: Vector3) -> void:
	var route: PackedVector3Array = planner.find_route(from, to, heading)
	var length := 0.0
	for i in range(route.size() - 1):
		length += Vector2(route[i + 1].x - route[i].x, route[i + 1].z - route[i].z).length()
	var first := route[1] if route.size() > 1 else from
	var backwards := (first - from).dot(heading) < -0.5
	print("GPSPROBE ", label, " points=", route.size(), " length=", snappedf(length, 0.1),
		" first=", first, " backwards=", backwards)
