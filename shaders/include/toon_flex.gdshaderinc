// =============================================================================
// toon_flex.gdshaderinc: wind-driven cloth motion (sails billow, flags flap).
//
// Meshes mark which vertices may move in their UV2 channel:
//   UV2.x = billow weight (sails puff out sideways with the wind)
//   UV2.y = flutter weight (flags ripple along their length)
// Everything else has UV2 = (0, 0) and is left untouched. The outline shader
// includes this file too, so outlines move exactly with the cloth.
// =============================================================================

global uniform float world_time;
// xy = wind direction (world XZ), z = strength (1 = breeze), w = gust (unused yet).
global uniform vec4 wind;

const float SAIL_BILLOW_METERS = 0.22;
const float FLAG_FLUTTER_METERS = 0.10;
const float FLAG_WAVE_SPEED = 11.0;
const float FLAG_WAVE_DENSITY = 9.0;

vec3 toon_flex(vec3 v, vec2 weights, mat4 model) {
	if (weights.x <= 0.0 && weights.y <= 0.0) {
		return v;
	}
	// Wind in the model's own space (rotation only, so transpose == inverse).
	vec3 wind_local = transpose(mat3(model)) * vec3(wind.x, 0.0, wind.y);
	float side = wind_local.x >= 0.0 ? 1.0 : -1.0;
	float gust = 0.82 + 0.18 * sin(world_time * 1.7 + v.y * 0.8) + 0.06 * sin(world_time * 4.3 + v.z * 3.0);
	v.x += side * weights.x * SAIL_BILLOW_METERS * wind.z * gust * (0.45 + 0.55 * abs(wind_local.x));
	// A ripple travelling from the mast toward the flag tip.
	float ph = world_time * FLAG_WAVE_SPEED - v.z * FLAG_WAVE_DENSITY;
	float strength = 0.6 + 0.4 * wind.z;
	v.x += weights.y * FLAG_FLUTTER_METERS * sin(ph) * strength;
	v.y += weights.y * FLAG_FLUTTER_METERS * 0.35 * sin(ph * 0.7 + 1.3) * strength;
	return v;
}
