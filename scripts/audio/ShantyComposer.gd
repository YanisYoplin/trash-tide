class_name ShantyComposer
extends RefCounted
## Writes the game's sea shanty (Phase 7). Pure: give it a seed and it writes
## the same tune every time, so the theme is always "our" song.
##
## How a section (8 bars) is written, like a songwriter would:
##   1. Chords: pick one of the classic sing-along progressions in a major
##      key (I = home, IV, V = "almost home", vi = the sad-ish one).
##   2. Rhythm: each bar gets a rhythm pattern (shanty-style long-short
##      steps). Bars 1, 3 and 5 share one, so the tune feels like a tune.
##   3. Melody: on the beats it sings a note of the chord, between beats it
##      steps up or down the scale. Bars 3, 5 and 6 repeat earlier bars
##      (moved to fit their chords): repetition is what makes it catchy.
##      Bar 8 lands home (or on "almost home" to lead back in).
##   4. Fiddle: a slower line on the beats, high up, on chord notes that
##      differ from the melody, with a little run up every fourth bar.
##
## A "minor" tune uses the same scale but lives on its sad chord (vi), like the
## old sailors' work songs. A "calm" one (for the night) sings longer notes.
##
## Notes are scale steps ("degrees": 0 = the key's home note, 7 = an octave
## up) until `to_midi` turns them into MIDI note numbers.

## The major scale, in semitones above the home note.
const MAJOR: Array[int] = [0, 2, 4, 5, 7, 9, 11]
const BARS: int = 8
## A minor tune's home note, as a scale degree of its major key.
const HOME_MINOR: int = 5
## Chord progressions, one chord per bar (0 = I, 3 = IV, 4 = V, 5 = vi, 1 = ii).
## "A" sections come home at the end; "B" sections end on V, leading back in.
const PROGRESSIONS_A: Array[Array] = [
	[0, 3, 0, 4, 0, 3, 4, 0],
	[0, 0, 3, 4, 0, 3, 4, 0],
	[0, 5, 3, 4, 0, 5, 4, 0],
	[0, 4, 5, 3, 0, 3, 4, 0],
]
const PROGRESSIONS_B: Array[Array] = [
	[5, 3, 0, 4, 5, 3, 4, 4],
	[3, 0, 5, 4, 3, 0, 1, 4],
	[5, 1, 4, 0, 5, 3, 4, 4],
	[3, 4, 0, 5, 3, 4, 1, 4],
]
## The same for minor tunes: home is vi (5).
const PROGRESSIONS_A_MINOR: Array[Array] = [
	[5, 5, 4, 4, 5, 5, 4, 5],
	[5, 3, 4, 5, 5, 3, 4, 5],
	[5, 1, 5, 4, 5, 1, 4, 5],
	[5, 0, 4, 5, 3, 0, 4, 5],
]
const PROGRESSIONS_B_MINOR: Array[Array] = [
	[0, 4, 5, 5, 0, 4, 1, 4],
	[3, 0, 4, 5, 3, 0, 1, 4],
	[0, 0, 4, 4, 5, 3, 1, 4],
	[1, 5, 1, 4, 3, 0, 1, 4],
]
## Rhythm patterns (lengths in quick steps): 6 steps a bar (6/8) or 8 (4/4).
const RHYTHMS_6: Array[Array] = [
	[3, 3], [2, 1, 2, 1], [1, 1, 1, 3], [2, 1, 3], [3, 2, 1], [1, 1, 1, 1, 1, 1], [3, 1, 1, 1], [2, 1, 1, 1, 1],
]
const RHYTHMS_8: Array[Array] = [
	[2, 2, 2, 2], [1, 1, 2, 2, 2], [2, 1, 1, 2, 2], [3, 1, 2, 2], [1, 1, 1, 1, 2, 2], [4, 2, 2], [2, 2, 4], [2, 1, 1, 1, 1, 2],
]
## Calm tunes: long notes with room to breathe.
const RHYTHMS_CALM_6: Array[Array] = [
	[6], [3, 3], [3, 2, 1], [2, 1, 3], [4, 2], [3, 3],
]
const RHYTHMS_CALM_8: Array[Array] = [
	[4, 4], [2, 2, 4], [4, 2, 2], [6, 2], [3, 1, 4], [8],
]
const CADENCE_6: Array[int] = [3, 3]
const CADENCE_8: Array[int] = [2, 2, 4]
## Which bars copy an earlier bar's shape (-1 = written fresh, -2 = the ending).
const COPY_FROM: Array[int] = [-1, -1, 0, -1, 0, 1, -1, -2]
## The phrase's shape: how many scale steps above its middle each bar aims
## for. It climbs to a high point in bar 3, dips, climbs again and comes home.
const ARC: Array[int] = [0, 2, 4, 1, 0, 3, 1, -1]
## Which rhythm (by plan slot) each bar uses: slots 0..3, the ending is separate.
const RHYTHM_PLAN: Array[int] = [0, 1, 0, 2, 0, 1, 3, -1]


