class_name MusicEngine
extends RefCounted
## The band (Phase 7): plays the shanties ShantyComposer writes, live, a chunk
## of samples at a time. It runs on its own thread (LiveStream calls `fill`),
## so the game's frame rate never waits on the music.
##
## The players:
##   squeezebox  two slightly out-of-tune buzzy reeds per note, a soft filter
##               and a bellows pulse on every quick step (always playing)
##   bass        a plucked bass: home note on beat 1, the fifth on beat 2
##   melody      a plucked string; long notes get mandolin-style re-plucks
##   drums       a deck stomp, a clap, a shaker and a tambourine
##   fiddle      a bowed line high above, with vibrato and slides
## Plucks, bass notes and drum hits are made once at the start with Synth (a
## small "sampler"); the squeezebox and fiddle are made live.
##
## The game talks to it from the main thread with set_mix / start_dance /
## end_dance (they take a lock); everything else belongs to the music thread.
##
## Form: A A B A. A is the tune's theme (always the same); each time round a
## new B is written, so it never gets stale. After a few rounds the tune ends
## on one last chord, the band takes a breath (only waves), and the next tune
## from the song book (MusicDef.songs) begins: calm ones after dark.

enum Player { SQUEEZE, BASS, MELODY, DRUMS, FIDDLE }
const PLAYERS: int = 5
## Sampler voices that can ring at once.
const MAX_VOICES: int = 28
## The biggest chunk `fill` is asked for.
const MAX_FRAMES: int = 4096
## Stereo position of each player (-1 = left, 1 = right).
const PAN: Array[float] = [0.0, 0.0, 0.25, 0.0, -0.3]
## Stereo position of each drum: stomp, clap, shaker (right), tambourine (left).
const DRUM_PAN: Array[float] = [0.0, 0.1, 0.35, -0.35]
## Seconds a note made for the sampler lasts at most.
const NOTE_SECONDS: float = 1.4
## The bass plays in the octave whose top is this many semitones under the
## key's home note (the home note itself lands an octave below it).
const BASS_TOP: int = 6
## The squeezebox plays its chord between these notes.
const SQUEEZE_LOW: int = 52
const SQUEEZE_HIGH: int = 71
## Form of a song: which section plays (0 = A, 1 = B).
const FORM: Array[int] = [0, 0, 1, 0]
## Seconds the squeezebox takes to die away after a tune, and to come back in.
const SQUEEZE_FADE_OUT: float = 1.8
const SQUEEZE_FADE_IN: float = 0.05
## The night harp's notes are made while the first tune plays: one every this
## many chunks (all of them take a second, too long to wait for the music).
const HARP_EVERY: int = 12

var def: MusicDef
var rate: int = 32000
## How far into the song we are, for tests and the F1 overlay.
var bars_played: int = 0
## Seconds of music made so far.
var seconds_made: float = 0.0
## Which tune of the song book is playing.
var song_index: int = 0

# --- set by the main thread (under _lock) ---
var _lock := Mutex.new()
var _want := PackedFloat32Array()
var _want_gain: float = 1.0
var _dance_lead: float = -1.0
var _dance_bpm: float = 120.0
var _end_dance: bool = false
var _want_night: bool = false
var _want_song: int = -1

