// =============================================================================
// suction.gdshader: the vacuum hose's whirl (Phase 3).
//
// A see-through cone in front of the nozzle. White cartoon speed-lines spiral
// along it toward the mouth while you hold the button; `strength` fades the
// whole thing in and out. Drawn on a CylinderMesh: UV.x goes around, UV.y
// runs from the narrow end (the nozzle, 0) to the wide end (1).
// =============================================================================
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Day/night (Phase 6): unlit things dim with the light at night.
global uniform vec3 fx_unlit_tint;

uniform float strength = 0.0;
uniform float now = 0.0;
uniform vec3 line_color : source_color = vec3(1.0, 1.0, 1.0);

void fragment() {
	float along = UV.y;
	// Spiral stripes that race toward the nozzle (UV.y shrinking over time).
	float spiral = fract(UV.x * 6.0 + along * 1.5 + now * 4.0);
	float dash = fract(along * 3.0 + now * 3.2);
	float line = smoothstep(0.0, 0.08, spiral) * (1.0 - smoothstep(0.16, 0.24, spiral));
	line *= smoothstep(0.1, 0.25, dash) * (1.0 - smoothstep(0.55, 0.7, dash));
	// Fade at both ends, strongest near the nozzle.
	float ends = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.55, 1.0, along));
	ALBEDO = line_color * fx_unlit_tint;
	ALPHA = clamp(line * ends * strength * 0.85, 0.0, 1.0);
}
