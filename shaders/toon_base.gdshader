// =============================================================================
// toon_base.gdshader: the material for every cel-shaded object (boats, props,
// characters). Colors come from the mesh's vertex colors, so one material (and
// one draw call) covers a whole multi-colored boat.
//
// Mesh channels it reads (written by scripts/world/MeshKit.gd):
//   COLOR        albedo (already linear)
//   UV2          cloth flex weights (see toon_flex.gdshaderinc)
//   CUSTOM0.xyz  smoothed normal (used by the outline pass)
//   CUSTOM0.w    shininess 0..1 (hard specular blob)
// =============================================================================
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/include/noise.gdshaderinc"
#include "res://shaders/include/toon_light.gdshaderinc"
#include "res://shaders/include/toon_flex.gdshaderinc"

// Where the light/shadow edge sits (-1..1 on N.L). Slightly above 0 = chunkier shadows.
uniform float band_threshold = 0.02;
// Anti-aliasing width of the edge (keep tiny: this is not a soft gradient).
uniform float band_softness = 0.012;
uniform float rim_strength = 0.28;
uniform float spec_strength = 0.9;
// First-person hands ("view model"): squeeze their depth toward the camera so
// they always draw in front of the boat and the sea. 0 = a normal object.
uniform float view_model_depth : hint_range(0.0, 0.99) = 0.0;

varying float v_shiny;
varying vec3 v_world;
varying float v_cloud;

void vertex() {
	VERTEX = toon_flex(VERTEX, UV2, MODEL_MATRIX);
	v_shiny = CUSTOM0.w;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	clip.z = mix(clip.z, clip.w, view_model_depth);
	POSITION = clip;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	v_cloud = cloud_shadow_at(v_world.xz);
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL,
			band_threshold, band_softness, v_cloud, v_shiny * spec_strength, rim_strength,
			DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
