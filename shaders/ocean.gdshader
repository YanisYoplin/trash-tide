// =============================================================================
// ocean.gdshader: the hero of the game. A calm, storybook, cel-shaded sea.
//
//   * Gerstner waves (shared with the CPU, see waves.gdshaderinc)
//   * cobalt water, lighter toward the camera, with toon crest/trough bands
//   * curly hand-drawn white foam squiggles (iso-lines of warped noise)
//   * four-point toon star sun glints that twinkle
//   * a scalloped foam ring + ripples hugging the boat hull
//   * drifting cloud shadows
//   * trash water: murky olive where the grid still has trash, a painted
//     "trash crust" far away (the 3D pieces take over up close), toon ripple
//     rings from pickups and the dashed reach line around the boat
//   * foam shorelines: a thick, breathing white band around every cleared
//     area, and fresh clean water fading in from murky
//   * a bow wave that grows as the boat picks up speed
//   * striped warning tape on the water at the edge of the playable sea
// =============================================================================
shader_type spatial;
render_mode world_vertex_coords, cull_back, depth_draw_opaque;

#include "res://shaders/include/waves.gdshaderinc"
#include "res://shaders/include/noise.gdshaderinc"
#include "res://shaders/include/toon_light.gdshaderinc"

global uniform float world_time;
// xy = foam layer A offset, zw = foam layer B offset (both wrap 0..1 seamlessly).
global uniform vec4 ocean_scroll;
// Direction TOWARD the sun (world space).
global uniform vec3 sun_dir;
// x, z = boat position, z = heading (radians), w = 1 when a boat exists.
global uniform vec4 boat_pose;
// Waterline outline of the hull: x = half width, y = half length (m),
// z = how much the bow pinches in (0..1), w = center offset along the hull (m).
global uniform vec4 boat_hull;
// The boat's motion: xy = velocity (m/s), z = speed along the bow as a share
// of top speed (-1..1).
global uniform vec4 boat_motion;
// Trash grid: xy = world X/Z of its corner, z = 1 / its width (m), w = pollution 0..1
// (share of all trash still floating; tints the sea outside the grid).
global uniform vec4 trash_field;
// Near field of 3D trash: xy = center, z = fade start, w = fade end (m).
global uniform vec4 trash_near;
// Reach line: x = how far from its middle line (m), y = visibility 0..1,
// z = "too far!" warning flash 0..1.
global uniform vec4 reach_ring;
// Middle line of the reach zone around the hull: from xy to zw (world XZ).
global uniform vec4 reach_segment;
// The tool's area (Phase 3): see trash_motion.gdshaderinc.
global uniform vec4 tool_area;
global uniform vec4 tool_area_shape;

group_uniforms water;
uniform vec3 color_near : source_color = vec3(0.18, 0.45, 0.88);
uniform vec3 color_deep : source_color = vec3(0.09, 0.27, 0.72);
uniform vec3 color_crest : source_color = vec3(0.30, 0.58, 0.94);
uniform vec3 color_trough : source_color = vec3(0.08, 0.23, 0.62);
uniform float near_distance = 4.0;
uniform float far_distance = 70.0;
uniform float crest_threshold = 0.45;
uniform float crest_strength = 0.75;
uniform float trough_threshold = -0.5;
uniform float trough_strength = 0.55;
uniform float band_fade_start = 60.0;
uniform float band_fade_end = 220.0;
uniform float amp_fade_start = 140.0;
uniform float amp_fade_end = 450.0;

group_uniforms foam;
uniform vec3 foam_color : source_color = vec3(1.0);
// Extra cool light on foam (linear), so it reads pure white under a warm sun.
uniform vec3 foam_lift = vec3(0.0, 0.05, 0.17);
// Phase 4 (90% clean): glowing sea sparkles in clean water. 0 = off, 1 = full.
global uniform float biolum;
// Phase 6 day/night: the sea-glow shines brighter at night, and the sun-lit
// extras (glints, foam lift) dim with the light (both pushed by DayCycle).
global uniform float sea_glow_boost;
global uniform vec3 sea_tint;
global uniform vec3 fx_unlit_tint;
uniform vec3 biolum_color : source_color = vec3(0.35, 0.95, 1.0);
uniform float biolum_sparkle_scale = 0.45;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D warp_noise : filter_linear_mipmap, repeat_enable;
uniform float foam_tile_meters = 30.0;
// Full stroke width in meters (strokes taper from this to nothing).
uniform float foam_stroke_width = 0.3;
uniform float foam_layer_b_width_scale = 0.72;
uniform float foam_min_slope = 2.0;
// UV step used to measure the noise slope (about 1.5 texels).
uniform float foam_slope_step = 0.003;
uniform float foam_warp_strength = 0.16;
uniform float foam_coverage = 0.55;
uniform float foam_fade_start = 40.0;
uniform float foam_fade_end = 170.0;
uniform float foam_fleck_distance = 45.0;
uniform int foam_detail = 2;

