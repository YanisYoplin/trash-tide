// =============================================================================
// noise.gdshaderinc: tiny hash + value-noise helpers, plus the drifting cloud
// shadow pattern shared by the ocean and every toon object (so a boat sailing
// under a cloud darkens exactly like the water around it).
// =============================================================================

// Cloud shadows: xy offset of the pattern (wrapped by the CPU to stay precise).
global uniform vec2 cloud_drift;
// x = pattern scale (per meter), y = coverage, z = strength, w = edge softness.
global uniform vec4 cloud_shadow_params;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Smooth value noise that repeats every `period` units (so offsets can wrap).
float value_noise_periodic(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(mod(i, period));
	float b = hash12(mod(i + vec2(1.0, 0.0), period));
	float c = hash12(mod(i + vec2(0.0, 1.0), period));
	float d = hash12(mod(i + vec2(1.0, 1.0), period));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// 0 = full sun, up to cloud_shadow_params.z = inside a cloud's shadow.
float cloud_shadow_at(vec2 xz) {
	vec2 p = xz * cloud_shadow_params.x + cloud_drift;
	float n = 0.62 * value_noise_periodic(p, 256.0)
			+ 0.38 * value_noise_periodic(p * 2.0 + vec2(17.0, 31.0), 512.0);
	float edge = 1.0 - cloud_shadow_params.y;
	float s = smoothstep(edge - cloud_shadow_params.w, edge + cloud_shadow_params.w, n);
	return s * cloud_shadow_params.z;
}
