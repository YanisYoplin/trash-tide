class_name Synth
extends RefCounted
## The game's synthesizer (Phase 7): turns SoundDefs / SoundLayers into audio
## samples (numbers between -1 and 1, `rate` of them per second).
##
## Pure math: no nodes and no autoloads, so it runs on worker threads (the
## sound bank renders on all CPU cores while the boot splash shows) and the
## music engine reuses it for its instruments.
##
## How a layer is made, sample by sample:
##   1. a pitch (glide, jump, vibrato) drives an oscillator (sine, saw...),
##      or hiss comes from a noise generator, or a plucked string rings
##   2. a filter shapes the tone (muffled, thin, nasal)
##   3. optional distortion / lo-fi crunch
##   4. a volume envelope (fade in, hold, fade down, release) and tremolo

## Seconds of overlap used to make a looping sound loop without a click.
const LOOP_FADE: float = 0.25
## Filter settings are recomputed every this many samples during a sweep.
const FILTER_STEP: int = 16
## Highest usable filter cutoff, as a share of the sample rate.
const MAX_CUTOFF_SHARE: float = 0.45


## The whole sound: every layer mixed, the echo added, made loopable if it
## loops, then scaled so its loudest moment reaches `peak`.
static func render(def: SoundDef, rate: int, peak: float, seed_value: int = 1) -> PackedFloat32Array:
	# A looping sound plays its layers for the whole length, then its last
	# LOOP_FADE seconds are folded over its start (so the loop is that much
	# shorter than the layers). Loop layers should start and end at full
	# volume (attack 0, tiny release).
	var seconds: float = def.length()
	var fade: float = minf(LOOP_FADE, seconds * 0.25) if def.loop else 0.0
	var n: int = maxi(int(ceil(seconds * float(rate))), 1)
	var out := PackedFloat32Array()
	out.resize(n)
	for k: int in def.layers.size():
		render_layer_into(out, def.layers[k], rate, seed_value * 92821 + k * 7919 + 17)
	if def.echo > 0.0:
		add_echo(out, int(def.echo * float(rate)), def.echo_feedback)
	if fade > 0.0:
		out = _make_loop(out, int(fade * float(rate)))
	normalize(out, peak)
	return out


