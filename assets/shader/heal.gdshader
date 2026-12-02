// Pixelated card sweep overlay for healing and strength in Godot 4.
// Based on: MIT License. Copyright (c) 2026 gennai (https://gennai.itch.io)
// Animate progress from 0 to 1 once. Card3D supplies shared body/art coordinates.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_disabled;

group_uniforms heal;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float band_width : hint_range(0.05, 1.0) = 0.45;
uniform float edge_width : hint_range(0.0, 0.2) = 0.05;
uniform float wobble : hint_range(0.0, 0.2) = 0.04;
uniform float tint_amount : hint_range(0.0, 1.0) = 0.35;
uniform float grow : hint_range(0.0, 0.1) = 0.004;

group_uniforms card_range;
uniform float card_y_min = -0.5;
uniform float card_y_max = 0.5;

group_uniforms sparkles;
uniform float sparkle_amount : hint_range(0.0, 1.0) = 0.12;
uniform float seed : hint_range(0.0, 100.0) = 0.0;

group_uniforms pixelation;
uniform float pixel_size : hint_range(0.005, 0.3) = 0.03;
uniform int color_steps : hint_range(2, 8) = 4;
uniform float anim_fps : hint_range(1.0, 30.0) = 12.0;

group_uniforms look;
uniform vec4 heal_color : source_color = vec4(0.15, 0.85, 0.3, 1.0);
uniform vec4 glow_color : source_color = vec4(0.75, 1.0, 0.65, 1.0);
uniform bool use_strength_palette = false;
uniform vec4 strength_color : source_color = vec4(1.0, 0.12, 0.12, 1.0);
uniform vec4 strength_glow_color : source_color = vec4(1.0, 0.38, 0.31, 1.0);
uniform float glow_energy : hint_range(0.0, 6.0) = 2.0;

varying vec3 v_local;
varying float card_front;
uniform bool use_card_projection = false;
uniform mat4 card_space_transform = mat4(1.0);
uniform bool exclude_artwork = false;
uniform vec4 artwork_rect = vec4(0.0);

float hs_hash(vec3 p) {
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float hs_post(float x) {
	float s = float(color_steps);
	return floor(clamp(x, 0.0, 1.0) * s + 0.5) / s;
}

void vertex() {
	v_local = VERTEX;
	card_front = normalize((card_space_transform * vec4(NORMAL, 0.0)).xyz).z;
	if (use_card_projection) {
		v_local = (card_space_transform * vec4(VERTEX, 1.0)).xyz;
	}
	VERTEX += NORMAL * grow;
}

void fragment() {
	if (progress <= 0.0 || progress >= 1.0 || strength <= 0.0 || (use_card_projection && card_front < 0.5)) {
		discard;
	}
	if (exclude_artwork && v_local.x >= artwork_rect.x && v_local.x <= artwork_rect.z
			&& v_local.y >= artwork_rect.y && v_local.y <= artwork_rect.w) {
		discard;
	}

	vec3 cell = floor(v_local / pixel_size);
	vec3 snapped = (cell + 0.5) * pixel_size;
	float t = floor(TIME * anim_fps);
	float h = (snapped.y - card_y_min) / max(card_y_max - card_y_min, 0.0001);
	float j = (hs_hash(vec3(cell.x, 0.0, seed)) - 0.5) * wobble;
	float front = progress * (1.0 + band_width + edge_width) - edge_width;
	float d = front + j - h;
	float a = 0.0;
	float bright = 0.0;

	if (d >= 0.0 && d <= band_width + edge_width) {
		if (d < edge_width) {
			a = 1.0;
			bright = 1.0;
		} else {
			float tail = 1.0 - (d - edge_width) / band_width;
			tail = hs_post(tail);
			a = tint_amount + tail * 0.55;
			bright = tail * 0.5;
			float sp = hs_hash(cell + vec3(t, 0.0, seed));
			if (sp < sparkle_amount * tail) {
				a = 1.0;
				bright = 1.0;
			}
		}
	} else {
		discard;
	}

	float fade = min(smoothstep(0.0, 0.08, progress), 1.0 - smoothstep(0.92, 1.0, progress));
	fade = hs_post(fade);
	vec3 tint = use_strength_palette ? strength_color.rgb : heal_color.rgb;
	vec3 glow = use_strength_palette ? strength_glow_color.rgb : glow_color.rgb;
	vec3 col = mix(tint * 0.5, tint, hs_post(bright));
	vec3 em = glow * glow_energy * hs_post(bright) + tint * 0.3 * a;
	ALBEDO = col;
	EMISSION = em * strength * fade;
	ALPHA = hs_post(a) * strength * fade;
}
