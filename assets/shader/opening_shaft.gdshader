shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

varying vec2 circum;
varying float height;

void vertex() {
	circum = normalize(VERTEX.xz);
	height = VERTEX.y;
	float a = atan(circum.y, circum.x);
	float fold = height * 1.32 + 2.1 * sin(a * 3.0 + height * 0.13) + 0.7 * sin(a * 8.0 - height * 0.21);
	VERTEX.xz += circum * (0.25 * cos(fold) + 0.12 * sin(a * 7.0 + height * 0.35));
}

void fragment() {
	float a = atan(circum.y, circum.x);
	float fold = height * 1.32 + 2.1 * sin(a * 3.0 + height * 0.13) + 0.7 * sin(a * 8.0 - height * 0.21);
	float grain = sin(19.0 * a - height * 0.9 + 2.0 * sin(9.0 * a + height * 0.5));
	float ridge = 0.5 + 0.5 * cos(fold + 0.12 * grain);
	float flow = 0.5 + 0.5 * sin(a * 3.0 + height * 0.23 + sin(fold * 0.7) + TIME * 0.38);
	vec3 flesh = mix(vec3(0.024, 0.005, 0.028), vec3(0.26, 0.025, 0.081), ridge * ridge);
	vec3 glint = mix(vec3(0.60, 0.095, 0.15), vec3(0.018, 0.40, 0.38), smoothstep(0.20, 0.85, flow));
	float crest = pow(ridge, 8.0) * (0.63 + 0.37 * grain);
	float filaments = 0.5 + 0.5 * sin(41.0 * a + height * 1.7 + 3.0 * sin(fold) + 2.0 * grain);
	vec3 wall = flesh + glint * (0.85 * crest + 0.10 * pow(filaments, 5.0) * ridge);
	ALBEDO = wall * exp(-length(VERTEX) * 0.042);
}
