shader_type canvas_item;

uniform float strength = 0.55;

void fragment() {
	float a = (1.0 - smoothstep(0.0, 1.0, UV.y)) * strength;
	COLOR = vec4(0.004, 0.007, 0.015, a);
}
