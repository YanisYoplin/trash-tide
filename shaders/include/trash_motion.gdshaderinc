// =============================================================================
// trash_motion.gdshaderinc: how a floating piece of trash moves.
//
// A million pieces can't each have a script, so ALL of their motion happens
// here on the GPU: riding the waves (same wave math as the sea), bobbing,
// tipping with the slope, a lazy spin, the hover "lift + jiggle", shrinking
// away at the edge of the near field (where the far-away trash "crust" painted
// on the sea takes over), and being stirred by the boat: a ring of bobbing
// when it bumps into the trash, and a dip-and-lean as it sails past.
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
// The boat stirs the trash (Phase 2).
// trash_push: xy = where the boat bumped into trash (world XZ), z = seconds
// since, w = how high the pieces bob (m).
global uniform vec4 trash_push;
// trash_push_shape: x = how far the bump ring spreads (m), y = how long it
// lasts (s), z = how close the hull must pass to rock a piece (m), w = how far
// those pieces dip and lean away (m).
global uniform vec4 trash_push_shape;
// The boat: see ocean.gdshader for what is packed in these.
global uniform vec4 boat_pose;
global uniform vec4 boat_hull;
global uniform vec4 boat_motion;
// The tool's area (Phase 3): every piece a net / magnet / vacuum would catch
// lights up. tool_area: xy = center (world XZ; the cone's tip), z = radius (or
// the cone's length), w = strength 0..1. tool_area_shape: xy = cone direction,
// z = cos(half angle), w = flags (1 circle, 2 cone, +4 metal only).
global uniform vec4 tool_area;
global uniform vec4 tool_area_shape;
// Phase 5. The Whirlpool Generator: pieces near it get dragged round and
// round, inward and down. xy = center (world XZ), z = radius (m), w = how far
// along it is (0 = off, 0..1 over its life).
global uniform vec4 vortex;
// The Orbital Laser: pieces under the beam float up, jiggle and glow before
// they vanish. xy = center (world XZ), z = radius (m), w = heat 0..1.
global uniform vec4 laser_burn;

// true = a piece in the sea (MultiMesh); false = a loose piece (flying, on deck).
uniform bool floating = true;
uniform float bob_amplitude = 0.03;
uniform float bob_speed = 2.2;
uniform float tilt_follow = 0.75;
uniform float hover_lift = 0.16;
uniform float hover_scale = 1.12;
// Metal trash (the magnet only lights up these).
uniform bool metal = false;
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

// How the boat stirs a piece at `p`: moves it by `offset` and tips its `up`.
void boat_nudge(vec2 p, float phase, inout vec3 up, out vec3 offset) {
	offset = vec3(0.0);
	// 1. A bump sends a ring of bobbing out through the trash.
	if (trash_push.z < trash_push_shape.y) {
		vec2 from_hit = p - trash_push.xy;
		float dist = length(from_hit);
		float life = trash_push.z / max(trash_push_shape.y, 0.01);
		float behind = life * trash_push_shape.x - dist; // > 0 once the ring has passed
		float amount = step(0.0, behind) * (1.0 - smoothstep(0.0, trash_push_shape.x, dist)) * (1.0 - life);
		float bob = sin(behind * 6.0) * amount;
		offset.y += bob * trash_push.w;
		up = normalize(up + vec3(from_hit.x, 0.0, from_hit.y) / max(dist, 0.05) * bob * 0.35);
	}
	// 2. Sailing past: pieces next to the hull dip, bob and lean away from it.
	float speed = abs(boat_motion.z);
	if (speed > 0.01 && boat_pose.w > 0.5) {
		vec2 rel = p - boat_pose.xy;
		float c = cos(boat_pose.z);
		float s = sin(boat_pose.z);
		// Into the boat's own space, then the closest point on its middle line.
		vec2 local = vec2(c * rel.x - s * rel.y, s * rel.x + c * rel.y);
		local.y -= boat_hull.w;
		float half_len = max(boat_hull.y - boat_hull.x, 0.0);
		vec2 off_line = vec2(local.x, local.y - clamp(local.y, -half_len, half_len));
		float gap = length(off_line);
		float near = 1.0 - smoothstep(boat_hull.x, boat_hull.x + trash_push_shape.z, gap);
		vec2 away_l = off_line / max(gap, 0.05);
		vec2 away = vec2(c * away_l.x + s * away_l.y, -s * away_l.x + c * away_l.y);
		float sway = near * speed;
		offset.y += (sin(world_time * 6.0 + phase * 5.0) * 0.5 - 0.5) * trash_push_shape.w * sway;
		offset.xz += away * sway * trash_push_shape.w;
		up = normalize(up + vec3(away.x, 0.0, away.y) * sway * 0.4);
	}
}

