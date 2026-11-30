shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float speed : hint_range(0.0, 1.0) = 0.0;
uniform float blackout : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 radial = SCREEN_UV - vec2(0.5);
	vec2 metric = radial * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	// Normalized to each screen axis so even the top and bottom fall out of focus.
	float focus_radius = mix(0.44, 0.28, speed);
	float edge = smoothstep(focus_radius, 1.0, length(radial) * 2.0);
	float pull = speed * edge;
	float short_side_px = 1.0 / max(SCREEN_PIXEL_SIZE.x, SCREEN_PIXEL_SIZE.y);
	float blur_lod = log2(1.0 + 0.038 * short_side_px * pull);
	vec2 twist = vec2(-radial.y, radial.x) * sin(length(metric) * 12.0 - TIME * 2.4);
	vec2 uv = SCREEN_UV + twist * (0.007 * pull);
	vec2 streak = radial * (0.033 * pull);
	vec3 image = textureLod(frame, uv, blur_lod).rgb * 0.50;
	image += textureLod(frame, uv - streak * 0.45, blur_lod).rgb * 0.30;
	image += textureLod(frame, uv - streak, blur_lod).rgb * 0.20;
	image.r = mix(image.r, textureLod(frame, uv + streak * 0.48, blur_lod).r, pull * 0.65);
	image.b = mix(image.b, textureLod(frame, uv - streak * 1.35, blur_lod).b, pull * 0.65);
	COLOR = vec4(image * (1.0 - blackout), 1.0);
}