group_uniforms glints;
uniform vec3 glint_color : source_color = vec3(1.0);
uniform float glint_cells_per_meter = 0.8;
uniform float glint_chance = 0.28;
uniform float glint_size = 0.42;
uniform float glint_twinkle_speed = 2.6;
uniform float glint_max_distance = 75.0;

group_uniforms hull_foam;
uniform float hull_foam_width = 0.22;
// How far the water sinks under the hull (m). It starts right at the hull's
// edge, so a wave can't rise over a low deck next to the hull walls.
uniform float hull_dent = 1.6;
// Water this far (m) inside the hull outline is never drawn at all: the deck
// and the hull sides cover that spot, so nothing can poke through the floor.
uniform float hull_cut_margin = 0.05;
uniform float hull_ripple_speed = 0.4;
uniform float hull_ripple_reach = 1.8;
uniform float bow_wave_width = 0.3;

group_uniforms shoreline;
uniform float shore_band = 0.36;
uniform float shore_breathe = 0.1;
uniform float shore_breathe_speed = 0.45;
uniform float shore_scallop = 0.09;
uniform float shore_line_level = 0.13;
uniform float shore_line_width = 0.05;
uniform float shore_ink = 0.45;

group_uniforms trash_water;
// One pixel per grid cell: R = pieces (x8), G = dominant type, B = clean age.
uniform sampler2D trash_density : filter_linear, repeat_disable;
uniform float grid_texels = 384.0;
uniform vec3 murk_near : source_color = vec3(0.56, 0.6, 0.32);
uniform vec3 murk_far : source_color = vec3(0.37, 0.43, 0.24);
uniform vec3 murk_swirl : source_color = vec3(0.3, 0.34, 0.19);
uniform vec3 murk_sheen : source_color = vec3(0.7, 0.68, 0.43);
uniform float murk_min = 0.7;
// Density (0..1 = 0..32 pieces) where the murk is thickest.
uniform float murk_full_density = 0.31;

group_uniforms trash_crust;
uniform float crust_cell = 0.34;
uniform float crust_coverage = 1.5;
uniform vec3 crust_ink : source_color = vec3(0.17, 0.16, 0.13);
// Blobs never get smaller than this many pixels: further away each blob
// stands for a whole clump of trash (no shimmering confetti).
uniform float crust_min_pixels = 8.0;
// Linear colors (4 paint jobs per trash type), the mix odds and the average color.
uniform vec3 crust_colors[64];
uniform float crust_cdf[16];
uniform int crust_type_count = 10;
uniform float crust_dominant_share = 0.55;
uniform vec3 crust_mean = vec3(0.5);

group_uniforms ripples;
// Ring buffer of pickup ripples: x, z = where, z = start time (world_time), w = strength.
uniform vec4 ripples[8];
uniform float ripple_time = 1.15;
uniform float ripple_radius = 1.4;
uniform vec3 ripple_color : source_color = vec3(1.0);

group_uniforms reach;
uniform vec3 reach_color : source_color = vec3(1.0, 0.95, 0.77);
uniform vec3 reach_warn_color : source_color = vec3(1.0, 0.48, 0.27);
uniform vec3 tool_color : source_color = vec3(1.0, 0.85, 0.23);
group_uniforms;

varying vec3 v_world;
// Calm-water (rest) position: trash marks are painted here so they ride the waves.
varying vec2 v_rest;
varying vec3 v_normal_w;
varying float v_height;
varying float v_cloud;

// The boat's waterline outline: `local` gets the point in the boat's own space
// (x = across, y = along the hull, bow toward -y; x squeezed by the bow pinch);
// returns the distance (m) to the outline, negative inside the hull.
float hull_distance(vec2 wp, out vec2 local) {
	vec2 rel = wp - boat_pose.xy;
	float c = cos(boat_pose.z);
	float s = sin(boat_pose.z);
	local = vec2(c * rel.x - s * rel.y, s * rel.x + c * rel.y);
	local.y -= boat_hull.w;
	vec2 ab = max(boat_hull.xy, vec2(0.05));
	// An ellipse pinched toward the pointy bow.
	float bow = clamp(-local.y / ab.y, 0.0, 1.0);
	local.x /= max(1.0 - boat_hull.z * bow * bow, 0.2);
	// Approximate distance (m) to the ellipse: its value divided by its slope.
	float k0 = length(local / ab);
	float k1 = length(local / (ab * ab));
	return k0 * (k0 - 1.0) / max(k1, 1e-4);
}

