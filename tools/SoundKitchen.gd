class_name SoundKitchen
extends RefCounted
## Cooks finished sound effects out of real recordings (the audio overhaul).
##
## A recipe (tools/sound_designs.gd) is a stack of layers. Each layer is either
##   * a RECORDING: a short cut out of a real recording ("rec"), or
##   * a SYNTH layer: the old synthesizer (a SoundLayer, it has a "wave").
## The kitchen cuts, tunes, filters and stacks them, puts them in a small
## room, evens out the loudness and tames the peaks. tools/cook_sounds.gd
## then writes the result to res://audio/sfx/<id>_1.wav, _2.wav... (several
## "takes", so the same thing never sounds exactly the same twice).
##
## What a recording layer can say (only "rec" is needed):
##   rec     Array of "name@seconds": which recording, and about where in it
##           the hit is (it snaps to the exact start). Take 1 uses the first,
##           take 2 the second, and so on, around and around.
##   len     seconds to cut out            at      when it starts (seconds)
##   db      loudness next to the others   db_rand random +- decibels
##   semi    pitch shift in semitones      wobble  random +- semitones per take
##   tune    slide the pitch so the note rings at exactly this many Hz
##   tune_lo / tune_hi  where to look for the recording's own note (Hz)
##   own     ...or just say it: the note (Hz) of each recording in "rec"
##   bend    [[semitones, seconds], ...] one per recording: start this far off
##           and slide to the right note (a cheek opening goes "wOP")
##   notes   [[seconds, Hz, db], ...]: play the cut once per note (with tune)
##   in/out  fade in / fade out (seconds)  decay   dies away: -60 dB after this
##   hp/lp   cut everything below / above this many Hz
##   eq      [[Hz, db, width], ...] boost or cut around a frequency
##   drive   warm distortion (0..3)        rev     true = play it backwards
##   scatter how many copies to sprinkle between "from" and "to" seconds,
##           each "fall" db quieter toward the end; "bunch" > 1 packs them
##           toward the start
##   trem    [times per second, depth 0..1]: pulse the loudness
##   tile    (loops) seconds to repeat, for recordings shorter than the loop
##   snap    false = cut exactly at the time given (steady sounds)
##   spread  (stereo sounds) how many seconds apart the two ears listen
##
## A recipe can also say "stereo": true with "pan" [[from, to], ...] (-1 left,
## 1 right), "half_rate": true (soft sounds: half the file size), and for a
## climbing "ladder", "variants": how many different versions of every note.
## The third kind of layer is a bass that goes wub-wub: see _add_wub.

const RATE: int = 44100
## Every finished sound is this loud to the ear (its loudest tenth of a
## second), so SoundDef.volume_db alone decides the mix.
const TARGET_DB: float = -17.0
## Loops are judged by their average instead.
const PEAK: float = 0.93
## The limiter may squash peaks by at most this much; a sound that would need
## more just ends up a bit quieter (tiny ticks).
const MAX_SQUASH_DB: float = 7.0
const LOOP_FADE: float = 0.4
## A finished sound is judged mostly above this pitch (Hz): deep bass shakes
## the room but hardly sounds loud, and small speakers drop it entirely.
const JUDGE_FROM: float = 150.0

## Recording name -> file, and the loaded recordings.
var _files: Dictionary[String, String] = {}
var _tapes: Dictionary[String, AudioStreamWAV] = {}
var _lock := Mutex.new()
## Things worth telling the cook ("no such recording...").
var notes: PackedStringArray = []


## Everything about one finished take.
class Dish:
	var pcm := PackedFloat32Array()
	## True = pcm holds left, right, left, right...
	var stereo: bool = false
	var rate: int = RATE
	var squash_db: float = 0.0
	var loud_db: float = 0.0


## Finds every .wav in `folder` (and below) and remembers it by file name.
func stock(folder: String) -> void:
	for f: String in DirAccess.get_files_at(folder):
		if f.get_extension().to_lower() == "wav" and not f.begins_with("."):
			_files[f.get_basename()] = folder + "/" + f
	for d: String in DirAccess.get_directories_at(folder):
		stock(folder + "/" + d)


func has_recording(rec: String) -> bool:
	return _files.has(rec.get_slice("@", 0))


func file_of(rec: String) -> String:
	return _files.get(rec.get_slice("@", 0), "")


