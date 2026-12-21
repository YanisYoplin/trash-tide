// =============================================================================
// wake.gdshader: the boat's toon wake (spec section 9).
//
// Two white foam ribbons spread out behind the stern in a V, with a wider
// churned "wash" stripe between them that fades quickly. As they age they
// widen, thin out and break up into cartoon foam blobs, then vanish.
//
// The mesh is a fixed strip of vertices that only carry numbers (which trail
// point, which ribbon, which edge); this shader puts them in place from the
// `trail` array that SailingFx updates (newest point first). So the CPU never
// rebuilds a mesh: it just moves a few numbers each frame.
// =============================================================================
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Day/night (Phase 6): unlit things dim with the light at night.
global uniform vec3 fx_unlit_tint;

#include "res://shaders/include/waves.gdshaderinc"

// Must match SailingFx.TRAIL_POINTS.
const int TRAIL_POINTS = 48;

// One entry per trail point, newest first:
// xy = where the stern was (world XZ), z = the boat's heading then (radians),
// w = when (SailingFx clock, seconds; negative = unused).
uniform vec4 trail[TRAIL_POINTS];
// How fast the boat was going at each point (0..1 of "full wake" speed).
uniform float trail_strength[TRAIL_POINTS];
// SailingFx clock now (seconds).
uniform float now = 0.0;
uniform float life = 4.5;
uniform float start_width = 0.9;
uniform float spread = 0.55;
uniform float line_width = 0.24;
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
// Lifts the ribbons just above the water so they never flicker into it (m).
uniform float lift = 0.03;

varying float v_age;
varying float v_along;
varying float v_across;
varying float v_strength;
varying flat float v_wash;

float hash1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}

void vertex() {
	int i = clamp(int(VERTEX.x + 0.5), 0, TRAIL_POINTS - 1);
	int ribbon = int(VERTEX.y + 0.5); // 0 = left arm, 1 = middle wash, 2 = right arm
	float edge = VERTEX.z; // 0 or 1: the two long edges of a ribbon
	vec4 pt = trail[i];
	float age = now - pt.w;
	float u = clamp(age / max(life, 0.01), 0.0, 1.0);
	float strength = trail_strength[i] * step(0.0, pt.w) * step(age, life);
	vec2 right = vec2(cos(pt.z), -sin(pt.z));
	float side = float(ribbon - 1);
	float wash = ribbon == 1 ? 1.0 : 0.0;
	// The arms spread out as they age (and wiggle a little, hand-drawn style);
	// the wash stays behind the stern.
	float wiggle = sin(pt.w * 5.3 + side * 2.0) * 0.07 * smoothstep(0.0, 0.3, u);
	float offset = side * (start_width * 0.5 + spread * age + wiggle);
	// Arms: thin at the stern, full a moment later, thinning out with age.
	float grow = smoothstep(0.0, 0.12, u);
	float arm_width = line_width * (0.35 + 0.65 * grow) * (1.0 - 0.6 * u) * (0.45 + 0.55 * strength);
	float wash_width = start_width * 0.8 * (1.0 - u * 0.7);
	// A bit wider than drawn: the fragment shader eats into the edges.
	float width = mix(arm_width, wash_width, wash) * 1.3 * step(0.001, strength);
	vec2 p = pt.xy + right * (offset + (edge - 0.5) * width);
	vec3 n;
	vec3 d = ocean_displace(p, n);
	VERTEX = vec3(p.x, lift, p.y) + d;
	v_age = u;
	v_along = pt.w * 3.0;
	v_across = edge;
	v_strength = strength;
	v_wash = wash;
}

void fragment() {
	float across = abs(v_across * 2.0 - 1.0); // 0 = middle of the ribbon, 1 = its edge
	// Wavy, bitten edges: how far the foam reaches across changes along the ribbon.
	float reach = mix(0.5, 0.95, noise1(v_along * mix(2.4, 1.3, v_wash) + 31.0 * v_wash));
	float body = step(across, reach);
	// Breaks up into blobs as it ages (more and bigger gaps later on).
	float blobs = noise1(v_along * mix(1.2, 0.9, v_wash) + 7.0 + v_wash * 17.0);
	float gap = mix(-0.05, 0.7, v_age) + v_wash * 0.15;
	float keep = step(gap, blobs);
	float on = body * keep * step(0.02, v_strength);
	ALBEDO = foam_color * fx_unlit_tint;
	// The middle wash is a see-through churned stripe, the arms solid foam.
	ALPHA = on * mix(1.0, 0.4, v_wash);
}