# --- the music thread's own ---
var _song: ShantyDef
var _night: bool = false
## The home note of what's playing now.
var _key: int = 55
## Samples left of the breath between two tunes (0 = a tune is playing).
var _breath_left: int = 0
## Tunes played lately, the latest last.
var _recent := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _level := PackedFloat32Array()
var _target := PackedFloat32Array()
var _gain: float = 1.0
var _target_gain: float = 1.0
var _dancing: bool = false
var _lead_frames: int = 0
var _sections: Array[ShantyComposer.Section] = []
var _dance_section: ShantyComposer.Section
var _form_pos: int = 0
var _step: int = 0 # quick step inside the current section
var _cycle: int = 0
var _step_frames: float = 1.0
var _until_step: float = 0.0
var _mel_i: int = 0
var _fid_i: int = 0
var _sec: ShantyComposer.Section
# Sampler.
var _pluck: Dictionary[int, PackedFloat32Array] = {}
var _soft_pluck: Dictionary[int, PackedFloat32Array] = {}
var _harp_wait: int = HARP_EVERY
var _bass: Dictionary[int, PackedFloat32Array] = {}
var _drums: Array[PackedFloat32Array] = []
var _v_data: Array[PackedFloat32Array] = []
var _v_pos := PackedInt32Array()
var _v_gain := PackedFloat32Array()
var _v_player := PackedInt32Array()
var _v_pan := PackedFloat32Array()
var _v_next: int = 0
# Squeezebox: three notes, two reeds each.
var _sq_freq := PackedFloat64Array()
var _sq_pa := PackedFloat64Array()
var _sq_pb := PackedFloat64Array()
var _sq_lp1: float = 0.0
var _sq_lp2: float = 0.0
var _sq_midi := PackedInt32Array()
var _pulse_t: float = 0.0
var _pulse_accent: float = 1.0
## The squeezebox's fade between tunes: now, and its change per sample.
var _sq_gate: float = 1.0
var _sq_gate_step: float = 0.0
# Fiddle.
var _f_freq: float = 440.0
var _f_target: float = 440.0
var _f_phase: float = 0.0
var _f_env: float = 0.0
var _f_on: bool = false
var _f_left: int = 0
var _f_held: float = 0.0
var _f_vib: float = 0.0
var _f_lp1: float = 0.0
var _f_lp2: float = 0.0
# Mixing.
var _mix_l := PackedFloat32Array()
var _mix_r := PackedFloat32Array()
var _sq_buf := PackedFloat32Array()
var _noise: int = 12345


func _init(music: MusicDef, mix_rate: int) -> void:
	def = music
	rate = mix_rate
	_key = def.key_root
	_rng.randomize()
	_want.resize(PLAYERS)
	_level.resize(PLAYERS)
	_target.resize(PLAYERS)
	_want[Player.SQUEEZE] = 1.0
	_want[Player.BASS] = 1.0
	_v_data.resize(MAX_VOICES)
	_v_pos.resize(MAX_VOICES)
	_v_gain.resize(MAX_VOICES)
	_v_player.resize(MAX_VOICES)
	_v_pos.fill(-1)
	_sq_freq.resize(3)
	_sq_pa.resize(3)
	_sq_pb.resize(3)
	_sq_midi.resize(3)
	_mix_l.resize(MAX_FRAMES)
	_mix_r.resize(MAX_FRAMES)
	_sq_buf.resize(MAX_FRAMES)
	_v_pan.resize(MAX_VOICES)


# ----------------------------------------------------------------------------
# Called from the main thread
# ----------------------------------------------------------------------------

## Which players play (each 0..1, in Player order), the band's volume, and
## whether it's dark out (then the next tune is a calm one).
func set_mix(players: PackedFloat32Array, gain: float, night: bool = false) -> void:
	_lock.lock()
	for i: int in mini(players.size(), PLAYERS):
		_want[i] = players[i]
	_want_gain = gain
	_want_night = night
	_lock.unlock()


## Plays this tune of the song book now (F3's "Next tune", the music lab).
func play_song(index: int) -> void:
	_lock.lock()
	_want_song = index
	_lock.unlock()


## The win dance: after `lead_in` seconds the band plays the dance tune in 4/4
## at `bpm`, on the dancers' beat.
func start_dance(lead_in: float, bpm: float) -> void:
	_lock.lock()
	_dance_lead = maxf(lead_in, 0.0)
	_dance_bpm = bpm
	_lock.unlock()


func end_dance() -> void:
	_lock.lock()
	_end_dance = true
	_lock.unlock()


# ----------------------------------------------------------------------------
# The music thread
# ----------------------------------------------------------------------------

