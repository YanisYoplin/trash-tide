// =============================================================================
// ocean.gdshader: the hero of the game. A calm, storybook, cel-shaded sea.
//
//   * Gerstner waves (shared with the CPU, see waves.gdshaderinc)
//   * cobalt water, lighter toward the camera, with toon crest/trough bands
//   * curly hand-drawn white foam squiggles (iso-lines of warped noise)
//   * four-point toon star sun glints that twinkle
//   * a scalloped foam ring + ripples hugging the boat hull
//   * drifting cloud shadows
//
// Phase 1 will add the trash "crust" and the murky/clean water mask here.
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
uniform float hull_ripple_speed = 0.4;
uniform float hull_ripple_reach = 1.8;
group_uniforms;

varying vec3 v_world;
varying vec3 v_normal_w;
varying float v_height;
varying float v_cloud;

void vertex() {
	vec3 wp = VERTEX;
	float d = length(wp.xz - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(amp_fade_start, amp_fade_end, d);
	vec3 n;
	vec3 disp = ocean_displace(wp.xz, n);
	wp += disp * fade;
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
	vec2 rel = wp - boat_pose.xy;
	float c = cos(boat_pose.z);
	float s = sin(boat_pose.z);
	// Into the boat's own space (x = across, y = along the hull, bow toward -y).
	vec2 local = vec2(c * rel.x - s * rel.y, s * rel.x + c * rel.y);
	local.y -= boat_hull.w;
	vec2 ab = max(boat_hull.xy, vec2(0.05));
	// Waterline outline: an ellipse pinched toward the pointy bow.
	float bow = clamp(-local.y / ab.y, 0.0, 1.0);
	local.x /= max(1.0 - boat_hull.z * bow * bow, 0.2);
	// Approximate distance (m) to the ellipse: its value divided by its slope.
	float k0 = length(local / ab);
	float k1 = length(local / (ab * ab));
	float sd = k0 * (k0 - 1.0) / max(k1, 1e-4);
	float ang = atan(local.y, local.x);
	float scallop = 0.035 * sin(ang * 11.0 + world_time * 2.2) + 0.02 * sin(ang * 19.0 - world_time * 3.1);
	float fw = max(fwidth(sd), 1e-4);
	float band = 1.0 - smoothstep(hull_foam_width + scallop - fw, hull_foam_width + scallop + fw, sd);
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

void fragment() {
	vec3 wp = v_world;
	vec3 cam = CAMERA_POSITION_WORLD;
	float dist = length(wp.xz - cam.xz);
	vec3 view_w = normalize(cam - wp);

	// 1. Water body: friendly blue up close, deep cobalt further out.
	vec3 col = mix(color_near, color_deep, smoothstep(near_distance, far_distance, dist));
	float trough = 1.0 - smoothstep(trough_threshold - 0.03, trough_threshold + 0.03, v_height);
	float crest = smoothstep(crest_threshold - 0.03, crest_threshold + 0.03, v_height);
	float bands = 1.0 - smoothstep(band_fade_start, band_fade_end, dist);
	col = mix(col, color_trough, trough * trough_strength * bands);
	col = mix(col, color_crest, crest * crest_strength * bands);

	// 2. Foam: curly squiggles + the ring around the boat.
	float foam = clamp(max(foam_squiggles(wp.xz, dist), hull_foam(wp.xz)), 0.0, 1.0);
	col = mix(col, foam_color, foam);

	// 3. Clouds drifting overhead shade the water (and hide the glints).
	v_cloud = cloud_shadow_at(wp.xz);
	float glint = sun_glints(wp, view_w, dist) * (1.0 - clamp(v_cloud * 2.5, 0.0, 1.0));

	ALBEDO = col;
	EMISSION = glint_color * glint * 1.35 + foam_lift * foam;
}

void light() {
	// The sea is almost always lit; the band only shows boat shadows and clouds.
	toon_light(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL,
			-0.25, 0.02, v_cloud, 0.0, 0.0, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