## Loads the recordings before the worker threads start cooking.
func load_tape(rec: String) -> void:
	var rec_name: String = rec.get_slice("@", 0)
	if _tapes.has(rec_name) or not _files.has(rec_name):
		return
	var tape: AudioStreamWAV = AudioStreamWAV.load_from_file(_files[rec_name])
	_lock.lock()
	_tapes[rec_name] = tape
	_lock.unlock()


# ----------------------------------------------------------------------------
# One finished sound
# ----------------------------------------------------------------------------

## Cooks take number `take` (0, 1, 2...) of `spec`.
func cook(spec: Dictionary, take: int) -> Dish:
	var looping: bool = spec.get("loop", false)
	var dish := Dish.new()
	if spec.get("stereo", false):
		_cook_stereo(spec, take, dish)
		return dish
	var out: PackedFloat32Array = _mix_layers(spec, take, 0.0)
	_master(out, looping, dish)
	if not looping:
		_trim(out)
	dish.pcm = out
	return dish


## Two versions of the same moment, one per ear: each ear hears a slightly
## different bit of the recording ("spread" seconds apart), which is what makes
## real water sound wide. "pan" [[from, to], ...] moves each take across, so a
## wave can roll from one side to the other (-1 = left, 1 = right).
func _cook_stereo(spec: Dictionary, take: int, dish: Dish) -> void:
	var looping: bool = spec.get("loop", false)
	var l: PackedFloat32Array = _mix_layers(spec, take, -1.0)
	var r: PackedFloat32Array = _mix_layers(spec, take, 1.0)
	var n: int = mini(l.size(), r.size())
	var pans: Array = spec.get("pan", [[0.0, 0.0]])
	var pan: Array = pans[take % pans.size()]
	var both := PackedFloat32Array()
	both.resize(n * 2)
	for i: int in n:
		var p: float = (lerpf(float(pan[0]), float(pan[1]), float(i) / float(n)) + 1.0) * PI * 0.25
		both[i] = l[i] * cos(p) * 1.414
		both[n + i] = r[i] * sin(p) * 1.414
	_master(both, looping, dish) # one after the other: both ears get the same gain
	var skip: int = 2 if spec.get("half_rate", false) else 1 # soft sounds need no treble: half the size
	@warning_ignore("integer_division")
	var frames: int = n / skip
	dish.pcm.resize(frames * 2)
	for i: int in frames:
		dish.pcm[i * 2] = both[i * skip]
		dish.pcm[i * 2 + 1] = both[n + i * skip]
	dish.stereo = true
	@warning_ignore("integer_division")
	dish.rate = RATE / skip


## All the layers of one take, mixed together (before the final loudness).
## `side` is -1 / 1 for the left / right ear of a stereo sound, else 0.
func _mix_layers(spec: Dictionary, take: int, side: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(spec["id"]) + str(take))
	var looping: bool = spec.get("loop", false)
	var seconds: float = float(spec.get("len", 0.0))
	var layers: Array = spec["layers"]
	if spec.has("ladder"):
		layers = _on_step(layers, spec["ladder"][take % (spec["ladder"] as Array).size()])
	if seconds <= 0.0:
		for l: Dictionary in layers:
			seconds = maxf(seconds, _layer_end(l))
	var room: float = spec.get("room", 0.0)
	var room_size: float = spec.get("room_size", 0.35)
	var tail: float = float(spec.get("tail", 0.0)) + (room_size * 1.6 if room > 0.0 and not looping else 0.0)
	if looping:
		seconds += LOOP_FADE
	var out := PackedFloat32Array()
	out.resize(int((seconds + tail) * RATE) + 1)
	for k: int in layers.size():
		var l: Dictionary = layers[k]
		if side != 0.0:
			l = l.duplicate()
			l["side"] = side
		if l.has("wub"):
			_add_wub(out, l, take, seconds if looping else 0.0)
		elif l.has("rec"):
			_add_recording(out, l, take, rng, seconds if looping else 0.0)
		else:
			_add_synth(out, l, hash(String(spec["id"])) % 9973 + take * 131 + k * 17, seconds if looping else 0.0)
	if spec.has("echo") and float(spec["echo"]) > 0.0:
		Synth.add_echo(out, int(float(spec["echo"]) * RATE), spec.get("echo_feedback", 0.35))
	if room > 0.0:
		_add_room(out, room, room_size)
	if spec.has("hp"):
		filter_hp(out, spec["hp"])
	if spec.has("lp"):
		filter_lp(out, spec["lp"])
	if spec.has("glue"):
		_normalize(out, 0.9)
		_drive(out, spec["glue"])
	if looping:
		out = _fold_loop(out, int(LOOP_FADE * RATE))
	return out


