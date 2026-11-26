shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float window_scale_x = 1.55;
uniform float window_scale_y = 2.15;
uniform float window_cut_x = 0.17;
uniform float window_cut_y = 0.22;
uniform float lit_ratio = 0.34;
uniform float emission_energy = 0.9;
uniform sampler2D facade_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wall_tex_scale = 0.11;

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 vcol;
varying vec4 vcustom;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
	vcustom = INSTANCE_CUSTOM;
}

void fragment() {
	float vertical = 1.0 - step(0.5, abs(wnrm.y));
	float rooftop = step(0.5, wnrm.y);

	float wall_u = abs(wnrm.x) > 0.5 ? wpos.z : wpos.x;
	vec2 wall_uv = vec2(wall_u, wpos.y) * wall_tex_scale;
	vec3 facade_color = texture(facade_albedo, wall_uv).rgb;
	vec3 facade_normal_tex = texture(facade_normal, wall_uv).rgb;
	float facade_rough = texture(facade_roughness, wall_uv).r;

	// Project facade coordinates from world position so the window grid
	// stays consistent on every scaled building.
	float u = abs(wnrm.x) > 0.5 ? wpos.z : wpos.x;
	vec2 cell = vec2(u / window_scale_x, (wpos.y - 0.2) / window_scale_y);
	vec2 id = floor(cell);
	vec2 f = fract(cell);

	float wx = step(window_cut_x, f.x) * step(f.x, 1.0 - window_cut_x);
	float wy = step(window_cut_y, f.y) * step(f.y, 1.0 - window_cut_y);
	float window = wx * wy * vertical;

	// A thin crossbar turns each window into four panes.
	float bar_x = step(0.485, f.x) * step(f.x, 0.515);
	float bar_y = step(0.48, f.y) * step(f.y, 0.52);
	float crossbar = max(bar_x, bar_y) * window;
	window *= 1.0 - crossbar * 0.92;

	float seed = vcustom.x;
	float h1 = hash21(id + vec2(seed * 17.3, seed * 5.1));
	float h2 = hash21(id.yx * 1.73 + seed * 9.7);
	float h3 = hash21(id + 31.7);

	float lit = step(1.0 - lit_ratio, h3) * window;
	vec3 warm = vec3(1.0, 0.55, 0.20);
	vec3 cool = vec3(0.45, 0.70, 1.0);
	vec3 window_color = mix(warm, cool, step(0.62, h2));
	float intensity = (0.35 + h2 * 0.9) * emission_energy;

	vec3 base = vcol.rgb;
	// Concrete tile texture multiplies the per-building tint.
	base *= 0.62 + facade_color * 1.15;
	// Concrete grime and per-floor variation.
	float grime = hash21(vec2(id.y, 3.0)) * 0.12;
	vec3 albedo = base * (0.82 + h1 * 0.28 - grime);
	albedo *= mix(0.62, 1.0, smoothstep(0.0, 7.0, wpos.y));

	// Dark glass in unlit windows, and a subtle reflective sheen.
	albedo = mix(albedo, vec3(0.02, 0.035, 0.05), window * 0.85);
	float roof = rooftop * (0.55 + h1 * 0.25);
	albedo = mix(albedo, base * roof, rooftop);

	ALBEDO = albedo;
	METALLIC = mix(0.05, 0.45, window);
	ROUGHNESS = mix(0.62, 0.14, window * 0.8);
	ROUGHNESS = mix(ROUGHNESS, facade_rough, 0.3 * (1.0 - window));
	EMISSION = window_color * lit * intensity;
	NORMAL_MAP = facade_normal_tex;
	NORMAL_MAP_DEPTH = 0.28 * (1.0 - window);

	// Faint ground-floor shop glow on some facades.
	float shopfront = (1.0 - step(3.4, wpos.y)) * window * step(0.55, h1) * vertical;
	EMISSION += vec3(1.0, 0.5, 0.18) * shopfront * 0.45;
}
