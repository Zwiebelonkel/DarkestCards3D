// Pixelated Poison Status Overlay for Any Mesh for Godot 4
// Based on: MIT License. Copyright (c) 2026 gennai (https://gennai.itch.io)
//
// Retro / pixel-art variant: the bubble pattern is snapped to a grid in local space,
// edges are hard (no smoothstep), colours are posterized and the animation runs at a
// low, fixed frame rate.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_disabled;

group_uniforms poison;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float pulse_speed : hint_range(0.0, 8.0) = 3.0;
uniform float rim_power : hint_range(0.5, 6.0) = 2.2;
uniform float tint_amount : hint_range(0.0, 1.0) = 0.3;
uniform float grow : hint_range(0.0, 0.1) = 0.012;

group_uniforms bubbles;
uniform float bubble_scale : hint_range(1.0, 30.0) = 6.0;
uniform float rise_speed : hint_range(0.0, 3.0) = 0.6;
uniform float bubble_amount : hint_range(0.0, 1.0) = 0.7;
uniform float seed : hint_range(0.0, 100.0) = 0.0;

group_uniforms pixelation;
// Size of one "pixel" in local units. Smaller = finer pixels.
uniform float pixel_size : hint_range(0.005, 0.3) = 0.04;
// Number of brightness steps for rim, tint and alpha (posterize).
uniform int color_steps : hint_range(2, 8) = 4;
// Frame rate of the animation (pulse and rising bubbles).
uniform float anim_fps : hint_range(1.0, 30.0) = 8.0;
// Pixelates the rim too (snaps the rim to the same grid as the bubbles).
uniform bool pixelate_rim = true;

group_uniforms look;
uniform vec4 poison_color : source_color = vec4(0.25, 0.8, 0.12, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 1.0, 0.35, 1.0);
uniform float glow_energy : hint_range(0.0, 6.0) = 1.6;

varying vec3 v_local;
varying vec3 v_normal_local;
// Card body and artwork share one pattern; avoid blending twice over the art.
uniform bool use_card_projection = false;
uniform mat4 card_space_transform = mat4(1.0);
uniform bool exclude_artwork = false;
uniform vec4 artwork_rect = vec4(0.0);

float ps_hash(vec3 p) {
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 ps_hash3(vec3 p) {
	return vec3(ps_hash(p), ps_hash(p + 17.3), ps_hash(p + 41.9));
}

float ps_post(float x) {
	float s = float(color_steps);
	return floor(clamp(x, 0.0, 1.0) * s + 0.5) / s;
}

// Rising bubbles with hard edges. x = ring, y = body.
vec2 ps_bubbles(vec3 p, float t) {
	vec3 q = p * bubble_scale + vec3(0.0, -t, 0.0);
	vec3 i = floor(q);
	vec3 f = fract(q);
	vec2 res = vec2(0.0);
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 cid = i + g + seed;
				vec3 h = ps_hash3(cid);
				float rad = 0.14 + 0.2 * h.x;
				float d = length(g + h - f) / rad;
				float on = step(h.y, bubble_amount);
				float ring = step(abs(d - 0.92), 0.12) * on;
				float body = step(d, 1.0) * on;
				res = max(res, vec2(ring, body * 0.5));
			}
		}
	}
	return res;
}

void vertex() {
	v_local = VERTEX;
	if (use_card_projection) {
		v_local = (card_space_transform * vec4(VERTEX, 1.0)).xyz;
	}
	v_normal_local = NORMAL;
	VERTEX += NORMAL * grow;
}

void fragment() {
	if (exclude_artwork && v_local.x >= artwork_rect.x && v_local.x <= artwork_rect.z
			&& v_local.y >= artwork_rect.y && v_local.y <= artwork_rect.w) {
		discard;
	}

	// Snap to the pixel grid in local space.
	vec3 snapped = (floor(v_local / pixel_size) + 0.5) * pixel_size;

	// Stepped time for a choppy, retro animation.
	float t = floor(TIME * anim_fps) / anim_fps;

	// Rim: optionally computed from the snapped position so it forms blocky bands.
	vec3 n = normalize(v_normal_local);
	float fres_raw = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float fres = pixelate_rim ? ps_post(fres_raw) : fres_raw;
	// Break the rim up into the pixel grid with a tiny per-pixel dither threshold.
	if (pixelate_rim) {
		float dither = ps_hash(floor(v_local / pixel_size) + seed) * (1.0 / float(color_steps));
		fres = ps_post(fres_raw + dither - 0.5 / float(color_steps));
	}

	float pu = 0.6 + 0.4 * (0.5 + 0.5 * cos(t * pulse_speed));
	pu = ps_post(pu);

	vec2 b = ps_bubbles(snapped, t * rise_speed);
	float rim = fres * pu;

	vec3 col = poison_color.rgb * (0.25 + 0.5 * rim);
	vec3 em = glow_color.rgb * glow_energy * (rim * 0.9 + b.x * 0.8) + poison_color.rgb * b.y * 0.6;
	float a = tint_amount + rim * 0.6 + b.x * 0.45 + b.y * 0.2;

	ALBEDO = col;
	EMISSION = em * strength;
	ALPHA = ps_post(a) * strength;
}