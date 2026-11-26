extends RefCounted
## Single source of truth for the street grid. City, traffic, props, demo
## helpers and shaders all derive their coordinates from here.

const PITCH := 62.0
const ROAD_HALF := 7.0
const BLOCK_SIZE := 48.0
const WALL_LIMIT := 198.0
const CITY_EXTENT := 205.0
const MOON_SHADOW_DISTANCE := 140.0

# Seven north/south and seven east/west streets -> 6x6 blocks.
const ROAD_LINES := [-186.0, -124.0, -62.0, 0.0, 62.0, 124.0, 186.0]
const BLOCK_CENTERS := [-155.0, -93.0, -31.0, 31.0, 93.0, 155.0]
const CITY_HALF := 155.0


static func road_grid_lines() -> Array:
	return ROAD_LINES


static func is_near_intersection(value: float, threshold := 12.0) -> bool:
	for line in ROAD_LINES:
		if absf(value - line) < threshold:
			return true
	return false
