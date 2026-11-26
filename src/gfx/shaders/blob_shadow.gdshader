shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float opacity = 0.55;
uniform vec2 squash = vec2(1.0, 0.62);

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float d = length(c * squash);
	float a = smoothstep(1.0, 0.15, d) * opacity;
	ALBEDO = vec3(0.0);
	ALPHA = a;
}
