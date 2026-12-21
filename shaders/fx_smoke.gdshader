// =============================================================================
// fx_smoke.gdshader: round, puffy cartoon smoke balls (spec 14.4).
//
// One MultiMesh draws every puff in the game. Each puff swells, drifts and
// shrinks away entirely on the GPU (see fx_motion.gdshaderinc). Lighting is
// the same hard two-tone toon light as everything else, so smoke sits in flat
// light and shadow bands. Fire puffs glow yellow, then orange, then turn grey.
// =============================================================================
shader_type spatial;
render_mode cull_back, depth_draw_opaque, world_vertex_coords, shadows_disabled;

#include "res://shaders/include/toon_light.gdshaderinc"
#include "res://shaders/include/fx_motion.gdshaderinc"

// Light-side color of each kind (0 steam, 1 smoke, 2 soot, 3 fire, 4 dust).
uniform vec3 steam_color : source_color = vec3(0.98);
uniform vec3 smoke_color : source_color = vec3(0.79, 0.78, 0.82);
uniform vec3 soot_color : source_color = vec3(0.36, 0.35, 0.44);
uniform vec3 fire_hot_color : source_color = vec3(1.0, 0.95, 0.63);
uniform vec3 fire_warm_color : source_color = vec3(1.0, 0.6, 0.24);
uniform vec3 dust_color : source_color = vec3(0.91, 0.83, 0.65);
uniform float fire_glow_share = 0.32;
uniform float band_threshold = 0.05;
uniform float band_softness = 0.015;
uniform float rim_strength = 0.35;

varying flat float v_kind;
varying flat float v_u;

void vertex() {
	float age = fx_age(INSTANCE_CUSTOM.x);
	float u = age / max(INSTANCE_CUSTOM.y, 0.001);
	float seed = fract(COLOR.a);
	v_kind = floor(COLOR.a);
	v_u = u;
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 moved = center + fx_smoke_offset(age, COLOR.rgb, INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.z);
	// A gentle breathing wobble so a cloud of puffs never looks stamped out.
	float wob = 1.0 + 0.07 * sin(world_time * 5.0 + seed * 40.0 + VERTEX.y * 3.0);
	VERTEX = moved + (VERTEX - center) * fx_smoke_scale(u) * wob;
}

vec3 kind_color(float kind, float u) {
	if (kind < 0.5) {
		return steam_color;
	}
	if (kind < 1.5) {
		return smoke_color;
	}
	if (kind < 2.5) {
		return soot_color;
	}
	if (kind < 3.5) {
		// Fire: hot yellow -> orange -> grey smoke.
		float t = u / max(fire_glow_share, 0.01);
		vec3 c = mix(fire_hot_color, fire_warm_color, step(0.45, t));
		return mix(c, smoke_color, step(1.0, t));
	}
	return dust_color;
}

void fragment() {
	vec3 c = kind_color(v_kind, v_u);
	ALBEDO = c;
	// Fire glows on its own (it stays bright in shadow and at night).
	if (v_kind > 2.5 && v_kind < 3.5) {
		EMISSION = c * (1.0 - step(1.0, v_u / max(fire_glow_share, 0.01))) * 0.9;
	}
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL,
			band_threshold, band_softness, 0.0, 0.0, rim_strength,
			DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
