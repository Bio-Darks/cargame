extends RefCounted
## Central registry for authored assets. Gameplay never hardcodes a model path:
## it asks the registry, which can be swapped for an art pack without touching
## the rest of the code.

const TAXI_GLB := "res://assets/models/vehicles/taxi/taxi.glb"
const TAXI_BLEND := "res://assets/models/vehicles/taxi/taxi.blend"
const PEDESTRIAN_GLB := "res://assets/models/actors/pedestrian.glb"

const HDRI_NIGHT := "res://assets/hdri/moonless_golf_2k.hdr"

const TEX_ASPHALT := "res://assets/textures/asphalt/"
const TEX_PAVERS := "res://assets/textures/pavers/"
const TEX_FACADE := "res://assets/textures/facade/"
const TEX_TREE_LEAVES := "res://assets/textures/foliage/tree_leaves.png"
const TEX_SHRUB := "res://assets/textures/foliage/shrub.png"

const PROP_SCENES := {
	"street_lamp": "res://assets/models/props/street_lamp_02/street_lamp_02_1k.gltf",
	"bench": "res://assets/models/props/modular_street_seating/modular_street_seating_1k.gltf",
	"dumpster": "res://assets/models/props/metal_trash_can/metal_trash_can_1k.gltf",
	"hydrant": "res://assets/models/props/fire_hydrant/fire_hydrant_1k.gltf",
	"planter": "res://assets/models/props/planter_box_03/planter_box_03_1k.gltf",
	"shrub": "res://assets/models/props/shrub_02/shrub_02_1k.gltf",
}


static func has(path: String) -> bool:
	return path != "" and ResourceLoader.exists(path)


static func load_scene(path: String) -> PackedScene:
	if not has(path):
		return null
	var res = load(path)
	return res as PackedScene


static func instantiate(path: String) -> Node:
	var packed := load_scene(path)
	if packed == null:
		return null
	return packed.instantiate()


static func load_texture(path: String) -> Texture2D:
	if not has(path):
		return null
	var res = load(path)
	if res is Texture2D:
		return res
	return null


static func texture_set(dir: String) -> Dictionary:
	return {
		"albedo": load_texture(dir + "diff.jpg"),
		"normal": load_texture(dir + "normal.jpg"),
		"roughness": load_texture(dir + "roughness.jpg"),
		"ao": load_texture(dir + "ao.jpg"),
	}


static func hdri() -> Texture2D:
	return load_texture(HDRI_NIGHT)