void vertex() {
	vec3 wp = VERTEX;
	v_rest = wp.xz;
	float d = length(wp.xz - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(amp_fade_start, amp_fade_end, d);
	vec3 n;
	vec3 disp = ocean_displace(wp.xz, n);
	wp += disp * fade;
	// Under the middle of the hull the water sinks, so waves never poke up
	// through a low deck (the foam ring at the hull's edge is untouched).
	if (boat_pose.w > 0.5) {
		vec2 local;
		float sd = hull_distance(v_rest, local);
		wp.y -= hull_dent * smoothstep(-0.02, -0.3, sd);
	}
	n = normalize(mix(vec3(0.0, 1.0, 0.0), n, fade));
	VERTEX = wp;
	NORMAL = n;
	v_world = wp;
	v_normal_w = n;
	v_height = disp.y / ocean_total_amplitude() * fade;
}

// One foam stroke layer: a line along the curve where the noise crosses 0.5.
//
// The distance to that curve is measured in METERS (noise offset divided by
// the noise slope), so a stroke keeps an even, brush-like width instead of
// turning into hairlines or fat blobs. `taper` (0..1) thins it to a point.
// Strokes thinner than a pixel fade out instead of shimmering.
float foam_stroke(vec2 uv, float uv_scale, float width_m, float taper) {
	// Four taps around the point: their average is the noise value, their
	// differences the slope (central differences give smooth stroke edges).
	float e = foam_slope_step;
	float n_l = texture(foam_noise, uv - vec2(e, 0.0)).r;
	float n_r = texture(foam_noise, uv + vec2(e, 0.0)).r;
	float n_d = texture(foam_noise, uv - vec2(0.0, e)).r;
	float n_u = texture(foam_noise, uv + vec2(0.0, e)).r;
	float n = 0.25 * (n_l + n_r + n_d + n_u);
	float slope_uv = length(vec2(n_r - n_l, n_u - n_d)) / (2.0 * e);
	float slope_m = max(slope_uv, foam_min_slope) * uv_scale / foam_tile_meters;
	float d = abs(n - 0.5) / slope_m;
	float hw = 0.5 * width_m * taper;
	float aa = max(fwidth(d), 1e-4);
	float cover = clamp(2.0 * hw / aa, 0.0, 1.0);
	float hw_drawn = max(hw, 0.5 * aa);
	return (1.0 - smoothstep(hw_drawn - 0.5 * aa, hw_drawn + 0.5 * aa, d)) * cover;
}

float foam_squiggles(vec2 wp, float dist) {
	float fade = 1.0 - smoothstep(foam_fade_start, foam_fade_end, dist);
	if (fade <= 0.0) {
		return 0.0;
	}
	vec2 uv = wp / foam_tile_meters;
	// Domain warp: bends the noise so its contour lines curl into hooks and loops.
	vec2 warp = vec2(
			texture(warp_noise, uv * 0.5 + vec2(0.13, 0.71) + ocean_scroll.zw).r,
			texture(warp_noise, uv * 0.5 + vec2(0.57, 0.29) - ocean_scroll.xy).r) - 0.5;
	// Stroke mask: slowly varying noise that thins lines to nothing in places,
	// breaking endless contours into separate hand-drawn strokes.
	float edge = 1.0 - foam_coverage;
	float taper_a = smoothstep(edge, edge + 0.22, texture(warp_noise, uv * 1.7 + ocean_scroll.zw).r);
	vec2 uv_a = uv + warp * foam_warp_strength + ocean_scroll.xy;
	float foam = foam_stroke(uv_a, 1.0, foam_stroke_width, taper_a);
	if (foam_detail >= 1) {
		float taper_b = smoothstep(edge, edge + 0.22, texture(warp_noise, uv * 2.3 - ocean_scroll.xy + 0.5).r);
		vec2 uv_b = uv * 1.37 - warp * foam_warp_strength * 1.3 + ocean_scroll.zw + 0.37;
		foam = max(foam, foam_stroke(uv_b, 1.37, foam_stroke_width * foam_layer_b_width_scale, taper_b));
	}
	if (foam_detail >= 2) {
		// Tiny white flecks riding the highest crests, close to the camera only.
		float fleck_noise = texture(foam_noise, uv * 20.0 + ocean_scroll.xy * 3.0).r;
		float fleck = smoothstep(0.64, 0.7, v_height) * smoothstep(0.76, 0.79, fleck_noise);
		foam = max(foam, fleck * (1.0 - smoothstep(foam_fleck_distance * 0.6, foam_fleck_distance, dist)));
	}
	return foam * fade;
}

float hull_foam(vec2 wp) {
	if (boat_pose.w < 0.5) {
		return 0.0;
	}
	vec2 local;
	float sd = hull_distance(wp, local);
	vec2 ab = max(boat_hull.xy, vec2(0.05));
	float ang = atan(local.y, local.x);
	float scallop = 0.035 * sin(ang * 11.0 + world_time * 2.2) + 0.02 * sin(ang * 19.0 - world_time * 3.1);
	float fw = max(fwidth(sd), 1e-4);
	// Sailing: a bow wave piles up in front (behind, when backing up).
	float speed = clamp(boat_motion.z, -1.0, 1.0);
	float ahead = clamp(-local.y / ab.y * sign(speed + 1e-4), 0.0, 1.0);
	float bow_wave = bow_wave_width * abs(speed) * ahead * ahead;
	float width = hull_foam_width + scallop + bow_wave;
	float band = 1.0 - smoothstep(width - fw, width + fw, sd);
	// Two thin ripple rings spreading outward, half a cycle apart.
	float ring = 0.0;
	for (int i = 0; i < 2; i++) {
		float p = fract(world_time * hull_ripple_speed + float(i) * 0.5);
		float r = hull_foam_width + 0.1 + p * hull_ripple_reach;
		float half_w = 0.035 * (1.0 - p) + 0.008;
		float line = 1.0 - smoothstep(half_w - fw, half_w + fw, abs(sd - r - scallop * 0.6));
		ring = max(ring, line * (1.0 - p) * 0.75);
	}
	return max(band, ring);
}

float sun_glints(vec3 wp, vec3 view_w, float dist) {
	vec2 g = wp.xz * glint_cells_per_meter;
	// Screen-space derivative taken before any branch (derivatives need all 4 pixels of a quad).
	float fwg = max(fwidth(g.x), 1e-4);
	if (dist > glint_max_distance) {
		return 0.0;
	}
	vec2 cell = floor(g);
	float rnd = hash12(cell);
	if (rnd > glint_chance) {
		return 0.0;
	}
	vec3 reflected = reflect(-normalize(sun_dir), v_normal_w);
	float lobe = smoothstep(0.6, 0.97, dot(reflected, view_w));
	float crest = smoothstep(0.15, 0.65, v_height);
	float twinkle = max(sin(world_time * glint_twinkle_speed * (0.6 + rnd * 1.8) + rnd * 40.0), 0.0);
	float size = glint_size * twinkle * max(lobe, crest * 0.6);
	if (size < 0.02) {
		return 0.0;
	}
	vec2 q = fract(g) - 0.5 - (hash22(cell) - 0.5) * 0.45;
	vec2 aq = abs(q);
	// Four-point star = two thin crossing diamonds.
	float star = max(1.0 - (aq.x / size + aq.y / (size * 0.16)),
			1.0 - (aq.y / size + aq.x / (size * 0.16)));
	float fw = fwg * 2.0 / size;
	float far_fade = 1.0 - smoothstep(glint_max_distance * 0.6, glint_max_distance, dist);
	return smoothstep(0.0, fw + 0.04, star) * far_fade;
}

// How much trash floats at rest position p (0..1 = 0..32 pieces per cell).
// Outside the grid the sea mirrors the nearest edge, scaled by how polluted
// the whole ocean still is, so the horizon clears up as you clean.
float trash_density_at(vec2 p) {
	vec2 uv = (p - trash_field.xy) * trash_field.z;
	float d = textureLod(trash_density, uv, 0.0).r;
	bool inside = uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 1.0 && uv.y < 1.0;
	return inside ? d : d * trash_field.w;
}

// "Is there trash here?" 1 = trash, 0 = clean water, and in between for
// freshly cleaned cells fading out (the texture's alpha; the texture filter
// smooths it between cells, and four nearby taps soften it more, so clean
// water gets round, organic edges instead of 1 m squares). Outside the grid
// the sea copies the nearest edge while the ocean is still polluted.
float presence_at(vec2 p) {
	vec2 uv = (p - trash_field.xy) * trash_field.z;
	float a = textureLod(trash_density, uv, 0.0).a;
	bool inside = uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 1.0 && uv.y < 1.0;
	return inside ? a : a * clamp(trash_field.w * 8.0, 0.0, 1.0);
}

float trash_presence(vec2 p, float spread) {
	return 0.25 * (presence_at(p + vec2(-spread, -spread)) + presence_at(p + vec2(spread, -spread))
			+ presence_at(p + vec2(-spread, spread)) + presence_at(p + vec2(spread, spread)));
}

// Picks a trash type index for a crust blob (dominant type, else by rarity).
int crust_type(vec2 cell_uv, float h) {
	ivec2 texel = clamp(ivec2(cell_uv * grid_texels), ivec2(0), ivec2(int(grid_texels) - 1));
	int dom = int(texelFetch(trash_density, texel, 0).g * 255.0 + 0.5);
	if (h < crust_dominant_share) {
		return clamp(dom, 0, 15);
	}
	float u = (h - crust_dominant_share) / max(1.0 - crust_dominant_share, 1e-4);
	for (int i = 0; i < 16; i++) {
		if (i >= crust_type_count) {
			break;
		}
		if (u < crust_cdf[i]) {
			return i;
		}
	}
	return 0;
}

// One layer of flat, ink-edged trash blobs (bottle/bag-shaped capsules).
// px = meters per pixel. rgb/alpha out; far away the blobs melt into an
// average color instead of shimmering.
void crust_layer(vec2 p, float cell, float salt, float px, out vec3 rgb, out float alpha) {
	vec2 q = p / cell;
	vec2 id = floor(q) + salt;
	vec2 f = fract(q) - 0.5;
	vec2 center = (floor(q) + 0.5) * cell;
	float dens = trash_density_at(center);
	float pieces = dens * 32.0;
	float odds = pieces * cell * cell * crust_coverage;
	float present = step(hash12(id + 0.37), odds);
	// Blob shape: a capsule with a random direction, length and fatness.
	float ang = hash12(id + 3.3) * 6.2831853;
	vec2 dir = vec2(cos(ang), sin(ang));
	vec2 jit = (hash22(id + 1.7) - 0.5) * 0.22;
	vec2 pm = (f - jit) * cell;
	float half_len = mix(0.03, 0.1, hash12(id + 5.5)) * cell / 0.34;
	float rad = mix(0.035, 0.065, hash12(id + 9.9)) * cell / 0.34;
	float along = clamp(dot(pm, dir), -half_len, half_len);
	vec2 to_edge = pm - dir * along;
	float sd = length(to_edge) - rad;
	float body = 1.0 - smoothstep(-px, px, sd);
	float ink = 1.0 - smoothstep(-px, px, sd - max(0.016, px * 1.1));
	vec2 trash_uv = (center - trash_field.xy) * trash_field.z;
	int ty = crust_type(trash_uv, hash12(id + 7.1));
	vec3 bc = crust_colors[ty * 4 + clamp(int(hash12(id + 2.9) * 4.0), 0, 3)];
	// Toon shading: the side facing away from the sun is darker.
	float lit = step(-0.25, dot(normalize(to_edge + vec2(1e-5)), normalize(sun_dir.xz + vec2(1e-5))));
	bc = mix(bc * 0.68, bc, lit);
	vec3 near_rgb = mix(crust_ink, bc, body);
	float near_a = ink * present;
	// Far away: average color, covering about as much as the blobs would.
	float far_a = clamp(odds, 0.0, 1.0) * 0.6;
	vec3 far_rgb = mix(crust_ink, crust_mean, 0.85);
	float detail = smoothstep(3.0, 9.0, cell / max(px, 1e-5));
	rgb = mix(far_rgb, near_rgb, detail);
	alpha = mix(far_a, near_a, detail);
}

// Toon ripple rings spreading from where trash was picked up.
float ripple_rings(vec2 p, float px) {
	float v = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 r = ripples[i];
		if (r.w <= 0.0) {
			continue;
		}
		float age = mod(world_time - r.z + 3600.0, 3600.0);
		float t = age / ripple_time;
		if (t >= 1.0) {
			continue;
		}
		float d = length(p - r.xy);
		for (int k = 0; k < 2; k++) {
			float tk = clamp(t * (1.0 + float(k) * 0.55) - float(k) * 0.12, 0.0, 1.0);
			float ease = 1.0 - (1.0 - tk) * (1.0 - tk);
			float rad = 0.12 + ease * ripple_radius * (1.0 - float(k) * 0.35);
			float w = mix(0.06, 0.012, tk) * r.w;
			float ring = 1.0 - smoothstep(w - px, w + px, abs(d - rad));
			v = max(v, ring * (1.0 - tk) * step(0.001, tk));
		}
	}
	return v;
}

