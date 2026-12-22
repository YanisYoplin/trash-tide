// =============================================================================
// tornado.gdshader: the TRASHNADO's funnel (chat sabotage, Phase 8).
//
// A twisted cone (StreamModels.tornado: uv.x = around, uv.y = up) that bends
// like a snake and spins. Cartoon bands of grey-green dust wind up it; the
// same toon lighting as everything else, so it sits in the scene.
// =============================================================================
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

global uniform float world_time;

#include "res://shaders/include/noise.gdshaderinc"
#include "res://shaders/include/toon_light.gdshaderinc"

uniform vec3 dust_color : source_color = vec3(0.62, 0.66, 0.58);
uniform vec3 band_color : source_color = vec3(0.42, 0.46, 0.4);
uniform vec3 trash_color : source_color = vec3(0.55, 0.42, 0.3);
// Turns per second.
uniform float spin = 1.4;
// How far the funnel snakes sideways at the top (units of its height).
uniform float sway = 0.08;
// 0 = gone, 1 = full size (it grows up from the water and shrinks away).
uniform float grow = 1.0;

varying vec3 v_world;
varying float v_cloud;

void vertex() {
	float v = UV.y;
	float t = world_time;
	// Snake: the funnel's middle line wanders, more toward the top.
	vec2 bend = vec2(sin(t * 1.3 + v * 3.0), cos(t * 1.1 + v * 2.4)) * sway * v * v;
	VERTEX.xz = VERTEX.xz * grow + bend;
	VERTEX.y *= grow;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = world_time;
	// Bands that wind up and round as it spins.
	float wind = UV.x * 3.0 - UV.y * 4.0 + t * spin;
	float bands = step(0.55, fract(wind));
	float specks = step(0.82, fract(UV.x * 11.0 + UV.y * 23.0 - t * spin * 2.3));
	vec3 col = mix(dust_color, band_color, bands);
	col = mix(col, trash_color, specks * 0.6 * step(0.15, UV.y));
	// Darker near the water where the spray is.
	col *= mix(0.78, 1.0, smoothstep(0.0, 0.25, UV.y));
	ALBEDO = col;
	v_cloud = cloud_shadow_at(v_world.xz);
}

void light() {
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL,
			0.02, 0.012, v_cloud, 0.0, 0.25, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
