// A compact curling V of green water. No lane or aiming marks: those belong
// only to the captain's Channel Cutter. The mesh moves with the real catch.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/include/waves.gdshaderinc"

global uniform vec3 fx_unlit_tint;
uniform float travel = 0.0;
varying vec2 foam;

void vertex() {
	float side = VERTEX.x * 2.0;
	float aft = VERTEX.z * 7.0 + 2.0;
	float curl = abs(side) * 1.35 + 0.1 * sin(23.0 * side + travel);
	vec3 local_point = vec3(VERTEX.x, 0.0, aft + curl);
	vec3 world = (MODEL_MATRIX * vec4(local_point, 1.0)).xyz;
	vec3 wave_n;
	vec3 drift = ocean_displace(world.xz, wave_n);
	float crest = 1.0 - smoothstep(0.0, 1.9, abs(aft));
	world.y = 0.18 + crest * (1.1 + 0.32 * abs(side));
	foam = vec2(side, aft);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world + drift, 1.0));
}

void fragment() {
	float side = abs(foam.x);
	float aft = foam.y;
	float froth = sin(foam.x * 37.0 + travel) * 0.13;
	float lip = 1.0 - smoothstep(0.28, 0.4, abs(aft + froth));
	float lace = 1.0 - smoothstep(0.05, 0.17, abs(aft - 1.2 - froth * 2.0));
	float wash = smoothstep(-1.2, -0.3, aft) * (1.0 - smoothstep(0.4, 4.8, aft));
	vec3 water = mix(vec3(0.0, 0.65, 0.42), vec3(0.52, 1.0, 0.78), lace);
	ALBEDO = mix(water, vec3(1.0, 0.99, 0.8), lip) * fx_unlit_tint;
	ALPHA = max(lip, wash * 0.84) * (1.0 - smoothstep(0.89, 1.0, side));
}
