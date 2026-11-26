extends Node3D
## Glowing dashed route painted on the road. Rebuilt only when the route
## changes, so the per-frame cost is just the shader animation.

const ROUTE_SHADER := preload("res://src/gfx/shaders/route.gdshader")

const WIDTH := 0.62
const Y := 0.045

var _mesh := ImmediateMesh.new()
var _instance: MeshInstance3D


func _ready() -> void:
	_instance = MeshInstance3D.new()
	_instance.name = "RouteMesh"
	_instance.mesh = _mesh
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = ROUTE_SHADER
	_instance.material_override = material
	add_child(_instance)


func set_route(points: PackedVector3Array) -> void:
	_mesh.clear_surfaces()
	if points.size() < 2:
		_instance.visible = false
		return
	_instance.visible = true

	var flat := PackedVector3Array()
	for p in points:
		flat.append(Vector3(p.x, Y, p.z))

	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var travelled := 0.0
	for i in range(flat.size() - 1):
		var a := flat[i]
		var b := flat[i + 1]
		var segment := b - a
		var length := segment.length()
		if length < 0.08:
			continue
		var dir := segment / length
		var side := Vector3(-dir.z, 0.0, dir.x) * (WIDTH * 0.5)
		var u0 := travelled * 0.5
		var u1 := (travelled + length) * 0.5
		_quad(a - side, a + side, b + side, b - side, u0, u1)
		_joint(a, u0)
		_joint(b, u1)
		travelled += length
	_mesh.surface_end()


func set_color(color: Color) -> void:
	if _instance == null:
		return
	var material := _instance.material_override as ShaderMaterial
	if material != null:
		material.set_shader_parameter("color", color)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float) -> void:
	_vert(a, Vector2(u0, 0.0))
	_vert(b, Vector2(u0, 1.0))
	_vert(c, Vector2(u1, 1.0))
	_vert(a, Vector2(u0, 0.0))
	_vert(c, Vector2(u1, 1.0))
	_vert(d, Vector2(u1, 0.0))


func _joint(p: Vector3, u: float) -> void:
	var half := WIDTH * 0.5
	_vert(p + Vector3(-half, 0, -half), Vector2(u, 0.0))
	_vert(p + Vector3(-half, 0, half), Vector2(u, 1.0))
	_vert(p + Vector3(half, 0, half), Vector2(u, 1.0))
	_vert(p + Vector3(-half, 0, -half), Vector2(u, 0.0))
	_vert(p + Vector3(half, 0, half), Vector2(u, 1.0))
	_vert(p + Vector3(half, 0, -half), Vector2(u, 0.0))


func _vert(p: Vector3, uv: Vector2) -> void:
	_mesh.surface_add_vertex(p)
	_mesh.surface_set_uv(uv)
