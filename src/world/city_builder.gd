extends Node3D
## Procedurally builds the night city: roads, blocks, towers, neon, lamps,
## rain, sky and the surrounding skyline.

const MatLib := preload("res://src/gfx/material_library.gd")
const Layout := preload("res://src/world/city_layout.gd")
const VegetationBuilder := preload("res://src/world/vegetation_builder.gd")
const StreetFurniture := preload("res://src/world/street_furniture.gd")
const PedestrianAmbience := preload("res://src/world/pedestrian_ambience.gd")

const PITCH := Layout.PITCH
const ROAD_HALF := Layout.ROAD_HALF
const BLOCK_SIZE := Layout.BLOCK_SIZE
const BLOCK_HALF := BLOCK_SIZE * 0.5
const WALL_LIMIT := Layout.WALL_LIMIT
const ROAD_LINES := Layout.ROAD_LINES
const BLOCK_CENTERS := Layout.BLOCK_CENTERS

var curb_points: Array[Vector3] = []
var _park_centers: Array[Vector3] = []

var _rng := RandomNumberGenerator.new()
var _collision_body: StaticBody3D
var _rain: GPUParticles3D
var _rain_focus := Vector3.ZERO

# Building records used to attach neon signs and roof lights.
var _building_records: Array[Dictionary] = []


func _ready() -> void:
	_rng.randomize()
	_build_environment()
	_build_ground()
	_collision_body = StaticBody3D.new()
	_collision_body.name = "CityCollision"
	_collision_body.collision_layer = 1
	_collision_body.collision_mask = 0
	add_child(_collision_body)
	_build_blocks()
	_build_buildings()
	_build_building_details()
	var quality := get_node_or_null("/root/Quality")
	var is_mobile: bool = quality != null and quality.is_mobile
	VegetationBuilder.build(self, _park_centers, _rng, is_mobile)
	StreetFurniture.build(self, _park_centers, curb_points, _rng, is_mobile)
	var walkers := PedestrianAmbience.new()
	walkers.name = "Pedestrians"
	add_child(walkers)
	_build_skyline()
	_build_lamps()
	_build_boundary()
	_build_intersection_lights()
	_build_rain()
	_build_reflection_probe()


func update_focus(focus: Vector3) -> void:
	_rain_focus = Vector3(focus.x, 16.0, focus.z)
	if _rain != null:
		_rain.global_position = _rain_focus


func random_curb_point() -> Vector3:
	return curb_points[_rng.randi_range(0, curb_points.size() - 1)]


func pick_destination(from: Vector3, min_distance := 85.0, max_distance := 280.0) -> Vector3:
	for attempt in 40:
		var p: Vector3 = curb_points[_rng.randi_range(0, curb_points.size() - 1)]
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d >= min_distance and d <= max_distance:
			return p
	var fallback: Vector3 = curb_points[_rng.randi_range(0, curb_points.size() - 1)]
	return fallback


# ---------------------------------------------------------------------------
# Environment / lighting
# ---------------------------------------------------------------------------

func _build_environment() -> void:
	var sky := Sky.new()
	var hdri := MatLib.hdri_texture()
	if hdri != null:
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = hdri
		panorama.energy_multiplier = 0.5
		sky.sky_material = panorama
	else:
		sky.sky_material = MatLib.sky_material()
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.09, 0.11, 0.17)
	env.ambient_light_energy = 1.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.background_energy_multiplier = 0.6

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.tonemap_white = 6.0

	env.glow_enabled = true
	env.glow_intensity = 0.92
	env.glow_strength = 1.0
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set("glow_levels/1", 0.0)
	env.set("glow_levels/2", 0.35)
	env.set("glow_levels/3", 0.8)
	env.set("glow_levels/4", 1.0)
	env.set("glow_levels/5", 0.75)
	env.set("glow_levels/6", 0.35)

	env.fog_enabled = true
	env.fog_light_color = Color(0.055, 0.065, 0.105)
	env.fog_light_energy = 0.55
	env.fog_density = 0.0095
	env.fog_sky_affect = 0.28
	env.fog_aerial_perspective = 0.4
	env.fog_height = 1.5
	env.fog_height_density = 0.08

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.rotation_degrees = Vector3(-42.0, 137.0, 0.0)
	moon.light_color = Color(0.48, 0.58, 0.86)
	moon.light_energy = 0.42
	moon.shadow_enabled = false
	moon.directional_shadow_max_distance = Layout.MOON_SHADOW_DISTANCE
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.shadow_blur = 2.2
	moon.shadow_bias = 0.06
	moon.shadow_normal_bias = 3.0
	add_child(moon)

	# Soft city bounce so that facades facing away from the moon are not black.
	var fill := DirectionalLight3D.new()
	fill.name = "CityFill"
	fill.rotation_degrees = Vector3(-18.0, -55.0, 0.0)
	fill.light_color = Color(0.55, 0.38, 0.30)
	fill.light_energy = 0.32
	fill.shadow_enabled = false
	add_child(fill)


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(700.0, 700.0)
	var ground := MeshInstance3D.new()
	ground.name = "WetAsphalt"
	ground.mesh = plane
	ground.material_override = MatLib.road_material()
	add_child(ground)


