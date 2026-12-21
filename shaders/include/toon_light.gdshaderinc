// =============================================================================
// toon_light.gdshaderinc: the cel-shading heart of the game's look.
//
// Call toon_light(...) from a shader's light() function. The environment's
// ambient light is switched off on purpose, so this function decides ALL of
// the lighting:
//   lit side    = color x warm sunlight
//   shadow side = color x sunlight x toon_shadow_tint (a cool blue-purple)
// with a crisp edge between the two. Shadows are never grey or black.
// =============================================================================

// Linear-space color that shadows multiply by (set from data/world_look.tres).
global uniform vec3 toon_shadow_tint;

void toon_light(vec3 normal, vec3 light_dir, vec3 view, float attenuation, vec3 light_color,
		bool directional, float threshold, float softness, float occlusion,
		float spec_amount, float rim_amount, inout vec3 diffuse_out, inout vec3 specular_out) {
	float ndl = dot(normal, light_dir);
	// Hard two-tone band (softness is a hair of anti-aliasing, not a gradient).
	float band = smoothstep(threshold - softness, threshold + softness, ndl);
	vec3 sun = light_color / PI;
	float lit;
	if (directional) {
		// Received shadows get the same hard edge as the shading band.
		float shadow = smoothstep(0.44, 0.56, attenuation);
		lit = band * shadow * (1.0 - occlusion);
		diffuse_out += sun * mix(toon_shadow_tint, vec3(1.0), lit);
	} else {
		// Point / spot lights only add light; their falloff stays smooth.
		lit = band * attenuation;
		diffuse_out += sun * lit;
	}
	// Hard-edged specular "blob" on shiny surfaces (tin, varnish, ducks...).
	if (spec_amount > 0.0) {
		vec3 h = normalize(light_dir + view);
		float spec = smoothstep(0.952, 0.962, dot(normal, h)) * lit;
		specular_out += sun * spec * spec_amount;
	}
	// Thin bright rim on the sun-facing silhouette.
	if (rim_amount > 0.0) {
		float rim = 1.0 - max(dot(normal, view), 0.0);
		float rim_mask = smoothstep(0.66, 0.70, rim) * smoothstep(0.0, 0.3, ndl) * lit;
		specular_out += sun * rim_mask * rim_amount;
	}
}
