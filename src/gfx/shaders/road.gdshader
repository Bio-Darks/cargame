shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float pitch = 62.0;
uniform float road_half = 7.0;
uniform vec3 asphalt : source_color = vec3(0.140, 0.145, 0.160);
uniform vec3 asphalt_worn : source_color = vec3(0.14, 0.145, 0.16);
uniform vec3 line_color : source_color = vec3(0.62, 0.53, 0.28);
uniform vec3 white_line : source_color = vec3(0.50, 0.55, 0.64);
uniform float city_extent = 205.0;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_ao : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_map : filter_linear, repeat_disable;
uniform float texture_scale = 0.17;
uniform float normal_strength = 0.7;
uniform vec3 asphalt_tint : source_color = vec3(0.85, 0.85, 0.90);

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float band(float d, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - aa, half_width + aa, d);
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 tuv = p * texture_scale;
	vec3 tex_albedo = texture(asphalt_albedo, tuv).rgb;
	vec3 tex_normal = texture(asphalt_normal, tuv).rgb;
	float tex_rough = texture(asphalt_roughness, tuv).r;
	float tex_ao = texture(asphalt_ao, tuv).r;

	vec2 wuv = clamp((p + vec2(city_extent)) / (city_extent * 2.0), 0.0, 1.0);
	vec4 wear_data = texture(wear_map, wuv);
	float district_wear = wear_data.r;
	float district_grime = wear_data.g;
	float pothole_density = wear_data.b;

	// Distance to the nearest street center line on each axis.
	float gx = abs(fract(p.x / pitch + 0.5) - 0.5) * pitch;
	float gz = abs(fract(p.y / pitch + 0.5) - 0.5) * pitch;

	float on_x_road = 1.0 - step(road_half, gx); // street running along Z
	float on_z_road = 1.0 - step(road_half, gz); // street running along X
	float road = max(on_x_road, on_z_road);
	float intersection = on_x_road * on_z_road;

	// Keep paint inside the block grid.
	float in_city = (1.0 - step(city_extent, abs(p.x))) * (1.0 - step(city_extent, abs(p.y)));

	// Dashed centre lines.
	float center_z = band(gx, 0.15, 0.05) * step(road_half + 5.2, gz);
	float center_x = band(gz, 0.15, 0.05) * step(road_half + 5.2, gx);
	float dash_z = step(mod(p.y, 9.0), 4.5);
	float dash_x = step(mod(p.x, 9.0), 4.5);

	// Dashed white lane dividers.
	float lane_z = band(abs(gx - 3.45), 0.09, 0.04) * step(road_half + 5.2, gz);
	float lane_x = band(abs(gz - 3.45), 0.09, 0.04) * step(road_half + 5.2, gx);

	// Solid edge lines.
	float edge_z = band(abs(gx - (road_half - 0.55)), 0.08, 0.04) * step(road_half + 5.2, gz);
	float edge_x = band(abs(gz - (road_half - 0.55)), 0.08, 0.04) * step(road_half + 5.2, gx);

	// Zebra crossings next to every intersection.
	float cross_z_zone = step(road_half + 0.7, gz) * (1.0 - step(road_half + 4.2, gz)) * (1.0 - step(road_half - 1.0, gx));
	float cross_z = cross_z_zone * step(fract(gz * 0.85), 0.52);
	float cross_x_zone = step(road_half + 0.7, gx) * (1.0 - step(road_half + 4.2, gx)) * (1.0 - step(road_half - 1.0, gz));
	float cross_x = cross_x_zone * step(fract(gx * 0.85), 0.52);

	float paint = max(max(center_z * dash_z, center_x * dash_x), max(lane_z * dash_z, lane_x * dash_x));
	float white_paint = max(max(edge_z, edge_x), max(cross_z, cross_x));
	float yellow_paint = max(center_z * dash_z, center_x * dash_x) * step(0.02, road);

	// Wet, grimy asphalt.
	float grain = vnoise(p * 1.7);
	float fine_grain = vnoise(p * 17.0);
	float coarse = vnoise(p * 0.16);
	float puddle = smoothstep(0.62, 0.92, vnoise(p * 0.21 + vec2(13.0, 7.0)));
	float brightness = 0.72 + grain * 0.55;
	vec3 tex_col = tex_albedo * asphalt_tint;
	vec3 albedo = mix(asphalt, tex_col, 0.55) * brightness * (0.90 + fine_grain * 0.20);
	albedo *= mix(1.0, tex_ao, 0.6);

	// Darker polished tyre tracks on each side of the centre line.
	float track_z = band(abs(gx - 2.05), 0.72, 0.5) * on_x_road * (1.0 - intersection);
	float track_x = band(abs(gz - 2.05), 0.72, 0.5) * on_z_road * (1.0 - intersection);
	albedo *= 1.0 - max(track_z, track_x) * 0.16;

	// Slightly darker, dirtier near the gutters.
	float gutter = smoothstep(road_half - 1.3, road_half, max(gx * on_x_road, gz * on_z_road));
	albedo *= mix(1.0, 0.62, gutter);
	albedo *= mix(1.0, 0.90, district_wear);

	// ---------------------------------------------------------------
	// Street decay: pale aggregate, tar cracks, patches and potholes.
	// ---------------------------------------------------------------
	// Small white stones exposed in the asphalt.
	vec2 speck_cell = p * 4.0;
	vec2 speck_id = floor(speck_cell);
	vec2 speck_f = fract(speck_cell) - 0.5;
	vec2 speck_off = vec2(hash21(speck_id + 1.7), hash21(speck_id + 4.3)) - 0.5;
	float speck = (1.0 - smoothstep(0.05, 0.13, length(speck_f - speck_off * 0.55)))
		* step(0.95, hash21(speck_id));
	speck *= 0.35 + district_wear * 0.65;
	albedo = mix(albedo, vec3(0.70, 0.69, 0.65), speck * 0.60);

	// Patches where the top layer has worn away reveal pale aggregate.
	float exposed = smoothstep(0.55, 0.82, vnoise(p * 0.28 + vec2(61.0, 5.0)))
		* (0.20 + district_wear * 0.60);
	albedo = mix(albedo, albedo * 1.35 + vec3(0.012), exposed * 0.35);

	// Thin tar cracks, stronger in the old town and industrial blocks.
	float crack_a = 1.0 - abs(vnoise(p * 0.72 + vec2(4.3, 9.1)) * 2.0 - 1.0);
	crack_a = pow(crack_a, 14.0);
	float crack_b = 1.0 - abs(vnoise(p * 2.4 + vec2(21.0, 3.0)) * 2.0 - 1.0);
	crack_b = pow(crack_b, 18.0);
	float crack = clamp(crack_a * 0.9 + crack_b * 0.55, 0.0, 1.0)
		* smoothstep(0.30, 0.72, district_wear);
	albedo = mix(albedo, albedo * 0.35, crack);
	float crack_soft = pow(1.0 - abs(vnoise(p * 0.72 + vec2(4.3, 9.1)) * 2.0 - 1.0), 5.0)
		* smoothstep(0.38, 0.78, district_wear);
	albedo = mix(albedo, albedo * 1.30 + vec3(0.009), crack_soft * 0.22);

	// Broad repaired/tarred areas.
	float tar = smoothstep(0.63, 0.74, vnoise(p * 0.11 + vec2(51.0, 17.0)))
		* smoothstep(0.25, 0.65, district_wear);
	albedo = mix(albedo, albedo * 0.82 + vec3(0.006), tar * 0.35);

	// Potholes: dark bowl with a pale broken rim.
	vec2 hole_cell = p * 0.55 + vec2(3.0, 7.0);
	vec2 hole_id = floor(hole_cell);
	vec2 hole_f = fract(hole_cell) - 0.5;
	vec2 hole_off = vec2(hash21(hole_id + 1.1), hash21(hole_id + 6.3)) - 0.5;
	float hole_dist = length(hole_f - hole_off * 0.4);
	float pothole = (1.0 - smoothstep(0.09, 0.16, hole_dist))
		* step(0.988 - pothole_density * 0.05, hash21(hole_id + 2.9));
	pothole *= smoothstep(0.32, 0.72, district_wear);
	float hole_rim = smoothstep(0.09, 0.12, hole_dist)
		* (1.0 - smoothstep(0.17, 0.22, hole_dist)) * pothole;
	albedo = mix(albedo, albedo * 0.16, pothole);
	albedo += vec3(0.055, 0.053, 0.050) * hole_rim;

	// Oil and grime in industrial streets.
	float oil = smoothstep(0.70, 0.92, vnoise(p * 0.24 + vec2(91.0, 33.0)))
		* smoothstep(0.45, 0.85, district_grime);
	albedo *= 1.0 - oil * 0.30;

	// Faded, chipped paint in deteriorated districts.
	float paint_strength = clamp(1.0 - district_wear * 0.72, 0.15, 1.0);
	float paint_chip = smoothstep(0.58, 0.74, vnoise(p * 2.7 + vec2(33.0, 8.0)));
	paint_strength *= mix(1.0, paint_chip, 0.40 * district_wear);

	albedo = mix(albedo, line_color, yellow_paint * in_city * road * 0.95 * paint_strength);
	albedo = mix(albedo, white_line, white_paint * in_city * road * 0.90 * paint_strength);

	float paint_mask = max(yellow_paint, white_paint) * in_city * road;
	float wear = vnoise(p * 6.0) * 0.25;
	// Damp sheen only: keep the base asphalt matte so no black glass patches.
	ROUGHNESS = mix(0.68, 0.50, puddle);
	ROUGHNESS = mix(ROUGHNESS, tex_rough, 0.30);
	ROUGHNESS = mix(ROUGHNESS, 0.46, paint_mask * paint_strength);
	ROUGHNESS = mix(ROUGHNESS, 0.95, pothole);
	ROUGHNESS = mix(ROUGHNESS, 0.58, oil * 0.5);
	ROUGHNESS = mix(ROUGHNESS, 0.42, speck * 0.6);
	ROUGHNESS = mix(ROUGHNESS, 0.18, crack * 0.7);
	ALBEDO = albedo * mix(1.0, 0.74, paint_mask * wear);
	METALLIC = 0.04;
	SPECULAR = 0.45;
	NORMAL_MAP = tex_normal;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - paint_mask * 0.75);

	// The world fades into darkness outside the block grid.
	float edge = max(abs(p.x), abs(p.y));
	float outside = smoothstep(city_extent * 0.85, city_extent * 1.3, edge);
	ALBEDO *= mix(1.0, 0.10, outside);
	ROUGHNESS = mix(ROUGHNESS, 0.55, outside);
	SPECULAR = mix(SPECULAR, 0.1, outside);
}