# ---------------------------------------------------------------------------
# Blocks and buildings
# ---------------------------------------------------------------------------

func _build_blocks() -> void:
	var walk_mat := MatLib.pavement_material()
	var plaza_mat := MatLib.pavement_material()
	var curb_mat := MatLib.concrete_material()

	for cx in BLOCK_CENTERS:
		for cz in BLOCK_CENTERS:
			var slab := MatLib.mesh_box(Vector3(BLOCK_SIZE, 0.18, BLOCK_SIZE), walk_mat)
			slab.position = Vector3(cx, 0.09, cz)
			slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(slab)

			_add_curbs(cx, cz, curb_mat)
			_add_curb_points(cx, cz)

			var roll := _rng.randf()
			var forced_park: bool = (is_equal_approx(cx, 31.0) and is_equal_approx(cz, 31.0)) \
				or (is_equal_approx(cx, -31.0) and is_equal_approx(cz, -31.0)) \
				or (is_equal_approx(cx, 93.0) and is_equal_approx(cz, -31.0))
			if forced_park or roll < 0.13:
				_add_park(cx, cz, plaza_mat)
			else:
				_add_block_buildings(cx, cz, roll < 0.34)


func _add_curbs(cx: float, cz: float, curb_mat: Material) -> void:
	var inset := BLOCK_HALF - 0.3
	var strips := [
		{"pos": Vector3(cx, 0.12, cz - inset), "size": Vector3(BLOCK_SIZE + 0.6, 0.24, 0.6)},
		{"pos": Vector3(cx, 0.12, cz + inset), "size": Vector3(BLOCK_SIZE + 0.6, 0.24, 0.6)},
		{"pos": Vector3(cx - inset, 0.12, cz), "size": Vector3(0.6, 0.24, BLOCK_SIZE + 0.6)},
		{"pos": Vector3(cx + inset, 0.12, cz), "size": Vector3(0.6, 0.24, BLOCK_SIZE + 0.6)},
	]
	for s in strips:
		var strip := MatLib.mesh_box(s["size"], curb_mat)
		strip.position = s["pos"]
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strip)


func _add_curb_points(cx: float, cz: float) -> void:
	var inset := 1.5
	var sides := 4
	for side in sides:
		for i in 3:
			var t := lerpf(-BLOCK_HALF + 6.0, BLOCK_HALF - 6.0, (float(i) + 0.5) / 3.0)
			t += _rng.randf_range(-2.4, 2.4)
			var p := Vector3.ZERO
			match side:
				0:
					p = Vector3(cx + t, 0.19, cz - BLOCK_HALF + inset)
				1:
					p = Vector3(cx + t, 0.19, cz + BLOCK_HALF - inset)
				2:
					p = Vector3(cx - BLOCK_HALF + inset, 0.19, cz + t)
				_:
					p = Vector3(cx + BLOCK_HALF - inset, 0.19, cz + t)
			curb_points.append(p)


func _add_park(cx: float, cz: float, plaza_mat: Material) -> void:
	var lawn := MatLib.mesh_box(Vector3(BLOCK_SIZE - 7.0, 0.05, BLOCK_SIZE - 7.0), MatLib.grass_material())
	lawn.position = Vector3(cx, 0.24, cz)
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lawn)
	var plaza := MatLib.mesh_box(Vector3(BLOCK_SIZE - 7.0, 0.08, BLOCK_SIZE - 7.0), plaza_mat)
	plaza.position = Vector3(cx, 0.22, cz)
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plaza)

	# Cross-shaped footpaths leave four green/planting quadrants.
	var path_mat := MatLib.concrete_material()
	var path_a := MatLib.mesh_box(Vector3(BLOCK_SIZE - 12.0, 0.06, 3.4), path_mat)
	path_a.position = Vector3(cx, 0.255, cz)
	path_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(path_a)
	var path_b := MatLib.mesh_box(Vector3(3.4, 0.06, BLOCK_SIZE - 12.0), path_mat)
	path_b.position = Vector3(cx, 0.255, cz)
	path_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(path_b)

	# A circular focal planting bed.
	var bed_mesh := CylinderMesh.new()
	bed_mesh.top_radius = 3.4
	bed_mesh.bottom_radius = 3.6
	bed_mesh.height = 0.35
	bed_mesh.radial_segments = 24
	var bed := MatLib.mesh_instance(bed_mesh, path_mat)
	bed.position = Vector3(cx, 0.35, cz)
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)

	_park_centers.append(Vector3(cx, 0.24, cz))