// How much a piece at `p` glows because it's inside the tool's area.
float tool_glow(vec2 p) {
	if (tool_area.w <= 0.001) {
		return 0.0;
	}
	int flags = int(tool_area_shape.w + 0.5);
	if ((flags & 4) != 0 && !metal) {
		return 0.0;
	}
	vec2 d = p - tool_area.xy;
	float dist = length(d);
	float inside = step(dist, tool_area.z);
	if ((flags & 2) != 0 && dist > 1e-4) {
		inside *= step(tool_area_shape.z, dot(d / dist, tool_area_shape.xy));
	}
	return inside * tool_area.w * 0.65;
}

// The piece's numbers (see the top of this file), plus the tool-area glow.
vec4 trash_custom(vec4 instance_custom, vec3 origin) {
	if (!floating) {
		return free_custom;
	}
	vec4 c = instance_custom;
	c.y = max(c.y, tool_glow(origin.xz));
	if (laser_burn.w > 0.001) {
		// Under the laser: they glow and jiggle like hovered pieces.
		float under = 1.0 - smoothstep(laser_burn.z * 0.9, laser_burn.z * 1.1, length(origin.xz - laser_burn.xy));
		c.y = max(c.y, under * laser_burn.w);
	}
	return c;
}

// The Whirlpool Generator drags pieces near it round, inward and down.
void vortex_pull(vec2 p, float seed, inout vec3 move, inout mat3 rot) {
	if (vortex.w <= 0.0 || vortex.w >= 1.0) {
		return;
	}
	vec2 rel = p - vortex.xy;
	float dist = length(rel);
	float reach = vortex.z * 1.35;
	if (dist >= reach) {
		return;
	}
	// Spins up fast, then keeps turning; stronger toward the middle.
	float on = smoothstep(0.0, 0.12, vortex.w);
	float near = 1.0 - dist / reach;
	// The circle it has already eaten (same curve as BigTools' reach_share:
	// smoothstep(0.08, 0.8, age) x radius). Pieces just outside it are dragged
	// almost to the middle, so they vanish right as they arrive there.
	float eaten = smoothstep(0.08, 0.8, vortex.w) * vortex.z;
	float pull = 1.0 - clamp(max(dist - eaten, 0.0) / (vortex.z * 0.55), 0.0, 1.0);
	pull *= pull;
	// Pieces outside the circle are never taken: they only lean in a little.
	pull *= mix(1.0, 0.25, smoothstep(vortex.z, reach, dist));
	float turn = on * (near * (1.2 + near * 2.5) * vortex.w * 3.5 + pull * 4.0);
	float c = cos(turn);
	float s = sin(turn);
	float shrink = 1.0 - on * max(near * 0.45, pull * 0.95);
	vec2 swirled = vec2(c * rel.x - s * rel.y, s * rel.x + c * rel.y) * shrink;
	move.xz += swirled - rel;
	move.y -= on * (near * near * 0.6 + pull * pull * 0.9);
	rot = rot * rot_y(turn * (1.0 + seed));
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
		vec3 nudge;
		boat_nudge(origin.xz, phase, up, nudge);
		float spin = sin(world_time * 0.23 + phase * 3.1) * 0.4 * (seed - 0.5);
		rot = tip_to(up) * rot_y(spin);
		move = d + nudge + vec3(0.0, sin(world_time * bob_speed + phase) * bob_amplitude, 0.0);
		vortex_pull(origin.xz, seed, move, rot);
		if (laser_burn.w > 0.001) {
			// Lifted up into the beam, a little higher every moment.
			float under = 1.0 - smoothstep(laser_burn.z * 0.9, laser_burn.z * 1.1, length(origin.xz - laser_burn.xy));
			move.y += under * laser_burn.w * (0.25 + seed * 0.5);
		}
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