## Makes every sampled note and drum hit and writes the first songs. Call it
## once, on the music thread, before the first `fill`.
func prepare() -> void:
	var lo: int = mini(def.melody_low, def.fiddle_low) - 2
	var hi: int = def.melody_high + 2
	for m: int in range(lo, hi + 1):
		_pluck[m] = _render_note(def.pluck, m)
	for m: int in range(def.key_root - BASS_TOP - 11, def.key_root - BASS_TOP + 1):
		_bass[m] = _render_note(def.bass, m)
	for s: SoundDef in [def.stomp, def.clap, def.shaker, def.tambourine]:
		var pcm: PackedFloat32Array = Synth.render(s, rate, 0.9, 7)
		_drums.append(pcm)
	_start_song(0)
	_until_step = 0.0
	_voice_chord(_sec.chords[0])


## Fills `out` with the next stretch of music (stereo).
func fill(out: PackedVector2Array) -> void:
	var frames: int = mini(out.size(), MAX_FRAMES)
	_take_requests()
	_move_levels(frames)
	_harp_wait -= 1
	if _harp_wait == 0 and _make_harp_note():
		_harp_wait = HARP_EVERY
	for i: int in frames:
		_mix_l[i] = 0.0
		_mix_r[i] = 0.0
	var done: int = 0
	while done < frames:
		if _until_step <= 0.0:
			_on_step()
			_until_step += _step_frames
		var n: int = mini(frames - done, maxi(ceili(_until_step), 1))
		_render(done, n)
		done += n
		_until_step -= float(n)
	var g: float = _gain * def.band_volume
	for i: int in frames:
		out[i] = Vector2(_soft(_mix_l[i] * g), _soft(_mix_r[i] * g))
	seconds_made += float(frames) / float(rate)


## Makes the next missing note of the night harp; false when it has them all.
func _make_harp_note() -> bool:
	var m: int = def.melody_low - def.night_lower + _soft_pluck.size()
	if m > def.melody_high - def.night_lower:
		return false
	_soft_pluck[m] = _render_note(def.soft_pluck, m)
	return true


func _take_requests() -> void:
	_lock.lock()
	for i: int in PLAYERS:
		_target[i] = _want[i]
	_target_gain = _want_gain
	var lead: float = _dance_lead
	_dance_lead = -1.0
	var bpm: float = _dance_bpm
	var end: bool = _end_dance
	_end_dance = false
	_night = _want_night
	var song: int = _want_song
	_want_song = -1
	_lock.unlock()
	if lead >= 0.0:
		_begin_dance(lead, bpm)
	if end and _dancing:
		_dancing = false
		_start_song(song_index)
		_until_step = 0.0
	if song >= 0 and not _dancing:
		_breath_left = 0
		_start_song(song % def.songs.size())
		_until_step = 0.0


func _move_levels(frames: int) -> void:
	var dt: float = float(frames) / float(rate)
	var step: float = dt / maxf(def.join_fade, 0.05)
	for i: int in PLAYERS:
		var want: float = 1.0 if _dancing else _target[i]
		_level[i] = move_toward(_level[i], want, step)
	_gain = move_toward(_gain, _target_gain, dt * 1.5)
	var gate: float = move_toward(_sq_gate, 0.0, dt / SQUEEZE_FADE_OUT) if _breath_left > 0 \
			else move_toward(_sq_gate, 1.0, dt / SQUEEZE_FADE_IN)
	_sq_gate_step = (gate - _sq_gate) / float(maxi(frames, 1))


# ----------------------------------------------------------------------------
# The sequencer: what starts on each quick step
# ----------------------------------------------------------------------------