func _add_block_buildings(cx: float, cz: float, lowrise: bool) -> void:
	var palette := [
		Color(0.14, 0.155, 0.18),
		Color(0.18, 0.165, 0.16),
		Color(0.12, 0.14, 0.16),
		Color(0.20, 0.18, 0.15),
		Color(0.15, 0.14, 0.185),
		Color(0.105, 0.115, 0.13),
	]
	var center_distance := Vector2(cx, cz).length()
	var city_factor := clampf(1.0 - center_distance / 220.0, 0.0, 1.0)

	for ix in 2:
		for iz in 2:
			var bx := cx + (-9.5 if ix == 0 else 9.5) + _rng.randf_range(-0.5, 0.5)
			var bz := cz + (-9.5 if iz == 0 else 9.5) + _rng.randf_range(-0.5, 0.5)
			var w := _rng.randf_range(14.5, 19.0)
			var d := _rng.randf_range(14.5, 19.0)

			var h: float
			if lowrise:
				h = _rng.randf_range(4.5, 9.5)
			else:
				var base_h := lerpf(48.0, 12.0, clampf(center_distance / 220.0, 0.0, 1.0))
				h = base_h * _rng.randf_range(0.55, 1.35)
				if _rng.randf() < 0.12 * city_factor + 0.03:
					h *= 1.35

			var color: Color = palette[_rng.randi_range(0, palette.size() - 1)]
			color = color.lightened(_rng.randf_range(-0.02, 0.05))

			var record := {
				"pos": Vector3(bx, h * 0.5 + 0.18, bz),
				"size": Vector3(w, h, d),
				"height": h,
				"color": color,
				"block_x": cx,
				"block_z": cz,
			}
			_building_records.append(record)

			var shape := BoxShape3D.new()
			shape.size = Vector3(w, h, d)
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.position = record["pos"]
			_collision_body.add_child(collider)

			# A slightly thinner parapet strip breaks up the silhouette.
			if h > 10.0 and _rng.randf() < 0.4:
				var parapet := MatLib.mesh_box(
					Vector3(w * 0.35, 1.2, d * 0.35),
					MatLib.plastic(color.darkened(0.25), 0.7)
				)
				parapet.position = Vector3(bx, h + 0.78, bz)
				add_child(parapet)


func _build_buildings() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = box
	multimesh.instance_count = _building_records.size()

	for i in _building_records.size():
		var rec: Dictionary = _building_records[i]
		var size: Vector3 = rec["size"]
		var basis := Basis().scaled(size)
		var xform := Transform3D(basis, rec["pos"])
		multimesh.set_instance_transform(i, xform)
		multimesh.set_instance_color(i, rec["color"])
		multimesh.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0.0, 1.0))

	var inst := MultiMeshInstance3D.new()
	inst.name = "Buildings"
	inst.multimesh = multimesh
	inst.material_override = MatLib.building_material()
	inst.custom_aabb = AABB(Vector3(-260, 0, -260), Vector3(520, 120, 520))
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(inst)

	_build_neon_signs()
	_build_roof_lights()
	_build_shopfronts()


