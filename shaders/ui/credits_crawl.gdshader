// =============================================================================
// credits_crawl.gdshader: lays the credits page flat on the sea, so the words
// slide away from you toward the moon (Phase 9).
//
// `page` is a flat picture of the part of the credits that can be seen. For
// each screen pixel we work out where on that tilted page it lands: lines
// further away are smaller and closer together, just like a real road.
// =============================================================================
shader_type canvas_item;

uniform sampler2D page : source_color, filter_linear, repeat_disable;
uniform vec2 page_size = vec2(1200.0, 2600.0);
uniform vec2 screen_size = vec2(1600.0, 900.0);
// The page's width at the bottom of the screen (share of the screen's width).
uniform float near_width = 0.9;
// Where the page would shrink to a point (share of the screen, from the top).
uniform float vanish_y = 0.04;
// How flat the page lies (smaller = lies flatter, text looks squashed).
uniform float foreshorten = 0.8;
// The whole page fades away for "THE END".
uniform float alpha = 1.0;
// The page fades out between these heights (share of the screen, from the top).
uniform float fade_from = 0.42;
uniform float fade_to = 0.3;

void fragment() {
	float down = UV.y - vanish_y;
	float near = 1.0 - vanish_y;
	vec4 c = vec4(0.0);
	if (down > 0.02) {
		float shrink = down / near;
		// Wide screens keep the words the same shape: the width follows height.
		float w = min(near_width * screen_size.x, near_width * screen_size.y * 1.7778);
		float x = (UV.x - 0.5) * screen_size.x / (w * shrink) + 0.5;
		float per_px = page_size.x / w;
		float k = per_px / foreshorten * near * near * screen_size.y;
		float up = k * (1.0 / down - 1.0 / near);
		float y = 1.0 - up / page_size.y;
		if (x > 0.0 && x < 1.0 && y > 0.0) {
			// Far lines squeeze several page rows into one pixel: average them,
			// so the letters don't shimmer.
			float rows = k / (down * down) / screen_size.y / page_size.y;
			float cols = per_px / shrink / page_size.x;
			for (int i = 0; i < 4; i++) {
				for (int j = 0; j < 2; j++) {
					vec2 o = vec2((float(j) - 0.5) * 0.5 * cols, (float(i) - 1.5) * 0.25 * rows);
					vec4 s = texture(page, vec2(x, y) + o);
					c += vec4(s.rgb * s.a, s.a);
				}
			}
			c /= 8.0;
			c.rgb = c.a > 0.001 ? c.rgb / c.a : c.rgb;
		}
	}
	c.a *= smoothstep(fade_to, fade_from, UV.y) * alpha;
	COLOR = c;
}
