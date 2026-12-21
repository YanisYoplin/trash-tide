// =============================================================================
// fx_streak.gdshader: the thin white wind streaks that whip past (spec 14.3).
//
// Each streak is a ribbon laid along a path (some paths loop-the-loop). A
// window slides along the path: the head draws the line on, the tail rubs it
// out behind, so a short pointed stroke races along the curve while the whole
// thing drifts with the wind. The ribbon always turns its flat side to the camera.
//
// Mesh channels (built by ToonFx._streak_mesh):
//   VERTEX        a point on the path (the ribbon's middle line)
//   CUSTOM0.xyz   the path's direction at that point
//   UV.x          0 at the start of the path .. 1 at its end
//   UV.y          0 / 1 = the ribbon's two edges
// Per instance: COLOR.rgb = drift velocity (m/s), INSTANCE_CUSTOM = x birth
// time, y lifetime, z width (m), w random seed.
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, world_vertex_coords, shadows_disabled;

#include "res://shaders/include/fx_motion.gdshaderinc"

global uniform vec3 fx_unlit_tint;

uniform vec3 streak_color : source_color = vec3(1.0);
// Share of the path visible at once.
uniform float window = 0.55;

varying float v_along;
varying flat float v_head;
varying flat float v_tail;

void vertex() {
	float age = fx_age(INSTANCE_CUSTOM.x);
	float u = age / max(INSTANCE_CUSTOM.y, 0.001);
	float alive = step(0.0, u) * step(u, 1.0);
	float span = 1.0 + window;
	float head = clamp(u * span, 0.0, 1.0);
	float tail = clamp(u * span - window, 0.0, 1.0);
	v_head = head;
	v_tail = tail;
	v_along = UV.x;
	vec3 tangent = normalize(mat3(MODEL_MATRIX) * CUSTOM0.xyz);
	vec3 mid = VERTEX + COLOR.rgb * age;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - mid);
	vec3 side = normalize(cross(tangent, to_cam));
	// Pointed at both ends of the visible window, fattest in the middle.
	float x = clamp((UV.x - tail) / max(head - tail, 0.001), 0.0, 1.0);
	float inside = step(tail, UV.x) * step(UV.x, head);
	float w = INSTANCE_CUSTOM.z * pow(sin(3.14159 * x), 0.6) * inside * alive;
	VERTEX = mid + side * (UV.y - 0.5) * 2.0 * w;
}

void fragment() {
	if (v_along > v_head || v_along < v_tail) {
		discard;
	}
	ALBEDO = streak_color * fx_unlit_tint;
}