func _build_shopfronts() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var mullions: Array[Transform3D] = []
	var palette := [
		Color(0.62, 0.44, 0.22),
		Color(0.68, 0.56, 0.38),
		Color(0.32, 0.55, 0.68),
		Color(0.66, 0.30, 0.38),
		Color(0.38, 0.66, 0.46),
		Color(0.70, 0.42, 0.16),
	]

	for rec in _building_records:
		var pos: Vector3 = rec["pos"]
		var size: Vector3 = rec["size"]
		var bx: float = pos.x
		var bz: float = pos.z
		var cx: float = rec["block_x"]
		var cz: float = rec["block_z"]
		var h: float = rec["height"]
		if h < 5.0:
			continue
		var panel_y := 1.68
		# Ground-floor glazing only on the sides that face the surrounding street.
		var side_x := signf(bx - cx)
		var side_z := signf(bz - cz)
		if not is_zero_approx(side_x) and _rng.randf() < 0.7:
			var panel_w := size.z * _rng.randf_range(0.32, 0.52)
			var px: float = bx + side_x * (size.x * 0.5 + 0.07)
			var basis := Basis().scaled(Vector3(0.12, 2.3, panel_w))
			xforms.append(Transform3D(basis, Vector3(px, panel_y, bz)))
			colors.append(palette[_rng.randi_range(0, palette.size() - 1)])
			var n := maxi(1, int(panel_w / 1.8))
			for k in n:
				var offs := -panel_w * 0.5 + (float(k) + 0.5) * panel_w / float(n)
				var mb := Basis().scaled(Vector3(0.16, 2.3, 0.09))
				mullions.append(Transform3D(mb, Vector3(px + side_x * 0.05, panel_y, bz + offs)))
		if not is_zero_approx(side_z) and _rng.randf() < 0.7:
			var panel_w := size.x * _rng.randf_range(0.32, 0.52)
			var pz: float = bz + side_z * (size.z * 0.5 + 0.07)
			var basis := Basis().scaled(Vector3(panel_w, 2.3, 0.12))
			xforms.append(Transform3D(basis, Vector3(bx, panel_y, pz)))
			colors.append(palette[_rng.randi_range(0, palette.size() - 1)])
			var n := maxi(1, int(panel_w / 1.8))
			for k in n:
				var offs := -panel_w * 0.5 + (float(k) + 0.5) * panel_w / float(n)
				var mb := Basis().scaled(Vector3(0.09, 2.3, 0.16))
				mullions.append(Transform3D(mb, Vector3(bx + offs, panel_y, pz + side_z * 0.05)))

	_add_multimesh("Shopfronts", box, MatLib.neon_material(0.42), xforms, false, colors)
	var frame_mat := MatLib.plastic(Color(0.035, 0.04, 0.048), 0.55)
	_add_multimesh("ShopMullions", box, frame_mat, mullions, false)


