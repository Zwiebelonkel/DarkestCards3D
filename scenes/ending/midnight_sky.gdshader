shader_type sky;
void sky() {
	vec3 dir = EYEDIR;
	float h = max(dir.y, 0.0);
	vec3 col = mix(vec3(0.024,0.039,0.074), vec3(0.003,0.006,0.023), smoothstep(0.0,0.65,h));
	vec3 moon_dir = normalize(vec3(-0.22,0.29,-1.0));
	float d = distance(dir, moon_dir);
	col += vec3(0.13,0.17,0.24) * exp(-d * 30.0);
	col += vec3(0.78,0.84,0.86) * (1.0 - smoothstep(0.019,0.022,d));
	vec2 p = SKY_COORDS * vec2(920.0,460.0);
	float seed = fract(sin(dot(floor(p),vec2(12.71,71.13))) * 4375.54);
	float star = step(0.9935,seed) * (1.0 - smoothstep(0.1,0.42,length(fract(p)-0.5)));
	COLOR = col + star * smoothstep(0.025,0.27,h) * vec3(0.46,0.52,0.64);
}
