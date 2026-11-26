shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.62, 0.32);
uniform float strength = 0.5;

varying vec2 uv;

void vertex() {
	uv = UV;
}

void fragment() {
	vec2 c = (uv - 0.5) * 2.0;
	float r = clamp(length(c), 0.0, 1.0);
	float falloff = pow(1.0 - r, 2.6);
	ALBEDO = color;
	ALPHA = falloff * strength;
}
