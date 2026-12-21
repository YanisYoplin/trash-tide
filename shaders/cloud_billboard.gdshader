// =============================================================================
// cloud_billboard.gdshader: puffy toon clouds with spiral-curl ends.
//
// Drawn as a MultiMesh of camera-facing quads. Every cloud's shape is made in
// this shader from a handful of overlapping circles (the puffs), a flat bottom
// and two spiral curls, all randomized per cloud by INSTANCE_CUSTOM.x (seed).
// Clouds wrap around the camera so the sky never runs out of them.
// =============================================================================
shader_type spatial;
// Drawn in the transparent pass (soft anti-aliased edges, no depth-prepass mismatch
// speckles on far-away clouds). depth_draw_always keeps overlapping clouds in order.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_always;

#include "res://shaders/include/noise.gdshaderinc"

uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 shade_color : source_color = vec3(0.78, 0.82, 0.96);
uniform vec3 edge_color : source_color = vec3(0.65, 0.74, 0.94);
uniform vec3 haze_color : source_color = vec3(0.77, 0.91, 0.99);
// Wind drift (m), wrapped by the CPU.
uniform vec2 drift_offset = vec2(0.0);
// Clouds live within this distance (m) of the camera, wrapping around.
uniform float wrap_radius = 1700.0;
uniform float haze_start = 500.0;
uniform float haze_end = 2600.0;

// x = seed, y = puffiness, z = curl side bias, w = aspect (width / height).
// "flat" = the same exact value on every pixel of the cloud. (Interpolating it
// adds tiny rounding noise that the hash functions blow up into speckles.)
varying flat vec4 v_custom;
varying float v_dist;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec2 rel = base.xz + drift_offset - CAMERA_POSITION_WORLD.xz;
	rel = mod(rel + wrap_radius, 2.0 * wrap_radius) - wrap_radius;
	vec3 center = vec3(CAMERA_POSITION_WORLD.x + rel.x, base.y, CAMERA_POSITION_WORLD.z + rel.y);
	// Turn to face the camera around the vertical axis.
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	to_cam.y = 0.0;
	vec3 fwd = normalize(to_cam + vec3(0.0001, 0.0, 0.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 world = center + right * VERTEX.x * sx + vec3(0.0, 1.0, 0.0) * VERTEX.y * sy;
	v_dist = length(CAMERA_POSITION_WORLD - world);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

// Distance to an Archimedean spiral (r = b * theta) of `turns` windings.
float spiral_sd(vec2 p, float b, float turns) {
	float r = length(p);
	float th = atan(p.y, p.x);
	if (th < 0.0) {
		th += TAU;
	}
	float best = 1e9;
	for (int n = 0; n < 3; n++) {
		float tt = th + TAU * float(n);
		if (tt <= turns * TAU) {
			best = min(best, abs(r - b * tt));
		}
	}
	return max(best, r - b * turns * TAU);
}

void fragment() {
	float seed = v_custom.x;
	float aspect = max(v_custom.w, 1.0);
	// Cloud space: x in [-aspect/2, aspect/2], y in [0, 1] (0 = bottom).
	vec2 p = vec2((UV.x - 0.5) * aspect, 1.0 - UV.y);
	float base_y = 0.2;
	float span = aspect * 0.5 * 0.62;

	// Puffs: 5 overlapping circles, the middle one biggest.
	float d = 1e9;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float t = fi / 4.0;
		float rnd = hash11(seed * 13.7 + fi * 3.3);
		float middle = 1.0 - abs(t - 0.5) * 2.0;
		float r = (0.16 + 0.2 * middle + 0.08 * rnd) * (0.85 + 0.3 * v_custom.y);
		vec2 c = vec2(mix(-span, span, t) + (rnd - 0.5) * 0.12, base_y + r * 0.55);
		d = min(d, length(p - c) - r);
	}
	// Flat bottom.
	d = max(d, base_y - p.y);

	// Spiral curls tucked under each end.
	float curl_b = 0.025;
	float stroke = 0.036;
	vec2 left_c = vec2(-span - 0.1, base_y + 0.12);
	vec2 right_c = vec2(span + 0.1, base_y + 0.12);
	float curl_l = spiral_sd((p - left_c) * vec2(-1.0, 1.0), curl_b, 1.75) - stroke;
	float curl_r = spiral_sd(p - right_c, curl_b, 1.75) - stroke;
	// Far-away clouds are small on screen: drop the thin curls before they turn to speckles.
	float px = length(fwidth(p));
	float curl_hide = smoothstep(stroke * 0.6, stroke * 1.4, px) * 10.0;
	curl_l += curl_hide;
	curl_r += curl_hide;
	d = min(d, min(curl_l, curl_r));

	float fw = max(fwidth(d), 1e-4);
	if (d > fw) {
		discard;
	}
	// Flat toon shading: lavender belly, white top, light ink edge.
	float shade_line = base_y + 0.1 + 0.025 * sin(p.x * 9.0 + seed);
	vec3 col = mix(shade_color, cloud_color, smoothstep(shade_line - fw, shade_line + fw, p.y));
	col = mix(col, edge_color, smoothstep(-0.03 - fw, -0.03 + fw, d) * 0.85);
	// Phase 6: an inked swirl painted inside most clouds (storybook style),
	// turning the way the cloud's curls lean. Hidden when the cloud is far away.
	float swirl_rnd = hash11(seed * 7.1 + 2.3);
	if (swirl_rnd < 0.75 && px < 0.02) {
		float side = v_custom.z > 0.5 ? 1.0 : -1.0;
		vec2 sc = vec2(mix(-span, span, 0.3 + 0.4 * hash11(seed * 3.9)), base_y + 0.3 + 0.06 * swirl_rnd);
		float swirl = spiral_sd((p - sc) * vec2(side, 1.0), 0.015, 1.7);
		float line_w = 0.011;
		float swirl_line = 1.0 - smoothstep(line_w - fw, line_w + fw, swirl);
		// Only inside the cloud, well clear of its edge; fades as it gets small.
		swirl_line *= smoothstep(-0.05, -0.09, d) * (1.0 - smoothstep(0.008, 0.02, px));
		col = mix(col, edge_color, swirl_line * 0.75);
	}
	col = mix(col, haze_color, smoothstep(haze_start, haze_end, v_dist) * 0.8);
	ALBEDO = col;
	ALPHA = 1.0 - smoothstep(-fw, fw, d);
}
