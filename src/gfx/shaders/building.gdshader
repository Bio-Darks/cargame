shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float emission_energy = 0.80;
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

	float seed = vcustom.x;
	float style = vcustom.y * 3.0;
	float lit_ratio = clamp(vcustom.z, 0.05, 0.95);
	float warmth = clamp(vcustom.w, 0.0, 1.0);

	// Four window families: offices, tall apartments, wide modern bands and
	// small punched windows. Each building picks one from its custom data.
	vec2 win_scale = vec2(1.55, 2.15);
	vec2 win_cut = vec2(0.17, 0.22);
	if (style < 0.5) {
		win_scale = vec2(1.55, 2.15);
		win_cut = vec2(0.17, 0.22);
	} else if (style < 1.5) {
		win_scale = vec2(1.22, 2.65);
		win_cut = vec2(0.28, 0.16);
	} else if (style < 2.5) {
		win_scale = vec2(2.45, 1.85);
		win_cut = vec2(0.06, 0.27);
	} else {
		win_scale = vec2(1.28, 1.78);
		win_cut = vec2(0.29, 0.29);
	}

	float u = abs(wnrm.x) > 0.5 ? wpos.z : wpos.x;
	// Offset the grid per building so columns do not align across the city.
	vec2 cell = vec2(u / win_scale.x + seed * 4.7, (wpos.y - 0.2) / win_scale.y + seed * 1.9);
	vec2 id = floor(cell);
	vec2 f = fract(cell);

	// Signed-distance window mask: a single anti-aliased transition instead of
	// two overlapping smoothsteps, so grazing angles cannot create dark lines
	// inside a lit pane.
	vec2 win_half = vec2(0.5) - win_cut;
	vec2 sd2 = abs(f - 0.5) - win_half;
	float sd = max(sd2.x, sd2.y);
	float aa = max(max(fwidth(cell.x), fwidth(cell.y)), 0.0001) * 0.7;
	float window = (1.0 - smoothstep(-aa, aa, sd)) * vertical;

	vec3 base = vcol.rgb * 1.75;
	base *= 0.66 + facade_color * 1.60;
	vec3 albedo = base * (0.90 + hash21(id + seed * 3.1) * 0.20);
	albedo *= mix(0.78, 1.0, smoothstep(0.0, 9.0, wpos.y));
	albedo = mix(albedo, base * (0.6 + hash21(id) * 0.25), rooftop);

	// A pale stone sill under each window adds architecture without drawing
	// black frames over the glass.
	float sill_y = 1.0 - smoothstep(0.012, 0.03, abs(f.y - (win_cut.y - 0.02)));
	float sill_x = smoothstep(win_cut.x, win_cut.x + 0.02, f.x)
		* (1.0 - smoothstep(1.0 - win_cut.x - 0.02, 1.0 - win_cut.x, f.x));
	float sill = sill_y * sill_x * vertical * (1.0 - smoothstep(0.05, 0.20, aa));
	albedo = mix(albedo, base * 1.55, sill * 0.6);

	// Window interiors: some are fully lit, some dim. A soft vertical gradient
	// gives depth without drawing black lines over the lit panes.
	float h2 = hash21(id.yx * 1.73 + seed * 9.7);
	float h3 = hash21(id + 31.7 + seed * 11.0);
	float lit = step(1.0 - lit_ratio, h3) * window;

	// At distance, individual lit windows fade to the neighbourhood average,
	// which removes the "sparkling" flicker of sub-pixel windows.
	float far_fade = smoothstep(0.18, 0.72, aa);
	float lit_emission = mix(lit, lit_ratio * window, far_fade);

	vec3 warm = vec3(1.0, 0.55, 0.20);
	vec3 cool = vec3(0.45, 0.70, 1.0);
	vec3 window_color = mix(warm, cool, clamp(warmth + (h2 - 0.5) * 0.25, 0.0, 1.0));
	vec3 window_color_far = mix(warm, cool, warmth);

	float v = clamp((f.y - win_cut.y) / max(1.0 - 2.0 * win_cut.y, 0.01), 0.0, 1.0);
	float gradient = 0.62 + 0.38 * v;
	float intensity = (0.38 + h2 * 0.85) * emission_energy * gradient;
	float intensity_far = (0.38 + 0.5 * 0.85) * emission_energy * 0.8;
	float intensity_final = mix(intensity, intensity_far, far_fade);
	vec3 color_final = mix(window_color, window_color_far, far_fade);

	// Glass is never pure black: unlit panes keep a cool sheen, lit panes
	// carry a soft warm tint underneath the emission.
	vec3 glass = mix(vec3(0.10, 0.13, 0.17), color_final * (0.10 + h2 * 0.10), lit_emission);
	albedo = mix(albedo, glass, window * 0.8);

	ALBEDO = albedo;
	METALLIC = mix(0.05, 0.38, window);
	ROUGHNESS = mix(0.64, 0.16, window * 0.75);
	ROUGHNESS = mix(ROUGHNESS, facade_rough, 0.3 * (1.0 - window));
	EMISSION = color_final * lit_emission * intensity_final + glass * 0.05 + albedo * 0.08;

	// Warm bounce from the street lamps on the lower floors, fading with height.
	float street_bounce = smoothstep(16.0, 0.0, wpos.y) * 0.04;
	EMISSION += base * vec3(1.0, 0.62, 0.35) * street_bounce;
	NORMAL_MAP = facade_normal_tex;
	NORMAL_MAP_DEPTH = 0.24 * (1.0 - window);
}
