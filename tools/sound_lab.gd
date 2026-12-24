extends SceneTree
## Sound lab: checks every finished sound effect the way the game plays it
## (after import): a WAV file you can play, a spectrogram picture of it, and
## how long, loud and bright each take is.
##
##   godot --headless --path . --script res://tools/sound_lab.gd -- --out=<folder> [--only=id,id]
##
## A spectrogram reads like sheet music for noise: time runs left to right,
## pitch goes up (low notes at the bottom, a log scale from 40 Hz to 16 kHz,
## faint lines every octave), and brighter = louder. A whistle is a thin line,
## a hiss is a wide smear, a glide is a slanted line. The strip at the bottom
## is the loudness over time.

const FFT_SIZE: int = 512
const HALF: int = FFT_SIZE >> 1
const HOP: int = 128
const IMAGE_HEIGHT: int = 220
const WAVE_STRIP: int = 36
const PIXELS_PER_SECOND: float = 260.0
const MIN_WIDTH: int = 90
const LOW_HZ: float = 40.0
const HIGH_HZ: float = 16000.0
const FLOOR_DB: float = -80.0


func _initialize() -> void:
	var out_dir: String = ""
	var only: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			only = arg.substr(7).split(",")
	if out_dir == "":
		push_error("sound_lab: give --out=<folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var bank := load("res://data/audio/sound_bank.tres") as SoundBankDef
	print("sound              secs   peak dB  rms dB  bright Hz")
	var n: int = 0
	for s: SoundDef in bank.sounds:
		if not only.is_empty() and not only.has(String(s.id)):
			continue
		for take: int in maxi(s.clips.size(), 1):
			var rate: int = bank.mix_rate
			var pcm: PackedFloat32Array
			if s.clips.is_empty():
				pcm = Synth.render(s, rate, bank.peak, n + 1)
			else:
				rate = int(AudioServer.get_mix_rate())
				pcm = played(s.clips[take])
			var title: String = "%s_%d" % [s.id, take + 1]
			Synth.to_stream(pcm, rate, false).save_to_wav("%s/%s.wav" % [out_dir, title])
			var gain: float = db_to_linear(s.volume_db)
			var peak: float = 0.0
			for v: float in pcm:
				peak = maxf(peak, absf(v))
			spectrogram(pcm, rate).save_png("%s/%s.png" % [out_dir, title])
			print("%-17s %5.2f  %7.1f  %6.1f  %8.0f" % [title, float(pcm.size()) / float(rate),
					linear_to_db(maxf(peak * gain, 0.00001)), linear_to_db(maxf(Synth.rms(pcm) * gain, 0.00001)),
					brightness(pcm, rate)])
			n += 1
	print("sound_lab: %d recordings written to %s" % [n, out_dir])
	quit()


## A recording as the game's player puts it out (left ear).
static func played(clip: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var player: AudioStreamPlayback = clip.instantiate_playback()
	player.start(0.0)
	var frames: PackedVector2Array = player.mix_audio(1.0, int(clip.get_length() * AudioServer.get_mix_rate()))
	out.resize(frames.size())
	for i: int in frames.size():
		out[i] = frames[i].x
	return out


## A spectrogram image of `pcm` (see the top of this file).
static func spectrogram(pcm: PackedFloat32Array, rate: int) -> Image:
	var frames: int = maxi(floori(float(pcm.size() - FFT_SIZE) / float(HOP)) + 1, 1)
	var seconds: float = float(pcm.size()) / float(rate)
	var width: int = maxi(int(seconds * PIXELS_PER_SECOND), MIN_WIDTH)
	var img := Image.create(width, IMAGE_HEIGHT + WAVE_STRIP, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.02, 0.05))
	var window := PackedFloat32Array()
	window.resize(FFT_SIZE)
	for i: int in FFT_SIZE:
		window[i] = 0.5 - 0.5 * cos(TAU * float(i) / float(FFT_SIZE - 1))
	var columns: Array[PackedFloat32Array] = []
	var re := PackedFloat32Array()
	var im := PackedFloat32Array()
	re.resize(FFT_SIZE)
	im.resize(FFT_SIZE)
	for f: int in frames:
		for i: int in FFT_SIZE:
			var at: int = f * HOP + i
			re[i] = (pcm[at] if at < pcm.size() else 0.0) * window[i]
			im[i] = 0.0
		fft(re, im)
		var mags := PackedFloat32Array()
		mags.resize(HALF)
		for k: int in HALF:
			mags[k] = sqrt(re[k] * re[k] + im[k] * im[k]) / float(FFT_SIZE) * 4.0
		columns.append(mags)
	var bin_hz: float = float(rate) / float(FFT_SIZE)
	for x: int in width:
		var col: PackedFloat32Array = columns[mini(int(float(x) / float(width) * float(frames)), frames - 1)]
		for y: int in IMAGE_HEIGHT:
			var u: float = 1.0 - float(y) / float(IMAGE_HEIGHT - 1)
			var hz: float = LOW_HZ * pow(HIGH_HZ / LOW_HZ, u)
			var k: int = clampi(int(hz / bin_hz), 0, col.size() - 1)
			var db: float = linear_to_db(maxf(col[k], 0.0000001))
			img.set_pixel(x, y, _heat(clampf((db - FLOOR_DB) / -FLOOR_DB, 0.0, 1.0)))
	# Octave guide lines (every doubling from 125 Hz: 125, 250, 500, 1k...).
	var hz_line: float = 125.0
	while hz_line < HIGH_HZ:
		var yl: int = int((1.0 - log(hz_line / LOW_HZ) / log(HIGH_HZ / LOW_HZ)) * float(IMAGE_HEIGHT - 1))
		for x: int in range(0, width, 3):
			img.set_pixel(x, yl, Color(0.35, 0.35, 0.45))
		hz_line *= 2.0
	# Loudness strip.
	var per_px: int = maxi(floori(float(pcm.size()) / float(width)), 1)
	for x: int in width:
		var top: float = 0.0
		for i: int in range(x * per_px, mini((x + 1) * per_px, pcm.size())):
			top = maxf(top, absf(pcm[i]))
		var h: int = int(top * float(WAVE_STRIP - 2))
		for y: int in h:
			img.set_pixel(x, IMAGE_HEIGHT + WAVE_STRIP - 1 - y, Color(0.4, 0.85, 0.5))
	return img


## The average pitch of the energy ("spectral centroid", Hz): low = dark /
## boomy, high = bright / hissy.
static func brightness(pcm: PackedFloat32Array, rate: int) -> float:
	var re := PackedFloat32Array()
	var im := PackedFloat32Array()
	re.resize(FFT_SIZE)
	im.resize(FFT_SIZE)
	var num: float = 0.0
	var den: float = 0.0
	var f: int = 0
	while f * FFT_SIZE < pcm.size():
		for i: int in FFT_SIZE:
			var at: int = f * FFT_SIZE + i
			re[i] = pcm[at] if at < pcm.size() else 0.0
			im[i] = 0.0
		fft(re, im)
		for k: int in range(1, HALF):
			var m: float = sqrt(re[k] * re[k] + im[k] * im[k])
			num += m * float(k)
			den += m
		f += 1
	return num / maxf(den, 0.000001) * float(rate) / float(FFT_SIZE)


## In-place radix-2 FFT (the size must be a power of two).
static func fft(re: PackedFloat32Array, im: PackedFloat32Array) -> void:
	var n: int = re.size()
	var j: int = 0
	for i: int in range(1, n):
		var bit: int = n >> 1
		while (j & bit) != 0:
			j ^= bit
			bit >>= 1
		j |= bit
		if i < j:
			var swap_r: float = re[i]
			re[i] = re[j]
			re[j] = swap_r
			var swap_i: float = im[i]
			im[i] = im[j]
			im[j] = swap_i
	var size: int = 2
	while size <= n:
		var half: int = size >> 1
		var step: float = -TAU / float(size)
		for start: int in range(0, n, size):
			for k: int in half:
				var wr: float = cos(step * float(k))
				var wi: float = sin(step * float(k))
				var a: int = start + k
				var b: int = a + half
				var xr: float = re[b] * wr - im[b] * wi
				var xi: float = re[b] * wi + im[b] * wr
				re[b] = re[a] - xr
				im[b] = im[a] - xi
				re[a] += xr
				im[a] += xi
		size <<= 1


## Dark blue -> purple -> orange -> pale yellow.
static func _heat(u: float) -> Color:
	var stops: Array[Color] = [Color(0.02, 0.02, 0.08), Color(0.25, 0.05, 0.45), Color(0.8, 0.2, 0.35),
			Color(1.0, 0.6, 0.15), Color(1.0, 0.97, 0.75)]
	var x: float = u * float(stops.size() - 1)
	var i: int = mini(int(x), stops.size() - 2)
	return stops[i].lerp(stops[i + 1], x - float(i))