func _on_step() -> void:
	if _lead_frames > 0:
		# The dance's lead-in: a shaker roll getting louder, then GO.
		_play_drum(2, 0.3 + 0.5 * (1.0 - float(_lead_frames) / float(rate)))
		_lead_frames -= int(_step_frames)
		if _lead_frames <= 0:
			_until_step = 0.0
		return
	if _breath_left > 0:
		_breath_left -= int(_step_frames)
		if _breath_left > 0:
			return
		_start_song(_pick_song())
	if _step >= _sec.steps * ShantyComposer.BARS:
		_next_section()
		if _breath_left > 0:
			return
	var steps: int = _sec.steps
	var calm: bool = _is_calm()
	@warning_ignore("integer_division")
	var bar: int = _step / steps
	var in_bar: int = _step - bar * steps
	var chord: int = _sec.chords[bar]
	if in_bar == 0:
		_voice_chord(chord)
		bars_played += 1
	var beat_len: int = 3 if steps == 6 else 2
	var on_beat: bool = in_bar % beat_len == 0
	# Squeezebox bellows: a push on every step, harder on the beats.
	_pulse_t = 0.0
	_pulse_accent = 1.0 if on_beat else 0.55
	if calm:
		_pulse_accent *= 0.4 # long, even breaths
	# Bass: home note on the first beat, the fifth on the next (4/4: every beat).
	# Calm tunes: just the first beat of each bar.
	if on_beat and (in_bar == 0 or not calm):
		@warning_ignore("integer_division")
		var beat_i: int = in_bar / beat_len
		_play_bass(chord if beat_i % 2 == 0 else chord + 4)
	_drums_on(in_bar, bar, steps)
	# Melody notes starting now (and re-plucks of long ones; a calm tune lets
	# them ring).
	var lead: Dictionary[int, PackedFloat32Array] = _soft_pluck if calm else _pluck
	while _mel_i * 3 < _sec.melody.size() and _sec.melody[_mel_i * 3] <= _step:
		_mel_i += 1
	for k: int in range(maxi(_mel_i - 3, 0), _mel_i):
		var s: int = _sec.melody[k * 3]
		var length: int = _sec.melody[k * 3 + 1]
		if s == _step:
			_play_note(lead, _sec.melody[k * 3 + 2], Player.MELODY, 1.0)
		elif _step > s and _step < s + length and length >= 3 and not calm:
			_play_note(_pluck, _sec.melody[k * 3 + 2], Player.MELODY, 0.45)
	# Fiddle.
	while _fid_i * 3 < _sec.fiddle.size() and _sec.fiddle[_fid_i * 3] <= _step:
		var f: int = _fid_i * 3
		if _sec.fiddle[f] == _step:
			_f_target = _hz(_sec.fiddle[f + 2])
			if not _f_on or _f_env < 0.05:
				_f_freq = _f_target
				_f_held = 0.0
			_f_on = true
			_f_left = int(float(_sec.fiddle[f + 1]) * _step_frames)
		_fid_i += 1
	_step += 1


## The bass plays this scale degree, in its own octave.
func _play_bass(degree: int) -> void:
	var m: int = ShantyComposer.to_midi(degree, _key - 24)
	while m > def.key_root - BASS_TOP:
		m -= 12
	while m <= def.key_root - BASS_TOP - 12:
		m += 12
	_play_note(_bass, m, Player.BASS, 1.0)


func _drums_on(in_bar: int, bar: int, steps: int) -> void:
	if _is_calm():
		# Night: no stomping, just a shaker as soft as a breath.
		if in_bar == 0:
			_play_drum(2, 0.4)
		elif in_bar * 2 == steps:
			_play_drum(2, 0.25)
	elif steps == 6:
		# 6/8: stomp on both beats, clap on the second, shaker on every step,
		# tambourine on the last step of every other bar.
		if in_bar == 0 or in_bar == 3:
			_play_drum(0, 1.0 if in_bar == 0 else 0.8)
		if in_bar == 3:
			_play_drum(1, 0.8)
		_play_drum(2, 0.55 if in_bar % 3 == 0 else 0.3)
		if in_bar == 5 and bar % 2 == 1:
			_play_drum(3, 0.6)
	elif not _dancing:
		# A reel in 4/4: stomp on 1 and 3, clap on 2 and 4, a shaker between.
		if in_bar == 0 or in_bar == 4:
			_play_drum(0, 1.0 if in_bar == 0 else 0.8)
		elif in_bar == 2 or in_bar == 6:
			_play_drum(1, 0.7)
		_play_drum(2, 0.45 if in_bar % 2 == 1 else 0.3)
		if in_bar == 7 and bar % 2 == 1:
			_play_drum(3, 0.5)
	else:
		# 4/4 dance: four on the floor, claps on 2 and 4, shaker eighths.
		if in_bar % 2 == 0:
			_play_drum(0, 1.0)
		if in_bar == 2 or in_bar == 6:
			_play_drum(1, 0.9)
		_play_drum(2, 0.5 if in_bar % 2 == 1 else 0.3)
		if in_bar == 7:
			_play_drum(3, 0.7)


