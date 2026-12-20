// =============================================================================
// laser_beam.gdshader: the Orbital Laser's beam (Phase 5).
//
// Drawn on an open cylinder (UV.x around, UV.y along). A cartoon beam: a hot
// white core, then hard bands of cyan and magenta at the edges, with bright
// rings racing DOWN it toward the sea. Brighter than white, so it blooms.
// `power` 0..1 = how fat and bright it is (charging, burning, fading).
// =============================================================================
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float world_time;

uniform float power = 1.0;
uniform vec3 core_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 edge_color : source_color = vec3(0.35, 0.95, 1.0);
uniform vec3 rim_color : source_color = vec3(1.0, 0.35, 0.85);
uniform float glow = 2.4;
uniform float ring_speed = 3.0;
uniform float rings = 26.0;
// Far away, the tube is never thinner than this many metres of radius per metre
// of distance (0 = off). Sonar beacons and light pillars use it so they stay
// easy to spot across the whole ocean instead of shrinking to a hairline.
uniform float min_radius_per_meter = 0.0;

void vertex() {
	if (min_radius_per_meter > 0.0) {
		vec3 axis_point = (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
		float dist = length(CAMERA_POSITION_WORLD - axis_point);
		float radius = length(MODEL_MATRIX[0].xyz);
		VERTEX.xz *= max(1.0, dist * min_radius_per_meter / max(radius, 0.0001));
	}
}

void fragment() {
	// How square-on we see this bit of the tube: 1 = middle of the beam.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 col = rim_color;
	col = mix(col, edge_color, step(0.35, facing));
	col = mix(col, core_color, step(0.75, facing));
	// Bright rings racing down toward the water.
	float ring = step(0.82, fract(UV.y * rings - world_time * ring_speed));
	col += ring * edge_color * 0.6;
	// It fades out high up, so it seems to come from space.
	float top_fade = 1.0 - smoothstep(0.55, 1.0, 1.0 - UV.y);
	ALBEDO = col * glow * power * mix(0.35, 1.0, top_fade);
}
