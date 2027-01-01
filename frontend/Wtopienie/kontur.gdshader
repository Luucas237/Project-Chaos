shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec3 kolor : source_color = vec3(0.05, 0.04, 0.08);
uniform float grubosc = 0.016;

void vertex() {
	VERTEX += NORMAL * grubosc;
}

void fragment() {
	ALBEDO = kolor;
}
