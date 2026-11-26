extends RefCounted
## Small library of shared procedural materials, meshes and fonts.

const BUILDING_SHADER := preload("res://src/gfx/shaders/building.gdshader")
const NEON_SHADER := preload("res://src/gfx/shaders/neon.gdshader")
const ROAD_SHADER := preload("res://src/gfx/shaders/road.gdshader")
const SKY_SHADER := preload("res://src/gfx/shaders/sky.gdshader")
const LIGHT_POOL_SHADER := preload("res://src/gfx/shaders/light_pool.gdshader")
const BLOB_SHADOW_SHADER := preload("res://src/gfx/shaders/blob_shadow.gdshader")
const AssetRegistry := preload("res://src/gfx/asset_registry.gd")
const Layout := preload("res://src/world/city_layout.gd")

const FONT_NAMES := [
	"Bahnschrift SemiBold",
	"Bahnschrift",
	"Segoe UI Semibold",
	"Roboto Condensed",
	"DejaVu Sans",
	"sans-serif",
]

static var _building_material: ShaderMaterial
static var _road_material: ShaderMaterial
static var _sky_material: ShaderMaterial
static var _light_pool_material: ShaderMaterial
static var _blob_shadow_material: ShaderMaterial
static var _grass_material: StandardMaterial3D
static var _font_regular: SystemFont
static var _font_bold: SystemFont
static var _pbr_cache: Dictionary = {}
static var _pavement_material: StandardMaterial3D
static var _concrete_material: StandardMaterial3D
static var _foliage_cache: Dictionary = {}
static var _bark_material: StandardMaterial3D


