class_name AmbienceEngine
extends RefCounted
## The sound of the sea (Phase 7, spec section 16: "layered filtered-noise
## ocean + wind, intensity tied to boat speed"). Made live on its own thread
## (LiveStream calls `fill`), in stereo:
##   sea wash   deep rumbling noise that swells and sinks like waves rolling in
##              (left and right a little out of step, so it surrounds you)
##   surf       a hiss on the top of each swell (the waves breaking)
##   wind       noise through a whistling filter; louder and higher in gusts
##   hull rush  water rushing past the boat, rising with your speed
##
## The game sets the conditions from the main thread (set_conditions, under a
## lock); levels glide to them so nothing jumps.

var def: AudioDef
var rate: int = 32000

var _lock := Mutex.new()
var _want := Vector4(0.0, 0.5, 0.0, 1.0) # speed share, wind, night, gain
var _now := Vector4(0.0, 0.5, 0.0, 0.0)
var _t: float = 0.0
var _noise: int = 22222
# Filter states.
var _sea_l: float = 0.0
var _sea_r: float = 0.0
var _sea_l2: float = 0.0
var _sea_r2: float = 0.0
var _hiss_l: float = 0.0
var _hiss_r: float = 0.0
var _w1: float = 0.0
var _w2: float = 0.0
var _rush_a: float = 0.0
var _rush_b: float = 0.0


func _init(audio_def: AudioDef, mix_rate: int) -> void:
	def = audio_def
	rate = mix_rate


## How fast the boat goes (share of its top speed), how hard the wind blows
## (Wind strength: 1 = a breeze), how dark it is (0 day .. 1 night) and how
## loud the whole thing should be (0..1).
func set_conditions(speed_share: float, wind: float, night: float, gain: float) -> void:
	_lock.lock()
	_want = Vector4(clampf(speed_share, 0.0, 1.0), maxf(wind, 0.0), clampf(night, 0.0, 1.0), clampf(gain, 0.0, 1.0))
	_lock.unlock()


func fill(out: PackedVector2Array) -> void:
	var n: int = out.size()
	if n == 0:
		return
	_lock.lock()
	var want: Vector4 = _want
	_lock.unlock()
	var dt: float = float(n) / float(rate)
	var start: Vector4 = _now
	# Glide toward the new conditions over about half a second.
	_now = _now.lerp(want, minf(dt * 2.0, 1.0))
	var inv_rate: float = 1.0 / float(rate)
	var k_sea: float = 1.0 - exp(-TAU * 420.0 * inv_rate)
	var k_hiss: float = 1.0 - exp(-TAU * 2600.0 * inv_rate)
	var k_rush_hi: float = 1.0 - exp(-TAU * 1500.0 * inv_rate)
	var k_rush_lo: float = 1.0 - exp(-TAU * 220.0 * inv_rate)
	# Slow things (the swells, the wind's whistle) are worked out at both ends
	# of the chunk and slid between: far cheaper than every sample.
	var sw0: Vector2 = _swells(_t)
	var sw1: Vector2 = _swells(_t + dt)
	var wf0: float = _wind_g(start.y, _t, inv_rate)
	var wf1: float = _wind_g(_now.y, _t + dt, inv_rate)
	var damp: float = 0.35
	for i: int in n:
		var u: float = float(i) / float(n)
		var c: Vector4 = start.lerp(_now, u)
		var speed: float = c.x
		var gain: float = c.w * lerpf(1.0, def.night_level, c.z)
		var swell_l: float = lerpf(sw0.x, sw1.x, u)
		var swell_r: float = lerpf(sw0.y, sw1.y, u)
		# White noise, left and right.
		_noise = (_noise * 1103515245 + 12345) & 0x7FFFFFFF
		var wl: float = float(_noise) / 1073741824.0 - 1.0
		_noise = (_noise * 1103515245 + 12345) & 0x7FFFFFFF
		var wr: float = float(_noise) / 1073741824.0 - 1.0
		# Sea wash: noise through two soft low-pass filters (deep and round).
		_sea_l += k_sea * (wl - _sea_l)
		_sea_l2 += k_sea * (_sea_l - _sea_l2)
		_sea_r += k_sea * (wr - _sea_r)
		_sea_r2 += k_sea * (_sea_r - _sea_r2)
		var sea: float = (def.sea_level + def.sea_speed_boost * speed) * 2.6
		var l: float = _sea_l2 * sea * swell_l
		var r: float = _sea_r2 * sea * swell_r
		# Surf: the hiss left over above 2.6 kHz, only near the top of a swell.
		_hiss_l += k_hiss * (wl - _hiss_l)
		_hiss_r += k_hiss * (wr - _hiss_r)
		l += (wl - _hiss_l) * 0.07 * swell_l * swell_l * swell_l
		r += (wr - _hiss_r) * 0.07 * swell_r * swell_r * swell_r
		# Wind: a whistling band-pass (a "state-variable filter").
		var w_amt: float = clampf(c.y / 1.6, 0.0, 1.0)
		var g: float = lerpf(wf0, wf1, u)
		var a1: float = 1.0 / (1.0 + g * (g + damp))
		var v3: float = (wl + wr) * 0.5 - _w2
		var v1: float = a1 * _w1 + g * a1 * v3
		var v2: float = _w2 + g * v1
		_w1 = 2.0 * v1 - _w1
		_w2 = 2.0 * v2 - _w2
		var wind: float = v1 * damp * lerpf(def.wind_min, def.wind_max, w_amt) * 1.3
		# Hull rush: the band between 220 and 1500 Hz, swelling with speed.
		_rush_a += k_rush_hi * ((wl + wr) * 0.5 - _rush_a)
		_rush_b += k_rush_lo * (_rush_a - _rush_b)
		var rush: float = (_rush_a - _rush_b) * def.hull_rush_level * speed * speed * 1.1 * (0.85 + 0.15 * swell_l)
		out[i] = Vector2((l + wind + rush) * gain, (r + wind + rush) * gain)
	_t += dt


## How high the swell is, left and right, at time t: two slow waves
## multiplied, so no two swells are quite alike.
func _swells(t: float) -> Vector2:
	var p: float = maxf(def.sea_swell_period, 0.5)
	return Vector2(
			0.55 + 0.45 * (0.5 + 0.5 * sin(TAU * t / p)) * (0.6 + 0.4 * sin(TAU * t / (p * 1.618) + 1.0)),
			0.55 + 0.45 * (0.5 + 0.5 * sin(TAU * t / p + 1.3)) * (0.6 + 0.4 * sin(TAU * t / (p * 1.37) + 2.0)))


## The wind filter's tuning for this much wind at time t (it wanders a bit).
func _wind_g(wind: float, t: float, inv_rate: float) -> float:
	var hz: float = lerpf(def.wind_low_hz, def.wind_high_hz, clampf(wind / 1.6, 0.0, 1.0)) * (1.0 + 0.08 * sin(TAU * t * 0.13))
	return tan(PI * minf(hz * inv_rate, 0.45))