func _build_neon_signs() -> void:
	var signs: Array[Dictionary] = []
	var neon_colors := [
		Color(1.0, 0.18, 0.45),
		Color(0.15, 0.75, 1.0),
		Color(1.0, 0.55, 0.12),
		Color(0.55, 0.35, 1.0),
		Color(0.2, 1.0, 0.6),
		Color(1.0, 0.7, 0.16),
	]

	for rec in _building_records:
		if _rng.randf() > 0.9:
			continue
		var pos: Vector3 = rec["pos"]
		var size: Vector3 = rec["size"]
		var h: float = rec["height"]
		var color: Color = neon_colors[_rng.randi_range(0, neon_colors.size() - 1)]
		var sign_height := _rng.randf_range(0.8, 1.8)
		var sign_width := _rng.randf_range(2.5, 6.0)
		var y := clampf(_rng.randf_range(4.0, 20.0), 3.0, maxf(4.0, h - 3.0))
		var basis := Basis()
		var pos_out := Vector3.ZERO
		var face := _pick_street_face(rec)
		match face:
			0:
				pos_out = Vector3(pos.x - size.x * 0.5 - 0.12, y, pos.z)
				basis = Basis().scaled(Vector3(0.18, sign_height, sign_width))
			1:
				pos_out = Vector3(pos.x + size.x * 0.5 + 0.12, y, pos.z)
				basis = Basis().scaled(Vector3(0.18, sign_height, sign_width))
			2:
				pos_out = Vector3(pos.x, y, pos.z - size.z * 0.5 - 0.12)
				basis = Basis().scaled(Vector3(sign_width, sign_height, 0.18))
			_:
				pos_out = Vector3(pos.x, y, pos.z + size.z * 0.5 + 0.12)
				basis = Basis().scaled(Vector3(sign_width, sign_height, 0.18))
		signs.append({"xform": Transform3D(basis, pos_out), "color": color})

		# Some signs get a small companion strip, like a second neon tube.
		if _rng.randf() < 0.35:
			var strip_y := y + sign_height * 0.5 + 0.35
			var strip_pos := pos_out + Vector3(0, strip_y - y, 0)
			var strip_size := Vector3(sign_width * 0.75, 0.10, 0.10)
			if face < 2:
				strip_size = Vector3(0.12, 0.10, sign_width * 0.75)
			signs.append({
				"xform": Transform3D(Basis().scaled(strip_size), strip_pos),
				"color": color.lightened(0.15),
			})

	# Bright shop signs near street level bring colour into the canyons.
	for rec in _building_records:
		if _rng.randf() > 0.8:
			continue
		var pos: Vector3 = rec["pos"]
		var size: Vector3 = rec["size"]
		var color: Color = neon_colors[_rng.randi_range(0, neon_colors.size() - 1)]
		var face := _pick_street_face(rec)
		var width := _rng.randf_range(3.5, 8.5)
		var height := _rng.randf_range(0.55, 1.15)
		var y := _rng.randf_range(2.9, 4.6)
		var pos_out := Vector3.ZERO
		var basis := Basis()
		match face:
			0:
				pos_out = Vector3(pos.x - size.x * 0.5 - 0.14, y, pos.z)
				basis = Basis().scaled(Vector3(0.2, height, width))
			1:
				pos_out = Vector3(pos.x + size.x * 0.5 + 0.14, y, pos.z)
				basis = Basis().scaled(Vector3(0.2, height, width))
			2:
				pos_out = Vector3(pos.x, y, pos.z - size.z * 0.5 - 0.14)
				basis = Basis().scaled(Vector3(width, height, 0.2))
			_:
				pos_out = Vector3(pos.x, y, pos.z + size.z * 0.5 + 0.14)
				basis = Basis().scaled(Vector3(width, height, 0.2))
		signs.append({"xform": Transform3D(basis, pos_out), "color": color})

	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = signs.size()
	for i in signs.size():
		mm.set_instance_transform(i, signs[i]["xform"])
		mm.set_instance_color(i, signs[i]["color"])

	var inst := MultiMeshInstance3D.new()
	inst.name = "NeonSigns"
	inst.multimesh = mm
	inst.material_override = MatLib.neon_material(1.45)
	inst.custom_aabb = AABB(Vector3(-260, 0, -260), Vector3(520, 120, 520))
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _pick_street_face(rec: Dictionary) -> int:
	var pos: Vector3 = rec["pos"]
	var bx: float = rec.get("block_x", 0.0)
	var bz: float = rec.get("block_z", 0.0)
	var options: Array[int] = []
	options.append(1 if pos.x - bx > 0.5 else 0)
	options.append(3 if pos.z - bz > 0.5 else 2)
	return options[_rng.randi_range(0, options.size() - 1)]


func _build_roof_lights() -> void:
	var points: Array[Transform3D] = []
	for rec in _building_records:
		var h: float = rec["height"]
		if h > 30.0 and _rng.randf() < 0.6:
			var pos: Vector3 = rec["pos"]
			var top := Vector3(pos.x, h + 0.18 + 0.8, pos.z)
			points.append(Transform3D(Basis().scaled(Vector3(0.35, 1.6, 0.35)), top))

	if points.is_empty():
		return

	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, points[i])
		mm.set_instance_color(i, Color(1.0, 0.08, 0.05))

	var inst := MultiMeshInstance3D.new()
	inst.name = "RoofLights"
	inst.multimesh = mm
	inst.material_override = MatLib.neon_material(1.9)
	inst.custom_aabb = AABB(Vector3(-260, 0, -260), Vector3(520, 140, 520))
	add_child(inst)


func _build_skyline() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var count := 42
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = box
	mm.instance_count = count

	var colors := [
		Color(0.07, 0.08, 0.10),
		Color(0.09, 0.085, 0.09),
		Color(0.06, 0.075, 0.09),
	]
	for i in count:
		var angle := _rng.randf_range(0.0, TAU)
		var radius := _rng.randf_range(230.0, 330.0)
		var x := cos(angle) * radius
		var z := sin(angle) * radius
		var w := _rng.randf_range(16.0, 34.0)
		var d := _rng.randf_range(16.0, 34.0)
		var h := _rng.randf_range(30.0, 85.0)
		var xform := Transform3D(
			Basis().scaled(Vector3(w, h, d)),
			Vector3(x, h * 0.5, z)
		)
		mm.set_instance_transform(i, xform)
		mm.set_instance_color(i, colors[_rng.randi_range(0, colors.size() - 1)])
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0.0, 1.0))

	var inst := MultiMeshInstance3D.new()
	inst.name = "Skyline"
	inst.multimesh = mm
	inst.material_override = MatLib.building_material()
	inst.custom_aabb = AABB(Vector3(-260, 0, -260), Vector3(520, 120, 520))
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