static func plastic(color: Color, roughness := 0.5, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


static func emissive(color: Color, energy := 2.0, unshaded := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func glass(color := Color(0.015, 0.025, 0.04)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.05
	m.metallic = 0.75
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.06
	return m


static func glow_transparent(color: Color, alpha := 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	return m


static func building_material() -> ShaderMaterial:
	if _building_material == null:
		_building_material = ShaderMaterial.new()
		_building_material.shader = BUILDING_SHADER
		var facade := texture_set(AssetRegistry.TEX_FACADE)
		_building_material.set_shader_parameter("facade_albedo", facade["albedo"])
		_building_material.set_shader_parameter("facade_normal", facade["normal"])
		_building_material.set_shader_parameter("facade_roughness", facade["roughness"])
		_building_material.set_shader_parameter("wall_tex_scale", 0.11)
	return _building_material


static func texture_set(dir: String) -> Dictionary:
	if not _pbr_cache.has(dir):
		_pbr_cache[dir] = AssetRegistry.texture_set(dir)
	return _pbr_cache[dir]


static func hdri_texture() -> Texture2D:
	return AssetRegistry.hdri()


static func pavement_material() -> StandardMaterial3D:
	if _pavement_material == null:
		_pavement_material = _pbr_standard(
			texture_set(AssetRegistry.TEX_PAVERS),
			Color(0.72, 0.72, 0.75),
			0.72,
			0.82
		)
	return _pavement_material


static func concrete_material() -> StandardMaterial3D:
	if _concrete_material == null:
		_concrete_material = _pbr_standard(
			texture_set(AssetRegistry.TEX_FACADE),
			Color(0.46, 0.46, 0.48),
			0.28,
			0.7
		)
	return _concrete_material


static func _pbr_standard(set: Dictionary, tint: Color, uv_scale: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = set["albedo"]
	m.albedo_color = tint
	m.roughness = roughness
	m.metallic = 0.03
	m.normal_enabled = set["normal"] != null
	m.normal_texture = set["normal"]
	m.normal_scale = 0.8
	m.roughness_texture = set["roughness"]
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_enabled = set["ao"] != null
	m.ao_texture = set["ao"]
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = 0.5
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func foliage_material(texture_path: String, tint := Color(0.9, 1.0, 0.85)) -> StandardMaterial3D:
	var key := texture_path + "|" + str(tint)
	if _foliage_cache.has(key):
		return _foliage_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(texture_path)
	material.albedo_color = tint
	material.roughness = 0.88
	material.metallic = 0.0
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.34
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.emission_enabled = true
	material.emission = Color(0.020, 0.044, 0.020)
	material.emission_energy_multiplier = 0.9
	_foliage_cache[key] = material
	return material


static func bark_material() -> StandardMaterial3D:
	if _bark_material == null:
		_bark_material = plastic(Color(0.035, 0.027, 0.020), 0.92)
	return _bark_material


static func neon_material(energy := 3.2) -> ShaderMaterial:
	# New material per call so different neon groups can keep different
	# brightness levels (signs, roof beacons, street lamps...).
	var material := ShaderMaterial.new()
	material.shader = NEON_SHADER
	material.set_shader_parameter("energy", energy)
	return material


static func road_material() -> ShaderMaterial:
	if _road_material == null:
		_road_material = ShaderMaterial.new()
		_road_material.shader = ROAD_SHADER
		var asphalt := texture_set(AssetRegistry.TEX_ASPHALT)
		_road_material.set_shader_parameter("asphalt_albedo", asphalt["albedo"])
		_road_material.set_shader_parameter("asphalt_normal", asphalt["normal"])
		_road_material.set_shader_parameter("asphalt_roughness", asphalt["roughness"])
		_road_material.set_shader_parameter("asphalt_ao", asphalt["ao"])
		_road_material.set_shader_parameter("texture_scale", 0.22)
		_road_material.set_shader_parameter("pitch", Layout.PITCH)
		_road_material.set_shader_parameter("road_half", Layout.ROAD_HALF)
		_road_material.set_shader_parameter("city_extent", Layout.CITY_EXTENT)
		_road_material.set_shader_parameter("normal_strength", 0.8)
	return _road_material


static func sky_material() -> ShaderMaterial:
	if _sky_material == null:
		_sky_material = ShaderMaterial.new()
		_sky_material.shader = SKY_SHADER
	return _sky_material


static func light_pool_material() -> ShaderMaterial:
	if _light_pool_material == null:
		_light_pool_material = ShaderMaterial.new()
		_light_pool_material.shader = LIGHT_POOL_SHADER
	return _light_pool_material


static func blob_shadow_material() -> ShaderMaterial:
	if _blob_shadow_material == null:
		_blob_shadow_material = ShaderMaterial.new()
		_blob_shadow_material.shader = BLOB_SHADOW_SHADER
	return _blob_shadow_material


static func grass_material() -> StandardMaterial3D:
	if _grass_material == null:
		var noise := FastNoiseLite.new()
		noise.seed = 17
		noise.frequency = 0.06
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 4
		var noise_tex := NoiseTexture2D.new()
		noise_tex.noise = noise
		noise_tex.width = 256
		noise_tex.height = 256
		noise_tex.generate_mipmaps = true
		noise_tex.seamless = true
		var grass := StandardMaterial3D.new()
		grass.albedo_texture = noise_tex
		grass.albedo_color = Color(0.20, 0.36, 0.20)
		grass.roughness = 0.96
		grass.metallic = 0.0
		grass.emission_enabled = true
		grass.emission = Color(0.012, 0.030, 0.012)
		grass.emission_energy_multiplier = 1.0
		grass.uv1_triplanar = true
		grass.uv1_scale = Vector3(0.33, 0.33, 0.33)
		grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_grass_material = grass
	return _grass_material


static func ui_font(bold := false) -> SystemFont:
	if bold:
		if _font_bold == null:
			_font_bold = _make_font(700)
		return _font_bold
	if _font_regular == null:
		_font_regular = _make_font(400)
	return _font_regular


static func _make_font(weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(FONT_NAMES)
	f.font_weight = weight
	f.allow_system_fallback = true
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f


static func mesh_box(size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return mesh_instance(box, material)


static func mesh_instance(mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if material != null:
		mi.material_override = material
	return mi
