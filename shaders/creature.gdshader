// =============================================================================
// creature.gdshader: cel-shaded wildlife (fish, gulls, turtles, dolphins,
// orcas, the humpback). Same toon lighting as every other object
// (toon_light), with the body motion from creature_motion.gdshaderinc.
// Used on MultiMeshes with custom data (see that file).
// =============================================================================
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/include/noise.gdshaderinc"
#include "res://shaders/include/toon_light.gdshaderinc"
#include "res://shaders/include/creature_motion.gdshaderinc"

uniform float band_threshold = 0.02;
uniform float band_softness = 0.012;
uniform float rim_strength = 0.3;
uniform float spec_strength = 0.9;

varying float v_shiny;
varying vec3 v_world;
varying float v_cloud;

void vertex() {
	VERTEX = creature_motion(VERTEX, INSTANCE_CUSTOM);
	v_shiny = CUSTOM0.w;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
