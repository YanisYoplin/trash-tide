// =============================================================================
// recycler_core.gdshader: the recycler's glowing heart.
//
// A swirling, banded glow (brighter than white, so the environment's glow
// makes it bloom softly). `pulse` is driven by the Recycler script: it flares
// up every time the machine swallows or crunches a piece.
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

global uniform float world_time;

uniform vec3 core_color : source_color = vec3(0.35, 1.0, 0.72);
uniform vec3 core_hot : source_color = vec3(0.92, 1.0, 0.8);
uniform float glow = 1.3;
// 0..1, set from script.
uniform float pulse = 0.0;
// How fast the swirl turns (faster while working).
uniform float swirl_speed = 2.0;
// How much brighter it gets at full pulse.
uniform float pulse_boost = 2.5;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec2 p = v_local.xy * 24.0;
	float ang = atan(p.y, p.x);
	float r = length(p);
	float swirl = 0.5 + 0.5 * sin(ang * 3.0 + r * 2.2 - world_time * swirl_speed);
	float bands = smoothstep(0.55, 0.62, swirl);
	vec3 col = mix(core_color, core_hot, bands * 0.8 + pulse * 0.6);
	ALBEDO = col * (glow + pulse * pulse_boost);
}
