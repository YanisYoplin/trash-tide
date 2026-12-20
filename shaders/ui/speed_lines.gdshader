// =============================================================================
// speed_lines.gdshader: white comic-book speed lines around the screen edges
// while a Nitro Gust blows (sea chart, Phase 4). `strength` fades them.
// =============================================================================
shader_type canvas_item;

const float TURN = 6.28318530718;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
// Seconds (the lines jump to new spots a few times per second, like a comic).
uniform float now = 0.0;
// Width / height of the screen.
uniform float aspect = 1.78;

float hash1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float a = atan(p.y, p.x) / TURN + 0.5;
	float r = length(p);
	float beat = floor(now * 18.0);
	float lines = 0.0;
	// Two sets of lines: a few fat ones, many thin ones.
	for (int i = 0; i < 2; i++) {
		float count = (i == 0) ? 46.0 : 110.0;
		float cell = floor(a * count);
		float h = hash1(cell + beat * 3.7 + float(i) * 91.0);
		float middle = abs(fract(a * count) - 0.5) * 2.0;
		// Each line starts at its own distance and gets fatter outward.
		float start = mix(0.5, 0.95, hash1(cell * 1.7 + beat + float(i) * 13.0));
		float fat = clamp((r - start) * 1.6, 0.0, 0.85);
		lines = max(lines, step(0.62, h) * (1.0 - smoothstep(fat - 0.12, fat + 0.02, middle)) * step(start, r));
	}
	COLOR = vec4(1.0, 1.0, 1.0, lines * strength * 0.8);
}
