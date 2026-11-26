extends Node
## Global rendering quality switch. Keeps the cinematic look on desktop while
## giving mobile a sane footprint. Registered as the `Quality` autoload.

var is_mobile := false
var rain_amount := 2400
var shadow_atlas := 4096
var msaa := Viewport.MSAA_2X
var traffic_count := 14
var parked_count := 6
var intersection_lights := 6
var reflection_probe := true


func _ready() -> void:
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	_apply()


func _apply() -> void:
	if is_mobile:
		msaa = Viewport.MSAA_DISABLED
		shadow_atlas = 1024
		rain_amount = 1000
		traffic_count = 9
		parked_count = 3
		intersection_lights = 2
		reflection_probe = false
		Engine.max_fps = 60
	else:
		msaa = Viewport.MSAA_2X
		shadow_atlas = 2048
		rain_amount = 1700
		traffic_count = 14
		parked_count = 5
		intersection_lights = 4
		reflection_probe = true

	RenderingServer.directional_shadow_atlas_set_size(shadow_atlas, true)
	var viewport := get_viewport()
	if viewport != null:
		viewport.msaa_3d = msaa
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if is_mobile else Viewport.SCREEN_SPACE_AA_DISABLED
