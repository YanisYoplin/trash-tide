extends SceneTree
## Music lab (Phase 7): records the band and the sea to WAV files you can
## play, with a spectrogram picture of each, and says how much CPU they cost.
##
##   godot --headless --path . --script res://tools/music_lab.gd -- --out=<folder> [--seconds=20]
##
## Writes music_000.wav (just squeezebox + bass), music_025 (+ melody),
## music_050 (+ drums), music_075 (+ fiddle), dance.wav (the 100% dance tune),
## sea_still.wav / sea_sailing.wav, and prints the first tune's notes.

const SAMPLE_RATE: int = 32000
const CHUNK: int = 512


func _initialize() -> void:
	var out_dir: String = ""
	var seconds: float = 20.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--seconds="):
			seconds = arg.substr(10).to_float()
	if out_dir == "":
		push_error("music_lab: give --out=<folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var music := load("res://data/audio/music.tres") as MusicDef
	var audio := load("res://data/audio/audio.tres") as AudioDef
	_print_tune(music)
	print("recording          secs  peak dB  rms dB  ms per second of sound")
	for pct: int in [0, 25, 50, 75]:
		var band := MusicEngine.new(music, SAMPLE_RATE)
		var t0: int = Time.get_ticks_usec()
		band.prepare()
		if pct == 0:
			print("  (making the instruments took %.0f ms)" % (float(Time.get_ticks_usec() - t0) / 1000.0))
		var mix := PackedFloat32Array([1.0, 1.0, 0.0, 0.0, 0.0])
		for k: int in music.join_percent.size():
			if float(pct) >= music.join_percent[k]:
				mix[2 + k] = 1.0
		band.set_mix(mix, 1.0)
		# Start the joined players at full volume (no fade-in for the recording).
		var warm := PackedVector2Array()
		warm.resize(CHUNK)
		for i: int in int(music.join_fade * float(SAMPLE_RATE) / float(CHUNK)) + 1:
			band.fill(warm)
		_record(func(buf: PackedVector2Array) -> void: band.fill(buf), seconds, "%s/music_%03d" % [out_dir, pct])
	# The dance tune.
	var dancer := MusicEngine.new(music, SAMPLE_RATE)
	dancer.prepare()
	dancer.set_mix(PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0]), 1.25)
	dancer.start_dance(1.0, 120.0)
	_record(func(buf: PackedVector2Array) -> void: dancer.fill(buf), seconds, "%s/dance" % out_dir)
	# The sea, still and at full speed in a stiff breeze.
	var sea := AmbienceEngine.new(audio, SAMPLE_RATE)
	sea.set_conditions(0.0, 0.8, 0.0, 1.0)
	_record(func(buf: PackedVector2Array) -> void: sea.fill(buf), seconds * 0.5, "%s/sea_still" % out_dir)
	var sea2 := AmbienceEngine.new(audio, SAMPLE_RATE)
	sea2.set_conditions(1.0, 1.6, 0.0, 1.0)
	_record(func(buf: PackedVector2Array) -> void: sea2.fill(buf), seconds * 0.5, "%s/sea_sailing" % out_dir)
	quit()


## Runs `fill` for `seconds`, saves a stereo WAV + a spectrogram, prints numbers.
func _record(fill: Callable, seconds: float, path: String) -> void:
	var frames: int = int(seconds * float(SAMPLE_RATE))
	var buf := PackedVector2Array()
	buf.resize(CHUNK)
	var mono := PackedFloat32Array()
	mono.resize(frames)
	var bytes := PackedByteArray()
	bytes.resize(frames * 4)
	var done: int = 0
	var usec: int = 0
	var peak: float = 0.0
	while done < frames:
		var t0: int = Time.get_ticks_usec()
		fill.call(buf)
		usec += Time.get_ticks_usec() - t0
		for i: int in mini(CHUNK, frames - done):
			var v: Vector2 = buf[i]
			mono[done + i] = (v.x + v.y) * 0.5
			peak = maxf(peak, maxf(absf(v.x), absf(v.y)))
			bytes.encode_s16((done + i) * 4, int(clampf(v.x, -1.0, 1.0) * 32767.0))
			bytes.encode_s16((done + i) * 4 + 2, int(clampf(v.y, -1.0, 1.0) * 32767.0))
		done += CHUNK
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = true
	wav.data = bytes
	wav.save_to_wav(path + ".wav")
	var lab: GDScript = load("res://tools/sound_lab.gd")
	var img: Image = lab.call(&"spectrogram", mono, SAMPLE_RATE)
	img.save_png(path + ".png")
	print("%-16s %5.1f  %7.1f  %6.1f  %6.1f" % [path.get_file(), seconds, linear_to_db(maxf(peak, 0.00001)),
			linear_to_db(maxf(Synth.rms(mono), 0.00001)), float(usec) / 1000.0 / seconds])


## Prints the theme (section A) as note names, bar by bar.
func _print_tune(music: MusicDef) -> void:
	var names: Array[String] = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
	var chord_names: Array[String] = ["I", "ii", "iii", "IV", "V", "vi", "vii"]
	var sec: ShantyComposer.Section = ShantyComposer.compose(music.seed_value * 31, 6, true, music.key_root,
			music.melody_low, music.melody_high, music.fiddle_low, music.fiddle_high)
	var line: String = ""
	for bar: int in ShantyComposer.BARS:
		line += "| %s: " % chord_names[sec.chords[bar]]
		for k: int in sec.note_count():
			var s: int = sec.melody[k * 3]
			if s >= bar * sec.steps and s < (bar + 1) * sec.steps:
				var m: int = sec.melody[k * 3 + 2]
				line += "%s%d(%d) " % [names[m % 12], floori(m / 12.0) - 1, sec.melody[k * 3 + 1]]
	print("theme: ", line)
