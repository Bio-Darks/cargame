extends Node3D
## Cyan holographic drop-off marker.

const MatLib := preload("res://src/gfx/material_library.gd")

var _t := 0.0
var _ring: Node3D
var _diamond: Node3D
var _label: Label3D
var _done := false


func _ready() -> void:
	_t = randf() * 10.0
	_build()


func configure(destination_name: String) -> void:
	if _label != null:
		_label.text = "DESTINO\n%s" % destination_name
		_label.font_size = 40


func _build() -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.5
	ring_mesh.outer_radius = 1.75
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 8
	_ring = MeshInstance3D.new()
	_ring.mesh = ring_mesh
	_ring.material_override = MatLib.glow_transparent(Color(0.18, 0.9, 1.0), 0.65)
	_ring.rotation.x = PI * 0.5
	_ring.position.y = 0.07
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	var inner := TorusMesh.new()
	inner.inner_radius = 0.8
	inner.outer_radius = 0.9
	inner.rings = 28
	inner.ring_segments = 8
	var inner_ring := MeshInstance3D.new()
	inner_ring.mesh = inner
	inner_ring.material_override = MatLib.glow_transparent(Color(0.3, 0.95, 1.0), 0.45)
	inner_ring.rotation.x = PI * 0.5
	inner_ring.position.y = 0.06
	inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inner_ring)

	var column_mesh := CylinderMesh.new()
	column_mesh.top_radius = 0.32
	column_mesh.bottom_radius = 1.1
	column_mesh.height = 6.0
	column_mesh.radial_segments = 20
	var column := MeshInstance3D.new()
	column.mesh = column_mesh
	column.material_override = MatLib.glow_transparent(Color(0.15, 0.85, 1.0), 0.085)
	column.position.y = 3.0
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(column)

	_diamond = Node3D.new()
	_diamond.position.y = 3.1
	add_child(_diamond)
	var gem := MatLib.mesh_box(
		Vector3(0.32, 0.32, 0.32),
		MatLib.emissive(Color(0.2, 0.9, 1.0), 4.5)
	)
	gem.rotation = Vector3(0.62, 0.0, 0.62)
	_diamond.add_child(gem)

	_label = Label3D.new()
	_label.text = "DESTINO"
	_label.font = MatLib.ui_font(true)
	_label.font_size = 54
	_label.pixel_size = 0.0060
	_label.modulate = Color(0.55, 0.95, 1.0)
	_label.outline_size = 16
	_label.outline_modulate = Color(0.0, 0.02, 0.04, 0.95)
	_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_label.position = Vector3(0, 3.9, 0)
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	_diamond.rotation.y += delta * 1.4
	_diamond.position.y = 3.1 + sin(_t * 2.1) * 0.12
	var pulse := 1.0 + sin(_t * 2.6) * 0.05
	_ring.scale = Vector3(pulse, 1.0, pulse)
	_label.position.y = 3.9 + sin(_t * 1.8) * 0.07


func complete() -> void:
	if _done:
		return
	_done = true
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.9, 1.9, 1.9), 0.3)
	tween.tween_callback(queue_free)
