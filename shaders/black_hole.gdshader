// =============================================================================
// black_hole.gdshader: the Black Hole Recycler's heart (Phase 5).
//
// Two parts, told apart by vertex color:
//   black vertices = the hole: inky dark with a thin glowing rim
//   white vertices = the accretion disc: banded toon swirls racing round it,
//                    hot (orange) near the hole, purple further out
// Brighter than white where it glows, so the environment's glow blooms it.
// `pulse` flares up every time the machine swallows or crunches a piece.
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

global uniform float world_time;

uniform vec3 core_color : source_color = vec3(0.54, 0.3, 1.0);
uniform vec3 core_hot : source_color = vec3(1.0, 0.7, 0.36);
uniform float glow = 1.4;
uniform float pulse = 0.0;
uniform float swirl_speed = 2.0;
uniform float pulse_boost = 2.5;

// The hole's ink (a deep purple, never pure black: it's a cartoon).
const vec3 HOLE_INK = vec3(0.012, 0.004, 0.03);

varying vec3 v_local;
varying float v_disc;

void vertex() {
	v_local = VERTEX;
	v_disc = COLOR.r;
}

void fragment() {
	if (v_disc < 0.5) {
		// The hole: dark, with a hard bright rim facing the camera's edges.
		float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float rim = step(facing, 0.32 + 0.06 * sin(world_time * 3.0));
		ALBEDO = mix(HOLE_INK, core_hot * (glow + pulse * pulse_boost), rim);
	} else {
		float r = length(v_local);
		float ang = atan(v_local.z, v_local.x);
		// Inner stuff orbits faster (like a real one), in hard toon bands.
		float spin = world_time * swirl_speed * (1.6 / max(r, 0.05));
		float wave = sin(ang * 4.0 - r * 26.0 + spin);
		float bands = step(0.15, wave);
		float heat = clamp((0.42 - r) / 0.23, 0.0, 1.0);
		vec3 col = mix(core_color, core_hot, heat);
		col = mix(col * 0.55, col, bands);
		ALBEDO = col * (glow + pulse * pulse_boost);
	}
}
