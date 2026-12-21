// =============================================================================
// sky.gdshader: vivid storybook sky.
//   * deep-blue zenith -> bright mid -> pale horizon gradient
//   * a big sun disc with two hard-edged toon halo rings
//   * a puffy cloud bank sitting on the horizon (two parallax layers, flat
//     lavender undersides, light ink edges), slowly drifting with the wind
//   * Phase 6 day/night: the sun moves across the sky (sun_direction), and at
//     night big twinkly four-point stars and a glowing toon moon come out.
//     The colors are blended by scripts/systems/DayCycle.gd.
// The billboard clouds higher up are drawn separately (cloud_billboard.gdshader).
// =============================================================================
shader_type sky;

#include "res://shaders/include/noise.gdshaderinc"

// x = back layer drift, y = front layer drift (radians, wrapped by the CPU).
global uniform vec2 sky_drift;
// Phase 4 (99% clean): the rainbow. 0 = none, 1 = full.
global uniform float rainbow;

uniform vec3 zenith_color : source_color = vec3(0.17, 0.41, 0.86);
uniform vec3 mid_color : source_color = vec3(0.37, 0.64, 0.95);
uniform vec3 horizon_color : source_color = vec3(0.80, 0.93, 1.0);
uniform float mid_height = 0.22;

uniform vec3 sun_disc_color : source_color = vec3(1.0, 0.98, 0.92);
uniform float sun_disc_size = 0.045;
uniform vec3 halo_inner_color : source_color = vec3(1.0, 0.96, 0.78);
uniform float halo_inner_size = 0.11;
uniform vec3 halo_outer_color : source_color = vec3(0.89, 0.96, 1.0);
uniform float halo_outer_size = 0.23;
// Where the sun is (pushed by the day/night cycle; it may be below the horizon).
uniform vec3 sun_direction = vec3(0.39, 0.74, 0.55);
// The low evening sun looks bigger.
uniform float sun_size_scale = 1.0;

// Night (Phase 6): the moon and the stars.
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
uniform float moon_amount = 0.0;
uniform float moon_size = 0.055;
uniform vec3 moon_color : source_color = vec3(1.0, 0.97, 0.86);
uniform vec3 moon_shade_color : source_color = vec3(0.72, 0.78, 0.95);
uniform vec3 moon_halo_color : source_color = vec3(0.55, 0.65, 0.95);
uniform float star_amount = 0.0;
uniform vec3 star_color : source_color = vec3(1.0, 0.98, 0.88);
// Game clock (for twinkling).
global uniform float world_time;

uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 cloud_shade_color : source_color = vec3(0.78, 0.82, 0.96);
uniform vec3 cloud_edge_color : source_color = vec3(0.65, 0.74, 0.94);
// Height of the horizon cloud bank (radians).
uniform float bank_height = 0.096;
// The back cloud layer melts this much toward the horizon color (reads as further away).
uniform float back_layer_tint = 0.45;
// A solid flat base under the puffs, as a fraction of the bank height (no gaps down to the sea).
uniform float bank_base_fraction = 0.32;

// The rainbow sits opposite the sun, its center a little below the horizon so
// it makes a tall arch whatever the sun's height (radii in radians).
uniform float rainbow_radius = 0.73;
uniform float rainbow_width = 0.1;
uniform float rainbow_center_drop = 0.3;

vec3 rainbow_band(float t) {
	// t: 0 = inner edge (violet) .. 1 = outer edge (red), six flat toon bands.
	// (Light values, not screen values: that is why they look dark here.)
	if (t < 1.0 / 6.0) return vec3(0.30, 0.10, 0.72);
	if (t < 2.0 / 6.0) return vec3(0.03, 0.24, 0.95);
	if (t < 3.0 / 6.0) return vec3(0.07, 0.62, 0.13);
	if (t < 4.0 / 6.0) return vec3(1.0, 0.78, 0.06);
	if (t < 5.0 / 6.0) return vec3(1.0, 0.33, 0.03);
	return vec3(0.90, 0.06, 0.05);
}

