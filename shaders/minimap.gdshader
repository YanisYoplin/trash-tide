// North-up sea chart. Each density texel is one cell: R = piece count x 8,
// B = time since cleaning. Read the actual count, not the fading alpha.
shader_type canvas_item;

uniform sampler2D density : filter_linear, repeat_disable;
// xy = center in field UVs, z = half the visible span in the same units.
uniform vec3 view = vec3(0.5, 0.5, 0.5);
uniform bool expanded = false;
uniform float diameter = 156.0; // HUD units, before UI scaling
uniform vec3 water : source_color = vec3(0.07, 0.33, 0.65);
uniform vec3 fresh : source_color = vec3(0.20, 0.85, 0.87);
uniform vec3 edge : source_color = vec3(0.055, 0.16, 0.28);
uniform vec3 low : source_color = vec3(1.0, 0.86, 0.3);
uniform vec3 mid : source_color = vec3(1.0, 0.55, 0.2);
uniform vec3 high : source_color = vec3(0.86, 0.2, 0.18);
uniform vec3 amber : source_color = vec3(1.0, 0.58, 0.08);
uniform vec3 cream : source_color = vec3(1.0, 0.96, 0.80);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 uv = view.xy + p * view.z;
	float field_width = diameter / (2.0 * view.z);
	vec2 chart = uv * field_width;
	float pixel = fwidth(chart.x);
	if (!expanded && dot(p, p) > 1.0) {
		discard;
	}

	// Signed distance in HUD units to the square's nearest side. Put the
	// striped rope just OUTSIDE it so we never paint over the outer cells.
	vec2 sides = max(-chart, chart - field_width);
	float border = max(sides.x, sides.y);
	vec3 col = edge;
	if (border < 0.0) {
		vec4 d = textureLod(density, uv, 0.0);
		// Exact occupancy keeps narrow clean channels clear. When zoomed out
		// sample across the pixel so an isolated piece still lights it up.
		ivec2 cells = textureSize(density, 0);
		float amount = texelFetch(density, ivec2(uv * vec2(cells)), 0).r;
		if (pixel * float(cells.x) > field_width) {
			vec2 gap = vec2(0.25 * pixel / field_width);
			amount = max(amount, textureLod(density, uv + gap, 0.0).r);
			amount = max(amount, textureLod(density, uv - gap, 0.0).r);
			gap.y = -gap.y;
			amount = max(amount, textureLod(density, uv + gap, 0.0).r);
			amount = max(amount, textureLod(density, uv - gap, 0.0).r);
		}
		vec3 heat = mix(low, mid, step(0.25, d.r));
		heat = mix(heat, high, step(0.60, d.r));
		col = mix(water, fresh, (1.0 - d.b) * 0.65);
		col = mix(col, heat, step(0.006, amount));
		// A fine chart grid of constant line weight at both zoom levels.
		vec2 grid = abs(fract(uv * 12.0 + 0.5) - 0.5) * (field_width / 12.0);
		float line = 1.0 - smoothstep(0.0, pixel, min(grid.x, grid.y));
		col = mix(col, edge, line * 0.20);
	} else if (border < 7.0) {
		float phase = abs(fract((chart.x + chart.y) / 18.0) - 0.5);
		float stripe = 1.0 - smoothstep(0.20 - pixel / 36.0, 0.20 + pixel / 36.0, phase);
		float rope = 1.0 - smoothstep(1.8, 1.8 + pixel, abs(border - 3.5));
		col = mix(edge, mix(amber, cream, stripe), rope);
	}
	COLOR = vec4(col, 1.0);
}
