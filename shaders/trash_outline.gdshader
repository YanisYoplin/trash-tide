// =============================================================================
// trash_outline.gdshader: ink outlines for trash (inverted hull, like
// outline.gdshader) that move exactly with trash_instance.gdshader.
//
// Hovered pieces get a thick, bright yellow outline instead of the ink one.
// Removed pieces (zero-size transform) and pieces beyond the near field are
// collapsed to nothing so they don't leave tiny outline "dots" behind.
// Small pieces also drop their outline away from the boat (where it would be
// under a pixel wide anyway); TrashRenderer then draws those pieces without
// this pass at all, which saves a lot of GPU time.
// =============================================================================
shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_front, depth_draw_opaque, shadows_disabled;

#include "res://shaders/include/waves.gdshaderinc"
#include "res://shaders/include/trash_motion.gdshaderinc"

global uniform vec3 outline_color;
// x = thickness in pixels, y = distance (m) with full thickness, z = min scale far away.
global uniform vec4 outline_params;
uniform float thickness_scale = 1.0;
// First-person hands ("view model"): squeeze depth toward the camera (0 = normal).
uniform float view_model_depth : hint_range(0.0, 0.99) = 0.0;
uniform vec3 hover_color : source_color = vec3(1.0, 0.85, 0.23);
// Outline thickness multiplier while hovered.
uniform float hover_thickness = 2.2;
// Outline fades out between these distances from the boat (m); hovered pieces always keep it.
uniform vec2 fade_distance = vec2(100000.0, 100000.0);

varying flat float v_hover;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec4 c = trash_custom(INSTANCE_CUSTOM, origin);
	v_hover = c.y;
	float inst_scale = length(MODEL_MATRIX[0].xyz);
	float boat_dist = length(origin.xz - trash_near.xy);
	float fade = max(1.0 - smoothstep(fade_distance.x, fade_distance.y, boat_dist), v_hover);
	vec3 move = vec3(0.0);
	mat3 rot = mat3(1.0);
	float s = 0.0;
	// Far-away small pieces skip the (costly) wave math entirely.
	if (inst_scale > 1e-5 && fade > 1e-3) {
		trash_motion(origin, c, move, rot, s);
	}
	if (s < 1e-3) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0); // every corner on one spot: nothing drawn
	} else {
		vec3 world = origin + move + rot * (VERTEX - origin) * s;
		vec3 n = CUSTOM0.xyz;
		vec3 nw = dot(n, n) > 1e-6 ? rot * normalize(mat3(MODEL_MATRIX) * n) : rot * NORMAL;
		vec4 view_pos = VIEW_MATRIX * vec4(world, 1.0);
		vec4 clip = PROJECTION_MATRIX * view_pos;
		vec3 view_n = normalize(mat3(VIEW_MATRIX) * nw);
		vec2 screen_n = (PROJECTION_MATRIX * vec4(view_n, 0.0)).xy * VIEWPORT_SIZE * 0.5;
		float len = length(screen_n);
		screen_n = len > 1e-5 ? screen_n / len : vec2(0.0);
		float dist = max(-view_pos.z, 0.001);
		float dist_scale = clamp(outline_params.y / dist, outline_params.z, 1.0);
		float px = outline_params.x * thickness_scale * dist_scale * (1.0 + v_hover * (hover_thickness - 1.0)) * fade;
		clip.xy += screen_n * px * 2.0 / VIEWPORT_SIZE * clip.w;
		clip.z = mix(clip.z, clip.w, view_model_depth);
		POSITION = clip;
	}
}

void fragment() {
	ALBEDO = mix(outline_color, hover_color, v_hover);
}
