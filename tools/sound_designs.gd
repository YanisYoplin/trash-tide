class_name SoundDesigns
extends RefCounted
## Every sound effect in the game, and the band.
##
## Most sounds are made from REAL recordings: their recipes are in
## tools/sound_recipes.gd. The few below are still pure synthesizer (whale
## song, the laser, the sonar...), because that's what suits them. Both kinds
## are cooked into .wav files in res://audio/sfx/ by tools/cook_sounds.gd;
## then tools/make_default_data.gd -- --force writes the sound bank
## (res://data/audio/sound_bank.tres) that lists the files and how the game
## plays them. Check the result with tools/sound_lab.gd.
##
## A synth sound is a Dictionary of SoundDef settings plus "layers": a list of
## Dictionaries of SoundLayer settings (see those two scripts for what each
## word means). Notes on pitch: 440 Hz = A, 523 = C, 587 = D, 659 = E,
## 784 = G, 880 = A (an octave up); doubling = one octave.

const SINE: int = SoundLayer.Wave.SINE
const TRI: int = SoundLayer.Wave.TRIANGLE
const SAW: int = SoundLayer.Wave.SAW
const SQUARE: int = SoundLayer.Wave.SQUARE
const NOISE: int = SoundLayer.Wave.NOISE
const RUMBLE: int = SoundLayer.Wave.RUMBLE
const PLUCK: int = SoundLayer.Wave.PLUCK
const LP: int = SoundLayer.Filter.LOW_PASS
const HP: int = SoundLayer.Filter.HIGH_PASS
const BP: int = SoundLayer.Filter.BAND_PASS

## Where the cooked .wav files are.
const FOLDER: String = "res://audio/sfx"
## Synth loops play this long before they start over.
const LOOP_SECONDS: float = 2.25


## Every sound as a SoundDef (its files plus how to play it), ready to save.
static func build() -> Array[SoundDef]:
	var out: Array[SoundDef] = []
	for spec: Dictionary in specs():
		var def := SoundDef.new()
		for p: Dictionary in def.get_property_list():
			var key: String = p["name"]
			if spec.has(key) and key not in ["layers", "ladder", "echo", "echo_feedback", "tail"]:
				def.set(key, spec[key])
		def.climbs = spec.has("ladder")
		var n: int = 1
		while ResourceLoader.exists("%s/%s_%d.wav" % [FOLDER, spec["id"], n]):
			def.clips.append(load("%s/%s_%d.wav" % [FOLDER, spec["id"], n]) as AudioStreamWAV)
			n += 1
		if def.clips.is_empty():
			push_error("No files for the sound '%s': run tools/cook_sounds.gd" % spec["id"])
		out.append(def)
	return out


## Every recipe: the real recordings, then the synth ones below.
static func specs() -> Array[Dictionary]:
	var all: Array[Dictionary] = SoundRecipes.specs()
	for spec: Dictionary in _synth_specs():
		if spec.get("loop", false):
			spec["len"] = LOOP_SECONDS
		all.append(spec)
	return all


