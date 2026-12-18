// =============================================================================
// sparkle.gdshader: four-point toon star sparkles (spec section 14.4).
//
// Drawn as a MultiMesh of small quads that always face the camera. Each star
// circles its anchor (e.g. a golden duck), twinkles in and out, and rides the
// waves when `floating` is on. INSTANCE_CUSTOM:
//   x = phase 0..1, y = orbit radius (m), z = height above the anchor (m), w = speed 0..1
// =============================================================================
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/include/waves.gdshaderinc"

global uniform float world_time;
global uniform vec4 trash_near;

uniform vec3 color_core : source_color = vec3(1.0, 1.0, 0.92);
uniform vec3 color_edge : source_color = vec3(1.0, 0.76, 0.18);
uniform float star_size = 0.16;
// Above 1 = glows (the environment's glow picks up anything brighter than white).
uniform float intensity = 2.4;
uniform bool floating = true;

varying float v_twinkle;
varying vec2 v_uv;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec4 c = INSTANCE_CUSTOM;
	vec3 move = vec3(0.0);
	float fade = 1.0;
	if (floating) {
		vec3 wave_n;
		move = ocean_displace(origin.xz, wave_n);
		fade = 1.0 - smoothstep(trash_near.z, trash_near.w, length(origin.xz - trash_near.xy));
	}
	float t = world_time * (0.5 + c.w) + c.x * 6.2831853;
	vec3 orbit = vec3(cos(t) * c.y, c.z + 0.05 * sin(t * 2.3), sin(t) * c.y);
	float tw = pow(max(sin(world_time * (2.2 + c.w * 3.0) + c.x * 40.0), 0.0), 3.0);
	v_twinkle = tw;
	vec3 center = origin + move + orbit;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float s = star_size * (0.3 + tw) * fade;
	vec3 world = center + (right * VERTEX.x + up * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
	v_uv = VERTEX.xy;
}

void fragment() {
	vec2 q = abs(v_uv * 2.0);
	// Two thin crossing diamonds = a four-point star, plus a round hot core.
	float star = max(1.0 - (q.x + q.y * 5.0), 1.0 - (q.y + q.x * 5.0));
	float core = 1.0 - smoothstep(0.0, 0.32, length(q));
	float a = smoothstep(0.0, 0.1, star) + core * 0.6;
	vec3 col = mix(color_edge, color_core, clamp(core * 1.6 + 0.25, 0.0, 1.0));
	ALBEDO = col * a * intensity * v_twinkle;
}