## Adds one layer into `out` (mixing, not replacing), starting at its `start`.
static func render_layer_into(out: PackedFloat32Array, layer: SoundLayer, rate: int, seed_value: int) -> void:
	var r: float = float(rate)
	var first: int = int(layer.start * r)
	var count: int = mini(int(layer.duration() * r), out.size() - first)
	if count <= 0:
		return
	var dur: float = maxf(layer.duration(), 0.0001)
	# --- pitch ---
	var f0: float = maxf(layer.frequency, 1.0)
	var f1: float = layer.frequency_end if layer.frequency_end > 0.0 else f0
	var glides: bool = absf(f1 - f0) > 0.001
	var glide_len: float = layer.repeat if layer.repeat > 0.0 else dur
	var ratio: float = f1 / f0
	var jump_mult: float = pow(2.0, layer.jump / 12.0)
	var jumps: bool = layer.jump != 0.0
	var vib: float = layer.vibrato / 12.0
	# --- loudness ---
	var a: float = layer.attack
	var h_end: float = a + layer.hold
	var d_end: float = h_end + layer.decay
	var s_end: float = d_end + layer.sustain
	var sl: float = layer.sustain_level
	var rel: float = maxf(layer.release, 0.0001)
	var rel_level: float = sl if (layer.decay > 0.0 or layer.sustain > 0.0) else 1.0
	var plucked: bool = layer.wave == SoundLayer.Wave.PLUCK
	var trem: float = layer.tremolo
	# --- filter (a "TPT state-variable" filter: stays stable while sweeping) ---
	var filtering: bool = layer.filter != SoundLayer.Filter.NONE
	var c0: float = clampf(layer.cutoff, 10.0, r * MAX_CUTOFF_SHARE)
	var c1: float = clampf(layer.cutoff_end, 10.0, r * MAX_CUTOFF_SHARE) if layer.cutoff_end > 0.0 else c0
	var sweeps: bool = absf(c1 - c0) > 0.5
	var damp: float = 2.0 - 1.9 * layer.resonance # 2 = smooth (Q 0.5), 0.1 = rings (Q 10)
	var ic1: float = 0.0
	var ic2: float = 0.0
	var fa1: float = 0.0
	var fa2: float = 0.0
	var fa3: float = 0.0
	# --- color ---
	var drive_gain: float = 1.0 + layer.drive * 2.0
	var drive_norm: float = 1.0 / tanh(drive_gain)
	var crush_step: float = layer.crush / r
	var crush_acc: float = 1.0
	var crushed: float = 0.0
	var noise_mix: float = layer.noise_mix
	# --- oscillators / noise ---
	var state: int = (seed_value * 2654435761) & 0xFFFFFFFF
	var brown: float = 0.0
	var phase: float = 0.0
	# --- the plucked string (Karplus-Strong: a burst of noise circling a
	# tiny delay line, softened a little each lap, rings at the delay's pitch) ---
	var line := PackedFloat32Array()
	var period: float = 0.0
	var loss: float = 1.0
	var soft: float = 0.5
	if plucked:
		period = maxf(r / f0 - 0.5, 2.0)
		line.resize(int(period) + 4)
		var lp: float = 0.0
		var bright: float = lerpf(0.12, 1.0, layer.brightness)
		for j: int in line.size():
			state = (state * 1664525 + 1013904223) & 0xFFFFFFFF
			lp += bright * ((float(state) / 2147483648.0 - 1.0) - lp)
			line[j] = lp
		# Each lap around the line loses a little, so it fades to -60 dB
		# (silence) after `decay` seconds.
		loss = pow(0.001, 1.0 / (f0 * maxf(layer.decay, 0.05)))
		soft = lerpf(0.5, 0.06, layer.brightness)
	var line_size: int = line.size()
	var write_at: int = 0
	for i: int in count:
		var t: float = float(i) / r
		# ---- the raw sound ----
		var s: float = 0.0
		var white: float = 0.0
		if layer.wave == SoundLayer.Wave.NOISE or layer.wave == SoundLayer.Wave.RUMBLE or noise_mix > 0.0:
			state = (state * 1664525 + 1013904223) & 0xFFFFFFFF
			white = float(state) / 2147483648.0 - 1.0
		if plucked:
			var back: float = float(write_at) - period
			if back < 0.0:
				back += float(line_size)
			var b0: int = int(back)
			var fr: float = back - float(b0)
			var b1: int = (b0 + 1) % line_size
			var b2: int = (b0 + line_size - 1) % line_size
			var y0: float = lerpf(line[b0], line[b1], fr)
			var y1: float = lerpf(line[b2], line[b0], fr)
			s = loss * ((1.0 - soft) * y0 + soft * y1)
			if i < int(period):
				s = line[write_at] # the first lap is the pluck itself
			line[write_at] = s
			write_at = (write_at + 1) % line_size
		elif layer.wave == SoundLayer.Wave.NOISE:
			s = white
		elif layer.wave == SoundLayer.Wave.RUMBLE:
			brown = brown * 0.98 + white * 0.2
			s = brown * 1.6
		else:
			var tp: float = fmod(t, layer.repeat) if layer.repeat > 0.0 else t
			var f: float = f0
			if glides:
				f = f0 * pow(ratio, pow(minf(tp / glide_len, 1.0), layer.glide_curve))
			if jumps and tp >= layer.jump_time:
				f *= jump_mult
			if vib != 0.0:
				f *= pow(2.0, vib * sin(TAU * layer.vibrato_rate * t))
			var dt: float = f / r
			phase += dt
			if phase >= 1.0:
				phase -= floorf(phase)
			match layer.wave:
				SoundLayer.Wave.SINE:
					s = sin(TAU * phase)
				SoundLayer.Wave.TRIANGLE:
					s = 4.0 * absf(phase - 0.5) - 1.0
				SoundLayer.Wave.SAW:
					s = 2.0 * phase - 1.0 - _blep(phase, dt)
				SoundLayer.Wave.SQUARE:
					s = (1.0 if phase < layer.duty else -1.0) + _blep(phase, dt) \
							- _blep(fposmod(phase - layer.duty, 1.0), dt)
		if noise_mix > 0.0:
			s = lerpf(s, white, noise_mix)
		# ---- tone ----
		if filtering:
			if i % FILTER_STEP == 0:
				var fc: float = c0 * pow(c1 / c0, t / dur) if sweeps else c0
				var g: float = tan(PI * fc / r)
				fa1 = 1.0 / (1.0 + g * (g + damp))
				fa2 = g * fa1
				fa3 = g * fa2
			var v3: float = s - ic2
			var v1: float = fa1 * ic1 + fa2 * v3
			var v2: float = ic2 + fa2 * ic1 + fa3 * v3
			ic1 = 2.0 * v1 - ic1
			ic2 = 2.0 * v2 - ic2
			match layer.filter:
				SoundLayer.Filter.LOW_PASS:
					s = v2
				SoundLayer.Filter.BAND_PASS:
					s = v1 * damp
				SoundLayer.Filter.HIGH_PASS:
					s = s - damp * v1 - v2
		if layer.drive > 0.0:
			s = tanh(s * drive_gain) * drive_norm
		if crush_step > 0.0:
			crush_acc += crush_step
			if crush_acc >= 1.0:
				crush_acc -= 1.0
				crushed = s
			s = crushed
		# ---- loudness ----
		var env: float
		if t < a:
			env = t / a
		elif plucked and t < s_end:
			env = 1.0 # the string fades by itself
		elif t < h_end:
			env = 1.0
		elif t < d_end:
			env = sl + (1.0 - sl) * exp(-4.6 * (t - h_end) / layer.decay)
		elif t < s_end:
			env = sl
		else:
			var u: float = minf((t - s_end) / rel, 1.0)
			env = (1.0 if plucked else rel_level) * (1.0 - u) * (1.0 - u)
		if trem > 0.0:
			env *= 1.0 - trem * (0.5 + 0.5 * sin(TAU * layer.tremolo_rate * t))
		out[first + i] += s * env * layer.volume


