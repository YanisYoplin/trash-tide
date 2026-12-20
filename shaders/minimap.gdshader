// =============================================================================
// minimap.gdshader: the round mini-map's sea (Phase 5).
//
// Reads the trash density texture (one pixel per 1 m cell; see TrashRenderer:
// R = how much trash, A = "trash here", fading after a clean-up) and paints a
// cartoon chart: deep blue water, fresh clean water a lighter turquoise, and
// trash as a heat map (yellow -> orange -> red where it's thickest). Outside
// the round window it's see-through (the brass frame is drawn on top).
// =============================================================================
shader_type canvas_item;

uniform sampler2D density : filter_linear, repeat_disable;
// What part of the density texture to show: xy = center (0..1), z = half size.
uniform vec3 view = vec3(0.5, 0.5, 0.5);
uniform vec3 water : source_color = vec3(0.13, 0.36, 0.7);
uniform vec3 fresh : source_color = vec3(0.35, 0.85, 0.85);
uniform vec3 edge : source_color = vec3(0.06, 0.2, 0.45);
uniform vec3 low : source_color = vec3(1.0, 0.86, 0.3);
uniform vec3 mid : source_color = vec3(1.0, 0.55, 0.2);
uniform vec3 high : source_color = vec3(0.86, 0.2, 0.18);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec2 uv = view.xy + p * view.z;
	vec4 d = texture(density, uv);
	bool outside = uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0;
	vec3 col = water;
	// Fresh clean water glows a little (the B channel counts up after a clean).
	col = mix(col, fresh, (1.0 - d.b) * step(d.a, 0.99) * 0.6);
	// Trash: hard toon steps of the heat colors.
	float amount = d.r;
	vec3 heat = mix(low, mid, step(0.25, amount));
	heat = mix(heat, high, step(0.6, amount));
	col = mix(col, heat, step(0.02, amount) * step(0.5, d.a));
	if (outside) {
		col = edge;
	}
	// A faint grid of map lines.
	vec2 g = abs(fract(uv * 12.0) - 0.5);
	col = mix(col, col * 0.82, step(0.47, max(g.x, g.y)) * (1.0 - float(outside)));
	COLOR = vec4(col, 1.0);
}
