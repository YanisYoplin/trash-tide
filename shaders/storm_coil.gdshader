// A folded ribbon with a white-hot middle, a cyan band and a dark ink edge.
// Its clock comes from the pausable coil, not TIME. Each bend is a mesh row.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

instance uniform vec3 span = vec3(1.0, 0.0, 0.0);
instance uniform float spark = 0.0;
instance uniform float age = 0.0;
varying float across;

void vertex() {
	float u = VERTEX.z + 0.5;
	float arch = 4.0 * u * (1.0 - u);
	float row = round(14.0 * u);
	float kick = fract(sin(row * 17.9 + spark * 3.7) * 4375.8);
	float zig = (mod(row, 2.0) * 2.0 - 1.0) * (0.28 + 0.62 * kick);
	float run = length(span.xz);
	vec3 side = vec3(-span.z, 0.0, span.x) / max(run, 0.001);
	vec3 p = MODEL_MATRIX[3].xyz + span * (u - 0.5);
	p.y += arch * (1.2 + min(run * 0.16, 3.0) + zig);
	p += side * arch * (kick - 0.5) * min(2.6, run * 0.3);

	// Face the viewer, including when looking down the bolt from the deck.
	vec3 axis = span + vec3(0.0, 0.001, 0.0);
	vec3 rim = cross(axis, INV_VIEW_MATRIX[3].xyz - p);
	if (length(rim) < 0.001) {
		rim = INV_VIEW_MATRIX[0].xyz;
	}
	across = VERTEX.x * 2.0;
	float width = (0.17 + min(run * 0.012, 0.18)) * (1.0 - age * 0.74);
	p += normalize(rim) * across * width;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float d = abs(across);
	vec3 ink = mix(vec3(0.015, 0.075, 0.51), vec3(0.01, 0.94, 1.0), 1.0 - smoothstep(0.74, 0.84, d));
	ALBEDO = mix(ink, vec3(1.0, 1.0, 0.88), 1.0 - smoothstep(0.33, 0.48, d));
	ALPHA = (1.0 - smoothstep(0.42, 1.0, age)) * (1.0 - smoothstep(0.9, 1.0, d));
}