## A "ladder" sound has one take per note, climbing. "step" in a layer means
## "play my note": 1 = the note itself, 2 = an octave higher, 0.5 = lower.
## "fold" [low, high] moves it by octaves until it fits between those (Hz).
static func _on_step(layers: Array, note_hz: float) -> Array:
	var out: Array = []
	for l: Dictionary in layers:
		var c: Dictionary = l.duplicate()
		if c.has("step"):
			var hz: float = note_hz * float(c["step"])
			if c.has("fold"):
				while hz < float(c["fold"][0]):
					hz *= 2.0
				while hz > float(c["fold"][1]):
					hz *= 0.5
			if c.has("rec"):
				c["tune"] = hz
			else:
				c["frequency"] = hz
				if c.has("step_end"):
					c["frequency_end"] = note_hz * float(c["step_end"])
		out.append(c)
	return out


static func _layer_end(l: Dictionary) -> float:
	if l.has("wub"):
		var longest: float = 0.0
		for w: Array in l["wub"]:
			longest = maxf(longest, float(w[2]))
		return float(l.get("at", 0.0)) + longest
	if l.has("rec"):
		var last: float = l.get("at", 0.0)
		if l.has("notes"):
			for n: Array in l["notes"]:
				last = maxf(last, float(l.get("at", 0.0)) + float(n[0]))
		elif l.has("scatter"):
			last += float(l.get("to", 0.3))
		return last + float(l.get("len", 0.3))
	return _synth_layer(l, 0.0).end_time()


static func _synth_layer(l: Dictionary, loop_seconds: float) -> SoundLayer:
	var layer := SoundLayer.new()
	if loop_seconds > 0.0:
		layer.attack = 0.0
		layer.hold = loop_seconds
		layer.decay = 0.0
		layer.release = 0.0001
	for key: String in l:
		if key not in ["db", "step", "step_end", "fold", "side"]:
			layer.set(key, l[key])
	return layer


func _add_synth(out: PackedFloat32Array, l: Dictionary, seed_value: int, loop_seconds: float) -> void:
	var layer: SoundLayer = _synth_layer(l, loop_seconds)
	if not l.has("db"):
		Synth.render_layer_into(out, layer, RATE, seed_value)
		return
	# With a "db" it's balanced by ear loudness, like the recordings.
	var one := PackedFloat32Array()
	one.resize(mini(int(layer.end_time() * RATE) + 1, out.size()))
	Synth.render_layer_into(one, layer, RATE, seed_value)
	_mix_in(out, one, 0, _gain_for(one, loop_seconds > 0.0) * db_to_linear(float(l["db"])))


func _add_recording(out: PackedFloat32Array, l: Dictionary, take: int, rng: RandomNumberGenerator, loop_seconds: float) -> void:
	var recs: Array = l["rec"]
	var at: float = l.get("at", 0.0)
	var db: float = l.get("db", 0.0)
	var db_rand: float = l.get("db_rand", 0.0)
	if l.has("notes"):
		var played: Array = l["notes"]
		for i: int in played.size():
			var note: Array = played[i]
			var one: PackedFloat32Array = _cut(l, recs[(take + i) % recs.size()], rng, float(note[1]), 0.0)
			_mix_in(out, one, int((at + float(note[0])) * RATE), _gain_for(one, false) * db_to_linear(db + float(note[2])))
		return
	var copies: int = l.get("scatter", 1)
	var from: float = l.get("from", 0.0)
	var to: float = l.get("to", 0.3)
	var fall: float = l.get("fall", 0.0)
	var bunch: float = l.get("bunch", 1.0)
	# Sprinkled bits are little one-shots, even inside a loop.
	var steady: float = loop_seconds if copies == 1 else 0.0
	for i: int in copies:
		var pick: int = take if copies == 1 else rng.randi_range(0, recs.size() - 1)
		var one: PackedFloat32Array = _cut(l, recs[pick % recs.size()], rng, float(l.get("tune", 0.0)), steady)
		var when: float = at
		var quieter: float = rng.randf_range(-db_rand, db_rand)
		if copies > 1:
			# Spread out evenly, then nudged, so it's lively but never lumpy.
			var u: float = pow(clampf((float(i) + rng.randf()) / float(copies), 0.0, 1.0), bunch)
			when += lerpf(from, to, u)
			quieter -= fall * u
		_mix_in(out, one, int(when * RATE), _gain_for(one, steady > 0.0) * db_to_linear(db + quieter))


