// =============================================================================
// credits_sky.gdshader: the view behind the credits (Phase 9). A storybook
// night: a big moon low over the sea, twinkling toon stars, soft cloud banks,
// a shooting star now and then, and rolling wave lines with a moonlight path.
// Everything is flat colors with hard edges, like the rest of the game.
// =============================================================================
shader_type canvas_item;

uniform float now = 0.0;
uniform vec2 screen_size = vec2(1600.0, 900.0);
// Where the sea meets the sky (share of the screen, from the top).
uniform float horizon = 0.3;
uniform vec3 sky_top : source_color = vec3(0.063, 0.082, 0.251);
uniform vec3 sky_low : source_color = vec3(0.243, 0.243, 0.561);
uniform vec3 moon : source_color = vec3(1.0, 0.957, 0.816);
uniform vec3 sea_far : source_color = vec3(0.133, 0.2, 0.478);
uniform vec3 sea_near : source_color = vec3(0.035, 0.07, 0.22);
uniform vec3 cloud : source_color = vec3(0.318, 0.322, 0.651);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Four-pointed twinkling stars, one per cell of a grid.
float stars(vec2 p, float cells, float seed) {
	vec2 g = p * cells;
	vec2 id = floor(g);
	float r = hash21(id + seed);
	if (r < 0.72) {
		return 0.0;
	}
	vec2 mid = vec2(hash21(id + seed + 7.1), hash21(id + seed + 3.7)) * 0.6 + 0.2;
	vec2 d = abs(fract(g) - mid);
	float blink = 0.65 + 0.35 * sin(now * mix(1.0, 3.0, hash21(id + 9.0)) + r * 40.0);
	float s = mix(0.05, 0.15, hash21(id + seed + 1.3)) * blink;
	// A pinched diamond: |x|^0.5 + |y|^0.5 makes the four points.
	return step(sqrt(d.x) + sqrt(d.y), sqrt(s) * 1.25);
}

void fragment() {
	float aspect = screen_size.x / max(screen_size.y, 1.0);
	vec2 p = vec2((UV.x - 0.5) * aspect, UV.y);
	vec3 c;
	vec2 moon_at = vec2(0.0, horizon - 0.075);
	float moon_d = distance(p, moon_at);
	if (UV.y < horizon) {
		float h = UV.y / horizon;
		// The sky in five flat steps.
		c = mix(sky_top, sky_low, floor(h * 6.0) / 5.0);
		float st = max(stars(p, 13.0, 0.0), stars(p, 24.0, 20.0) * 0.7);
		c = mix(c, vec3(1.0, 0.97, 0.86), st * smoothstep(0.98, 0.7, h));
		// One shooting star every few seconds.
		float beat = floor(now / 5.0);
		float u = fract(now / 5.0) * 5.0;
		vec2 a = vec2(mix(-0.8, 0.5, hash21(vec2(beat, 1.0))), mix(0.01, 0.1, hash21(vec2(beat, 2.0))));
		vec2 dir = normalize(vec2(1.0, 0.28));
		vec2 rel = p - (a + dir * u * 0.9);
		float along = dot(rel, dir);
		float off = abs(dot(rel, vec2(-dir.y, dir.x)));
		if (u < 0.9 && along < 0.0 && along > -0.16) {
			c = mix(c, vec3(1.0, 0.97, 0.86), step(off, 0.0028 * (1.0 + along / 0.16)));
		}
		// The moon: a disc with two rings of glow.
		c = mix(c, mix(c, moon, 0.14), step(moon_d, 0.21));
		c = mix(c, mix(c, moon, 0.2), step(moon_d, 0.155));
		c = mix(c, moon, step(moon_d, 0.105));
		float crater = min(distance(p, moon_at + vec2(-0.035, -0.02)) - 0.017,
				min(distance(p, moon_at + vec2(0.04, -0.045)) - 0.011, distance(p, moon_at + vec2(0.02, 0.03)) - 0.014));
		c = mix(c, moon * 0.88, step(crater, 0.0) * step(moon_d, 0.105));
		// Cloud banks along the horizon.
		float puffs = abs(sin(p.x * 9.0 + now * 0.02 + 1.0)) * 0.6 + abs(sin(p.x * 17.0 - now * 0.03)) * 0.4;
		float bank = horizon - 0.008 - 0.05 * puffs * smoothstep(0.1, 0.45, abs(p.x));
		c = mix(c, cloud, step(bank, UV.y));
	} else {
		// The sea: bands that get wider toward you, with scalloped edges.
		float depth = (UV.y - horizon) / (1.0 - horizon);
		float far = 1.0 / (depth + 0.05);
		float row = far * 2.4 + now * 0.35;
		float wob = sin(p.x * far * 2.6 + floor(row) * 2.1 + now * 0.7) * 0.22;
		float band = fract(row + wob);
		c = mix(sea_far, sea_near, floor(sqrt(depth) * 6.0) / 6.0 + 0.08);
		c = mix(c, c * 1.35 + vec3(0.012, 0.02, 0.05), step(band, 0.16));
		// Moonlight on the water: broken bars under the moon.
		float lane = 0.05 + depth * 0.13;
		float bar = step(band, 0.3) * step(abs(p.x + wob * 0.12), lane * (0.55 + 0.45 * sin(floor(row + wob) * 5.3)));
		// (Fades out up close, where the words are biggest.)
		c = mix(c, moon, bar * 0.75 * smoothstep(0.42, 0.0, depth));
	}
	COLOR = vec4(c, 1.0);
}