func _next_section() -> void:
	_step = 0
	if _dancing:
		_start_section(_dance_section)
		return
	_form_pos += 1
	if _form_pos >= FORM.size():
		_form_pos = 0
		_cycle += 1
		if _cycle >= _song.rounds or (_song.night != _night and _has_song(_night)):
			_end_song()
			return
		# A fresh middle part every time round.
		_sections[1] = _write(1 + _cycle, false)
	_start_section(_sections[FORM[_form_pos]])


## One last chord together (cha!), then a breath of only waves.
func _end_song() -> void:
	var home: int = ShantyComposer.HOME_MINOR if _song.minor else 0
	_voice_chord(home)
	_pulse_t = 0.0
	_pulse_accent = 1.0
	_play_bass(home)
	if not _is_calm():
		_play_drum(0, 1.0)
		_play_drum(3, 0.6)
	_breath_left = maxi(int(def.song_gap * float(rate)), 1)


## A tune for this time of day that hasn't been played lately.
func _pick_song() -> int:
	var fits := PackedInt32Array()
	for i: int in def.songs.size():
		if def.songs[i].night == _night:
			fits.append(i)
	if fits.is_empty():
		return song_index
	# Forget the oldest until something is left to choose from.
	while true:
		var fresh := PackedInt32Array()
		for i: int in fits:
			if not _recent.has(i):
				fresh.append(i)
		if not fresh.is_empty():
			return fresh[_rng.randi() % fresh.size()]
		_recent.remove_at(0)
	return song_index


func _has_song(night: bool) -> bool:
	for s: ShantyDef in def.songs:
		if s.night == night:
			return true
	return false


## True while a night tune plays (the dance is never calm).
func _is_calm() -> bool:
	return _song.night and not _dancing


func _start_song(index: int) -> void:
	song_index = index
	_song = def.songs[index]
	while _song.night and _make_harp_note():
		pass # (only when a night tune is asked for in the first seconds)
	_key = _song.key_root
	if _recent.has(index):
		_recent.remove_at(_recent.find(index))
	_recent.append(index)
	_cycle = 0
	_form_pos = 0
	_sections.assign([_write(0, true), _write(1, false)])
	_start_section(_sections[0])
	_set_tempo(_song.tempo_bpm, 3 if _song.steps == 6 else 2)


func _start_section(s: ShantyComposer.Section) -> void:
	_sec = s
	_step = 0
	_mel_i = 0
	_fid_i = 0


func _write(variant: int, home: bool) -> ShantyComposer.Section:
	return write_section(def, _song, variant, home)


## A tune's part: variant 0 = its theme, 1, 2, 3... = its middle parts.
static func write_section(music: MusicDef, song: ShantyDef, variant: int, home: bool) -> ShantyComposer.Section:
	var down: int = music.night_lower if song.night else 0
	return ShantyComposer.compose(song.seed_value * 31 + variant * 977, song.steps, home, song.key_root,
			music.melody_low - down, music.melody_high - down, music.fiddle_low - down, music.fiddle_high - down,
			song.minor, song.night)


func _begin_dance(lead: float, bpm: float) -> void:
	_dancing = true
	_breath_left = 0
	_key = def.key_root
	_dance_section = ShantyComposer.compose(def.dance_seed, 8, true, def.key_root,
			def.melody_low, def.melody_high, def.fiddle_low, def.fiddle_high)
	_start_section(_dance_section)
	_set_tempo(bpm, 2)
	_lead_frames = int(lead * float(rate))
	_until_step = 0.0


## Quick steps last 60 / bpm / per_beat seconds.
func _set_tempo(bpm: float, per_beat: int) -> void:
	_step_frames = float(rate) * 60.0 / maxf(bpm, 20.0) / float(per_beat)


