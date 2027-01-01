shader_type spatial;
// Postać i wrogowie: ostre cienie jak w anime, a w ścianie płaski malunek tuszem.
uniform vec3 kolor : source_color = vec3(0.85, 0.66, 0.42);
uniform vec3 papier : source_color = vec3(0.96, 0.93, 0.85);
uniform vec3 blysk : source_color = vec3(1.0, 0.2, 0.15);
uniform float plaskosc : hint_range(0.0, 1.0) = 0.0;
uniform float wyblakniecie : hint_range(0.0, 1.0) = 0.0;
uniform float sila_blysku : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Najpierw znika nasycenie, potem kolor zamienia się w szkic z kreskowaniem.
	float szarosc = dot(kolor, vec3(0.3, 0.59, 0.11));
	vec3 k = mix(kolor, vec3(szarosc), smoothstep(0.1, 0.7, wyblakniecie));
	float kreska = step(0.72, fract((FRAGCOORD.x + FRAGCOORD.y) / 7.0));
	vec3 szkic = mix(papier, vec3(0.12), kreska);
	k = mix(k, szkic, smoothstep(0.7, 0.8, wyblakniecie));
	k = mix(k, blysk, sila_blysku);
	ALBEDO = k * (1.0 - plaskosc);
	EMISSION = k * plaskosc;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float n = dot(NORMAL, LIGHT) * ATTENUATION;
	DIFFUSE_LIGHT += (step(0.05, n) * 0.6 + step(0.55, n) * 0.4) * LIGHT_COLOR / PI;
}