// Dashed line around the boat: how far your arms reach (a rounded "capsule"
// hugging the hull).
float reach_mark(vec2 p, float px) {
	if (reach_ring.y <= 0.001 || boat_pose.w < 0.5) {
		return 0.0;
	}
	vec2 a = reach_segment.xy;
	vec2 ab = reach_segment.zw - a;
	float len = length(ab);
	vec2 dir = len > 1e-4 ? ab / len : vec2(1.0, 0.0);
	vec2 nrm = vec2(-dir.y, dir.x);
	vec2 ap = p - a;
	float along = dot(ap, dir);
	vec2 off = ap - dir * clamp(along, 0.0, len);
	float r = reach_ring.x;
	float w = 0.045 + 0.02 * reach_ring.z;
	float ring = 1.0 - smoothstep(w - px, w + px, abs(length(off) - r));
	// Distance along the outline, for the dashes: down one side, round the
	// far end, back up the other side, round the near end.
	float u;
	if (along >= len) {
		u = len + atan(dot(off, dir), dot(off, nrm)) * r;
	} else if (along <= 0.0) {
		u = 2.0 * len + 3.14159265 * r + atan(-dot(off, dir), -dot(off, nrm)) * r;
	} else {
		u = dot(off, nrm) >= 0.0 ? along : len + 3.14159265 * r + (len - along);
	}
	float perimeter = 2.0 * len + 6.2831853 * r;
	float dashes = max(floor(perimeter / 0.4 + 0.5), 4.0);
	float tri = abs(fract(u / perimeter * dashes - world_time * 0.35) - 0.5) * 2.0;
	float dash = smoothstep(0.3, 0.42, tri);
	return ring * dash * reach_ring.y;
}