## "Wub-wub": a fat bass (five saws a hair out of tune, plus a deep pure tone)
## behind a filter that opens and shuts like a mouth saying "wow".
## "wub": [[Hz, wubs, seconds, how far it opens (Hz)], ...], one per take.
## "sub" = how much of the deep tone, "grit" = how hard it's squashed (more =
## brighter), "squelch" = how much the filter sings (more = more of a tune!).
func _add_wub(out: PackedFloat32Array, l: Dictionary, take: int, loop_seconds: float) -> void:
	var all: Array = l["wub"]
	var w: Array = all[take % all.size()]
	var hz: float = w[0]
	var wubs: float = w[1]
	var secs: float = float(w[2])
	var open_hz: float = w[3]
	var rate: float = wubs / secs # wubs a second
	if loop_seconds > 0.0:
		secs = loop_seconds
	var n: int = int(secs * RATE)
	var one := PackedFloat32Array()
	one.resize(n)
	var phase := PackedFloat64Array([0.0, 0.21, 0.47, 0.68, 0.9])
	var tune := PackedFloat64Array([1.0, 1.006, 0.9935, 1.0125, 0.988])
	var sub: float = 0.0
	# Two filters in a row (each a "state-variable filter").
	var a1: float = 0.0
	var a2: float = 0.0
	var b1: float = 0.0
	var b2: float = 0.0
	var shut_hz: float = l.get("shut", 130.0)
	var damp: float = 1.0 / float(l.get("squelch", 1.0))
	var deep: float = l.get("sub", 0.9)
	var grit: float = l.get("grit", 1.6)
	for i: int in n:
		var t: float = float(i) / RATE
		var u: float = fposmod(t * rate, 1.0)
		# Opens fast, shuts slower: "wUb".
		var open: float = pow(sin(PI * pow(u, 0.72)), 1.5)
		var s: float = 0.0
		for v: int in 5:
			var dt: float = hz * tune[v] / RATE
			phase[v] = fposmod(phase[v] + dt, 1.0)
			s += 2.0 * phase[v] - 1.0
		s *= 0.2
		var g: float = tan(PI * minf(shut_hz * pow(open_hz / shut_hz, open), 16000.0) / RATE)
		var k: float = 1.0 / (1.0 + g * (g + damp))
		var x3: float = s - a2
		var x1: float = k * a1 + g * k * x3
		var x2: float = a2 + g * x1
		a1 = 2.0 * x1 - a1
		a2 = 2.0 * x2 - a2
		x3 = x2 - b2
		var y1: float = k * b1 + g * k * x3
		var y2: float = b2 + g * y1
		b1 = 2.0 * y1 - b1
		b2 = 2.0 * y2 - b2
		# Squash it warmly, and lay the deep tone under it.
		sub = fposmod(sub + hz / RATE, 1.0)
		one[i] = tanh(y2 * grit) * (0.3 + 0.7 * open) + sin(TAU * sub) * deep * (0.25 + 0.75 * open)
	if loop_seconds <= 0.0:
		_fades(one, 0.004, 0.05, 0.0)
	_mix_in(out, one, int(float(l.get("at", 0.0)) * RATE), _gain_for(one, loop_seconds > 0.0) * db_to_linear(float(l.get("db", 0.0))))


## Real glockenspiel notes (recorded by cabled_mess): MIDI note -> recordings.
const GLOCK: Dictionary[int, Array] = {
	86: ["348870", "348872", "348873", "348874", "348875"], 88: ["348871", "348876", "348877", "348879"],
	89: ["348878", "348880"], 90: ["348886", "348887", "348888"], 91: ["348882", "348883", "348884", "348885"],
	93: ["348889", "348890", "348891", "348892", "348893"], 95: ["348904", "348905", "348906", "348907"],
	96: ["348908", "348909", "348910", "348911"], 98: ["348914", "348915", "348916", "348917"],
	100: ["348918", "348919", "348920"], 101: ["348921", "348922", "348923", "348924"],
}


## The glockenspiel recording closest to `hz` (so it's barely shifted).
static func _glock_for(hz: float, rng: RandomNumberGenerator) -> String:
	var want: float = 69.0 + 12.0 * log(maxf(hz, 1.0) / 440.0) / log(2.0)
	var best: int = 86
	for midi: int in GLOCK:
		if absf(float(midi) - want) < absf(float(best) - want):
			best = midi
	var takes: Array = GLOCK[best]
	return takes[rng.randi() % takes.size()]


