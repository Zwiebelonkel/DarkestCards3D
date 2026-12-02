shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform bool is_parchment = false;
uniform sampler2D page_texture : filter_linear, repeat_disable;
uniform float unrolled_fraction = 1.0;

void fragment() {
	if (is_parchment) {
		vec3 page = texture(page_texture, vec2(UV.x, UV.y * unrolled_fraction)).rgb;
		// The paper viewport draws in sRGB. Forward+ shades the mesh in linear space.
		ALBEDO = OUTPUT_IS_SRGB ? page : pow(page, vec3(2.2));
	} else {
		vec3 facing = normalize(NORMAL);
		float light = max(dot(facing, normalize(vec3(-0.2, 0.6, 0.78))), 0.0);
		float sheen = pow(light, 16.0);
		ALBEDO = tint.rgb * (0.50 + 0.65 * light) + sheen * vec3(0.10, 0.067, 0.03);
	}
	ALPHA = 1.0;
}