// The outline of where a net / magnet / crane will land (a spinning dashed
// circle), or the vacuum's cone (two edges and an arc).
float tool_mark(vec2 p, float px) {
	if (tool_area.w <= 0.001) {
		return 0.0;
	}
	int flags = int(tool_area_shape.w + 0.5);
	vec2 d = p - tool_area.xy;
	float dist = length(d);
	float w = 0.035;
	float ang = atan(d.y, d.x);
	if ((flags & 2) == 0) {
		float ring = 1.0 - smoothstep(w - px, w + px, abs(dist - tool_area.z));
		float dashes = max(floor(6.2831853 * tool_area.z / 0.3 + 0.5), 6.0);
		float tri = abs(fract(ang / 6.2831853 * dashes + world_time * 0.6) - 0.5) * 2.0;
		return ring * smoothstep(0.25, 0.4, tri) * tool_area.w;
	}
	// Cone: its two straight edges and the far arc.
	vec2 dir = tool_area_shape.xy;
	float c = tool_area_shape.z;
	float s = sqrt(max(1.0 - c * c, 0.0));
	vec2 e1 = vec2(dir.x * c - dir.y * s, dir.x * s + dir.y * c);
	vec2 e2 = vec2(dir.x * c + dir.y * s, -dir.x * s + dir.y * c);
	float a1 = clamp(dot(d, e1), 0.0, tool_area.z);
	float a2 = clamp(dot(d, e2), 0.0, tool_area.z);
	float edge = min(length(d - e1 * a1), length(d - e2 * a2));
	float inside = step(c, dist > 1e-4 ? dot(d / dist, dir) : 1.0);
	float arc = abs(dist - tool_area.z) + (1.0 - inside) * 10.0;
	float line = 1.0 - smoothstep(w - px, w + px, min(edge, arc));
	float tri = abs(fract(dist / 0.35 - world_time * 1.5) - 0.5) * 2.0;
	return line * mix(1.0, smoothstep(0.25, 0.4, tri), step(arc, edge)) * tool_area.w * 0.8;
}