static func _synth_specs() -> Array[Dictionary]:
	return [
		# ------------------------------------------------------------------
		# The Recycler: one hum per model (loops, at the machine)
		# ------------------------------------------------------------------
		{"id": &"hum_black_hole", "loop": true, "hp": 60.0, "volume_db": -22.0, "max_voices": 1,
				"positional": true, "near_distance": 4.0, "far_distance": 60.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 120.0},
			{"wave": SINE, "frequency": 41.0, "tremolo": 0.3, "tremolo_rate": 0.444, "volume": 0.6},
			{"wave": SINE, "frequency": 82.5, "vibrato": 0.5, "vibrato_rate": 0.444, "volume": 0.25},
			{"wave": NOISE, "filter": BP, "cutoff": 3000.0, "resonance": 0.8, "tremolo": 0.6, "tremolo_rate": 0.889, "volume": 0.05},
		]},
		# ------------------------------------------------------------------
		# The late game
		# ------------------------------------------------------------------
		{"id": &"laser_charge", "volume_db": 0.0, "max_voices": 1, "min_gap": 0.5, "layers": [
			{"wave": SINE, "frequency": 200.0, "frequency_end": 2400.0, "glide_curve": 2.0, "tremolo": 0.6, "tremolo_rate": 30.0, "attack": 0.3, "decay": 0.1, "volume": 0.6},
			{"wave": SAW, "frequency": 100.0, "frequency_end": 600.0, "filter": LP, "cutoff": 2000.0, "attack": 0.3, "decay": 0.1, "volume": 0.3},
		]},
		{"id": &"laser_burn", "volume_db": 2.0, "max_voices": 1, "min_gap": 0.5, "layers": [
			{"wave": SAW, "frequency": 82.0, "drive": 1.5, "filter": LP, "cutoff": 2500.0, "tremolo": 0.4, "tremolo_rate": 60.0, "attack": 0.01, "hold": 0.5, "decay": 0.2, "volume": 0.8},
			{"wave": NOISE, "filter": HP, "cutoff": 2000.0, "tremolo": 0.8, "tremolo_rate": 25.0, "attack": 0.01, "hold": 0.5, "decay": 0.2, "volume": 0.5},
			{"wave": SINE, "frequency": 3300.0, "vibrato": 0.3, "vibrato_rate": 13.0, "attack": 0.01, "hold": 0.5, "decay": 0.2, "volume": 0.2},
			{"wave": RUMBLE, "filter": LP, "cutoff": 200.0, "attack": 0.01, "hold": 0.5, "decay": 0.4, "volume": 0.6},
		]},
		{"id": &"sonar_ping", "volume_db": 1.0, "max_voices": 1, "min_gap": 0.5, "echo": 0.42, "echo_feedback": 0.45, "tail": 1.5, "layers": [
			{"wave": SINE, "frequency": 1320.0, "attack": 0.003, "decay": 1.2},
			{"wave": SINE, "frequency": 2640.0, "attack": 0.003, "decay": 0.3, "volume": 0.15},
		]},
		{"id": &"beacon_blip", "volume_db": -8.0, "max_voices": 4, "min_gap": 0.1,
				"positional": true, "near_distance": 20.0, "far_distance": 200.0, "layers": [
			{"wave": SINE, "frequency": 1760.0, "attack": 0.002, "decay": 0.25},
			{"wave": SINE, "frequency": 2637.0, "attack": 0.002, "decay": 0.15, "volume": 0.3},
		]},
		# ------------------------------------------------------------------
		# Rewards and tricks
		# ------------------------------------------------------------------
		{"id": &"fanfare", "volume_db": 2.0, "max_voices": 1, "min_gap": 1.0, "echo": 0.24, "echo_feedback": 0.2, "tail": 0.5, "layers": [
			# A bright brass arpeggio up the home chord (G B D G), then the chord held.
			{"wave": SAW, "frequency": 392.0, "filter": LP, "cutoff": 1500.0, "cutoff_end": 3500.0, "attack": 0.02, "hold": 0.05, "decay": 0.15, "volume": 0.7},
			{"wave": SAW, "frequency": 493.9, "filter": LP, "cutoff": 1500.0, "cutoff_end": 3500.0, "start": 0.09, "attack": 0.02, "hold": 0.05, "decay": 0.15, "volume": 0.7},
			{"wave": SAW, "frequency": 587.3, "filter": LP, "cutoff": 1800.0, "cutoff_end": 3800.0, "start": 0.18, "attack": 0.02, "hold": 0.05, "decay": 0.15, "volume": 0.7},
			{"wave": SAW, "frequency": 784.0, "vibrato": 0.15, "vibrato_rate": 6.0, "filter": LP, "cutoff": 2500.0, "cutoff_end": 1600.0, "start": 0.27, "attack": 0.03, "hold": 0.5, "decay": 0.6, "volume": 0.8},
			{"wave": SAW, "frequency": 587.3, "vibrato": 0.15, "vibrato_rate": 5.6, "filter": LP, "cutoff": 2200.0, "cutoff_end": 1400.0, "start": 0.27, "attack": 0.03, "hold": 0.5, "decay": 0.6, "volume": 0.5},
			{"wave": SAW, "frequency": 493.9, "vibrato": 0.15, "vibrato_rate": 5.3, "filter": LP, "cutoff": 2000.0, "cutoff_end": 1300.0, "start": 0.27, "attack": 0.03, "hold": 0.5, "decay": 0.6, "volume": 0.5},
			{"wave": SINE, "frequency": 196.0, "start": 0.27, "attack": 0.02, "hold": 0.5, "decay": 0.6, "volume": 0.6},
			{"wave": SINE, "frequency": 3136.0, "start": 0.27, "attack": 0.002, "decay": 0.8, "tremolo": 0.6, "tremolo_rate": 12.0, "volume": 0.12},
		]},
		{"id": &"win_jingle", "volume_db": 2.0, "max_voices": 1, "min_gap": 2.0, "echo": 0.3, "echo_feedback": 0.25, "tail": 0.8, "layers": [
			# Home, the IV chord, the V chord, and home again an octave up: "ta-da!"
			{"wave": SAW, "frequency": 392.0, "filter": LP, "cutoff": 2200.0, "attack": 0.02, "hold": 0.18, "decay": 0.15, "volume": 0.6},
			{"wave": SAW, "frequency": 493.9, "filter": LP, "cutoff": 2200.0, "attack": 0.02, "hold": 0.18, "decay": 0.15, "volume": 0.5},
			{"wave": SAW, "frequency": 523.3, "filter": LP, "cutoff": 2400.0, "start": 0.32, "attack": 0.02, "hold": 0.18, "decay": 0.15, "volume": 0.6},
			{"wave": SAW, "frequency": 659.3, "filter": LP, "cutoff": 2400.0, "start": 0.32, "attack": 0.02, "hold": 0.18, "decay": 0.15, "volume": 0.5},
			{"wave": SAW, "frequency": 587.3, "filter": LP, "cutoff": 2600.0, "start": 0.64, "attack": 0.02, "hold": 0.18, "decay": 0.15, "volume": 0.6},
			{"wave": SAW, "frequency": 740.0, "filter": LP, "cutoff": 2600.0, "start": 0.64, "attack": 0.02, "hold": 0.18, "decay": 0.15, "volume": 0.5},
			{"wave": SAW, "frequency": 784.0, "vibrato": 0.18, "vibrato_rate": 6.0, "filter": LP, "cutoff": 3200.0, "cutoff_end": 1800.0, "start": 0.96, "attack": 0.03, "hold": 1.0, "decay": 0.9, "volume": 0.8},
			{"wave": SAW, "frequency": 987.8, "vibrato": 0.18, "vibrato_rate": 5.7, "filter": LP, "cutoff": 3000.0, "cutoff_end": 1700.0, "start": 0.96, "attack": 0.03, "hold": 1.0, "decay": 0.9, "volume": 0.55},
			{"wave": SAW, "frequency": 1174.7, "vibrato": 0.18, "vibrato_rate": 5.4, "filter": LP, "cutoff": 3000.0, "cutoff_end": 1700.0, "start": 0.96, "attack": 0.03, "hold": 1.0, "decay": 0.9, "volume": 0.5},
			{"wave": SINE, "frequency": 196.0, "start": 0.96, "attack": 0.02, "hold": 1.0, "decay": 0.9, "volume": 0.7},
			{"wave": NOISE, "filter": HP, "cutoff": 4000.0, "start": 0.96, "attack": 0.002, "decay": 1.4, "volume": 0.3},
			{"wave": SINE, "frequency": 3136.0, "start": 0.96, "attack": 0.002, "decay": 1.2, "tremolo": 0.7, "tremolo_rate": 14.0, "volume": 0.15},
		]},
		# ------------------------------------------------------------------
		# Sea life (at the animals)
		# ------------------------------------------------------------------
		{"id": &"whale_song", "volume_db": 1.0, "pitch_random": 2.0, "max_voices": 1, "min_gap": 8.0, "echo": 0.38, "echo_feedback": 0.4, "tail": 1.5,
				"positional": true, "near_distance": 20.0, "far_distance": 200.0, "layers": [
			{"wave": SINE, "frequency": 220.0, "frequency_end": 420.0, "glide_curve": 1.5, "vibrato": 0.25, "vibrato_rate": 3.0, "attack": 0.4, "hold": 0.8, "decay": 0.9},
			{"wave": SINE, "frequency": 440.0, "frequency_end": 840.0, "glide_curve": 1.5, "vibrato": 0.25, "vibrato_rate": 3.0, "attack": 0.4, "hold": 0.8, "decay": 0.9, "volume": 0.25},
			{"wave": SINE, "frequency": 300.0, "frequency_end": 160.0, "vibrato": 0.3, "vibrato_rate": 2.5, "start": 1.6, "attack": 0.3, "hold": 0.6, "decay": 0.8, "volume": 0.8},
		]},
		{"id": &"dolphin", "volume_db": -2.0, "pitch_random": 2.0, "max_voices": 2, "min_gap": 2.0,
				"positional": true, "near_distance": 6.0, "far_distance": 60.0, "layers": [
			{"wave": SINE, "frequency": 5200.0, "frequency_end": 8800.0, "glide_curve": 0.6, "repeat": 0.18, "vibrato": 0.4, "vibrato_rate": 9.0,
					"tremolo": 0.6, "tremolo_rate": 5.5, "attack": 0.01, "hold": 0.5, "decay": 0.1, "volume": 0.6},
			# Clicks.
			{"wave": NOISE, "filter": HP, "cutoff": 3000.0, "tremolo": 1.0, "tremolo_rate": 45.0, "start": 0.6, "attack": 0.005, "hold": 0.3, "decay": 0.05, "volume": 0.5},
		]},
		{"id": &"orca", "volume_db": -2.0, "pitch_random": 2.0, "max_voices": 2, "min_gap": 3.0,
				"positional": true, "near_distance": 8.0, "far_distance": 90.0, "layers": [
			{"wave": SAW, "frequency": 1300.0, "frequency_end": 900.0, "filter": BP, "cutoff": 1500.0, "resonance": 0.5, "vibrato": 0.2, "vibrato_rate": 7.0,
					"attack": 0.05, "hold": 0.2, "decay": 0.3},
			{"wave": SINE, "frequency": 2600.0, "frequency_end": 1800.0, "attack": 0.05, "hold": 0.2, "decay": 0.3, "volume": 0.2},
			{"wave": SAW, "frequency": 1000.0, "frequency_end": 1400.0, "filter": BP, "cutoff": 1500.0, "resonance": 0.5, "vibrato": 0.2, "vibrato_rate": 7.0,
					"start": 0.55, "attack": 0.05, "hold": 0.15, "decay": 0.3, "volume": 0.8},
		]},
		# ------------------------------------------------------------------
		# Chat events (Phase 8 uses these)
		# ------------------------------------------------------------------
		{"id": &"tornado", "loop": true, "volume_db": -3.0, "max_voices": 1,
				"positional": true, "near_distance": 15.0, "far_distance": 150.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 600.0, "tremolo": 0.4, "tremolo_rate": 1.78},
			{"wave": NOISE, "filter": BP, "cutoff": 700.0, "resonance": 0.6, "tremolo": 0.5, "tremolo_rate": 0.889, "volume": 0.6},
			{"wave": SINE, "frequency": 340.0, "vibrato": 1.2, "vibrato_rate": 0.889, "volume": 0.08},
		]},
		# ------------------------------------------------------------------
		# Phase 8: chat events
		# ------------------------------------------------------------------
		{"id": &"bomb_whistle", "volume_db": -1.0, "max_voices": 2, "min_gap": 0.3,
				"positional": true, "near_distance": 15.0, "far_distance": 160.0, "layers": [
			# The classic falling-bomb whistle.
			{"wave": SINE, "frequency": 2200.0, "frequency_end": 600.0, "glide_curve": 0.8, "vibrato": 0.05, "vibrato_rate": 11.0, "attack": 0.05, "hold": 0.8, "decay": 0.15},
			{"wave": NOISE, "filter": BP, "cutoff": 2400.0, "cutoff_end": 700.0, "resonance": 0.5, "attack": 0.1, "hold": 0.7, "decay": 0.15, "volume": 0.25},
		]},
	]


