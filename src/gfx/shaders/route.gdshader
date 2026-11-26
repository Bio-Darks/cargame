shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(0.18, 0.9, 1.0);
uniform float energy = 1.6;
uniform float flow = 1.2;

varying vec2 route_uv;

void vertex() {
	route_uv = UV;
}

void fragment() {
	// Dashes travel toward the destination; edges stay soft.
	float dash = step(0.32, fract(route_uv.x * 0.55 - TIME * flow));
	float edge = smoothstep(0.0, 0.22, route_uv.y) * smoothstep(1.0, 0.78, route_uv.y);
	ALBEDO = color * energy;
	ALPHA = (0.16 + dash * 0.8) * edge;
}
