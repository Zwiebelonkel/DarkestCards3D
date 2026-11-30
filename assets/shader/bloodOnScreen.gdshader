shader_type canvas_item;
render_mode unshaded;

// Refraction approach and noise adapted from Élie Michel's July 2017
// rain-on-glass shader (CC BY 3.0, https://creativecommons.org/licenses/by/3.0/).
// Changes: red absorption, impact-driven drops, gravity, rivulets and per-drop fade.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// Script advances age so offline pause freezes both gravity and fading.
const int MAX_DROPS = 48;
uniform vec4 drops[48]; // origin UV, radius in screen heights, age
uniform vec4 motion[48]; // fall speed, lifetime, shape seed, trail length
uniform vec4 blood_color : source_color = vec4(0.62, 0.008, 0.018, 0.90);
uniform float refraction_strength : hint_range(0.0, 2.0) = 0.85;
uniform float pixel_size : hint_range(1.0, 16.0, 1.0) = 6.0;

vec2 rand(vec2 c) {
	mat2 m = mat2(vec2(12.9898, 0.16180), vec2(78.233, 0.31415));
	return fract(sin(m * c) * vec2(43758.5453, 14142.1));
}

vec2 noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 weight = fract(p);
	weight = weight * weight * (3.0 - 2.0 * weight);
	return mix(mix(rand(cell), rand(cell + vec2(1.0, 0.0)), weight.x),
		mix(rand(cell + vec2(0.0, 1.0)), rand(cell + vec2(1.0)), weight.x), weight.y);
}

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	// Quantize the whole droplet, including silhouette, normals and refraction.
	vec2 pixel_step = SCREEN_PIXEL_SIZE * max(pixel_size, 1.0);
	vec2 pixel_uv = (floor(SCREEN_UV / pixel_step) + 0.5) * pixel_step;
	vec2 point = pixel_uv * aspect;
	float coverage = 0.0;
	vec3 tint = vec3(0.0);
	for (int i = 0; i < MAX_DROPS; i++) {
		vec4 drop = drops[i];
		if (drop.z <= 0.0) { continue; }
		vec4 flow = motion[i];
		float age = drop.w;
		float fall_time = max(age - 0.16, 0.0);
		float fall = flow.x * fall_time + 0.002 * fall_time * fall_time;
		// Slight sideways meander while the rounded drop slides down the glass.
		float sideways = sin(fall_time * 1.2 + flow.z) * min(fall_time, 1.0) * drop.z * 0.13;
		vec2 center = drop.xy * aspect + vec2(sideways, fall);
		float radius = drop.z * mix(0.35, 1.0, smoothstep(0.0, 0.075, age));
		float trail = min(fall, flow.w);
		vec2 local = point - center;
		// Skip expensive shape work outside this droplet and its thin streak.
		if (abs(local.x) > radius * 1.4 || local.y > radius * 1.6 || local.y < -trail - radius * 1.4) { continue; }
		vec2 displacement = (noise(point * 42.0 + flow.z) - 0.5) * 0.045;
		vec2 round_point = local / vec2(radius, radius * 1.22);
		// Narrower at the top, full rounded bead at the lower end; no spiky rim.
		round_point.x *= 1.0 + clamp(-round_point.y, 0.0, 1.0) * 0.22;
		round_point += displacement;
		float distance = length(round_point);
		float body = 1.0 - smoothstep(0.92, 1.02, distance);
		float along = clamp(-local.y / max(trail, 0.0001), 0.0, 1.0);
		float streak_width = radius * mix(0.24, 0.055, along);
		float streak = (1.0 - smoothstep(streak_width * 0.65, streak_width, abs(local.x)))
			* step(-trail, local.y) * step(local.y, 0.0)
			* (1.0 - smoothstep(0.65, 1.0, along)) * 0.58;
		float fade = 1.0 - smoothstep(flow.y * 0.30, flow.y, age);
		float alpha = max(body, streak) * fade * blood_color.a;
		float thickness = sqrt(max(1.0 - distance * distance, 0.0));
		vec3 normal = normalize(vec3(round_point, max(thickness, 0.16)));
		vec2 offset = normal.xy * radius / aspect * refraction_strength;
		// Clamp sampling to the viewport when a droplet reaches an edge.
		vec2 refracted_uv = (floor((pixel_uv - offset) / pixel_step) + 0.5) * pixel_step;
		vec3 behind = textureLod(screen_texture, clamp(refracted_uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
		vec3 absorption = exp(-vec3(0.40, 4.8, 4.3) * (0.45 + thickness * 0.55));
		vec3 wet_color = behind * absorption + blood_color.rgb * (0.06 + thickness * 0.18);
		float glint = pow(max(dot(normal, normalize(vec3(-0.45, -0.65, 0.75))), 0.0), 34.0);
		float rim = pow(1.0 - max(normal.z, 0.0), 3.0);
		wet_color += vec3(0.50, 0.29, 0.27) * glint + vec3(0.10, 0.025, 0.024) * rim;
		tint += wet_color * alpha * (1.0 - coverage);
		coverage += alpha * (1.0 - coverage);
	}
	if (coverage < 0.002) { discard; }
	COLOR = vec4(tint / max(coverage, 0.0001), coverage);
}
