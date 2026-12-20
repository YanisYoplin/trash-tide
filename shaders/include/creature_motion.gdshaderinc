// =============================================================================
// creature_motion.gdshaderinc: how the wildlife moves (Phase 4).
//
// Tails sway, flukes pump and wings flap right here on the graphics card, so a
// whole school of fish costs almost nothing. Which part of a model moves comes
// from WHERE the vertex sits in the model (no special mesh data):
//   - swim: vertices toward the tail (+Z) sway; from swim_zone.x, fully by swim_zone.y
//   - flap: vertices far out to the sides (|x|) lift; from flap_zone.x, fully by flap_zone.y
// Every animal is one MultiMesh instance; its custom data says how it moves:
//   x = phase (so they don't all move in step)   y = how hard it swims
//   z = how hard it flaps                         w = wing pose (+ = wings held up)
// The outline shader includes this file too, so outlines move with the body.
// =============================================================================

global uniform float world_time;

uniform vec2 swim_zone = vec2(0.0, 0.2);
uniform float swim_amp = 0.05;
uniform float swim_freq = 9.0;
// How many "waves" run down the body (higher = wigglier).
uniform float swim_wave = 3.0;
// 0 = sway side to side (fish, turtles), 1 = pump up and down (dolphins, whales).
uniform float swim_vertical = 0.0;
uniform vec2 flap_zone = vec2(0.1, 0.5);
uniform float flap_amp = 0.5;
uniform float flap_freq = 7.0;

vec3 creature_motion(vec3 v, vec4 c) {
	float w = smoothstep(swim_zone.x, swim_zone.y, v.z);
	float sway = swim_amp * c.y * w * w * sin(world_time * swim_freq + c.x - v.z * swim_wave);
	v.x += sway * (1.0 - swim_vertical);
	v.y += sway * swim_vertical;
	float out_x = abs(v.x);
	float f = smoothstep(flap_zone.x, flap_zone.y, out_x);
	float lift = (c.w + c.z * sin(world_time * flap_freq + c.x * 1.7)) * flap_amp;
	v.y += f * lift * max(out_x - flap_zone.x, 0.0);
	return v;
}
