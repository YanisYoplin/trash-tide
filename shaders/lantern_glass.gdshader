shader_type spatial;
// lantern_glass.gdshader: the glowing glass of the masthead lantern (Phase 6).
// Unlit: by day it is a pale glass, at night it shines brighter than white so
// the screen's glow makes a soft halo around it. DayCycle sets `glow`.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec3 glow_color : source_color = vec3(1.0, 0.75, 0.45);
uniform vec3 day_color : source_color = vec3(0.93, 0.9, 0.8);
// 0 = daytime glass, 1 = full night glow.
uniform float glow = 0.0;
uniform float glow_strength = 2.6;

void fragment() {
	// A brighter core where the glass faces the camera (a candle inside).
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 lit = glow_color * glow_strength * (0.65 + 0.35 * facing);
	ALBEDO = mix(day_color, lit, glow);
}
