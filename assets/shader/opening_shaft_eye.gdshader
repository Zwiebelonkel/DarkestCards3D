shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D eye_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform mat3 model_to_eye = mat3(1.0);
instance uniform float palette_offset = 0.0;
varying flat vec3 iris_color;
varying vec3 eye_normal;

void vertex() {
	// The source GLB's mesh has its own pivot rotation. Apply it before aiming +Z.
	vec3 forward = normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), forward));
	mat3 facing = mat3(right, cross(forward, right), forward);
	mat3 wall_basis = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	VERTEX = transpose(wall_basis) * facing * model_to_eye * VERTEX;
	eye_normal = facing * model_to_eye * NORMAL;
	float hue = fract(INSTANCE_CUSTOM.x + palette_offset);
	iris_color = mix(vec3(0.035), vec3(1.0), clamp(abs(fract(hue + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0));
}

void fragment() {
	vec3 original = texture(eye_texture, UV).rgb;
	// Recolour the original green iris fibers, preserving the veins, pupil and glints.
	float green = original.g - max(original.r, original.b);
	vec3 color = mix(original, iris_color * original.g, smoothstep(0.003, 0.065, green));
	float shaping = 0.53 + 0.47 * max(dot(normalize(eye_normal), normalize(vec3(-0.45, 0.84, 0.32))), 0.0);
	ALBEDO = color * shaping * exp(-length(VERTEX) * 0.036);
}