## Spreads the chord over three squeezebox notes, each moving as little as
## it can from where it was (smooth, like a real player's hands).
func _voice_chord(chord: int) -> void:
	var tones: Array[int] = []
	for m: int in range(SQUEEZE_LOW, SQUEEZE_HIGH + 1):
		var d: int = ShantyComposer.to_degree(m, _key)
		if ShantyComposer.to_midi(d, _key) == m and ShantyComposer.is_chord_tone(d, chord):
			tones.append(m)
	for v: int in 3:
		var best: int = tones[0]
		for m: int in tones:
			if _sq_midi[v] == 0:
				best = tones[mini(v * 2 + 1, tones.size() - 1)]
				break
			if absi(m - _sq_midi[v]) < absi(best - _sq_midi[v]) and not _taken(m, v):
				best = m
		_sq_midi[v] = best
		_sq_freq[v] = _hz(best)


func _taken(m: int, upto: int) -> bool:
	for v: int in upto:
		if _sq_midi[v] == m:
			return true
	return false


func _play_note(bank: Dictionary[int, PackedFloat32Array], midi: int, player: int, gain: float) -> void:
	if not bank.has(midi):
		return
	_voice(bank[midi], player, gain, PAN[player])


func _play_drum(which: int, gain: float) -> void:
	if which < _drums.size():
		_voice(_drums[which], Player.DRUMS, gain, DRUM_PAN[which])


## Starts a sampled sound in the next free voice (or the oldest one).
func _voice(data: PackedFloat32Array, player: int, gain: float, pan: float) -> void:
	var slot: int = -1
	for i: int in MAX_VOICES:
		if _v_pos[i] < 0:
			slot = i
			break
	if slot < 0:
		slot = _v_next
		_v_next = (_v_next + 1) % MAX_VOICES
	_v_data[slot] = data
	_v_pos[slot] = 0
	_v_gain[slot] = gain
	_v_player[slot] = player
	_v_pan[slot] = pan


# ----------------------------------------------------------------------------
# Making the sound
# ----------------------------------------------------------------------------

func _render(at: int, n: int) -> void:
	_render_voices(at, n)
	if _level[Player.SQUEEZE] > 0.001:
		_render_squeeze(at, n)
	if _level[Player.FIDDLE] > 0.001 or _f_env > 0.0:
		_render_fiddle(at, n)


func _render_voices(at: int, n: int) -> void:
	for v: int in MAX_VOICES:
		var pos: int = _v_pos[v]
		if pos < 0:
			continue
		var p: int = _v_player[v]
		var g: float = _v_gain[v] * _level[p] * _volume(p)
		var data: PackedFloat32Array = _v_data[v]
		var end: int = mini(pos + n, data.size())
		var count: int = end - pos
		if g > 0.0001:
			var gl: float = g * (1.0 - _v_pan[v]) * 0.5
			var gr: float = g * (1.0 + _v_pan[v]) * 0.5
			for i: int in count:
				var s: float = data[pos + i]
				_mix_l[at + i] += s * gl
				_mix_r[at + i] += s * gr
		_v_pos[v] = -1 if end >= data.size() else end


func _render_squeeze(at: int, n: int) -> void:
	var g: float = _level[Player.SQUEEZE] * def.squeezebox_volume * 0.33
	var detune: float = pow(2.0, def.squeeze_detune / 1200.0)
	var k: float = 1.0 - exp(-TAU * def.squeeze_cutoff / float(rate))
	var pulse: float = def.squeeze_pulse
	var inv_rate: float = 1.0 / float(rate)
	var step_s: float = _step_frames * inv_rate
	for i: int in n:
		_sq_buf[i] = 0.0
	for v: int in 3:
		var da: float = _sq_freq[v] * inv_rate
		var db: float = da * detune
		var pa: float = _sq_pa[v]
		var pb: float = _sq_pb[v]
		for i: int in n:
			pa += da
			if pa >= 1.0:
				pa -= 1.0
			pb += db
			if pb >= 1.0:
				pb -= 1.0
			# Two reeds: a buzzy saw and a hollow square, a little out of tune.
			_sq_buf[i] += (2.0 * pa - 1.0) * 0.6 + (1.0 if pb < 0.5 else -1.0) * 0.35
		_sq_pa[v] = pa
		_sq_pb[v] = pb
	# Soften the reeds, add the bellows pulse (a push on every quick step).
	var lp1: float = _sq_lp1
	var lp2: float = _sq_lp2
	var gate: float = _sq_gate
	var gate_step: float = _sq_gate_step
	for i: int in n:
		var t: float = _pulse_t + float(i) * inv_rate
		var u: float = minf(t / maxf(step_s, 0.01), 1.0)
		var bellows: float = (1.0 - pulse) + pulse * _pulse_accent * (1.0 - u) * (1.0 - u)
		lp1 += k * (_sq_buf[i] - lp1)
		lp2 += k * (lp1 - lp2)
		var s: float = lp2 * g * bellows * gate
		gate += gate_step
		_mix_l[at + i] += s * 0.55
		_mix_r[at + i] += s * 0.45
	_sq_lp1 = lp1
	_sq_lp2 = lp2
	_sq_gate = clampf(gate, 0.0, 1.0)
	_pulse_t += float(n) * inv_rate


