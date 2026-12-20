// =============================================================================
// parchment.gdshader: the old sea chart the skill tree is drawn on (Phase 4).
//
// Warm paper with coffee-colored stains and fibers, a pale watercolor sea
// wash, wavy dashed depth lines around the middle, a faint latitude/longitude
// grid, and burnt, darkened edges. The paper, stains and lines live in
// "chart space", so they slide and zoom with the map; the burnt edges stay
// put like a frame.
// =============================================================================
shader_type canvas_item;

uniform vec2 rect_size = vec2(1920.0, 1080.0);
// Where the chart's center (the Captain) is on screen, in pixels.
uniform vec2 chart_center = vec2(960.0, 540.0);
uniform vec2 pan = vec2(0.0);
uniform float zoom = 1.0;
uniform vec4 paper : source_color = vec4(0.965, 0.902, 0.741, 1.0);
uniform vec4 paper_dark : source_color = vec4(0.84, 0.70, 0.47, 1.0);
uniform vec4 burn : source_color = vec4(0.36, 0.2, 0.08, 1.0);
uniform vec4 ink : source_color = vec4(0.17, 0.10, 0.05, 1.0);
uniform vec4 sea_ink : source_color = vec4(0.18, 0.42, 0.58, 1.0);
uniform float grid_step = 160.0;
uniform float contour_step = 92.0;
// 0..1: fades the whole chart in when it opens.
uniform float reveal = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.4);
		a *= 0.5;
	}
	return s;
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 chart = (px - chart_center) / zoom + pan;
	// Paper, stains and fibers.
	float stain = fbm(chart * 0.0035);
	float fiber = vnoise(chart * vec2(0.4, 0.05)) * 0.5 + vnoise(chart * 0.6) * 0.5;
	vec3 col = mix(paper.rgb, paper_dark.rgb, smoothstep(0.38, 0.9, stain) * 0.6);
	col *= 0.965 + 0.055 * fiber;
	// Coffee rings here and there.
	vec2 cell = floor(chart / 700.0);
	vec2 ring_c = (cell + 0.3 + 0.4 * vec2(hash(cell), hash(cell + 7.0))) * 700.0;
	float ring_r = 60.0 + 50.0 * hash(cell + 3.0);
	float ring = abs(length(chart - ring_c) - ring_r);
	col = mix(col, paper_dark.rgb * 0.92, (1.0 - smoothstep(1.0, 6.0, ring)) * 0.25 * step(0.55, hash(cell + 11.0)));
	// A watercolor sea wash.
	float wash = fbm(chart * 0.0021 + 3.7);
	col = mix(col, col * vec3(0.84, 0.95, 1.02), smoothstep(0.42, 0.72, wash) * 0.55);
	// Wavy, dashed depth lines around the middle.
	float wobble = (fbm(chart * 0.006) - 0.5) * 46.0;
	float r = length(chart) + wobble;
	float to_line = abs(fract(r / contour_step) - 0.5) * contour_step;
	float width = 1.0 / zoom;
	float contour = 1.0 - smoothstep(width * 0.6, width * 1.6, to_line);
	float around = atan(chart.y, chart.x) * max(r, 1.0) / 13.0;
	contour *= step(0.4, fract(around));
	contour *= smoothstep(120.0, 220.0, r) * (1.0 - smoothstep(780.0, 980.0, r));
	col = mix(col, sea_ink.rgb, contour * 0.28);
	// A faint latitude / longitude grid.
	vec2 g = abs(fract(chart / grid_step + 0.5) - 0.5) * grid_step;
	float grid = 1.0 - smoothstep(width * 0.5, width * 1.5, min(g.x, g.y));
	col = mix(col, ink.rgb, grid * 0.07);
	// Burnt, darker edges (fixed to the screen, like a frame).
	float edge = min(min(px.x, rect_size.x - px.x), min(px.y, rect_size.y - px.y));
	float ragged = 70.0 + fbm(px * 0.012) * 110.0;
	float burnt = 1.0 - smoothstep(0.0, ragged, edge);
	col = mix(col, burn.rgb, burnt * burnt * 0.85);
	col *= 1.0 - (1.0 - smoothstep(0.0, ragged * 2.6, edge)) * 0.18;
	COLOR = vec4(col, reveal);
}
