// =============================================================================
// fx_curl.gdshader: the spiral "curl tails" that fly off toon smoke (spec 14.4).
//
// A flat ribbon shaped like a curl, always turned to face the camera. It rides
// along with its puff (same motion), unrolls out of it, then winds itself up
// into its own tip and is gone. White (or smoke colored) with an ink edge.
//
// Mesh channels (built by ToonFx._curl_mesh):
//   VERTEX.xy   the curl's shape, in "curl sizes" (the instance scale)
//   UV.x        0 at the root (by the puff) .. 1 at the curled-up tip
//   UV.y        0 / 1 = the ribbon's two edges
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

#include "res://shaders/include/fx_motion.gdshaderinc"

global uniform vec3 outline_color;
// Day/night: unlit effects are multiplied by this, so they dim at night.
global uniform vec3 fx_unlit_tint;

uniform vec3 steam_color : source_color = vec3(0.98);
uniform vec3 smoke_color : source_color = vec3(0.79, 0.78, 0.82);
uniform vec3 soot_color : source_color = vec3(0.36, 0.35, 0.44);
uniform vec3 dust_color : source_color = vec3(0.91, 0.83, 0.65);
// Ink edge width in pixels.
uniform float ink_px = 1.6;

varying vec2 v_uv;
varying flat float v_kind;
varying flat float v_head;
varying flat float v_tail;

void vertex() {
	float age = fx_age(INSTANCE_CUSTOM.x);
	float u = age / max(INSTANCE_CUSTOM.y, 0.001);
	float seed = fract(COLOR.a);
	v_kind = floor(COLOR.a);
	v_uv = UV;
	// Unroll during the first half, wind up during the second.
	v_head = smoothstep(0.04, 0.5, u);
	v_tail = smoothstep(0.45, 1.0, u);
	float alive = step(0.0, u) * step(u, 1.0);
	vec3 center = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz) * alive;
	vec3 moved = center + fx_smoke_offset(age, COLOR.rgb, INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.z);
	// Turn the curl to a random angle in the screen plane.
	float ang = seed * 6.28318;
	vec2 p = VERTEX.xy;
	vec2 r = vec2(p.x * cos(ang) - p.y * sin(ang), p.x * sin(ang) + p.y * cos(ang));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 toward_cam = INV_VIEW_MATRIX[2].xyz;
	// Grows with its puff; sits a touch toward the camera so it draws over it.
	float s = size * (0.6 + 0.4 * smoothstep(0.0, 0.3, u));
	vec3 world = moved + (right * r.x + up * r.y) * s + toward_cam * size * 0.25;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

void fragment() {
	float along = v_uv.x;
	if (along > v_head || along < v_tail) {
		discard;
	}
	vec3 c = steam_color;
	if (v_kind > 0.5 && v_kind < 2.5) {
		c = v_kind < 1.5 ? smoke_color : soot_color;
	} else if (v_kind > 2.5 && v_kind < 3.5) {
		c = smoke_color;
	} else if (v_kind > 3.5) {
		c = dust_color;
	}
	// Ink along both edges and across the two moving ends.
	float edge = abs(v_uv.y - 0.5) * 2.0;
	float ink = step(1.0 - fwidth(edge) * ink_px, edge);
	float fa = fwidth(along) * ink_px;
	ink = max(ink, step(v_head - fa, along));
	if (v_tail > 0.001) {
		ink = max(ink, 1.0 - step(v_tail + fa, along));
	}
	ALBEDO = mix(c * fx_unlit_tint, outline_color, clamp(ink, 0.0, 1.0));
}
