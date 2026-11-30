shader_type spatial;
render_mode cull_disabled;

uniform sampler2D front_print : source_color, filter_linear, repeat_disable;
uniform sampler2D back_print : source_color, filter_linear, repeat_disable;
uniform vec4 paper : source_color = vec4(0.839, 0.765, 0.608, 1.0);
uniform float side = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float u = UV.x;
	float lift = sin(PI * progress);
	// The free corner leads the binding. Integrating the tangent keeps each
	// strip the same length throughout the turn.
	float bend = (1.60 + 0.65 * (UV.y - 0.5)) * lift;
	float root = PI * progress - 0.46 * bend;
	float angle = root + bend * u;
	vec2 arc = vec2(u * cos(root), u * sin(root));
	if (bend > 0.001) {
		arc = vec2(sin(angle) - sin(root), cos(root) - cos(angle)) / bend;
	}
	VERTEX = vec3(side * (0.085 * cos(PI * progress) + 3.22 * arc.x),
		(0.5 - UV.y) * 4.30, 3.22 * arc.y + 0.03 * lift);
	NORMAL = vec3(-side * sin(angle), 0.0, cos(angle)) * side;
}

void fragment() {
	bool front = FRONT_FACING == (side > 0.0);
	float offset = (0.085 + UV.x * 3.22) / 6.61;
	vec4 ink = front ? texture(front_print, vec2(0.5 + side * offset, UV.y))
			: texture(back_print, vec2(0.5 - side * offset, UV.y));
	float margin = smoothstep(0.006, 0.012, abs(abs(UV.y - 0.5) * 4.30 - 2.008));
	float rule = mix(0.85, 1.0, margin);
	ALBEDO = paper.rgb * rule * (1.0 - ink.a) + ink.rgb;
	ROUGHNESS = 0.95;
}