## The band's instruments for res://data/audio/music.tres (MusicDef).
static func music() -> MusicDef:
	var m := MusicDef.new()
	# A plucked string (mandolin-ish): bright, rings about a second.
	m.pluck = _layer({"wave": PLUCK, "brightness": 0.62, "attack": 0.001, "decay": 1.1, "release": 0.05})
	# A soft harp for the night tunes: round, no edge, rings on.
	m.soft_pluck = _layer({"wave": TRI, "filter": LP, "cutoff": 1500.0, "cutoff_end": 500.0, "attack": 0.008, "decay": 1.35, "release": 0.05})
	# A plucked bass: round and short.
	m.bass = _layer({"wave": TRI, "filter": LP, "cutoff": 900.0, "attack": 0.004, "hold": 0.04, "decay": 0.35,
			"sustain_level": 0.25, "sustain": 0.1, "release": 0.12, "drive": 0.4})
	m.stomp = _sound(&"stomp", [
		# A boot on a wooden deck: a low thump and a knock.
		{"wave": SINE, "frequency": 110.0, "frequency_end": 48.0, "glide_curve": 0.5, "attack": 0.001, "decay": 0.22},
		{"wave": NOISE, "filter": LP, "cutoff": 1200.0, "attack": 0.001, "decay": 0.04, "volume": 0.5},
		{"wave": TRI, "frequency": 220.0, "frequency_end": 160.0, "attack": 0.001, "decay": 0.05, "volume": 0.3},
	])
	m.clap = _sound(&"clap", [
		# A hand clap: three quick bursts of filtered noise, then a short tail.
		{"wave": NOISE, "filter": BP, "cutoff": 1400.0, "resonance": 0.3, "attack": 0.001, "decay": 0.01},
		{"wave": NOISE, "filter": BP, "cutoff": 1400.0, "resonance": 0.3, "start": 0.012, "attack": 0.001, "decay": 0.01},
		{"wave": NOISE, "filter": BP, "cutoff": 1300.0, "resonance": 0.3, "start": 0.024, "attack": 0.001, "decay": 0.12},
	])
	m.shaker = _sound(&"shaker", [
		{"wave": NOISE, "filter": HP, "cutoff": 5500.0, "attack": 0.012, "decay": 0.05},
	])
	m.tambourine = _sound(&"tambourine", [
		{"wave": NOISE, "filter": HP, "cutoff": 6000.0, "attack": 0.002, "decay": 0.2, "tremolo": 0.6, "tremolo_rate": 35.0},
		{"wave": SINE, "frequency": 5400.0, "attack": 0.001, "decay": 0.15, "volume": 0.2},
		{"wave": SINE, "frequency": 7100.0, "attack": 0.001, "decay": 0.12, "volume": 0.15},
	])
	m.songs = _song_book()
	return m


