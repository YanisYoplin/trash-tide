class_name WaveMath
extends RefCounted
## CPU copy of the ocean's wave function.
##
## The boat (and later floating things) ask "how high is the water here?" with
## WaveMath.height_at(x, z, time). The GPU uses the same math in
## shaders/include/waves.gdshaderinc; push_shader_globals() hands it the exact
## same numbers, so the boat always sits on the water the player sees.
##
## Each wave's phase is computed here in 64-bit precision and wrapped to 0..TAU
## before it goes to the GPU, so waves stay smooth even after hours of play.

const GRAVITY: float = 9.81
## The shader has exactly this many wave slots.
const WAVE_SLOTS: int = 4

## Simulated ocean time in seconds (advanced by World every physics tick).
static var sim_time: float = 0.0
## The wave clock moment being drawn this frame (set by World; used for effects
## that start "now", like ripple rings).
static var shader_time: float = 0.0

static var _dir_x: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
static var _dir_z: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
static var _amp: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
static var _k: PackedFloat64Array = PackedFloat64Array([1.0, 1.0, 1.0, 1.0])
static var _steep: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
static var _omega: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])


## Loads wave settings from an OceanDef (data/ocean.tres).
static func configure(def: OceanDef) -> void:
	for i: int in WAVE_SLOTS:
		_dir_x[i] = 0.0
		_dir_z[i] = 0.0
		_amp[i] = 0.0
		_k[i] = 1.0
		_steep[i] = 0.0
		_omega[i] = 0.0
	if def == null:
		return
	var count: int = mini(def.waves.size(), WAVE_SLOTS)
	for i: int in count:
		var w: WaveDef = def.waves[i]
		if w == null:
			continue
		# 0 degrees = travelling toward -Z ("north"), 90 = toward +X ("east").
		var ang: float = deg_to_rad(w.direction_degrees)
		_dir_x[i] = sin(ang)
		_dir_z[i] = -cos(ang)
		_k[i] = TAU / maxf(w.wavelength, 0.01)
		_amp[i] = w.amplitude
		_steep[i] = w.steepness
		_omega[i] = sqrt(GRAVITY * _k[i]) * def.wave_speed_scale


## Phase of wave i at time t, wrapped to 0..TAU.
static func phase(i: int, t: float) -> float:
	return fposmod(_omega[i] * t, TAU)


## How far the calm-water point (x, z) is pushed by the waves at time t.
static func displacement(x: float, z: float, t: float) -> Vector3:
	var dx: float = 0.0
	var dy: float = 0.0
	var dz: float = 0.0
	for i: int in WAVE_SLOTS:
		var a: float = _amp[i]
		if a <= 0.0:
			continue
		var th: float = _k[i] * (_dir_x[i] * x + _dir_z[i] * z) - phase(i, t)
		var c: float = cos(th)
		var horizontal: float = _steep[i] * a * c
		dx += horizontal * _dir_x[i]
		dz += horizontal * _dir_z[i]
		dy += a * sin(th)
	return Vector3(dx, dy, dz)


## Water surface height at world position (x, z) at time t.
static func height_at(x: float, z: float, t: float) -> float:
	# Gerstner waves also slide water sideways, so first find which calm-water
	# point ends up at (x, z). Two quick refinement steps are plenty.
	var px: float = x
	var pz: float = z
	for _step: int in 2:
		var d: Vector3 = displacement(px, pz, t)
		px = x - d.x
		pz = z - d.z
	return displacement(px, pz, t).y


## Sum of all wave amplitudes (the highest a crest can ever be).
static func total_amplitude() -> float:
	var s: float = 0.0
	for i: int in WAVE_SLOTS:
		s += _amp[i]
	return s


## Sends wave parameters + phases for time t to every shader.
static func push_shader_globals(t: float) -> void:
	RenderingServer.global_shader_parameter_set(&"ocean_wave_0", _wave_vec(0))
	RenderingServer.global_shader_parameter_set(&"ocean_wave_1", _wave_vec(1))
	RenderingServer.global_shader_parameter_set(&"ocean_wave_2", _wave_vec(2))
	RenderingServer.global_shader_parameter_set(&"ocean_wave_3", _wave_vec(3))
	RenderingServer.global_shader_parameter_set(&"ocean_steep",
			Vector4(_steep[0], _steep[1], _steep[2], _steep[3]))
	RenderingServer.global_shader_parameter_set(&"ocean_phase",
			Vector4(phase(0, t), phase(1, t), phase(2, t), phase(3, t)))


static func _wave_vec(i: int) -> Vector4:
	return Vector4(_dir_x[i], _dir_z[i], _amp[i], _k[i])
