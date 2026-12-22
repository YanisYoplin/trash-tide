// =============================================================================
// chat_shield.gdshader: the Chat Shield bubble (Streamer skill, Phase 8).
//
// A see-through soap bubble round your boat: a bright cartoon rim, a hex
// pattern that flickers, a shine blob. `pop` 0..1 grows it in, and when it
// blocks a sabotage it flashes (`flash`) and then pops (`pop` past 1 fades).
// =============================================================================
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

global uniform float world_time;
global uniform vec3 fx_unlit_tint;

uniform vec3 rim_color : source_color = vec3(0.45, 0.95, 1.0);
uniform vec3 hex_color : source_color = vec3(0.7, 1.0, 1.0);
// 0 = hidden, 1 = shown; it fades out from 1 to 2.
uniform float pop = 0.0;
uniform float flash = 0.0;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

// Distance to the nearest edge of a hex grid (0 on the lines).
float hex_lines(vec2 p) {
	p *= 6.0;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return 0.5 - max(dot(q, normalize(vec2(1.0, 1.7320508))), q.x);
}

void fragment() {
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.55, 0.9, fres);
	vec2 uv = vec2(atan(v_local.z, v_local.x) / 6.2831853, v_local.y * 0.5);
	float hex = 1.0 - smoothstep(0.0, 0.05, hex_lines(uv + vec2(world_time * 0.02, 0.0)));
	float flicker = 0.5 + 0.5 * sin(world_time * 6.0 + v_local.y * 9.0);
	float shine = smoothstep(0.86, 0.95, dot(normalize(v_local), normalize(vec3(-0.5, 0.7, 0.4))));
	vec3 col = mix(hex_color, rim_color, rim) + vec3(shine) + vec3(flash);
	float a = rim * 0.85 + hex * 0.22 * flicker + shine * 0.8 + flash * 0.4;
	float show = clamp(pop, 0.0, 1.0) * (1.0 - clamp(pop - 1.0, 0.0, 1.0));
	ALBEDO = col * fx_unlit_tint;
	ALPHA = clamp(a, 0.0, 1.0) * show;
}
