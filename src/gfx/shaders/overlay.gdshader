shader_type canvas_item;

uniform float vignette_strength = 0.62;
uniform float vignette_start = 0.30;
uniform float grain_amount = 0.0;
uniform vec3 warm_tint = vec3(0.055, 0.030, 0.018);
uniform vec3 cool_tint = vec3(0.012, 0.018, 0.038);

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 centered = SCREEN_UV - 0.5;
	float radius = length(centered * vec2(1.0, 0.85));
	float vig = smoothstep(vignette_start, 0.80, radius) * vignette_strength;

	float g = hash(floor(SCREEN_UV * vec2(960.0, 540.0)) + vec2(floor(TIME * 24.0)));
	float grain = (g - 0.5) * grain_amount;

	// Darken the corners with a subtle cool/warm split.
	vec3 tint = mix(cool_tint, warm_tint, 1.0 - smoothstep(0.15, 0.65, radius));
	float a = clamp(vig + grain * 0.35, 0.0, 1.0);
	COLOR = vec4(tint, a);
}