# ---------------------------------------------------------------------------
# Street furniture
# ---------------------------------------------------------------------------
func _build_lamps() -> void:
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.115
	pole_mesh.height = 4.8
	pole_mesh.radial_segments = 8
	pole_mesh.rings = 1
	poles.mesh = pole_mesh

	var bases := MultiMesh.new()
	bases.transform_format = MultiMesh.TRANSFORM_3D
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.16
	base_mesh.bottom_radius = 0.27
	base_mesh.height = 0.32
	base_mesh.radial_segments = 10
	bases.mesh = base_mesh

	var arms := MultiMesh.new()
	arms.transform_format = MultiMesh.TRANSFORM_3D
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(1.0, 0.07, 0.07)
	arms.mesh = arm_mesh

	var heads := MultiMesh.new()
	heads.transform_format = MultiMesh.TRANSFORM_3D
	heads.use_colors = true
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.72, 0.16, 0.34)
	heads.mesh = head_mesh

	var pole_xforms: Array[Transform3D] = []
	var base_xforms: Array[Transform3D] = []
	var arm_xforms: Array[Transform3D] = []
	var head_xforms: Array[Transform3D] = []
	var head_colors: Array[Color] = []
	var pool_xforms: Array[Transform3D] = []

	for line in ROAD_LINES:
		for axis in 2:
			var t := -180.0
			while t <= 180.0:
				var near_cross := false
				for other in ROAD_LINES:
					if absf(t - other) < 11.0:
						near_cross = true
						break
				if not near_cross:
					for side in [-1.0, 1.0]:
						var offset: float = side * (ROAD_HALF + 1.7)
						var base := Vector3(line + offset, 0.18, t) if axis == 0 else Vector3(t, 0.18, line + offset)
						pole_xforms.append(Transform3D(Basis(), base + Vector3(0, 2.4, 0)))
						base_xforms.append(Transform3D(Basis(), base + Vector3(0, 0.16, 0)))
						var head_pos := base + Vector3(-side * 0.35, 4.75, 0) if axis == 0 else base + Vector3(0, 4.75, -side * 0.35)
						head_xforms.append(Transform3D(Basis(), head_pos))

						var arm_basis := Basis()
						var arm_pos := base + Vector3(-side * 0.175, 4.62, 0) if axis == 0 else base + Vector3(0, 4.62, -side * 0.175)
						if axis == 0:
							arm_basis = Basis().scaled(Vector3(0.72, 1.0, 1.0))
						else:
							arm_basis = Basis(Vector3.UP, PI * 0.5).scaled(Vector3(0.72, 1.0, 1.0))
						arm_xforms.append(Transform3D(arm_basis, arm_pos))

						var warm := Color(1.0, 0.78, 0.48)
						if _rng.randf() < 0.2:
							warm = Color(1.0, 0.9, 0.75)
						head_colors.append(warm)

						var pool_basis := Basis().rotated(Vector3.RIGHT, -PI * 0.5)
						var pool_pos := base + Vector3(-side * 2.2, 0.02, 0) if axis == 0 else base + Vector3(0, 0.02, -side * 2.2)
						pool_xforms.append(Transform3D(pool_basis, pool_pos))
				t += 31.0

	var metal := MatLib.plastic(Color(0.05, 0.055, 0.065), 0.62, 0.35)
	_setup_multimesh("LampPoles", poles, pole_xforms, metal, false)
	_setup_multimesh("LampBases", bases, base_xforms, metal, false)
	_setup_multimesh("LampArms", arms, arm_xforms, metal, false)

	heads.instance_count = head_xforms.size()
	for i in head_xforms.size():
		heads.set_instance_transform(i, head_xforms[i])
		heads.set_instance_color(i, head_colors[i])
	var head_inst := MultiMeshInstance3D.new()
	head_inst.name = "LampHeads"
	head_inst.multimesh = heads
	head_inst.material_override = MatLib.neon_material(2.0)
	head_inst.custom_aabb = AABB(Vector3(-230, 0, -230), Vector3(460, 10, 460))
	head_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(head_inst)

	var pool_quad := QuadMesh.new()
	pool_quad.size = Vector2(12.5, 12.5)
	var pools := MultiMesh.new()
	pools.transform_format = MultiMesh.TRANSFORM_3D
	pools.mesh = pool_quad
	pools.instance_count = pool_xforms.size()
	for i in pool_xforms.size():
		pools.set_instance_transform(i, pool_xforms[i])
	var pool_inst := MultiMeshInstance3D.new()
	pool_inst.name = "LightPools"
	pool_inst.multimesh = pools
	pool_inst.material_override = MatLib.light_pool_material()
	pool_inst.custom_aabb = AABB(Vector3(-230, 0, -230), Vector3(460, 10, 460))
	pool_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool_inst)