## Cuts one piece out of a recording and shapes it.
func _cut(l: Dictionary, rec: String, rng: RandomNumberGenerator, tune: float, loop_seconds: float) -> PackedFloat32Array:
	if rec == "glock":
		rec = _glock_for(tune, rng)
	var tape: AudioStreamWAV = _tapes.get(rec.get_slice("@", 0))
	if tape == null:
		_note("missing recording %s" % rec)
		return PackedFloat32Array([0.0])
	var start: float = float(rec.get_slice("@", 1)) if rec.contains("@") else 0.0
	var recs: Array = l["rec"]
	var wobble: float = l.get("wobble", 0.0)
	var semi: float = float(l.get("semi", 0.0)) + rng.randf_range(-wobble, wobble)
	if l.get("snap", loop_seconds <= 0.0):
		start = _find_onset(tape, start)
	if l.has("side"):
		start += float(l["side"]) * float(l.get("spread", 0.12))
		semi += float(l["side"]) * 0.2
	if tune > 0.0 and l.has("own"):
		# The cook already knows the note this recording sings.
		semi = 12.0 * log(tune / float(l["own"][maxi(recs.find(rec), 0)])) / log(2.0)
	elif tune > 0.0:
		var own: float = find_note(_read(tape, start + 0.012, 0.25, 1.0), l.get("tune_lo", 200.0), l.get("tune_hi", 6000.0))
		if own > 0.0:
			semi = 12.0 * log(tune / own) / log(2.0)
	var seconds: float = l.get("len", 0.3)
	if loop_seconds > 0.0:
		seconds = float(l.get("tile", loop_seconds))
	var overlap: float = 0.08 if l.has("tile") else 0.0
	var bend: Array = l["bend"][maxi(recs.find(rec), 0)] if l.has("bend") else [0.0, 0.0]
	var x: PackedFloat32Array = _read(tape, start, seconds + overlap, pow(2.0, semi / 12.0), bend[0], bend[1])
	if l.get("rev", false):
		x.reverse()
	if l.has("hp"):
		filter_hp(x, l["hp"])
	if l.has("lp"):
		filter_lp(x, l["lp"])
	for band: Array in l.get("eq", []):
		filter_bell(x, band[0], band[1], band[2])
	if l.has("drive"):
		_normalize(x, 0.9)
		_drive(x, l["drive"])
	if l.has("tile"):
		x = _tile(x, int(overlap * RATE), int(loop_seconds * RATE))
	if l.has("trem"):
		var rate: float = l["trem"][0]
		var depth: float = l["trem"][1]
		for i: int in x.size():
			x[i] *= 1.0 - depth * (0.5 + 0.5 * cos(TAU * rate * float(i) / RATE))
	if loop_seconds <= 0.0:
		_fades(x, l.get("in", 0.0), l.get("out", minf(seconds * 0.5, 0.12)), l.get("decay", 0.0))
	return x


# ----------------------------------------------------------------------------
# Reading recordings
# ----------------------------------------------------------------------------

## `seconds` of sound starting at `start` in the recording, sped up by
## `speed` (2 = an octave up), at our sample rate, mono. `bend_semi` starts it
## that many semitones off, sliding to the right pitch in `bend_time` seconds.
static func _read(tape: AudioStreamWAV, start: float, seconds: float, speed: float,
		bend_semi: float = 0.0, bend_time: float = 0.0) -> PackedFloat32Array:
	var data: PackedByteArray = tape.data
	var ch: int = 2 if tape.stereo else 1
	var frames: int = data.size() >> (2 if tape.stereo else 1)
	var step: float = speed * float(tape.mix_rate) / float(RATE)
	var first: float = maxf(start, 0.0) * float(tape.mix_rate)
	var want: int = mini(int(seconds * RATE), int((float(frames) - first - 3.0) / step))
	var out := PackedFloat32Array()
	if want <= 0:
		out.append(0.0)
		return out
	out.resize(want)
	# The samples we need, as numbers.
	var lo: int = maxi(int(first) - 1, 0)
	var hi: int = mini(int(first + float(want) * step) + 3, frames)
	var raw := PackedFloat32Array()
	raw.resize(hi - lo)
	for i: int in raw.size():
		var v: float = float(data.decode_s16((lo + i) * ch * 2))
		if ch == 2:
			v = (v + float(data.decode_s16((lo + i) * 4 + 2))) * 0.5
		raw[i] = v / 32768.0
	var last: int = raw.size() - 1
	var bend_n: int = int(bend_time * RATE)
	var at: float = first - float(lo)
	for i: int in want:
		# A smooth curve through the four nearest samples ("cubic").
		var p: float = first + float(i) * step - float(lo)
		if bend_n > 0:
			p = minf(at, float(last))
			at += step * pow(2.0, bend_semi * maxf(1.0 - float(i) / float(bend_n), 0.0) / 12.0)
		var k: int = int(p)
		var f: float = p - float(k)
		var a: float = raw[maxi(k - 1, 0)]
		var b: float = raw[mini(k, last)]
		var c: float = raw[mini(k + 1, last)]
		var d: float = raw[mini(k + 2, last)]
		out[i] = b + 0.5 * f * (c - a + f * (2.0 * a - 5.0 * b + 4.0 * c - d + f * (3.0 * (b - c) + d - a)))
	return out


