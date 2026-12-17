// =============================================================================
// sky.gdshader: vivid storybook sky.
//   * deep-blue zenith -> bright mid -> pale horizon gradient
//   * a big sun disc with two hard-edged toon halo rings
//   * a puffy cloud bank sitting on the horizon (two parallax layers, flat
//     lavender undersides, light ink edges), slowly drifting with the wind
// The billboard clouds higher up are drawn separately (cloud_billboard.gdshader).
// =============================================================================
shader_type sky;

#include "res://shaders/include/noise.gdshaderinc"

// x = back layer drift, y = front layer drift (radians, wrapped by the CPU).
global uniform vec2 sky_drift;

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

uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 cloud_shade_color : source_color = vec3(0.78, 0.82, 0.96);
uniform vec3 cloud_edge_color : source_color = vec3(0.65, 0.74, 0.94);
// Height of the horizon cloud bank (radians).
uniform float bank_height = 0.096;
// The back cloud layer melts this much toward the horizon color (reads as further away).
uniform float back_layer_tint = 0.45;
// A solid flat base under the puffs, as a fraction of the bank height (no gaps down to the sea).
uniform float bank_base_fraction = 0.32;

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

		if (LIGHT0_ENABLED) {
			float ang = acos(clamp(dot(d, LIGHT0_DIRECTION), -1.0, 1.0));
			float aa = max(fwidth(ang), 1e-4);
			col = mix(col, halo_outer_color, (1.0 - smoothstep(halo_outer_size - aa, halo_outer_size + aa, ang)) * 0.42);
			col = mix(col, halo_inner_color, (1.0 - smoothstep(halo_inner_size - aa, halo_inner_size + aa, ang)) * 0.62);
			col = mix(col, sun_disc_color, 1.0 - smoothstep(sun_disc_size - aa, sun_disc_size + aa, ang));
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
