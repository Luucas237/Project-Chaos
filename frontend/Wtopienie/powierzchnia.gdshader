shader_type spatial;
// Wzór zależy od rodzaju powierzchni (kolejność jak w Powierzchnia.Typ).
uniform int typ = 0;
uniform vec3 kolor : source_color = vec3(0.5);
varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 a = abs(ln);
	vec2 uv = a.x > 0.5 ? lp.zy : (a.y > 0.5 ? lp.xz : lp.xy);
	vec3 k = kolor;
	if (typ == 1) { // papier: listwy shoji
		vec2 f = abs(fract(uv / vec2(1.0, 1.2)) - 0.5);
		k = mix(k, vec3(0.32, 0.2, 0.13), step(0.46, max(f.x, f.y)));
	} else if (typ == 2) { // cegła
		vec2 c = uv / vec2(0.8, 0.35);
		c.x += 0.5 * mod(floor(c.y), 2.0);
		vec2 f = abs(fract(c) - 0.5);
		k *= 0.88 + 0.24 * fract(sin(dot(floor(c), vec2(12.9, 78.2))) * 43758.5);
		k = mix(k, kolor * 0.45, step(0.45, max(f.x, f.y * 0.93)));
	} else if (typ == 4) { // neon
		EMISSION = kolor * (2.2 + 0.5 * sin(TIME * 9.0 + (lp.x + lp.y + lp.z) * 3.0));
	} else if (typ == 6) { // blacha falista
		k *= 0.8 + 0.3 * step(0.5, fract(uv.x * 2.5));
	} else if (typ == 7) { // tkanina
		k = mix(k, vec3(0.97, 0.93, 0.84), 1.0 - step(0.75, length(uv)));
	}
	ALBEDO = k;
	ROUGHNESS = 0.9;
}

void light() {
	float n = dot(NORMAL, LIGHT) * ATTENUATION;
	DIFFUSE_LIGHT += (step(0.05, n) * 0.65 + step(0.6, n) * 0.35) * LIGHT_COLOR / PI;
}