## Every tune the band knows. The first one is the game's theme. (The numbers
## after the names were picked by scoring hundreds of tunes; see ShantyDef.)
static func _song_book() -> Array[ShantyDef]:
	var book: Array[ShantyDef] = []
	# title, seed, beats a minute, steps (6 = jig, 8 = reel), key, minor, night
	for row: Array in [
		["The Trash Tide", 1717, 76.0, 6, 55, false, false],
		["Haul Away the Bottles", 90, 86.0, 6, 50, false, false],
		["The Rusty Bucket Reel", 543, 98.0, 8, 55, false, false],
		["Nets Over the Side", 24, 80.0, 6, 55, true, false],
		["A Gull Stole My Sandwich", 581, 90.0, 6, 48, false, false],
		["Two Sails and a Tin Can", 474, 104.0, 8, 50, false, false],
		["Storm to Starboard", 9, 92.0, 8, 48, true, false],
		["Blue Water Ahead", 605, 78.0, 6, 55, false, false],
		["Moon on the Water", 308, 52.0, 6, 55, false, true],
		["Stars in the Rigging", 77, 54.0, 6, 50, false, true],
		["The Whale's Lullaby", 74, 48.0, 6, 48, false, true],
		["Quiet Harbor", 661, 58.0, 8, 55, true, true],
	]:
		var s := ShantyDef.new()
		s.title = row[0]
		s.seed_value = row[1]
		s.tempo_bpm = row[2]
		s.steps = row[3]
		s.key_root = row[4]
		s.minor = row[5]
		s.night = row[6]
		book.append(s)
	return book


static func _layer(spec: Dictionary) -> SoundLayer:
	var layer := SoundLayer.new()
	for key: String in spec:
		layer.set(key, spec[key])
	return layer


static func _sound(id: StringName, layers: Array[Dictionary]) -> SoundDef:
	var s := SoundDef.new()
	s.id = id
	var list: Array[SoundLayer] = []
	for l: Dictionary in layers:
		list.append(_layer(l))
	s.layers = list
	return s
