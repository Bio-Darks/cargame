extends RefCounted
## Authored district plan for the city. The world is no longer one uniform
## procedural soup: each block belongs to a neighbourhood with its own
## architecture, lighting and road wear.

const Layout := preload("res://src/world/city_layout.gd")

const FINANCE := "finance"
const OLD_TOWN := "old_town"
const INDUSTRIAL := "industrial"
const RESIDENTIAL := "residential"
const PARK := "park"

# Rows are Z (north -> south), columns are X (west -> east).
const MAP := [
	["industrial", "industrial", "residential", "finance", "finance", "finance"],
	["industrial", "industrial", "residential", "finance", "finance", "finance"],
	["industrial", "old_town", "park", "residential", "park", "finance"],
	["old_town", "old_town", "residential", "park", "residential", "residential"],
	["old_town", "old_town", "residential", "residential", "residential", "residential"],
	["residential", "residential", "residential", "residential", "industrial", "industrial"],
]


static func district_at(cx: float, cz: float) -> String:
	var col := _nearest_index(cx)
	var row := _nearest_index(cz)
	return MAP[row][col]


static func district_at_world(x: float, z: float) -> String:
	return district_at(x, z)


static func wear_of(district: String) -> float:
	match district:
		FINANCE:
			return 0.12
		OLD_TOWN:
			return 0.78
		INDUSTRIAL:
			return 0.92
		PARK:
			return 0.20
		_:
			return 0.42


static func params(district: String) -> Dictionary:
	match district:
		FINANCE:
			return {
				"palette": [
					Color(0.090, 0.110, 0.150), Color(0.105, 0.125, 0.165),
					Color(0.075, 0.100, 0.140), Color(0.120, 0.140, 0.180),
					Color(0.080, 0.100, 0.130),
				],
				"height": 1.22,
				"base_h": 55.0,
				"spread": 1.25,
				"lit": Vector2(0.50, 0.70),
				"warm": Vector2(0.0, 0.26),
				"styles": [2, 2, 1, 2, 0],
				"setback": 0.55,
				"lowrise": 0.0,
				"neon": [
					Color(0.15, 0.75, 1.0), Color(0.35, 0.45, 1.0),
					Color(1.0, 0.30, 0.65), Color(0.2, 1.0, 0.75),
					Color(1.0, 0.72, 0.20), Color(0.65, 0.45, 1.0),
				],
				"shop": [
					Color(0.38, 0.58, 0.72), Color(0.68, 0.78, 0.88),
					Color(0.30, 0.55, 0.66), Color(0.62, 0.50, 0.38),
				],
			}
		OLD_TOWN:
			return {
				"palette": [
					Color(0.205, 0.145, 0.110), Color(0.180, 0.125, 0.095),
					Color(0.235, 0.175, 0.135), Color(0.160, 0.110, 0.085),
					Color(0.215, 0.160, 0.120),
				],
				"height": 0.82,
				"base_h": 18.0,
				"spread": 1.1,
				"lit": Vector2(0.30, 0.50),
				"warm": Vector2(0.70, 1.0),
				"styles": [3, 3, 1, 3, 3],
				"setback": 0.10,
				"lowrise": 0.5,
				"neon": [
					Color(1.0, 0.62, 0.18), Color(1.0, 0.28, 0.20),
					Color(1.0, 0.82, 0.45), Color(0.35, 0.90, 0.50),
					Color(0.90, 0.40, 0.30),
				],
				"shop": [
					Color(0.72, 0.52, 0.30), Color(0.62, 0.38, 0.30),
					Color(0.78, 0.66, 0.48), Color(0.42, 0.55, 0.40),
				],
			}
		INDUSTRIAL:
			return {
				"palette": [
					Color(0.150, 0.140, 0.120), Color(0.120, 0.140, 0.130),
					Color(0.180, 0.130, 0.100), Color(0.100, 0.110, 0.110),
					Color(0.160, 0.150, 0.100),
				],
				"height": 0.62,
				"base_h": 12.0,
				"spread": 0.55,
				"lit": Vector2(0.22, 0.40),
				"warm": Vector2(0.40, 0.75),
				"styles": [3, 3, 2, 1, 3],
				"setback": 0.0,
				"lowrise": 0.75,
				"neon": [
					Color(1.0, 0.55, 0.15), Color(0.20, 0.90, 0.55),
					Color(0.15, 0.75, 1.0), Color(1.0, 0.75, 0.28),
					Color(0.9, 0.35, 0.20),
				],
				"shop": [
					Color(0.55, 0.50, 0.40), Color(0.40, 0.52, 0.60),
					Color(0.62, 0.58, 0.45), Color(0.45, 0.60, 0.50),
				],
			}
		PARK:
			return {
				"palette": [Color(0.15, 0.18, 0.10)],
				"height": 0.0, "base_h": 0.0, "spread": 0.0,
				"lit": Vector2(0.2, 0.2), "warm": Vector2(0.5, 0.5),
				"styles": [0], "setback": 0.0, "lowrise": 1.0,
				"neon": [Color(1, 1, 1)], "shop": [Color(1, 1, 1)],
			}
		_:
			return {
				"palette": [
					Color(0.150, 0.145, 0.140), Color(0.130, 0.140, 0.160),
					Color(0.180, 0.160, 0.140), Color(0.120, 0.130, 0.140),
					Color(0.160, 0.140, 0.130),
				],
				"height": 0.92,
				"base_h": 26.0,
				"spread": 0.95,
				"lit": Vector2(0.32, 0.50),
				"warm": Vector2(0.30, 0.65),
				"styles": [0, 3, 1, 0],
				"setback": 0.28,
				"lowrise": 0.25,
				"neon": [
					Color(1.0, 0.60, 0.20), Color(0.25, 0.80, 1.0),
					Color(0.40, 1.0, 0.60), Color(1.0, 0.80, 0.35),
					Color(1.0, 0.40, 0.55),
				],
				"shop": [
					Color(0.55, 0.48, 0.38), Color(0.42, 0.55, 0.60),
					Color(0.62, 0.58, 0.45), Color(0.48, 0.58, 0.48),
				],
			}


static func _nearest_index(value: float) -> int:
	var best := 0
	var best_dist := INF
	for i in Layout.BLOCK_CENTERS.size():
		var d := absf(value - Layout.BLOCK_CENTERS[i])
		if d < best_dist:
			best_dist = d
			best = i
	return best