func _setup_multimesh(name: String, mm: MultiMesh, xforms: Array[Transform3D], material: Material, cast_shadow: bool) -> void:
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = name
	inst.multimesh = mm
	inst.material_override = material
	inst.custom_aabb = AABB(Vector3(-230, 0, -230), Vector3(460, 10, 460))
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)



func _build_boundary() -> void:
	var wall_mat := MatLib.plastic(Color(0.06, 0.065, 0.075), 0.8)
	var strip_mat := MatLib.emissive(Color(1.0, 0.45, 0.1), 1.6)
	var length := WALL_LIMIT * 2.0 + 4.0
	var walls := [
		{"pos": Vector3(0, 1.1, -WALL_LIMIT), "size": Vector3(length, 2.2, 1.4)},
		{"pos": Vector3(0, 1.1, WALL_LIMIT), "size": Vector3(length, 2.2, 1.4)},
		{"pos": Vector3(-WALL_LIMIT, 1.1, 0), "size": Vector3(1.4, 2.2, length)},
		{"pos": Vector3(WALL_LIMIT, 1.1, 0), "size": Vector3(1.4, 2.2, length)},
	]
	for w in walls:
		var mesh := MatLib.mesh_box(w["size"], wall_mat)
		mesh.position = w["pos"]
		add_child(mesh)

		var strip := MatLib.mesh_box(
			Vector3(w["size"].x * 0.98, 0.08, w["size"].z * 0.98),
			strip_mat
		)
		strip.position = w["pos"] + Vector3(0, w["size"].y * 0.5 + 0.05, 0)
		add_child(strip)

		var shape := BoxShape3D.new()
		shape.size = Vector3(w["size"].x, 6.0, w["size"].z)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(w["pos"].x, 3.0, w["pos"].z)
		_collision_body.add_child(collider)


func _build_intersection_lights() -> void:
	var positions := [
		Vector3(0, 6.0, 0),
		Vector3(62, 6.0, 0),
		Vector3(-62, 6.0, 0),
		Vector3(0, 6.0, 62),
		Vector3(0, 6.0, -62),
		Vector3(31, 6.0, 31),
	]
	var max_lights := 6
	var quality := get_node_or_null("/root/Quality")
	if quality != null:
		max_lights = quality.intersection_lights
	for i in mini(positions.size(), max_lights):
		var p: Vector3 = positions[i]
		var light := OmniLight3D.new()
		light.position = p
		light.light_color = Color(1.0, 0.68, 0.4)
		light.light_energy = 2.4
		light.omni_range = 26.0
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		add_child(light)


func _build_reflection_probe() -> void:
	var quality := get_node_or_null("/root/Quality")
	if quality != null and not quality.reflection_probe:
		return
	var probe := ReflectionProbe.new()
	probe.name = "CityReflection"
	probe.position = Vector3(0, 36, 0)
	probe.size = Vector3(410, 90, 410)
	probe.max_distance = 450.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.box_projection = true
	probe.cull_mask = 1
	probe.interior = false
	add_child(probe)


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	var quality := get_node_or_null("/root/Quality")
	_rain.amount = quality.rain_amount if quality != null else 2400
	_rain.lifetime = 1.6
	_rain.preprocess = 1.2
	_rain.local_coords = false
	_rain.interpolate = true
	_rain.emitting = true
	_rain.visibility_aabb = AABB(Vector3(-55, -25, -55), Vector3(110, 60, 110))
	_rain.position = Vector3(0, 16, 0)

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(48.0, 2.0, 48.0)
	pm.direction = Vector3(0.08, -1.0, 0.03)
	pm.spread = 3.0
	pm.initial_velocity_min = 26.0
	pm.initial_velocity_max = 34.0
	pm.gravity = Vector3(1.4, -6.0, 0.4)
	pm.scale_min = 0.55
	pm.scale_max = 1.5
	pm.color = Color(0.75, 0.82, 1.0, 0.55)
	_rain.process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2(0.018, 0.62)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rain_mat.albedo_color = Color(0.55, 0.65, 0.9, 0.32)
	rain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rain_mat.disable_receive_shadows = true
	quad.material = rain_mat
	_rain.draw_pass_1 = quad
	add_child(_rain)


