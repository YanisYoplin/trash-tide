// =============================================================================
// outline.gdshader: chunky ink outlines ("inverted hull" technique).
//
// Used as the next_pass of toon materials. It draws the mesh a second time,
// pushed outward and showing only its back faces, in the outline color. The
// object itself covers the middle, leaving a crisp ink line around the edge.
//
// - Pushes along the SMOOTHED normal (CUSTOM0.xyz) so hard low-poly corners
//   don't crack open.
// - Pushes in screen space, so the line is N pixels wide no matter the
//   resolution, and gets thinner for far-away objects (outline_params).
// =============================================================================
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

#include "res://shaders/include/toon_flex.gdshaderinc"

global uniform vec3 outline_color;
// x = thickness in pixels, y = distance (m) with full thickness, z = min scale far away.
global uniform vec4 outline_params;
// Per-material multiplier (e.g. thinner outlines on small trash).
uniform float thickness_scale = 1.0;
// First-person hands ("view model"): squeeze depth toward the camera (0 = normal).
uniform float view_model_depth : hint_range(0.0, 0.99) = 0.0;
// Per-object highlight: rgb = color, a = strength (0 = normal ink). Used to
// light up the recycler in yellow when the mouse is over it.
instance uniform vec4 outline_override = vec4(0.0);

varying flat vec4 v_override;

void vertex() {
	vec3 v = toon_flex(VERTEX, UV2, MODEL_MATRIX);
	vec3 n = CUSTOM0.xyz;
	if (dot(n, n) < 1e-6) {
		n = NORMAL;
	}
	vec4 view_pos = MODELVIEW_MATRIX * vec4(v, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	vec3 view_n = normalize(mat3(MODELVIEW_MATRIX) * n);
	// Direction of the normal on screen, measured in pixels.
	vec2 screen_n = (PROJECTION_MATRIX * vec4(view_n, 0.0)).xy * VIEWPORT_SIZE * 0.5;
	float len = length(screen_n);
	screen_n = len > 1e-5 ? screen_n / len : vec2(0.0);
	float dist = max(-view_pos.z, 0.001);
	float scale = clamp(outline_params.y / dist, outline_params.z, 1.0);
	v_override = outline_override;
	float px = outline_params.x * thickness_scale * scale * (1.0 + outline_override.a * 0.5);
	clip.xy += screen_n * px * 2.0 / VIEWPORT_SIZE * clip.w;
	clip.z = mix(clip.z, clip.w, view_model_depth);
	POSITION = clip;
}

void fragment() {
	ALBEDO = mix(outline_color, v_override.rgb, v_override.a);
}
