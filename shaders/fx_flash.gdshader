// =============================================================================
// fx_flash.gdshader: the radial toon "impact flash" on big hits (spec 14.4).
//
// A spiky white star with a yellow rim pops out (with a little overshoot),
// shrinks back to a dot, and leaves a thin ring that races outward. Always
// faces the camera. Drawn by one MultiMesh for every flash in the game.
//
// Per instance: transform = where + size, COLOR = core color,
// INSTANCE_CUSTOM = x birth time, y lifetime, z unused, w random seed.
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

#include "res://shaders/include/fx_motion.gdshaderinc"

global uniform vec3 fx_unlit_tint;

uniform vec3 ring_color : source_color = vec3(1.0, 0.82, 0.25);
// How bright the flash is (above 1 = it also glows).
uniform float brightness = 1.35;
uniform float spikes = 11.0;

varying vec2 v_uv;
varying flat float v_u;
varying flat float v_seed;
varying flat vec3 v_core;

void vertex() {
	float age = fx_age(INSTANCE_CUSTOM.x);
	float u = age / max(INSTANCE_CUSTOM.y, 0.001);
	v_u = u;
	v_seed = INSTANCE_CUSTOM.w;
	v_core = COLOR.rgb;
	v_uv = UV;
	float alive = step(0.0, u) * step(u, 1.0);
	vec3 center = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz) * alive;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 toward_cam = INV_VIEW_MATRIX[2].xyz;
	vec3 world = center + (right * VERTEX.x + up * VERTEX.y) * size + toward_cam * size * 0.5;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

float hash(float x) {
	return fract(sin(x * 91.7 + v_seed * 13.1) * 43758.5453);
}

void fragment() {
	vec2 p = (v_uv - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.28318 + 0.5;
	// Star outline: each spike gets its own length.
	float cell = floor(a * spikes);
	float f = abs(fract(a * spikes) - 0.5) * 2.0;
	float len = mix(0.55, 1.0, hash(cell));
	float star_r = mix(0.38, len, pow(1.0 - f, 2.2));
	// Pop out with overshoot, then shrink to nothing by 75% of the life.
	float grow = smoothstep(0.0, 0.12, v_u) * (1.0 + 0.25 * sin(clamp(v_u / 0.24, 0.0, 1.0) * 3.14159));
	float shrink = 1.0 - smoothstep(0.3, 0.75, v_u);
	float scale = grow * shrink * 0.8;
	float star = step(r, star_r * scale);
	float core = step(r, 0.42 * scale);
	// The ring races out while the star collapses.
	float ring_u = smoothstep(0.3, 1.0, v_u);
	float ring_r = mix(0.3, 1.0, ring_u);
	float ring_w = mix(0.09, 0.0, ring_u);
	float ring = step(abs(r - ring_r), ring_w) * step(0.3, v_u);
	if (star + ring < 0.5) {
		discard;
	}
	vec3 c = mix(ring_color, v_core, core);
	ALBEDO = c * brightness * max(fx_unlit_tint, vec3(0.75));
}
