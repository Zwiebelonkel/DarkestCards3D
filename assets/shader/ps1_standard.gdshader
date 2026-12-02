shader_type spatial;
// PS1MaterialShaders supplies render modes and feature defines per material.
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://assets/shader/ps1_vertex_jitter.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white;
uniform sampler2D metallic_texture : hint_default_white;
uniform sampler2D roughness_texture : hint_default_white;
uniform sampler2D emission_texture : source_color, hint_default_black;
uniform sampler2D normal_texture : hint_normal;
uniform sampler2D ao_texture : hint_default_white;
uniform vec4 metallic_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 roughness_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 ao_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform float metallic_amount = 0.0;
uniform float roughness_amount = 1.0;
uniform float specular_amount = 0.5;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 1.0;
uniform float normal_strength = 1.0;
uniform float ao_light_affect = 0.0;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
uniform vec3 uv2_scale = vec3(1.0);
uniform vec3 uv2_offset = vec3(0.0);
uniform float triplanar_sharpness = 1.0;
uniform float alpha_threshold = 0.5;
uniform float grow_amount = 0.0;
uniform float point_size = 1.0;
uniform float ps1_jitter_strength = 0.5;

#ifdef PS1_TRIPLANAR
varying vec3 triplanar_position;
varying vec3 triplanar_weights;
vec4 ps1_sample(sampler2D image, vec2 uv) {
	return texture(image, triplanar_position.xy) * triplanar_weights.z
		+ texture(image, triplanar_position.xz) * triplanar_weights.y
		+ texture(image, triplanar_position.zy * vec2(-1.0, 1.0)) * triplanar_weights.x;
}
#else
vec4 ps1_sample(sampler2D image, vec2 uv) {
	return texture(image, uv);
}
#endif

void vertex() {
	UV = UV * uv1_scale.xy + uv1_offset.xy;
	UV2 = UV2 * uv2_scale.xy + uv2_offset.xy;
#ifdef PS1_GROW
	VERTEX += NORMAL * grow_amount;
#endif
#ifdef PS1_POINT_SIZE
	POINT_SIZE = point_size;
#endif
#ifdef PS1_VERTEX_SRGB
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / vec3(1.055), vec3(2.4)),
			COLOR.rgb / vec3(12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
#endif
#ifdef PS1_BILLBOARD
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
#ifdef PS1_KEEP_SCALE
	MODELVIEW_MATRIX *= mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
#endif
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
#endif
#ifdef PS1_TRIPLANAR
	vec3 tri_position = VERTEX;
	vec3 tri_normal = NORMAL;
#ifdef PS1_WORLD_TRIPLANAR
	tri_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tri_normal = MODEL_NORMAL_MATRIX * NORMAL;
#endif
	triplanar_position = tri_position * uv1_scale + uv1_offset;
	triplanar_position *= vec3(1.0, -1.0, 1.0);
	triplanar_weights = pow(abs(tri_normal), vec3(triplanar_sharpness));
	triplanar_weights /= max(dot(triplanar_weights, vec3(1.0)), 0.0001);
#endif
	vec3 snapped = ps1_snap_view_vertex((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz,
		PROJECTION_MATRIX, VIEWPORT_SIZE, ps1_jitter_strength, true, true);
	POSITION = PROJECTION_MATRIX * vec4(snapped, 1.0);
}

void fragment() {
	vec2 uv = UV;
#ifdef PS1_POINT_SIZE
	uv = POINT_COORD;
#endif
	vec4 color = albedo_color * ps1_sample(albedo_texture, uv);
#ifdef PS1_VERTEX_COLOR
	color *= COLOR;
#endif
	ALBEDO = color.rgb;
	METALLIC = metallic_amount * dot(ps1_sample(metallic_texture, uv), metallic_channel);
	ROUGHNESS = roughness_amount * dot(ps1_sample(roughness_texture, uv), roughness_channel);
	SPECULAR = specular_amount;
#ifdef PS1_ALPHA
	ALPHA = color.a;
#endif
#ifdef PS1_SCISSOR
	ALPHA_SCISSOR_THRESHOLD = alpha_threshold;
#endif
#ifdef PS1_HASH
	ALPHA_HASH_SCALE = alpha_threshold;
#endif
#ifdef PS1_EMISSION
	vec2 emission_uv = uv;
#ifdef PS1_EMISSION_UV2
	emission_uv = UV2;
#endif
	vec3 light = ps1_sample(emission_texture, emission_uv).rgb;
#ifdef PS1_EMISSION_MULTIPLY
	EMISSION = emission_color * light * emission_energy;
#else
	EMISSION = (emission_color + light) * emission_energy;
#endif
#endif
#ifdef PS1_NORMAL
	NORMAL_MAP = ps1_sample(normal_texture, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
#endif
#ifdef PS1_AO
	vec2 ao_uv = uv;
#ifdef PS1_AO_UV2
	ao_uv = UV2;
#endif
	AO = dot(ps1_sample(ao_texture, ao_uv), ao_channel);
	AO_LIGHT_AFFECT = ao_light_affect;
#endif
}
