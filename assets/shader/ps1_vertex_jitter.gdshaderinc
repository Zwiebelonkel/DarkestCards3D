// The snapping used by ps1.gdshader, shared with existing material shaders.
// Work in view space so object scale, skinning and mesh animations stay intact.
vec3 ps1_snap_view_vertex(vec3 position, mat4 projection, vec2 viewport_size,
		float strength, bool depth_independent, bool snap_z) {
	if (strength <= 0.0) {
		return position;
	}
	float grid = max((1.0 - strength) * min(viewport_size.x, viewport_size.y) * 0.5, 1.0);
	float original_z = position.z;
	if (depth_independent) {
		float w = (projection * vec4(position, 1.0)).w;
		if (abs(w) < 0.0001) {
			return position;
		}
		position.xy = round(position.xy / w * grid) / grid * w;
		if (snap_z) {
			position.z = round(position.z / w * grid) / grid * w;
		}
	} else {
		position = round(position * grid) / grid;
		if (!snap_z) {
			position.z = original_z;
		}
	}
	return position;
}
