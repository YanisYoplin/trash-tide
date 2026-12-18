// =============================================================================
// trash_motion.gdshaderinc: how a floating piece of trash moves.
//
// A million pieces can't each have a script, so ALL of their motion happens
// here on the GPU: riding the waves (same wave math as the sea), bobbing,
// tipping with the slope, a lazy spin, the hover "lift + jiggle", and shrinking
// away at the edge of the near field (where the far-away trash "crust" painted
// on the sea takes over).
//
// Per-piece numbers arrive in INSTANCE_CUSTOM (or free_custom for loose pieces):
//   x = bob phase 0..1, y = hover 0..1, z = paint job index, w = random seed 0..1
//
// Include waves.gdshaderinc BEFORE this file.
// =============================================================================

global uniform float world_time;
// Near field: xy = center (world XZ), z = radius where pieces start shrinking,
// w = radius where they are gone (m).
global uniform vec4 trash_near;

// true = a piece in the sea (MultiMesh); false = a loose piece (flying, on deck).
uniform bool floating = true;
uniform float bob_amplitude = 0.03;
uniform float bob_speed = 2.2;
uniform float tilt_follow = 0.75;
uniform float hover_lift = 0.16;
uniform float hover_scale = 1.12;
// Loose pieces aren't in a MultiMesh, so their numbers come from here instead.
instance uniform vec4 free_custom = vec4(0.0, 0.0, 0.0, 0.5);

mat3 rot_axis(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	float t = 1.0 - c;
	vec3 a = axis;
	return mat3(
			vec3(t * a.x * a.x + c, t * a.x * a.y + s * a.z, t * a.x * a.z - s * a.y),
			vec3(t * a.x * a.y - s * a.z, t * a.y * a.y + c, t * a.y * a.z + s * a.x),
			vec3(t * a.x * a.z + s * a.y, t * a.y * a.z - s * a.x, t * a.z * a.z + c));
}

mat3 rot_y(float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

// Shortest rotation that turns straight-up into `up`.
mat3 tip_to(vec3 up) {
	vec3 axis = vec3(up.z, 0.0, -up.x); // cross((0, 1, 0), up)
	float s = length(axis);
	if (s < 1e-5) {
		return mat3(1.0);
	}
	return rot_axis(axis / s, atan(s, up.y));
}

vec4 trash_custom(vec4 instance_custom) {
	return floating ? instance_custom : free_custom;
}

// Where this piece is this frame:
//   move  = how far its pivot moves from the rest position (waves + bob + lift)
//   rot   = how it is tipped and turned around its pivot
//   scale = how big it is drawn (0 = hidden: beyond the near field)
void trash_motion(vec3 origin, vec4 custom, out vec3 move, out mat3 rot, out float scale) {
	float phase = custom.x * 6.2831853;
	float hover = custom.y;
	float seed = custom.w;
	if (floating) {
		vec3 wave_n;
		vec3 d = ocean_displace(origin.xz, wave_n);
		float r = length(origin.xz - trash_near.xy);
		scale = 1.0 - smoothstep(trash_near.z, trash_near.w, r);
		vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), wave_n, tilt_follow));
		float rock = 0.5 + seed;
		vec3 wobble = vec3(sin(world_time * bob_speed * 0.63 + phase * 1.7) * 0.13,
				0.0, sin(world_time * bob_speed * 0.47 + phase * 2.3) * 0.1) * rock;
		up = normalize(up + wobble * tilt_follow);
		float spin = sin(world_time * 0.23 + phase * 3.1) * 0.4 * (seed - 0.5);
		rot = tip_to(up) * rot_y(spin);
		move = d + vec3(0.0, sin(world_time * bob_speed + phase) * bob_amplitude, 0.0);
	} else {
		scale = 1.0;
		rot = mat3(1.0);
		move = vec3(0.0);
	}
	// Hovered: lift out of the water, grow a touch and jiggle with excitement.
	float jiggle = 1.0 + hover * 0.05 * sin(world_time * 14.0);
	scale *= (1.0 + hover * (hover_scale - 1.0)) * jiggle;
	move.y += hover * hover_lift;
}
