shader_type spatial;
varying vec3 bark_coord;
void vertex() { bark_coord = VERTEX; }
void fragment() {
	float a = atan(bark_coord.z,bark_coord.x);
	float stripe = sin(a*31.0 + 1.7*sin(bark_coord.y*2.1+a*5.0) + 0.67*sin(bark_coord.y*4.9-a*8.0));
	float ridge = smoothstep(-0.1,0.65,stripe);
	float grain = fract(sin(dot(floor(vec2(a*22.0,bark_coord.y*9.0)),vec2(19.45,83.36)))*4375.35);
	ALBEDO = mix(vec3(0.077,0.049,0.035), vec3(0.20,0.115,0.072), ridge*0.48+grain*0.52);
	ROUGHNESS = 0.95;
}