// Signed distance (in "cell" units) to a ring of puffy circles around the horizon.
float bank_sd(float az, float elev, float cells, float seed, float drift, float height_cells) {
	float cw = TAU / cells;
	float a = (az + drift) / cw;
	float e = elev / cw;
	float ci = floor(a);
	float d = 1e9;
	for (int k = -2; k <= 2; k++) {
		float idx = mod(ci + float(k), cells);
		float r = height_cells * (0.45 + 0.55 * hash11(idx * 1.7 + seed));
		float cx = ci + float(k) + 0.5 + (hash11(idx * 3.1 + seed + 7.0) - 0.5) * 0.9;
		float cy = r * (0.05 + 0.45 * hash11(idx * 5.3 + seed + 3.0));
		d = min(d, length(vec2(a - cx, e - cy)) - r);
	}
	// Flat base slab joining the puffs.
	d = min(d, e - height_cells * bank_base_fraction);
	return d;
}

// distance_tint: how much this layer melts toward the horizon color (far layers more).
vec3 shade_bank(vec3 col, float az, float elev, float cells, float seed, float drift, float haze,
		float distance_tint) {
	float cw = TAU / cells;
	float height_cells = bank_height / cw;
	float d = bank_sd(az, elev, cells, seed, drift, height_cells);
	float fw = max(fwidth(d), 1e-4);
	float inside = 1.0 - smoothstep(-fw, fw, d);
	if (inside <= 0.0) {
		return col;
	}
	float e = elev / cw;
	// Flat lavender underside, wavy just a little.
	float shade_line = height_cells * 0.28 + 0.08 * sin(az * cells * 0.5);
	vec3 c = mix(cloud_shade_color, cloud_color, smoothstep(shade_line - fw, shade_line + fw, e));
	// Light ink edge around each puff.
	float edge = smoothstep(-0.09 - fw, -0.09 + fw, d);
	c = mix(c, cloud_edge_color, edge * 0.8);
	c = mix(c, horizon_color, distance_tint);
	// Haze toward the horizon line.
	c = mix(c, horizon_color, haze * (1.0 - smoothstep(-0.2, height_cells * 0.6, e)));
	return mix(col, c, inside);
}

// Big storybook stars: four-point sparkles on a grid over the sky, each cell
// holding at most one star, twinkling on its own beat.
float stars(vec3 d) {
	if (d.y < 0.02) {
		return 0.0;
	}
	float az = atan(d.x, -d.z);
	float el = asin(clamp(d.y, -1.0, 1.0));
	// Cells about 2.5 degrees across (wider in azimuth near the zenith is fine).
	vec2 g = vec2(az * 23.0, el * 23.0);
	vec2 cell = floor(g);
	float have = step(0.72, hash11(cell.x * 17.3 + cell.y * 131.7));
	vec2 spot = vec2(hash11(cell.x * 3.1 + cell.y * 7.7), hash11(cell.x * 9.4 + cell.y * 1.3)) * 0.6 + 0.2;
	vec2 p = (g - cell - spot) * vec2(cos(el), 1.0);
	float size = mix(0.06, 0.2, pow(hash11(cell.x * 5.9 + cell.y * 2.7), 3.0));
	float twinkle = 0.75 + 0.25 * sin(world_time * (1.5 + 3.0 * hash11(cell.y * 4.4 + cell.x)) + cell.x);
	// Four-point star: |x|^0.5 + |y|^0.5 < r^0.5 (an "astroid").
	float s = sqrt(abs(p.x)) + sqrt(abs(p.y));
	float r = sqrt(size * twinkle);
	float aa = max(fwidth(s), 1e-4);
	// Stars fade out low in the sky so the horizon stays clean.
	return have * (1.0 - smoothstep(r - aa, r + aa, s)) * smoothstep(0.02, 0.18, d.y);
}

