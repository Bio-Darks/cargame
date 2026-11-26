shader_type sky;

uniform vec3 top_color = vec3(0.006, 0.012, 0.030);
uniform vec3 horizon_color = vec3(0.055, 0.048, 0.085);
uniform vec3 city_glow = vec3(0.34, 0.17, 0.11);
uniform vec3 moon_dir = vec3(-0.42, 0.30, -0.85);
uniform float moon_size = 0.99945;
uniform float star_density = 0.972;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);

	vec3 col = mix(horizon_color, top_color, pow(h, 0.30));

	// Warm light pollution hugging the horizon.
	float glow = pow(1.0 - h, 7.0);
	col += city_glow * glow * 0.55;

	// Stars, only above the city haze.
	vec2 sky_uv = vec2(atan(d.z, d.x) * 22.0, asin(clamp(d.y, -1.0, 1.0)) * 22.0);
	vec2 cell_id = floor(sky_uv);
	vec2 cell_uv = fract(sky_uv);
	float rnd = hash21(cell_id);
	vec2 star_pos = vec2(hash21(cell_id + 3.7), hash21(cell_id + 11.3)) * 0.7 + 0.15;
	float star_mask = step(star_density, rnd);
	float dist = length(cell_uv - star_pos);
	float star = star_mask * (1.0 - smoothstep(0.0, 0.11, dist)) * smoothstep(0.10, 0.45, h);
	float twinkle = 0.55 + 0.45 * sin(rnd * 62.0 + TIME * 1.7);
	col += vec3(0.75, 0.82, 1.0) * star * twinkle * 1.4;

	// Moon.
	vec3 md = normalize(moon_dir);
	float mdot = max(dot(d, md), 0.0);
	float disc = smoothstep(moon_size, moon_size + 0.00018, mdot);
	float halo = pow(mdot, 220.0) * 0.5 + pow(mdot, 18.0) * 0.10;
	col += vec3(1.0, 0.94, 0.82) * (disc * 4.5 + halo);

	// Thin, soft cloud bands lit by the city.
	float bands = sin(d.x * 7.0 + d.z * 4.0 + 1.7) * 0.5 + 0.5;
	float clouds = smoothstep(0.35, 0.95, bands * (1.0 - h)) * 0.05;
	col += vec3(0.22, 0.18, 0.25) * clouds;

	COLOR = col;
}
