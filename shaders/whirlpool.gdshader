// =============================================================================
// whirlpool.gdshader: Maelstrom Hands' mini-whirlpool (sea chart, Phase 4).
//
// A flat disc that hugs the waves. White cartoon foam arms spiral into a deep
// blue eye, and a ring of foam blobs marks the rim. `age` runs 0..1 over its
// life: it spins up fast, holds, then closes into the middle.
// The trash it swallows is moved by Perks.gd; this is only the water.
// =============================================================================
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Day/night (Phase 6): unlit things dim with the light at night.
global uniform vec3 fx_unlit_tint;

#include "res://shaders/include/waves.gdshaderinc"

const float TURN = 6.28318530718;

// 0 = just opened, 1 = gone.
uniform float age = 0.0;
// How far it has turned (turns).
uniform float spin = 0.0;
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 deep_color : source_color = vec3(0.02, 0.09, 0.36);
uniform vec3 rim_color : source_color = vec3(0.16, 0.47, 0.85);
uniform float arms = 4.0;
// Lifts the disc just above the water so it never flickers into it (m).
uniform float lift = 0.07;

varying vec2 v_disc;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wave_n;
	vec3 move = ocean_displace(world.xz, wave_n);
	world = vec3(world.x, 0.0, world.z) + move + vec3(0.0, lift, 0.0);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
	v_disc = UV * 2.0 - 1.0;
}

void fragment() {
	// Opens with a little overshoot, then shrinks shut at the end.
	float open = smoothstep(0.0, 0.16, age) * (1.0 + 0.12 * sin(clamp(age / 0.24, 0.0, 1.0) * 3.14159));
	open *= 1.0 - smoothstep(0.82, 1.0, age);
	float r = length(v_disc) / max(open, 0.001);
	float a = atan(v_disc.y, v_disc.x) / TURN;
	float aa = fwidth(r) + 0.004;
	// Spiral arms: tighter toward the middle, turning faster there too.
	float twist = 1.15 * log(max(r, 0.03));
	float arm = abs(fract((a + twist + spin) * arms) - 0.5) * 2.0;
	float edge = fwidth(arm) + 0.02;
	// Ragged edges, so the foam looks hand drawn.
	float wobble = 0.10 * sin(a * TURN * 9.0 + r * 21.0 + spin * 19.0);
	float width = mix(0.62, 0.34, r) + wobble;
	float foam = 1.0 - smoothstep(width - edge, width + edge, arm);
	foam *= smoothstep(0.16, 0.2, r) * (1.0 - smoothstep(0.86, 0.9, r));
	// A second, thinner set of lines between the arms.
	float thin = abs(fract((a + twist * 0.8 + spin * 0.7) * arms * 2.0 + 0.25) - 0.5) * 2.0;
	float thin_edge = fwidth(thin) + 0.03;
	foam = max(foam, (1.0 - smoothstep(0.16 - thin_edge, 0.16 + thin_edge, thin))
			* smoothstep(0.35, 0.4, r) * (1.0 - smoothstep(0.8, 0.84, r)));
	// The scalloped rim.
	float scallop = 0.93 + 0.035 * sin((a + spin * 0.5) * TURN * 14.0);
	float rim = 1.0 - smoothstep(0.05 - aa, 0.05 + aa, abs(r - scallop));
	foam = max(foam, rim);
	// The eye: two flat bands of deep blue (no gradients, it's a cartoon).
	vec3 water = mix(rim_color, deep_color, 1.0 - smoothstep(0.5 - aa, 0.5 + aa, r));
	water = mix(water, deep_color * 0.45, 1.0 - smoothstep(0.2 - aa, 0.2 + aa, r));
	ALBEDO = mix(water, foam_color, clamp(foam, 0.0, 1.0)) * fx_unlit_tint;
	float inside = 1.0 - smoothstep(0.98 - aa, 0.98 + aa, r);
	ALPHA = inside * clamp(mix(0.82, 1.0, foam), 0.0, 1.0) * step(0.001, open);
}
