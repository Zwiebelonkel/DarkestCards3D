shader_type spatial;
render_mode cull_disabled;
varying vec2 pavement;
void vertex() {
	pavement = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	vec2 grain = floor(pavement * 23.0);
	float grit = fract(sin(dot(mod(grain, vec2(387.0)),vec2(12.9898,78.233))) * 4375.5453);
	ALBEDO = mix(vec3(0.045,0.055,0.067), vec3(0.068,0.079,0.088), grit);
	ROUGHNESS = 0.85;
	SPECULAR = 0.20;
}

void light() {
	float lambert = max(dot(NORMAL, LIGHT), 0.0);
	float illumination = LIGHT_IS_DIRECTIONAL ? lambert : 0.25 + 0.75 * lambert;
	DIFFUSE_LIGHT += illumination * LIGHT_COLOR * ATTENUATION / PI;
}
