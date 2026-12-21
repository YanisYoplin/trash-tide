// =============================================================================
// fx_motion.gdshaderinc: shared motion for the toon effects kit (ToonFx).
//
// The CPU writes each effect ONCE, when it is born (where, how fast, when,
// how long). After that the GPU works out where it is every frame from the
// game clock, so hundreds of puffs cost no CPU time at all.
//
// Per-instance data written by scripts/systems/ToonFx.gd:
//   instance transform  where it was born, its size (and a random turn)
//   COLOR.rgb           starting velocity (m/s)
//   COLOR.a             kind (whole part) + a random seed (fraction)
//   INSTANCE_CUSTOM     x = birth time, y = lifetime (s), z = rise speed (m/s),
//                       w = drag (how fast the throw slows down)
// =============================================================================

// Game clock in seconds (slows in slow motion, stops in hitstop and pause).
global uniform float world_time;
// xy = wind direction, z = strength 0..1.
global uniform vec4 wind;

// Must match World.WORLD_TIME_WRAP (the clock wraps to keep float precision).
const float FX_TIME_WRAP = 3600.0;

// How much the wind pushes drifting smoke (m/s at full wind).
uniform float wind_drift = 0.9;
// Share of its life a puff takes to swell up.
uniform float swell_share = 0.14;
// How much bigger a puff grows over its life after the first swell.
uniform float growth = 0.6;

// Seconds since `born` (copes with the clock wrapping around).
float fx_age(float born) {
	float a = world_time - born;
	if (a < -FX_TIME_WRAP * 0.5) {
		a += FX_TIME_WRAP;
	}
	return a;
}

// How far a puff has moved after `age` seconds: thrown out fast, slowing
// down (drag), floating up (rise) and drifting with the wind.
vec3 fx_smoke_offset(float age, vec3 velocity, float drag, float rise) {
	float d = max(drag, 0.01);
	float travel = (1.0 - exp(-d * age)) / d;
	vec3 drift = vec3(wind.x, 0.0, wind.y) * (wind.z * wind_drift * age);
	return velocity * travel + drift + vec3(0.0, rise * age, 0.0);
}

// Size multiplier over a puff's life (u = 0..1): swells fast with a little
// overshoot, keeps growing, then shrinks away. Toon smoke never fades out.
float fx_smoke_scale(float u) {
	if (u < 0.0 || u > 1.0) {
		return 0.0;
	}
	float swell = smoothstep(0.0, swell_share, u);
	float pop = 1.0 + 0.18 * sin(clamp(u / max(swell_share * 2.0, 0.001), 0.0, 1.0) * 3.14159);
	float shrink = 1.0 - smoothstep(0.55, 1.0, u);
	return swell * pop * shrink * (1.0 + growth * u);
}