void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		// Nothing samples the sky for lighting (ambient is off), keep this pass trivial.
		COLOR = mix(horizon_color, zenith_color, clamp(d.y, 0.0, 1.0));
	} else {
		float y = clamp(d.y, -1.0, 1.0);
		float h = max(y, 0.0);
		vec3 col;
		if (h < mid_height) {
			col = mix(horizon_color, mid_color, smoothstep(0.0, 1.0, h / mid_height));
		} else {
			col = mix(mid_color, zenith_color, smoothstep(0.0, 1.0, (h - mid_height) / (1.0 - mid_height)));
		}

		if (star_amount > 0.001) {
			col = mix(col, star_color, stars(d) * star_amount);
		}

		{
			vec3 sd = normalize(sun_direction);
			float ang = acos(clamp(dot(d, sd), -1.0, 1.0));
			float aa = max(fwidth(ang), 1e-4);
			float k = sun_size_scale;
			// The sun sinks behind the horizon (no sun drawn under the sea line).
			float above = smoothstep(-0.01, 0.01, y);
			col = mix(col, halo_outer_color, (1.0 - smoothstep(halo_outer_size * k - aa, halo_outer_size * k + aa, ang)) * 0.42);
			col = mix(col, halo_inner_color, (1.0 - smoothstep(halo_inner_size * k - aa, halo_inner_size * k + aa, ang)) * 0.62);
			col = mix(col, sun_disc_color, (1.0 - smoothstep(sun_disc_size * k - aa, sun_disc_size * k + aa, ang)) * above);
		}

		if (moon_amount > 0.001) {
			vec3 md = normalize(moon_direction);
			float ang = acos(clamp(dot(d, md), -1.0, 1.0));
			float aa = max(fwidth(ang), 1e-4);
			float above = smoothstep(-0.01, 0.01, y);
			// Two soft toon halo rings, then the disc with a crescent of shade.
			col = mix(col, moon_halo_color, (1.0 - smoothstep(moon_size * 4.0 - aa, moon_size * 4.0 + aa, ang)) * 0.18 * moon_amount);
			col = mix(col, moon_halo_color, (1.0 - smoothstep(moon_size * 2.2 - aa, moon_size * 2.2 + aa, ang)) * 0.3 * moon_amount);
			float disc = (1.0 - smoothstep(moon_size - aa, moon_size + aa, ang)) * above;
			// The shade: a second disc pushed a little sideways and up.
			vec3 side = normalize(cross(md, vec3(0.0, 1.0, 0.0)) + vec3(0.0, 0.3, 0.0));
			vec3 shade_dir = normalize(md + side * moon_size * 0.75);
			float sang = acos(clamp(dot(d, shade_dir), -1.0, 1.0));
			float shade = 1.0 - smoothstep(moon_size * 0.95 - aa, moon_size * 0.95 + aa, sang);
			vec3 mc = mix(moon_color, moon_shade_color, shade);
			col = mix(col, mc, disc * moon_amount);
		}

		if (rainbow > 0.001 && y > 0.0) {
			vec3 anti = vec3(-sun_direction.x, 0.0, -sun_direction.z);
			anti = normalize(anti + vec3(0.0, 0.0, 1e-4));
			vec3 center = normalize(anti + vec3(0.0, -rainbow_center_drop, 0.0));
			float ra = acos(clamp(dot(d, center), -1.0, 1.0));
			float t = (ra - (rainbow_radius - rainbow_width * 0.5)) / rainbow_width;
			float ta = max(fwidth(t), 1e-4);
			float inside = smoothstep(-ta, ta, t) * (1.0 - smoothstep(1.0 - ta, 1.0 + ta, t));
			float feet = smoothstep(0.0, 0.06, y);
			col = mix(col, rainbow_band(clamp(t, 0.0, 1.0)), inside * feet * rainbow * 0.8);
		}

		if (y > -0.05 && y < 0.35) {
			float az = atan(d.x, -d.z);
			float elev = asin(y);
			col = shade_bank(col, az, elev, 96.0, 11.0, sky_drift.x, 0.55, back_layer_tint);
			col = shade_bank(col, az, elev, 60.0, 47.0, sky_drift.y, 0.25, 0.0);
		}
		COLOR = col;
	}
}