## A feedback echo, in place: every sample gets `feedback` times the sample
## `delay` samples earlier (which already has its own echo in it).
static func add_echo(out: PackedFloat32Array, delay: int, feedback: float) -> void:
	if delay <= 0:
		return
	for i: int in range(delay, out.size()):
		out[i] += out[i - delay] * feedback


## Scales `out` so its loudest sample is `peak` (silence stays silence).
static func normalize(out: PackedFloat32Array, peak: float) -> void:
	var top: float = 0.0
	for v: float in out:
		top = maxf(top, absf(v))
	if top < 0.000001:
		return
	var k: float = peak / top
	for i: int in out.size():
		out[i] *= k


## Loudness as RMS ("root mean square", the average energy), 0..1.
static func rms(samples: PackedFloat32Array) -> float:
	if samples.is_empty():
		return 0.0
	var sum: float = 0.0
	for v: float in samples:
		sum += v * v
	return sqrt(sum / float(samples.size()))


## Packs samples into a playable 16-bit AudioStreamWAV (mono).
static func to_stream(samples: PackedFloat32Array, rate: int, looping: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	if looping:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


## The "PolyBLEP" fix for saw and square waves: rounds off each sharp jump a
## little, so high notes don't grow harsh fake tones ("aliasing").
static func _blep(t: float, dt: float) -> float:
	if t < dt:
		var x: float = t / dt
		return x + x - x * x - 1.0
	if t > 1.0 - dt:
		var y: float = (t - 1.0) / dt
		return y * y + y + y + 1.0
	return 0.0


## Folds the last `fade` samples over the first ones (an even crossfade), so
## the end flows straight back into the start.
static func _make_loop(samples: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var n: int = samples.size() - fade
	if n <= fade:
		return samples
	for i: int in fade:
		var u: float = float(i) / float(fade)
		# Equal-power crossfade: the loudness doesn't dip in the middle.
		samples[i] = samples[i] * sin(u * PI * 0.5) + samples[n + i] * cos(u * PI * 0.5)
	samples.resize(n)
	return samples
