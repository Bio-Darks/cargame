shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float energy = 3.2;

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	ALBEDO = vcol.rgb * energy;
	ALPHA = vcol.a;
}
