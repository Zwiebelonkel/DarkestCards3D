shader_type spatial;

#include "res://assets/shader/ps1_vertex_jitter.gdshaderinc"

render_mode vertex_lighting,
			skip_vertex_transform,
			depth_draw_opaque,
			depth_prepass_alpha,
			specular_schlick_ggx,
			diffuse_lambert_wrap;


// =====================================================
// ALBEDO
// =====================================================

// Keine Textur gesetzt -> automatisch WEISS.
// Dadurch funktioniert die Albedo-Farbe auch alleine.
uniform sampler2D albedo : source_color, hint_default_white;

uniform vec4 albedo_color : source_color =
	vec4(1.0, 1.0, 1.0, 1.0);

// Character bodies opt into this. Other PS1 props keep their original
// appearance because the feature is disabled by default.
uniform bool skin_tone_enabled = false;
uniform vec4 skin_tone : source_color = vec4(0.62, 0.35, 0.22, 1.0);
uniform float skin_tone_strength : hint_range(0.0, 1.0) = 1.0;


// =====================================================
// SPECULAR
// =====================================================

// Keine Specular-Textur -> Schwarz = kein Specular
uniform sampler2D specular : hint_default_black;


// =====================================================
// EMISSION
// =====================================================

// GANZ WICHTIG:
// Keine Emission-Textur -> Schwarz = keine Emission
uniform sampler2D emission : source_color, hint_default_black;


// =====================================================
// PSX SETTINGS
// =====================================================

uniform float jitter : hint_range(0.0, 1.0) = 0.5;

uniform bool jitter_z_coordinate = true;
uniform bool jitter_depth_independent = true;

uniform bool affine_texture_mapping = true;

uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;


// =====================================================
// VARYINGS
// =====================================================

varying float vertex_depth;


float skin_mask(vec3 color) {
	float maximum = max(max(color.r, color.g), color.b);
	float minimum = min(min(color.r, color.g), color.b);
	float saturation = (maximum - minimum) / max(maximum, 0.0001);
	float warm_red = smoothstep(0.015, 0.11, color.r - color.g);
	float warm_blue = smoothstep(0.008, 0.075, color.g - color.b);
	float colorful = smoothstep(0.09, 0.32, saturation);
	float visible = smoothstep(0.025, 0.12, maximum);
	return clamp(warm_red * warm_blue * colorful * visible, 0.0, 1.0);
}


vec3 recolor_skin(vec3 source_rgb) {
	float source_value = max(max(source_rgb.r, source_rgb.g), source_rgb.b);
	float detail = clamp(source_value / 0.32, 0.55, 1.25);
	return clamp(skin_tone.rgb * detail, vec3(0.0), vec3(1.0));
}


// =====================================================
// VERTEX
// =====================================================

void vertex() {
	// Manuelle Transformation,
	// da skip_vertex_transform aktiviert ist.
	VERTEX = (
		MODELVIEW_MATRIX *
		vec4(VERTEX, 1.0)
	).xyz;


	// Normalen transformieren
	NORMAL = normalize(
		(
			MODELVIEW_MATRIX *
			vec4(NORMAL, 0.0)
		).xyz
	);


	VERTEX = ps1_snap_view_vertex(VERTEX, PROJECTION_MATRIX, VIEWPORT_SIZE,
		 jitter, jitter_depth_independent, jitter_z_coordinate);


	// =================================================
	// AFFINE TEXTURE MAPPING
	// =================================================

	vertex_depth = VERTEX.z;


	if (affine_texture_mapping) {
		UV *= vertex_depth;
	}
}


// =====================================================
// FRAGMENT
// =====================================================

void fragment() {

	vec2 uv = UV;


	// =================================================
	// AFFINE TEXTURE MAPPING
	// =====================================================

	if (affine_texture_mapping) {

		float safe_depth = vertex_depth;


		if (abs(safe_depth) < 0.0001) {
			safe_depth = -0.0001;
		}


		uv /= safe_depth;
	}


	// =================================================
	// ALBEDO
	// =====================================================

	// Wenn KEINE Textur gesetzt wurde:
	//
	// albedo_tex = weiß
	//
	// Dadurch:
	//
	// weiß * albedo_color
	// =
	// albedo_color

	vec4 albedo_tex = texture(
		albedo,
		uv
	);


	if (skin_tone_enabled) {
		float mask = skin_mask(albedo_tex.rgb) * skin_tone_strength;
		albedo_tex.rgb = mix(
			albedo_tex.rgb,
			recolor_skin(albedo_tex.rgb),
			mask
		);
	}


	vec4 final_albedo =
		albedo_tex *
		albedo_color;


	ALBEDO = final_albedo.rgb;

	ALPHA = final_albedo.a;


	// =================================================
	// ALPHA
	// =====================================================

	ALPHA_SCISSOR_THRESHOLD =
		alpha_scissor;


	// =================================================
	// EMISSION
	// =====================================================

	// Ohne Textur ist das automatisch SCHWARZ
	// und verändert die Albedo nicht.

	EMISSION = texture(
		emission,
		uv
	).rgb;


	// =================================================
	// SPECULAR
	// =====================================================

	// Ohne Textur automatisch 0.

	SPECULAR = texture(
		specular,
		uv
	).r;


	// =================================================
	// ROUGHNESS
	// =====================================================

	ROUGHNESS = 0.8;
}
