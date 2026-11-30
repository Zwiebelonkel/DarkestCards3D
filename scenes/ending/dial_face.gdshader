shader_type spatial;
render_mode unshaded;

uniform sampler2D dial : source_color, filter_linear_mipmap, repeat_disable;
uniform float diameter = 0.196;
varying vec2 face_uv;
varying float top_cap;

void vertex() {
	// Map the full printed face to the front cap independently of the sidewall UVs.
	face_uv = VERTEX.xz / diameter + vec2(0.5);
	top_cap = NORMAL.y;
}

void fragment() {
	ALBEDO = top_cap > 0.9 ? texture(dial, face_uv).rgb : vec3(0.012, 0.015, 0.017);
}
