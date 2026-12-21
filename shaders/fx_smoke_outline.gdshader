// =============================================================================
// fx_smoke_outline.gdshader: the ink outline around each smoke puff.
//
// The next_pass of fx_smoke. It moves the puff exactly like fx_smoke does,
// then pushes it outward in screen space and draws only the back faces, the
// same "inverted hull" trick as outline.gdshader.
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, world_vertex_coords, shadows_disabled;

#include "res://shaders/include/fx_motion.gdshaderinc"

global uniform vec3 outline_color;
// x = thickness in pixels, y = distance (m) with full thickness, z = min scale far away.
global uniform vec4 outline_params;
// Smoke gets a slightly thinner line than solid things.
uniform float thickness_scale = 0.8;

void vertex() {
	float age = fx_age(INSTANCE_CUSTOM.x);
	float u = age / max(INSTANCE_CUSTOM.y, 0.001);
	float seed = fract(COLOR.a);
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 moved = center + fx_smoke_offset(age, COLOR.rgb, INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.z);
	float wob = 1.0 + 0.07 * sin(world_time * 5.0 + seed * 40.0 + VERTEX.y * 3.0);
	vec3 world = moved + (VERTEX - center) * fx_smoke_scale(u) * wob;
	vec4 view_pos = VIEW_MATRIX * vec4(world, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	vec3 view_n = normalize(mat3(VIEW_MATRIX) * NORMAL);
	vec2 screen_n = (PROJECTION_MATRIX * vec4(view_n, 0.0)).xy * VIEWPORT_SIZE * 0.5;
	float len = length(screen_n);
	screen_n = len > 1e-5 ? screen_n / len : vec2(0.0);
	float dist = max(-view_pos.z, 0.001);
	float scale = clamp(outline_params.y / dist, outline_params.z, 1.0);
	float px = outline_params.x * thickness_scale * scale;
	clip.xy += screen_n * px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color;
}