## The exact moment a hit near `about` starts (seconds).
static func _find_onset(tape: AudioStreamWAV, about: float) -> float:
	var from: float = maxf(about - 0.03, 0.0)
	var x: PackedFloat32Array = _read(tape, from, 0.13, 1.0)
	var top: float = 0.0
	for v: float in x:
		top = maxf(top, absf(v))
	# The first properly loud moment, then back to where it started to rise
	# (5 ms at most, so background noise can't drag it early).
	for i: int in x.size():
		if absf(x[i]) > top * 0.35:
			var k: int = i
			var quiet: int = 0
			while k > maxi(i - 220, 0) and quiet < 22:
				k -= 1
				quiet = quiet + 1 if absf(x[k]) < top * 0.1 else 0
			return maxf(from + float(k) / RATE - 0.0005, 0.0)
	return about


## The strongest note in `x` between lo and hi (Hz), 0 if there's none.
static func find_note(x: PackedFloat32Array, lo: float, hi: float) -> float:
	var n: int = 16384
	var re := PackedFloat32Array()
	var im := PackedFloat32Array()
	re.resize(n)
	im.resize(n)
	var m: int = mini(x.size(), n)
	for i: int in m:
		re[i] = x[i] * (0.5 - 0.5 * cos(TAU * float(i) / float(maxi(m - 1, 1))))
	_fft(re, im)
	var hz: float = float(RATE) / float(n)
	var best: int = 0
	var best_mag: float = 0.0
	for k: int in range(maxi(int(lo / hz), 1), mini(int(hi / hz), (n >> 1) - 1)):
		var mag: float = re[k] * re[k] + im[k] * im[k]
		if mag > best_mag:
			best_mag = mag
			best = k
	if best == 0:
		return 0.0
	# Between two steps of the FFT: fit a little hill through three points.
	var l0: float = log(maxf(_power(re, im, best - 1), 1e-20))
	var l1: float = log(maxf(_power(re, im, best), 1e-20))
	var l2: float = log(maxf(_power(re, im, best + 1), 1e-20))
	var under: float = l0 - 2.0 * l1 + l2
	var shift: float = 0.5 * (l0 - l2) / under if absf(under) > 1e-9 else 0.0
	return (float(best) + clampf(shift, -0.5, 0.5)) * hz


static func _power(re: PackedFloat32Array, im: PackedFloat32Array, k: int) -> float:
	return re[k] * re[k] + im[k] * im[k]


## In-place FFT (sizes must be a power of two).
static func _fft(re: PackedFloat32Array, im: PackedFloat32Array) -> void:
	var n: int = re.size()
	var j: int = 0
	for i: int in range(1, n):
		var bit: int = n >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j ^= bit
		if i < j:
			var shake: float = re[i]
			re[i] = re[j]
			re[j] = shake
			var ti: float = im[i]
			im[i] = im[j]
			im[j] = ti
	var size: int = 2
	while size <= n:
		var half: int = size >> 1
		var ang: float = -TAU / float(size)
		for k: int in half:
			var wr: float = cos(ang * float(k))
			var wi: float = sin(ang * float(k))
			for i: int in range(k, n, size):
				var o: int = i + half
				var xr: float = re[o] * wr - im[o] * wi
				var xi: float = re[o] * wi + im[o] * wr
				re[o] = re[i] - xr
				im[o] = im[i] - xi
				re[i] += xr
				im[i] += xi
		size <<= 1


# ----------------------------------------------------------------------------
# Shaping
# ----------------------------------------------------------------------------

static func _mix_in(out: PackedFloat32Array, one: PackedFloat32Array, first: int, gain: float) -> void:
	var n: int = mini(one.size(), out.size() - first)
	for i: int in n:
		out[first + i] += one[i] * gain