# ---------------------------------------------------------------------------
# Facade detail, street awnings and puddles
# ---------------------------------------------------------------------------

func _build_building_details() -> void:
	var bands: Array[Transform3D] = []
	var roof_units: Array[Transform3D] = []
	var awnings: Array[Transform3D] = []
	var awning_colors: Array[Color] = []
	var awning_palette := [
		Color(0.28, 0.06, 0.07),
		Color(0.06, 0.16, 0.12),
		Color(0.07, 0.12, 0.24),
		Color(0.30, 0.25, 0.16),
	]

	for rec in _building_records:
		var pos: Vector3 = rec["pos"]
		var size: Vector3 = rec["size"]
		var h: float = rec["height"]
		var base_y := pos.y - size.y * 0.5
		var floor_height := _rng.randf_range(2.9, 3.35)
		var floors := int((h - 4.0) / floor_height)
		for f in range(2, floors):
			var y := base_y + f * floor_height
			var s := Vector3(size.x + 0.16, 0.09, size.z + 0.16)
			bands.append(Transform3D(Basis().scaled(s), Vector3(pos.x, y, pos.z)))

		bands.append(Transform3D(
			Basis().scaled(Vector3(size.x + 0.34, 0.5, size.z + 0.34)),
			Vector3(pos.x, base_y + h + 0.25, pos.z)
		))

		if h > 16.0 and _rng.randf() < 0.72:
			for i in _rng.randi_range(1, 2):
				var uw := _rng.randf_range(1.4, 3.2)
				var ud := _rng.randf_range(1.2, 2.8)
				var uh := _rng.randf_range(0.8, 1.8)
				var ux := pos.x + _rng.randf_range(-size.x * 0.28, size.x * 0.28)
				var uz := pos.z + _rng.randf_range(-size.z * 0.28, size.z * 0.28)
				roof_units.append(Transform3D(
					Basis().scaled(Vector3(uw, uh, ud)),
					Vector3(ux, base_y + h + uh * 0.5, uz)
				))
			if _rng.randf() < 0.35:
				roof_units.append(Transform3D(
					Basis().scaled(Vector3(0.08, _rng.randf_range(1.5, 3.5), 0.08)),
					Vector3(pos.x + _rng.randf_range(-1.0, 1.0), base_y + h + 1.7, pos.z)
				))

		if h > 5.0 and _rng.randf() < 0.55:
			var face := _pick_street_face(rec)
			var y := _rng.randf_range(3.0, 3.8)
			var depth := _rng.randf_range(1.2, 1.7)
			var width := clampf(size.x * 0.55, 2.6, 5.5)
			var cen := Vector3.ZERO
			var sc := Vector3.ZERO
			match face:
				0:
					cen = Vector3(pos.x - size.x * 0.5 - depth * 0.5, y, pos.z)
					sc = Vector3(depth, 0.14, width)
				1:
					cen = Vector3(pos.x + size.x * 0.5 + depth * 0.5, y, pos.z)
					sc = Vector3(depth, 0.14, width)
				2:
					cen = Vector3(pos.x, y, pos.z - size.z * 0.5 - depth * 0.5)
					sc = Vector3(width, 0.14, depth)
				_:
					cen = Vector3(pos.x, y, pos.z + size.z * 0.5 + depth * 0.5)
					sc = Vector3(width, 0.14, depth)
			awnings.append(Transform3D(Basis().scaled(sc), cen))
			awning_colors.append(awning_palette[_rng.randi_range(0, awning_palette.size() - 1)])

	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_add_multimesh("FacadeBands", box, MatLib.plastic(Color(0.24, 0.245, 0.26), 0.68), bands, false)
	_add_multimesh("RoofUnits", box, MatLib.plastic(Color(0.095, 0.10, 0.115), 0.55, 0.15), roof_units, true)
	var awning_mat := MatLib.plastic(Color(1, 1, 1), 0.68)
	awning_mat.vertex_color_use_as_albedo = true
	_add_multimesh("Awnings", box, awning_mat, awnings, false, awning_colors)


func _add_multimesh(name: String, mesh: Mesh, material: Material, xforms: Array[Transform3D], cast_shadow: bool, colors: Array[Color] = []) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = name
	inst.multimesh = mm
	inst.material_override = material
	inst.custom_aabb = AABB(Vector3(-150, 0, -150), Vector3(300, 110, 300))
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
