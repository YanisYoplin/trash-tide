// =============================================================================
// vignette.gdshader: a very subtle darkening of the screen corners (optional,
// toggled in Settings). Pulls the eye toward the boat in the middle.
// =============================================================================
shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.05, 0.09, 0.25, 1.0);
uniform float strength = 0.28;

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.0, 0.82)) * 1.45;
	float a = smoothstep(0.55, 1.15, d) * strength;
	COLOR = vec4(vignette_color.rgb, a);
}
