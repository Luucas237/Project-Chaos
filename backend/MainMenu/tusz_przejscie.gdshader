shader_type canvas_item;
// Plama tuszu zalewa ekran od środka. postep: 0 = nic, 1 = wszystko.
uniform float postep : hint_range(0.0, 1.0) = 0.0;
uniform float proporcje = 1.777;
uniform vec3 kolor : source_color = vec3(0.07, 0.055, 0.11);
uniform vec3 brzeg : source_color = vec3(1.0, 0.25, 0.64);

float hasz(vec2 p) {
	// Na liczbach całkowitych, bo zaokrąglenia dawały uskoki na granicach komórek.
	uvec2 q = uvec2(ivec2(p));
	uint h = q.x * 374761393u + q.y * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h ^= h >> 16u;
	return float(h & 65535u) / 65535.0;
}

float szum(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasz(i), hasz(i + vec2(1.0, 0.0)), f.x),
		mix(hasz(i + vec2(0.0, 1.0)), hasz(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(proporcje, 1.0);
	float ksztalt = length(p) + (szum(p * 5.0 + 50.0) - 0.5) * 0.5 + (szum(p * 14.0 + 90.0) - 0.5) * 0.18;
	float promien = mix(-0.4, 1.5, postep);
	float plama = step(ksztalt, promien);
	float obwodka = step(ksztalt, promien + 0.025) - plama;
	COLOR = vec4(mix(kolor, brzeg, obwodka), max(plama, obwodka));
}