## One written section: its chords, melody and fiddle line.
class Section:
	## Quick steps per bar (6 or 8).
	var steps: int = 6
	## The chord of each bar (a scale degree: 0 = I ... 6 = vii).
	var chords: PackedInt32Array = PackedInt32Array()
	## Melody notes as [start step, length in steps, MIDI note], flat.
	var melody: PackedInt32Array = PackedInt32Array()
	## Fiddle notes, the same way.
	var fiddle: PackedInt32Array = PackedInt32Array()

	func note_count() -> int:
		@warning_ignore("integer_division")
		return melody.size() / 3


## Writes one 8-bar section. `steps` = quick steps a bar (6 = 6/8, 8 = 4/4).
## `ending_home` = the last bar lands on the home note (else on V).
static func compose(seed_value: int, steps: int, ending_home: bool, key_root: int,
		melody_low: int, melody_high: int, fiddle_low: int, fiddle_high: int,
		minor: bool = false, calm: bool = false) -> Section:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var sec := Section.new()
	sec.steps = steps
	var progs: Array[Array] = PROGRESSIONS_A if ending_home else PROGRESSIONS_B
	if minor:
		progs = PROGRESSIONS_A_MINOR if ending_home else PROGRESSIONS_B_MINOR
	var prog: Array = progs[rng.randi() % progs.size()]
	for c: int in prog:
		sec.chords.append(c)
	var lo: int = to_degree(melody_low, key_root)
	var hi: int = to_degree(melody_high, key_root)
	# Pick four rhythms for the plan slots.
	var pool: Array[Array] = RHYTHMS_6 if steps == 6 else RHYTHMS_8
	if calm:
		pool = RHYTHMS_CALM_6 if steps == 6 else RHYTHMS_CALM_8
	var rhythms: Array[Array] = []
	for k: int in 4:
		rhythms.append(pool[rng.randi() % pool.size()])
	var middle: int = ((lo + hi) >> 1) - 1
	var prev: int = _nearest_chord_tone(sec.chords[0], middle, lo, hi)
	var shapes: Array[PackedInt32Array] = [] # each bar's notes, relative to its first note
	for bar: int in BARS:
		var chord: int = sec.chords[bar]
		var pattern: Array = (CADENCE_6 if steps == 6 else CADENCE_8) if RHYTHM_PLAN[bar] < 0 \
				else rhythms[RHYTHM_PLAN[bar]]
		var notes := PackedInt32Array()
		var aim: int = clampi(middle + ARC[bar], lo, hi)
		if COPY_FROM[bar] >= 0:
			notes = _reuse(shapes[COPY_FROM[bar]], chord, (prev + aim) >> 1, pattern, steps, lo, hi)
		elif COPY_FROM[bar] == -2:
			notes = _ending(chord, prev, pattern, (HOME_MINOR if minor else 0) if ending_home else 4, lo, hi)
		else:
			notes = _fresh(rng, chord, prev, aim, pattern, steps, lo, hi)
		var rel := PackedInt32Array()
		var at: int = 0
		for k: int in notes.size():
			rel.append(notes[k] - notes[0])
			sec.melody.append(bar * steps + at)
			sec.melody.append(pattern[k])
			sec.melody.append(to_midi(notes[k], key_root))
			at += pattern[k]
		shapes.append(rel)
		prev = notes[notes.size() - 1]
	_write_fiddle(rng, sec, key_root, fiddle_low, fiddle_high)
	return sec


## A MIDI note from a scale degree (0 = `key_root`, 7 = an octave up, -1 = one
## scale step below the home note).
static func to_midi(degree: int, key_root: int) -> int:
	var octave: int = floori(float(degree) / 7.0)
	return key_root + octave * 12 + MAJOR[degree - octave * 7]


## The nearest scale degree at or below a MIDI note.
static func to_degree(midi: int, key_root: int) -> int:
	var d: int = 0
	while to_midi(d + 1, key_root) <= midi:
		d += 1
	while to_midi(d, key_root) > midi:
		d -= 1
	return d


## True if `degree` is one of the chord's three notes.
static func is_chord_tone(degree: int, chord: int) -> bool:
	var rel: int = posmod(degree - chord, 7)
	return rel == 0 or rel == 2 or rel == 4


## The chord note nearest to `near` (inside lo..hi). `skip` = take the
## second-nearest instead (a leap).
static func _nearest_chord_tone(chord: int, near: int, lo: int, hi: int, skip: bool = false) -> int:
	var best: int = near
	var second: int = near
	var best_d: int = 999
	var second_d: int = 999
	for d: int in range(lo, hi + 1):
		if not is_chord_tone(d, chord):
			continue
		var dist: int = absi(d - near)
		if dist < best_d:
			second = best
			second_d = best_d
			best = d
			best_d = dist
		elif dist < second_d:
			second = d
			second_d = dist
	return second if skip and second_d < 999 else best