static func _fades(x: PackedFloat32Array, fade_in: float, fade_out: float, decay: float) -> void:
	var n: int = x.size()
	var a: int = mini(maxi(int(fade_in * RATE), 16), n)
	for i: int in a:
		x[i] *= float(i) / float(a)
	var b: int = mini(maxi(int(fade_out * RATE), 64), n)
	for i: int in b:
		var u: float = float(i) / float(b)
		x[n - 1 - i] *= u * u * (3.0 - 2.0 * u)
	if decay > 0.0:
		var k: float = pow(0.001, 1.0 / (decay * RATE))
		var g: float = 1.0
		for i: int in n:
			x[i] *= g
			g *= k


## Repeats a short piece until it's `want` samples long, blending each repeat
## into the next.
static func _tile(x: PackedFloat32Array, overlap: int, want: int) -> PackedFloat32Array:
	var piece: PackedFloat32Array = _fold_loop(x, mini(overlap, x.size() >> 2))
	var out := PackedFloat32Array()
	while out.size() < want:
		out.append_array(piece)
	out.resize(want)
	return out


## Folds the last `fade` samples over the first ones, so the end flows
## straight back into the start.
static func _fold_loop(x: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var n: int = x.size() - fade
	if n <= fade:
		return x
	for i: int in fade:
		var u: float = float(i) / float(fade)
		x[i] = x[i] * sin(u * PI * 0.5) + x[n + i] * cos(u * PI * 0.5)
	x.resize(n)
	return x


static func _drive(x: PackedFloat32Array, amount: float) -> void:
	var g: float = 1.0 + amount * 2.0
	var norm: float = 1.0 / tanh(g)
	for i: int in x.size():
		x[i] = tanh(x[i] * g) * norm


static func _normalize(x: PackedFloat32Array, peak: float) -> void:
	Synth.normalize(x, peak)


## The three filters are "biquads" (the standard audio-EQ recipes).
static func filter_hp(x: PackedFloat32Array, hz: float) -> void:
	var w: float = TAU * clampf(hz, 5.0, RATE * 0.45) / RATE
	var c: float = cos(w)
	var al: float = sin(w) * 0.7071
	_biquad(x, (1.0 + c) * 0.5, -(1.0 + c), (1.0 + c) * 0.5, 1.0 + al, -2.0 * c, 1.0 - al)


static func filter_lp(x: PackedFloat32Array, hz: float) -> void:
	var w: float = TAU * clampf(hz, 5.0, RATE * 0.45) / RATE
	var c: float = cos(w)
	var al: float = sin(w) * 0.7071
	_biquad(x, (1.0 - c) * 0.5, 1.0 - c, (1.0 - c) * 0.5, 1.0 + al, -2.0 * c, 1.0 - al)


static func filter_bell(x: PackedFloat32Array, hz: float, db: float, width: float) -> void:
	var a: float = pow(10.0, db / 40.0)
	var w: float = TAU * clampf(hz, 5.0, RATE * 0.45) / RATE
	var c: float = cos(w)
	var al: float = sin(w) * width * 0.5
	_biquad(x, 1.0 + al * a, -2.0 * c, 1.0 - al * a, 1.0 + al / a, -2.0 * c, 1.0 - al / a)


static func filter_shelf(x: PackedFloat32Array, hz: float, db: float) -> void:
	var a: float = pow(10.0, db / 40.0)
	var w: float = TAU * hz / RATE
	var c: float = cos(w)
	var sq: float = 2.0 * sqrt(a) * sin(w) * 0.7071
	_biquad(x, a * ((a + 1.0) + (a - 1.0) * c + sq), -2.0 * a * ((a - 1.0) + (a + 1.0) * c),
			a * ((a + 1.0) + (a - 1.0) * c - sq), (a + 1.0) - (a - 1.0) * c + sq,
			2.0 * ((a - 1.0) - (a + 1.0) * c), (a + 1.0) - (a - 1.0) * c - sq)


static func _biquad(x: PackedFloat32Array, b0: float, b1: float, b2: float, a0: float, a1: float, a2: float) -> void:
	b0 /= a0
	b1 /= a0
	b2 /= a0
	a1 /= a0
	a2 /= a0
	var z1: float = 0.0
	var z2: float = 0.0
	for i: int in x.size():
		var v: float = x[i]
		var y: float = b0 * v + z1
		z1 = b1 * v - a1 * y + z2
		z2 = b2 * v - a2 * y
		x[i] = y


## A small room: four echoing "combs" and two smoothing "all-passes" (the
## classic Schroeder reverb). It glues the layers together, as if they all
## happened in the same place.
static func _add_room(x: PackedFloat32Array, wet: float, seconds: float) -> void:
	var n: int = x.size()
	var sum := PackedFloat32Array()
	sum.resize(n)
	for d: int in [1116, 1277, 1422, 1617]:
		var back: float = pow(0.001, float(d) / (maxf(seconds, 0.05) * RATE))
		var line := PackedFloat32Array()
		line.resize(d)
		var p: int = 0
		var soft: float = 0.0
		for i: int in n:
			var y: float = line[p]
			soft = y * 0.65 + soft * 0.35
			line[p] = x[i] + soft * back
			sum[i] += y * 0.25
			p += 1
			if p == d:
				p = 0
	for d: int in [225, 556]:
		var line := PackedFloat32Array()
		line.resize(d)
		var p: int = 0
		for i: int in n:
			var y: float = line[p]
			var v: float = sum[i] + y * 0.5
			line[p] = v
			sum[i] = y - v * 0.5
			p += 1
			if p == d:
				p = 0
	for i: int in n:
		x[i] += sum[i] * wet


# ----------------------------------------------------------------------------
# Loudness
# ----------------------------------------------------------------------------

## How loud `x` is to the ear, in decibels: the bass is turned down and the
## treble up a little (as our ears do), then the loudest tenth of a second
## counts (or the average, for loops).
static func ear_db(x: PackedFloat32Array, average: bool, bass_from: float = 60.0) -> float:
	var y: PackedFloat32Array = x.duplicate()
	filter_hp(y, bass_from)
	filter_shelf(y, 1500.0, 4.0)
	var hop: int = 441
	var blocks := PackedFloat32Array()
	var i: int = 0
	while i < y.size():
		var s: float = 0.0
		for k: int in range(i, mini(i + hop, y.size())):
			s += y[k] * y[k]
		blocks.append(s)
		i += hop
	var best: float = 0.0
	var run: float = 0.0
	for b: int in blocks.size():
		run += blocks[b]
		if b >= 10 and not average:
			run -= blocks[b - 10]
		best = maxf(best, run)
	var samples: float = float(y.size()) if average else 4410.0
	return 10.0 * log(maxf(best / samples, 1e-12)) / log(10.0)


## The gain that brings `x` to 0 dB by ear (layers are balanced from there).
static func _gain_for(x: PackedFloat32Array, average: bool) -> float:
	return db_to_linear(clampf(-20.0 - ear_db(x, average), -60.0, 60.0))


## Brings the finished sound to TARGET_DB by ear and holds its peaks under
## PEAK with a fast limiter that sees each peak coming.
static func _master(x: PackedFloat32Array, looping: bool, dish: Dish) -> void:
	var gain: float = db_to_linear(TARGET_DB - ear_db(x, looping, JUDGE_FROM))
	var top: float = 0.0
	for v: float in x:
		top = maxf(top, absf(v))
	var over: float = linear_to_db(maxf(top * gain, 0.000001) / PEAK)
	if over > MAX_SQUASH_DB:
		gain *= db_to_linear(MAX_SQUASH_DB - over)
		over = MAX_SQUASH_DB
	dish.squash_db = maxf(over, 0.0)
	for i: int in x.size():
		x[i] *= gain
	if over > 0.0:
		_limit(x)
	dish.loud_db = ear_db(x, looping, JUDGE_FROM)


static func _limit(x: PackedFloat32Array) -> void:
	var n: int = x.size()
	var need := PackedFloat32Array()
	need.resize(n)
	for i: int in n:
		var v: float = absf(x[i])
		need[i] = PEAK / v if v > PEAK else 1.0
	# Going down ahead of each peak (about 1 ms), coming back up slowly (60 ms).
	var down: float = 1.0 / (0.001 * RATE)
	var g: float = 1.0
	for i: int in range(n - 1, -1, -1):
		g = minf(need[i], g + down * 0.5)
		need[i] = g
	var up: float = 1.0 / (0.06 * RATE)
	g = 1.0
	for i: int in n:
		g = minf(need[i], g + up)
		x[i] = clampf(x[i] * g, -PEAK, PEAK)


## Cuts the silence off the end.
static func _trim(x: PackedFloat32Array) -> void:
	var n: int = x.size()
	while n > 1 and absf(x[n - 1]) < 0.0008:
		n -= 1
	x.resize(n)
	var b: int = mini(220, n)
	for i: int in b:
		x[n - 1 - i] *= float(i) / float(b)


func _note(text: String) -> void:
	_lock.lock()
	if not notes.has(text):
		notes.append(text)
	_lock.unlock()
