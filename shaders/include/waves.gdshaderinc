// =============================================================================
// waves.gdshaderinc: the ocean's wave function, shared by every shader that
// needs to know where the water surface is (ocean, floating trash...).
//
// IMPORTANT: this math MUST stay identical to scripts/world/WaveMath.gd, which
// is the CPU copy used for boat buoyancy. The CPU pushes all wave parameters
// (and each wave's phase, computed in double precision) into these global
// uniforms every frame, so CPU and GPU never drift apart.
// =============================================================================

// Per wave: xy = travel direction (world XZ, unit length), z = amplitude (m),
// w = wavenumber k = 2*PI / wavelength.
global uniform vec4 ocean_wave_0;
global uniform vec4 ocean_wave_1;
global uniform vec4 ocean_wave_2;
global uniform vec4 ocean_wave_3;
// Steepness (0 = sine, 1 = sharp Gerstner crest) for waves 0..3.
global uniform vec4 ocean_steep;
// Current phase (radians, already wrapped to 0..TAU) for waves 0..3.
global uniform vec4 ocean_phase;

// Adds one Gerstner wave's displacement and normal contribution.
void gerstner_add(vec4 w, float q, float ph, vec2 p, inout vec3 disp, inout vec3 n) {
	float th = w.w * dot(w.xy, p) - ph;
	float c = cos(th);
	float s = sin(th);
	disp += vec3(q * w.z * w.x * c, w.z * s, q * w.z * w.y * c);
	float wa = w.w * w.z;
	n += vec3(-w.x * wa * c, -q * wa * s, -w.y * wa * c);
}

// Displacement of the calm water point p (world XZ). Writes the surface normal.
vec3 ocean_displace(vec2 p, out vec3 normal) {
	vec3 d = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	gerstner_add(ocean_wave_0, ocean_steep.x, ocean_phase.x, p, d, n);
	gerstner_add(ocean_wave_1, ocean_steep.y, ocean_phase.y, p, d, n);
	gerstner_add(ocean_wave_2, ocean_steep.z, ocean_phase.z, p, d, n);
	gerstner_add(ocean_wave_3, ocean_steep.w, ocean_phase.w, p, d, n);
	normal = normalize(n);
	return d;
}

// Sum of all amplitudes: used to normalize height into -1..1 for color bands.
float ocean_total_amplitude() {
	return max(ocean_wave_0.z + ocean_wave_1.z + ocean_wave_2.z + ocean_wave_3.z, 0.0001);
}
