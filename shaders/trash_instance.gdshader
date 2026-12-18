// =============================================================================
// trash_instance.gdshader: cel-shaded floating trash (spec section 4.3).
//
// One material per trash type, drawn as a MultiMesh: every piece of that type
// near the camera in a single draw call. Motion comes from trash_motion
// (no per-piece scripts, no per-frame uploads).
//
// Paint jobs: mesh areas whose vertex-color alpha is 0.25 take paint_primary,
// alpha 0.5 take paint_secondary (vertex RGB shades them), alpha 1 keeps the
// mesh's own color. The piece's paint job index is INSTANCE_CUSTOM.z.
// =============================================================================
shader_type spatial;
render_mode world_vertex_coords, cull_back, depth_draw_opaque;

#include "res://shaders/include/waves.gdshaderinc"
#include "res://shaders/include/noise.gdshaderinc"
#include "res://shaders/include/toon_light.gdshaderinc"
#include "res://shaders/include/trash_motion.gdshaderinc"

// Linear colors, one per paint job (set from the TrashType resource).
uniform vec3 paint_primary[4];
uniform vec3 paint_secondary[4];
uniform vec3 hover_color : source_color = vec3(1.0, 0.85, 0.23);
// Self-glow (the golden duck shines even in shadow).
uniform float emission_strength = 0.0;
uniform float band_threshold = 0.02;
uniform float band_softness = 0.012;
uniform float rim_strength = 0.3;
uniform float spec_strength = 0.9;
// First-person hands ("view model"): squeeze depth toward the camera (0 = normal).
uniform float view_model_depth : hint_range(0.0, 0.99) = 0.0;

varying flat vec4 v_custom;
varying float v_shiny;
varying vec3 v_world;
varying float v_cloud;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec4 c = trash_custom(INSTANCE_CUSTOM, origin);
	v_custom = c;
	vec3 move;
	mat3 rot;
	float s;
	trash_motion(origin, c, move, rot, s);
	VERTEX = origin + move + rot * (VERTEX - origin) * s;
	NORMAL = rot * NORMAL;
	v_shiny = CUSTOM0.w;
	v_world = VERTEX;
	vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(VERTEX, 1.0));
	clip.z = mix(clip.z, clip.w, view_model_depth);
	POSITION = clip;
}

void fragment() {
	int idx = clamp(int(v_custom.z + 0.5), 0, 3);
	vec3 base = COLOR.rgb;
	if (COLOR.a < 0.375) {
		base *= paint_primary[idx];
	} else if (COLOR.a < 0.75) {
		base *= paint_secondary[idx];
	}
	float hover = v_custom.y;
	// Hover highlight that works even when outlines are off: a bright rim.
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim_mask = smoothstep(0.5, 0.56, rim);
	ALBEDO = mix(base, hover_color, hover * 0.2);
	EMISSION = base * emission_strength + hover_color * hover * (0.1 + 0.6 * rim_mask);
	v_cloud = cloud_shadow_at(v_world.xz);
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL,
			band_threshold, band_softness, v_cloud, v_shiny * spec_strength, rim_strength,
			DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
