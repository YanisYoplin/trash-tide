// A pair of channel markers before launch; a white-tipped wave cuts out
// between them. The CPU keeps the crest over the row actually being cleared.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/include/waves.gdshaderinc"

global uniform vec3 fx_unlit_tint;
// Metres from the boat. A negative value means the captain is still aiming.
uniform float front = -1.0;
varying vec2 lane;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wave_n;
	vec3 drift = ocean_displace(world.xz, wave_n);
	// Local -Z points forward; the plane runs from +0.5 to -0.5.
	lane = vec2(VERTEX.x * 2.0, (0.5 - VERTEX.z) * length(MODEL_MATRIX[2].xyz));
	float crest = 1.0 - smoothstep(0.0, 3.0, abs(lane.y - front));
	world.y = 0.52 + step(0.0, front) * crest * 1.3;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world + drift, 1.0));
}

void fragment() {
	float side = abs(lane.x);
	float aft = front - lane.y;
	float dash = step(0.35, fract(lane.y / 5.0));
	float rail = smoothstep(0.935, 0.97, side) * dash;
	float arrow = (1.0 - smoothstep(0.035, 0.075, abs(fract((lane.y + side * 3.0) / 12.0) - 0.5)))
			* (1.0 - smoothstep(0.35, 0.42, side));
	float curl = aft - side * 1.3 + 0.21 * sin(lane.x * 31.0 + front);
	float crest = 1.0 - smoothstep(0.55, 0.9, abs(curl));
	float wash = (1.0 - smoothstep(0.0, 8.0, curl)) * smoothstep(-1.1, 0.0, curl);
	float launched = step(0.0, front);
	float guide = mix(max(rail, arrow), rail * step(aft, 0.0), launched);
	vec3 sea = mix(vec3(0.01, 0.51, 0.66), vec3(0.95, 1.0, 1.0), crest);
	vec3 ink = mix(vec3(1.0, 0.72, 0.06), vec3(1.0), rail);
	ALBEDO = mix(ink, sea, launched * step(-1.0, curl)) * fx_unlit_tint;
	ALPHA = max(guide * 0.87, launched * max(crest, wash * 0.8));
}