void fragment() {
	vec3 wp = v_world;
	vec3 cam = CAMERA_POSITION_WORLD;
	float dist = length(wp.xz - cam.xz);
	vec3 view_w = normalize(cam - wp);
	// Meters per pixel (taken up here: derivatives must not sit inside branches).
	float px = max(max(fwidth(v_rest.x), fwidth(v_rest.y)), 1e-5);
	float px_world = max(max(fwidth(wp.x), fwidth(wp.z)), 1e-5);

	// 1. Water body: friendly blue up close, deep cobalt further out.
	float far_t = smoothstep(near_distance, far_distance, dist);
	vec3 col = mix(color_near, color_deep, far_t);
	float trough = 1.0 - smoothstep(trough_threshold - 0.03, trough_threshold + 0.03, v_height);
	float crest = smoothstep(crest_threshold - 0.03, crest_threshold + 0.03, v_height);
	float bands = 1.0 - smoothstep(band_fade_start, band_fade_end, dist);
	col = mix(col, color_trough, trough * trough_strength * bands);
	col = mix(col, color_crest, crest * crest_strength * bands);

	// 2. Trash water: murky wherever the grid still has trash. The edge is
	//    smoothed and pushed around by noise, so cleared areas look like
	//    organic pools instead of 1 m squares.
	vec2 uv = v_rest / foam_tile_meters;
	vec2 warp = vec2(texture(warp_noise, uv * 2.3).r, texture(warp_noise, uv * 2.3 + vec2(0.37, 0.71)).r) - 0.5;
	float dens = trash_density_at(v_rest);
	float presence = trash_presence(v_rest + warp * 0.9, 0.35);
	float edge_aa = max(fwidth(presence), 0.02);
	float murk_mask = smoothstep(0.5 - edge_aa, 0.5 + edge_aa, presence);
	// Foam shorelines: a thick scalloped white band on the clean side of every
	// trash edge, breathing in and out (each stretch of shore at its own pace),
	// plus a thinner line further out in the blue.
	float scallop = (texture(warp_noise, uv * 9.0).r - 0.5) * 2.0 * shore_scallop;
	float breathe = sin(world_time * shore_breathe_speed * 6.2831853 + warp.x * 14.0) * shore_breathe;
	float inner = 0.5 - shore_band + breathe + scallop;
	float shore = smoothstep(inner - edge_aa, inner + edge_aa, presence) * (1.0 - murk_mask);
	float wide = trash_presence(v_rest + warp * 0.9, 1.05);
	float wide_aa = max(fwidth(wide), 1e-4);
	float line_m = abs(wide - shore_line_level + breathe * 0.35) * px / wide_aa;
	float shore_line = (1.0 - smoothstep(shore_line_width - px, shore_line_width + px, line_m))
			* (1.0 - murk_mask) * step(0.002, wide);
	float ink_edge = smoothstep(0.5 + edge_aa * 2.0, 0.5, presence) * murk_mask;
	float murk = murk_mask * mix(murk_min, 1.0, smoothstep(0.0, murk_full_density, dens));
	vec3 murk_col = mix(murk_near, murk_far, far_t);
	float sheen = smoothstep(0.58, 0.78, texture(warp_noise, uv * 0.35 + ocean_scroll.zw * 0.6).r);
	murk_col = mix(murk_col, murk_sheen, sheen * 0.32);
	murk_col *= mix(1.0, 0.84, trough * bands);
	murk_col = mix(murk_col, murk_col * 1.18, crest * bands * 0.7);
	col = mix(col, murk_col, murk);
	col = mix(col, murk_swirl, ink_edge * shore_ink);

	// 3. Foam: white curly squiggles on clean water; on murky water the same
	//    curls become lazy, oily swirl lines.
	float squiggles = foam_squiggles(wp.xz, dist);
	float hull = hull_foam(wp.xz);
	col = mix(col, murk_swirl, squiggles * murk * 0.55);
	float foam = clamp(max(max(squiggles * (1.0 - murk), hull), max(shore, shore_line)), 0.0, 1.0);

	// 4. Far-away trash crust (the 3D pieces take over inside the near field).
	float crust_vis = smoothstep(trash_near.z, trash_near.w, length(v_rest - trash_near.xy)) * murk_mask;
	if (crust_vis > 0.001) {
		// Two blob sizes, cross-faded, keep every blob at least a few pixels wide.
		float lod = max(log2(px * crust_min_pixels / crust_cell), 0.0);
		float l0 = floor(lod);
		float lt = lod - l0;
		float c0 = crust_cell * exp2(l0);
		vec3 c_rgb;
		float c_a;
		crust_layer(v_rest, c0, l0 * 17.0, px, c_rgb, c_a);
		col = mix(col, c_rgb, c_a * crust_vis * (1.0 - lt));
		crust_layer(v_rest, c0 * 2.0, l0 * 17.0 + 17.0, px, c_rgb, c_a);
		col = mix(col, c_rgb, c_a * crust_vis * lt);
		if (l0 < 0.5) {
			// Up close, a second offset layer makes the crust denser.
			crust_layer(v_rest + crust_cell * 0.5, crust_cell * 0.8, 41.0, px, c_rgb, c_a);
			col = mix(col, c_rgb, c_a * crust_vis * 0.85 * (1.0 - lt));
		}
	}

	// 5. Pickup ripples and the reach circle.
	float ripple = ripple_rings(wp.xz, px_world);
	foam = max(foam, ripple * 0.95);
	col = mix(col, foam_color, foam);
	col = mix(col, ripple_color, ripple * murk * 0.4);
	float reach = reach_mark(wp.xz, px_world);
	vec3 reach_col = mix(reach_color, reach_warn_color, reach_ring.z);
	col = mix(col, reach_col, reach * 0.85);
	float tool_line = tool_mark(wp.xz, px_world);
	col = mix(col, tool_color, tool_line * 0.9);

	// 6. Clouds drifting overhead shade the water (and hide the glints).
	v_cloud = cloud_shadow_at(wp.xz);
	float glint = sun_glints(wp, view_w, dist) * (1.0 - clamp(v_cloud * 2.5, 0.0, 1.0)) * (1.0 - murk);

	// 7. Glowing sea sparkles in clean water (the 90% reward): the foam lines
	//    and crests glow cyan, and tiny specks twinkle on the swell.
	vec3 glow = vec3(0.0);
	if (biolum > 0.001) {
		float speck_n = texture(warp_noise, wp.xz * biolum_sparkle_scale + vec2(world_time * 0.013, 0.0)).r;
		float twinkle = 0.5 + 0.5 * sin(world_time * 3.1 + speck_n * 40.0);
		float speck = smoothstep(0.74, 0.8, speck_n) * twinkle * (1.0 - smoothstep(25.0, 90.0, dist));
		float clean_w = 1.0 - murk_mask;
		glow = biolum_color * biolum * clean_w * (foam * 0.55 + crest * bands * 0.18 + speck * 0.9) * sea_glow_boost;
		col = mix(col, biolum_color, biolum * clean_w * speck * 0.35);
	}

	col *= sea_tint;
	vec3 highlights = (glint_color * glint * 1.35 + foam_lift * foam) * fx_unlit_tint + reach_col * reach * 0.35 + tool_color * tool_line * 0.4
			+ glow;

	// 8. Warning tape centred on the playable square. Use the actual world
	//    position, so the swell lifts the tape but never slides it past the limit.
	float half_span = 0.5 / trash_field.z;
	vec2 from_center = wp.xz - trash_field.xy - half_span;
	float edge = max(abs(from_center.x), abs(from_center.y)) - half_span;
	if (dist < 70.0 && abs(edge) < 1.6) {
		// One diagonal pattern across both axes joins cleanly at every corner.
		// Soften the stripes to their average when a pixel spans a whole repeat.
		float phase = abs(fract((from_center.x + from_center.y) / 3.2) - 0.5);
		float blur = min(px_world / 3.2, 0.25);
		float cream = 1.0 - smoothstep(0.2 - blur, 0.2 + blur, phase);
		cream = mix(cream, 0.4, smoothstep(0.6, 3.2, px_world));
		vec3 paint = mix(vec3(1.0, 0.31, 0.012), vec3(1.0, 0.88, 0.58), cream);
		// A shaded outer lip and dark ink on both sides separate it from foam.
		float aa = min(px_world * 0.5, 0.75);
		paint *= 1.0 - 0.32 * smoothstep(0.38 - aa, 0.38 + aa, edge);
		float face = 1.0 - smoothstep(0.62 - aa, 0.62 + aa, abs(edge));
		paint = mix(vec3(0.012, 0.022, 0.046), paint, face);
		float tape = 1.0 - smoothstep(0.82 - aa, 0.82 + aa, abs(edge));
		tape *= (1.0 - smoothstep(35.0, 70.0, dist)) * min(1.0, 1.5 / px_world);
		// Keep the aiming marks on top. Part of the paint lights itself at night.
		tape *= 1.0 - max(reach, tool_line);
		col = mix(col, paint * 0.4, tape);
		highlights = mix(highlights, paint * 0.6, tape);
	}
	ALBEDO = col;
	EMISSION = highlights;
	// 9. Inside the hull there is no water to see: cut it out (done last, after
	//    every fwidth() above, so the screen-space slopes stay valid).
	if (boat_pose.w > 0.5) {
		vec2 hull_local;
		if (hull_distance(wp.xz, hull_local) < -hull_cut_margin) {
			discard;
		}
	}
}

void light() {
	// The sea is almost always lit; the band only shows boat shadows and clouds.
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL,
			-0.25, 0.02, v_cloud, 0.0, 0.0, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