## A bar written fresh: chord notes on the beats (drifting toward `aim`, the
## phrase's shape), steps up or down the scale in between.
static func _fresh(rng: RandomNumberGenerator, chord: int, prev: int, aim: int, pattern: Array, steps: int,
		lo: int, hi: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var at: int = 0
	var cur: int = prev
	var beat: int = 3 if steps == 6 else 2
	var repeated: bool = false
	for len_steps: int in pattern:
		if at % beat == 0:
			var pick: int = _nearest_chord_tone(chord, (cur + aim) >> 1, lo, hi, rng.randf() < 0.25)
			if pick == cur and rng.randf() < 0.6:
				pick = _nearest_chord_tone(chord, cur + (1 if aim >= cur else -1) * 2, lo, hi)
			cur = pick
			repeated = false
		elif rng.randf() < 0.12 and not repeated:
			repeated = true # a repeated note now and then: shanties love that
		else:
			repeated = false
			var dir: int = 1 if aim > cur else -1
			if aim == cur or rng.randf() < 0.3:
				dir = -dir
			if cur >= hi - 1:
				dir = -1
			elif cur <= lo + 1:
				dir = 1
			cur = clampi(cur + dir * (2 if rng.randf() < 0.15 else 1), lo, hi)
		out.append(cur)
		at += len_steps
	return out


## An earlier bar's shape, moved to start on a chord note near `prev`, with
## its beat notes nudged onto this bar's chord.
static func _reuse(shape: PackedInt32Array, chord: int, prev: int, pattern: Array, steps: int,
		lo: int, hi: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var start: int = _nearest_chord_tone(chord, prev, lo, hi)
	var beat: int = 3 if steps == 6 else 2
	var at: int = 0
	for k: int in pattern.size():
		var d: int = clampi(start + (shape[k] if k < shape.size() else 0), lo, hi)
		if at % beat == 0 and not is_chord_tone(d, chord):
			d = _nearest_chord_tone(chord, d, lo, hi)
		out.append(d)
		at += int(pattern[k])
	return out


## The last bar: a chord note, then the scale degree `goal_rel` (home, or V to
## lead back in), held long.
static func _ending(chord: int, prev: int, pattern: Array, goal_rel: int, lo: int, hi: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var goal: int = prev
	var best: int = 999
	for d: int in range(lo, hi + 1):
		if posmod(d, 7) == goal_rel and absi(d - prev) < best:
			best = absi(d - prev)
			goal = d
	for k: int in pattern.size():
		if k == pattern.size() - 1:
			out.append(goal)
		elif k == 0:
			out.append(_nearest_chord_tone(chord, goal + 2, lo, hi))
		else:
			out.append(clampi(goal + (1 if goal < hi else -1), lo, hi))
	return out


## The fiddle: one long note a beat, high, on a chord note that isn't the
## melody's, moving as little as it can; a quick run up every fourth bar.
static func _write_fiddle(rng: RandomNumberGenerator, sec: Section, key_root: int, low: int, high: int) -> void:
	var lo: int = to_degree(low, key_root)
	var hi: int = to_degree(high, key_root)
	var beat: int = 3 if sec.steps == 6 else 4
	var cur: int = _nearest_chord_tone(sec.chords[0] + 2, (lo + hi) >> 1, lo, hi)
	for bar: int in BARS:
		var chord: int = sec.chords[bar]
		var at: int = 0
		while at < sec.steps:
			var step: int = bar * sec.steps + at
			var run: bool = bar % 4 == 3 and at + beat >= sec.steps and bar < BARS - 1
			if run:
				# Three quick notes climbing to the next bar's chord.
				var target: int = _nearest_chord_tone(sec.chords[bar + 1], cur, lo, hi)
				var n: int = beat
				for k: int in n:
					sec.fiddle.append(step + k)
					sec.fiddle.append(1)
					sec.fiddle.append(to_midi(clampi(target - (n - k), lo, hi), key_root))
				cur = target
			else:
				var pick: int = _nearest_chord_tone(chord, cur, lo, hi, rng.randf() < 0.2)
				var sung: int = _melody_degree_at(sec, step, key_root)
				if posmod(pick - sung, 7) == 0:
					pick = _nearest_chord_tone(chord, pick + 1, lo, hi)
				cur = pick
				sec.fiddle.append(step)
				sec.fiddle.append(beat)
				sec.fiddle.append(to_midi(cur, key_root))
			at += beat


## The melody's scale degree sounding at `step` (-99 = none).
static func _melody_degree_at(sec: Section, step: int, key_root: int) -> int:
	for k: int in sec.note_count():
		var s: int = sec.melody[k * 3]
		if step >= s and step < s + sec.melody[k * 3 + 1]:
			return to_degree(sec.melody[k * 3 + 2], key_root)
	return -99