func _render_fiddle(at: int, n: int) -> void:
	var inv_rate: float = 1.0 / float(rate)
	var g: float = _level[Player.FIDDLE] * def.fiddle_volume
	var k: float = 1.0 - exp(-TAU * def.fiddle_cutoff / float(rate))
	var glide: float = 1.0 - exp(-inv_rate / maxf(def.fiddle_glide, 0.001))
	var attack: float = inv_rate / 0.06
	var release: float = inv_rate / 0.12
	var vib_depth: float = def.fiddle_vibrato / 12.0
	var gl: float = g * (1.0 - PAN[Player.FIDDLE]) * 0.5
	var gr: float = g * (1.0 + PAN[Player.FIDDLE]) * 0.5
	for i: int in n:
		if _f_on:
			_f_env = minf(_f_env + attack, 1.0)
			_f_left -= 1
			if _f_left <= 0:
				_f_on = false
		else:
			_f_env = maxf(_f_env - release, 0.0)
		_f_freq += (_f_target - _f_freq) * glide
		_f_held += inv_rate
		_f_vib += def.fiddle_vibrato_rate * inv_rate
		if _f_vib >= 1.0:
			_f_vib -= 1.0
		var vib: float = vib_depth * clampf((_f_held - def.fiddle_vibrato_delay) * 4.0, 0.0, 1.0)
		var f: float = _f_freq * (1.0 + 0.6931 * vib * sin(TAU * _f_vib))
		_f_phase += f * inv_rate
		if _f_phase >= 1.0:
			_f_phase -= 1.0
		# A bowed string: a saw with a breath of bow noise, softened.
		_noise = (_noise * 1103515245 + 12345) & 0x7FFFFFFF
		var raw: float = 2.0 * _f_phase - 1.0 + (float(_noise) / 1073741824.0 - 1.0) * 0.06
		_f_lp1 += k * (raw - _f_lp1)
		_f_lp2 += k * (_f_lp1 - _f_lp2)
		var s: float = _f_lp2 * _f_env
		_mix_l[at + i] += s * gl
		_mix_r[at + i] += s * gr


func _volume(p: int) -> float:
	match p:
		Player.BASS:
			return def.bass_volume
		Player.MELODY:
			return def.melody_volume
		Player.DRUMS:
			return def.drums_volume
	return 1.0


## One sampled note at a MIDI pitch, from a SoundLayer recipe.
func _render_note(recipe: SoundLayer, midi: int) -> PackedFloat32Array:
	var layer: SoundLayer = recipe.duplicate() as SoundLayer
	layer.frequency = _hz(midi)
	var pcm := PackedFloat32Array()
	pcm.resize(int(minf(layer.duration(), NOTE_SECONDS) * float(rate)))
	Synth.render_layer_into(pcm, layer, rate, midi * 131 + 7)
	Synth.normalize(pcm, 0.8)
	return pcm


static func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, float(midi - 69) / 12.0)


## Gentle limiter: loud peaks are rounded off instead of clipping.
static func _soft(x: float) -> float:
	if x > 1.0:
		return 1.0
	if x < -1.0:
		return -1.0
	return x * (1.5 - 0.5 * x * x)
