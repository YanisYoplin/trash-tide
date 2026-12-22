// =============================================================================
// firework.gdshader: one toon firework (the win show, Phase 9).
//
// The mesh is a bag of little diamond-shaped sparks. Each spark knows which way
// it flies (its position in the mesh, longer = faster), a random number (UV2.x) and whether it's
// an inner spark (UV2.y). All the movement happens here, from one number:
// `age` in seconds. While age < climb the sparks trail up behind the rocket;
// then they burst out, slow down in the air, droop, twinkle and shrink away.
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

instance uniform float age = -1.0;
instance uniform float climb = 0.9;
instance uniform float life = 2.6;
instance uniform float burst_size = 10.0;
// Where the rocket took off, relative to where it bursts (m).
instance uniform vec3 launch_offset = vec3(0.0, -30.0, 0.0);
instance uniform vec4 color_a : source_color = vec4(1.0, 0.82, 0.25, 1.0);
instance uniform vec4 color_b : source_color = vec4(1.0, 0.35, 0.24, 1.0);

// Size of a spark (share of the burst) and how far sparks droop.
uniform float spark_size = 0.05;
uniform float droop = 0.35;
// Above 1 = it glows.
uniform float brightness = 1.7;

varying vec2 v_uv;
varying flat vec3 v_color;
varying flat float v_glow;

// Where a spark is `t` seconds after the burst (0..life), in burst space.
vec3 fly(vec3 dir, float t) {
	float u = clamp(t / life, 0.0, 1.0);
	// Air drag: fast at first, then it hangs.
	float reach = 1.0 - exp(-4.2 * u);
	return dir * burst_size * reach - vec3(0.0, 1.0, 0.0) * burst_size * droop * u * u;
}

void vertex() {
	float r = UV2.x;
	vec3 here;
	vec3 before;
	vec3 dir = mat3(MODEL_MATRIX) * VERTEX;
	float size = spark_size * burst_size;
	if (age < climb) {
		// The rocket's tail: sparks strung out behind it, more spread at the end.
		float lag = r * 0.35;
		float u = clamp(age / climb - lag, 0.0, 1.0);
		float ease = 1.0 - (1.0 - u) * (1.0 - u);
		here = launch_offset * (1.0 - ease) + dir * lag * 0.9;
		before = here + launch_offset * 0.02;
		size *= (1.0 - lag * 2.4) * step(0.0, age) * step(0.001, u) * 0.75;
		v_color = mix(vec3(1.0, 0.93, 0.7), color_a.rgb, lag * 2.0);
		v_glow = 1.0;
	} else {
		float t = age - climb;
		float u = t / life;
		here = fly(dir, t);
		before = fly(dir, max(t - 0.05, 0.0));
		// Twinkle near the end, then shrink away (each at its own moment).
		float blink = mix(1.0, step(0.35, fract(t * 7.0 + r * 9.0)), smoothstep(0.45, 0.6, u));
		size *= (1.0 - smoothstep(0.55 + r * 0.25, 0.75 + r * 0.25, u)) * blink * step(u, 1.0);
		// White-hot first, then its own color.
		v_color = mix(vec3(1.0, 0.98, 0.9), mix(color_a.rgb, color_b.rgb, UV2.y), smoothstep(0.02, 0.14, u));
		v_glow = mix(1.35, 0.85, smoothstep(0.0, 0.6, u));
	}
	vec3 center = MODEL_MATRIX[3].xyz + here;
	vec3 view_here = (VIEW_MATRIX * vec4(center, 1.0)).xyz;
	vec3 view_before = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + before, 1.0)).xyz;
	// Stretch the diamond along the way it flies (a little streak).
	vec2 along = view_here.xy - view_before.xy;
	float speed = length(along);
	along = speed > 0.001 ? along / speed : vec2(0.0, 1.0);
	vec2 across = vec2(-along.y, along.x);
	float stretch = 1.0 + min(speed / max(size, 0.001) * 0.9, 3.5);
	vec2 corner = (UV - 0.5) * 2.0 * size;
	view_here.xy += across * corner.x + along * corner.y * stretch;
	v_uv = (UV - 0.5) * 2.0;
	POSITION = PROJECTION_MATRIX * vec4(view_here, 1.0);
}

void fragment() {
	// A fat diamond with a pale heart: two flat toon tones.
	float d = abs(v_uv.x) + abs(v_uv.y);
	if (d > 1.0) {
		discard;
	}
	vec3 c = mix(v_color, vec3(1.0, 0.98, 0.88), step(d, 0.42));
	ALBEDO = c * brightness * v_glow;
}
