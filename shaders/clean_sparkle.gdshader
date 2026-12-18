// =============================================================================
// clean_sparkle.gdshader: a burst of toon stars where water turns clean.
//
// Each star is one quad of a MultiMesh that always faces the camera. SailingFx
// writes a star once when it starts (INSTANCE_CUSTOM) and never touches it
// again: this shader pops it up, flies it outward and lets it twinkle out.
//   x = when it started (SailingFx clock, s), y = direction (radians),
//   z = how far it flies out (m), w = size multiplier
// =============================================================================
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/include/waves.gdshaderinc"

// SailingFx clock now (seconds).
uniform float now = 0.0;
uniform float life = 0.9;
uniform float star_size = 0.2;
uniform float rise = 0.45;
uniform vec3 color_core : source_color = vec3(1.0, 1.0, 0.95);
uniform vec3 color_edge : source_color = vec3(0.55, 0.9, 1.0);
// Above 1 = glows.
uniform float intensity = 2.2;

varying float v_fade;
varying vec2 v_uv;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec4 c = INSTANCE_CUSTOM;
	float u = clamp((now - c.x) / max(life, 0.01), 0.0, 1.0);
	vec3 wave_n;
	vec3 move = ocean_displace(origin.xz, wave_n);
	float out_u = 1.0 - (1.0 - u) * (1.0 - u);
	float r = c.z * (0.2 + 0.8 * out_u);
	vec3 center = origin + move + vec3(cos(c.y) * r, 0.06 + rise * out_u, sin(c.y) * r);
	float pop = sin(u * 3.14159265) * step(u, 0.999) * step(0.0, now - c.x);
	float tw = 0.75 + 0.25 * sin(now * 23.0 + c.y * 7.0);
	float s = star_size * c.w * pop * tw;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = center + (right * VERTEX.x + up * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
	v_fade = pop;
	v_uv = VERTEX.xy;
}

void fragment() {
	vec2 q = abs(v_uv * 2.0);
	// Two thin crossing diamonds = a four-point star, plus a round hot core.
	float star = max(1.0 - (q.x + q.y * 5.0), 1.0 - (q.y + q.x * 5.0));
	float core = 1.0 - smoothstep(0.0, 0.32, length(q));
	float a = smoothstep(0.0, 0.1, star) + core * 0.6;
	vec3 col = mix(color_edge, color_core, clamp(core * 1.6 + 0.25, 0.0, 1.0));
	ALBEDO = col * a * intensity * v_fade;
}
