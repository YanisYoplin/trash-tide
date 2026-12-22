class_name SoundDesigns
extends RefCounted
## The recipe for every sound effect (Phase 7). tools/make_default_data.gd
## turns these into res://data/audio/sound_bank.tres; after that the .tres is
## what the game reads (tweak it in the Inspector, or change a recipe here and
## rerun the maker with -- --force, then listen with tools/sound_lab.gd).
##
## Each sound is a Dictionary of SoundDef settings plus "layers": a list of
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

## Looping sounds: every layer plays this long (the loop is LOOP_FADE shorter).
const LOOP_SECONDS: float = 2.25


## Every sound as a SoundDef, ready to save.
static func build() -> Array[SoundDef]:
	var out: Array[SoundDef] = []
	for spec: Dictionary in specs():
		var def := SoundDef.new()
		for key: String in spec:
			if key != "layers":
				def.set(key, spec[key])
		var layers: Array[SoundLayer] = []
		for l: Dictionary in spec["layers"]:
			var layer := SoundLayer.new()
			if def.loop:
				# Loops: full volume from the first sample to the last.
				layer.attack = 0.0
				layer.hold = LOOP_SECONDS
				layer.decay = 0.0
				layer.release = 0.0001
			for key: String in l:
				layer.set(key, l[key])
			layers.append(layer)
		def.layers = layers
		out.append(def)
	return out


static func specs() -> Array[Dictionary]:
	return [
		# ------------------------------------------------------------------
		# The core loop: grab, splash, drop in, crunch, coins
		# ------------------------------------------------------------------
		{"id": &"plip", "volume_db": -9.0, "max_voices": 6, "min_gap": 0.02, "layers": [
			# A quick upward "plip" that lands on D (the game pitches it up the
			# music's scale as your combo grows).
			{"wave": SINE, "frequency": 1046.5, "frequency_end": 1174.7, "glide_curve": 0.35, "attack": 0.002, "decay": 0.11},
			{"wave": TRI, "frequency": 2349.3, "attack": 0.002, "decay": 0.045, "volume": 0.22},
			{"wave": NOISE, "filter": BP, "cutoff": 3200.0, "resonance": 0.3, "attack": 0.001, "decay": 0.03, "volume": 0.18},
		]},
		{"id": &"grab_swish", "volume_db": -17.0, "pitch_random": 2.0, "min_gap": 0.05, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 700.0, "cutoff_end": 2600.0, "resonance": 0.4, "attack": 0.04, "decay": 0.12},
		]},
		{"id": &"splash_small", "volume_db": -10.0, "pitch_random": 3.0, "max_voices": 8, "min_gap": 0.025,
				"positional": true, "near_distance": 4.0, "far_distance": 45.0, "layers": [
			{"wave": NOISE, "filter": LP, "cutoff": 6000.0, "cutoff_end": 1200.0, "attack": 0.003, "decay": 0.22, "volume": 0.8},
			{"wave": SINE, "frequency": 380.0, "frequency_end": 900.0, "glide_curve": 0.6, "attack": 0.002, "decay": 0.05, "volume": 0.5, "start": 0.01},
			{"wave": SINE, "frequency": 520.0, "frequency_end": 1200.0, "glide_curve": 0.6, "attack": 0.002, "decay": 0.04, "volume": 0.3, "start": 0.07},
			{"wave": NOISE, "filter": HP, "cutoff": 3500.0, "attack": 0.01, "decay": 0.15, "tremolo": 0.6, "tremolo_rate": 40.0, "volume": 0.25, "start": 0.02},
		]},
		{"id": &"splash_big", "volume_db": -4.0, "pitch_random": 2.0, "max_voices": 4, "min_gap": 0.08,
				"positional": true, "near_distance": 8.0, "far_distance": 90.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 900.0, "cutoff_end": 200.0, "attack": 0.01, "hold": 0.05, "decay": 0.7},
			{"wave": NOISE, "filter": LP, "cutoff": 9000.0, "cutoff_end": 1500.0, "attack": 0.005, "decay": 0.45, "volume": 0.7},
			{"wave": NOISE, "filter": HP, "cutoff": 4000.0, "attack": 0.02, "decay": 0.6, "tremolo": 0.7, "tremolo_rate": 23.0, "volume": 0.25, "start": 0.15},
			{"wave": SINE, "frequency": 160.0, "frequency_end": 70.0, "attack": 0.002, "decay": 0.18, "volume": 0.6},
		]},
		{"id": &"clunk", "volume_db": -6.0, "pitch_random": 2.0, "min_gap": 0.04,
				"positional": true, "near_distance": 4.0, "far_distance": 40.0, "layers": [
			# A low thud, a short metal ring (two out-of-tune partials) and a click.
			{"wave": SINE, "frequency": 150.0, "frequency_end": 55.0, "attack": 0.002, "decay": 0.16},
			{"wave": TRI, "frequency": 466.0, "attack": 0.002, "decay": 0.25, "volume": 0.3},
			{"wave": SINE, "frequency": 1240.0, "attack": 0.001, "decay": 0.12, "volume": 0.15},
			{"wave": NOISE, "filter": LP, "cutoff": 2500.0, "attack": 0.001, "decay": 0.03, "volume": 0.5},
		]},
		{"id": &"tok", "volume_db": -13.0, "pitch_random": 4.0, "max_voices": 6, "min_gap": 0.02,
				"positional": true, "near_distance": 3.0, "far_distance": 30.0, "layers": [
			# Hollow plastic landing.
			{"wave": SINE, "frequency": 620.0, "frequency_end": 380.0, "attack": 0.001, "decay": 0.05},
			{"wave": NOISE, "filter": BP, "cutoff": 1800.0, "resonance": 0.5, "attack": 0.001, "decay": 0.03, "volume": 0.5},
		]},
		{"id": &"clink", "volume_db": -15.0, "pitch_random": 3.0, "max_voices": 6, "min_gap": 0.02,
				"positional": true, "near_distance": 3.0, "far_distance": 30.0, "layers": [
			# A tin can: bright, out-of-tune partials that die fast.
			{"wave": SINE, "frequency": 2637.0, "attack": 0.001, "decay": 0.18, "volume": 0.6},
			{"wave": SINE, "frequency": 3960.0, "attack": 0.001, "decay": 0.12, "volume": 0.35},
			{"wave": SINE, "frequency": 5320.0, "attack": 0.001, "decay": 0.07, "volume": 0.2},
			{"wave": NOISE, "filter": HP, "cutoff": 5000.0, "attack": 0.0005, "decay": 0.01, "volume": 0.4},
		]},
		{"id": &"pile_drop", "volume_db": -15.0, "pitch_random": 4.0, "max_voices": 4, "min_gap": 0.03, "layers": [
			{"wave": SINE, "frequency": 300.0, "frequency_end": 180.0, "attack": 0.001, "decay": 0.06},
			{"wave": NOISE, "filter": LP, "cutoff": 1500.0, "attack": 0.001, "decay": 0.03, "volume": 0.5},
		]},
		{"id": &"crunch", "volume_db": -10.0, "pitch_random": 2.0, "max_voices": 4, "min_gap": 0.06,
				"positional": true, "near_distance": 4.0, "far_distance": 40.0, "layers": [
			# Grinding: noise chopped 34 times a second, roughed up.
			{"wave": NOISE, "filter": BP, "cutoff": 900.0, "resonance": 0.3, "tremolo": 0.8, "tremolo_rate": 34.0,
					"attack": 0.005, "hold": 0.08, "decay": 0.18, "drive": 1.2},
			{"wave": RUMBLE, "filter": LP, "cutoff": 400.0, "attack": 0.005, "decay": 0.25, "volume": 0.6},
			{"wave": SAW, "filter": LP, "cutoff": 600.0, "frequency": 70.0, "frequency_end": 50.0, "attack": 0.005, "decay": 0.2, "volume": 0.3, "drive": 1.0},
		]},
		{"id": &"coin", "volume_db": -15.0, "pitch_random": 1.0, "max_voices": 6, "min_gap": 0.025, "layers": [
			# B then E: a little "ching".
			{"wave": SINE, "frequency": 1975.5, "jump": 5.0, "jump_time": 0.04, "attack": 0.001, "decay": 0.2},
			{"wave": SINE, "frequency": 3951.0, "jump": 5.0, "jump_time": 0.04, "attack": 0.001, "decay": 0.08, "volume": 0.3},
		]},
		{"id": &"ka_ching", "volume_db": -6.0, "max_voices": 2, "min_gap": 0.08, "layers": [
			# Drawer click, two register bells, and a jingle of coins.
			{"wave": NOISE, "filter": BP, "cutoff": 3500.0, "resonance": 0.3, "attack": 0.001, "decay": 0.05, "volume": 0.7},
			{"wave": SINE, "frequency": 1975.5, "start": 0.06, "attack": 0.001, "hold": 0.02, "decay": 0.6, "volume": 0.8},
			{"wave": SINE, "frequency": 3557.0, "start": 0.06, "attack": 0.001, "decay": 0.25, "volume": 0.25},
			{"wave": SINE, "frequency": 2637.0, "start": 0.12, "attack": 0.001, "decay": 0.7, "volume": 0.8},
			{"wave": SINE, "frequency": 5274.0, "start": 0.12, "attack": 0.001, "decay": 0.3, "volume": 0.2},
			{"wave": NOISE, "filter": HP, "cutoff": 6000.0, "start": 0.05, "attack": 0.005, "decay": 0.35, "tremolo": 0.9, "tremolo_rate": 28.0, "volume": 0.35},
		]},
		{"id": &"cant_afford", "volume_db": -14.0, "max_voices": 1, "min_gap": 0.25, "layers": [
			# "Nuh-uh": two low, slightly sour buzzes.
			{"wave": SQUARE, "duty": 0.3, "filter": LP, "cutoff": 1400.0, "frequency": 196.0, "attack": 0.005, "hold": 0.06, "decay": 0.1},
			{"wave": SQUARE, "duty": 0.3, "filter": LP, "cutoff": 1400.0, "frequency": 185.0, "start": 0.12, "attack": 0.005, "hold": 0.08, "decay": 0.12},
		]},
		{"id": &"hold_full", "volume_db": -16.0, "max_voices": 1, "min_gap": 0.4, "layers": [
			{"wave": SQUARE, "duty": 0.25, "filter": LP, "cutoff": 2500.0, "frequency": 440.0, "attack": 0.003, "hold": 0.05, "decay": 0.06, "volume": 0.8},
			{"wave": SQUARE, "duty": 0.25, "filter": LP, "cutoff": 2500.0, "frequency": 330.0, "start": 0.1, "attack": 0.003, "hold": 0.06, "decay": 0.1, "volume": 0.8},
		]},
		{"id": &"too_far", "volume_db": -15.0, "max_voices": 1, "min_gap": 0.3, "layers": [
			# A stretchy arm going "boing".
			{"wave": SINE, "frequency": 260.0, "vibrato": 1.5, "vibrato_rate": 14.0, "attack": 0.005, "decay": 0.35},
			{"wave": SINE, "frequency": 520.0, "vibrato": 1.5, "vibrato_rate": 14.0, "attack": 0.005, "decay": 0.2, "volume": 0.3},
		]},
		# ------------------------------------------------------------------
		# Menus
		# ------------------------------------------------------------------
		{"id": &"ui_click", "volume_db": -18.0, "pitch_random": 1.0, "min_gap": 0.03, "layers": [
			{"wave": SINE, "frequency": 1800.0, "frequency_end": 1200.0, "attack": 0.001, "decay": 0.025},
			{"wave": NOISE, "filter": HP, "cutoff": 4000.0, "attack": 0.0005, "decay": 0.008, "volume": 0.4},
		]},
		{"id": &"ui_hover", "volume_db": -30.0, "min_gap": 0.05, "layers": [
			{"wave": SINE, "frequency": 2400.0, "attack": 0.001, "decay": 0.015},
		]},
		{"id": &"ui_open", "volume_db": -15.0, "min_gap": 0.2, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 600.0, "cutoff_end": 2200.0, "attack": 0.03, "decay": 0.18, "tremolo": 0.5, "tremolo_rate": 30.0, "volume": 0.6},
			{"wave": SINE, "frequency": 1046.5, "start": 0.03, "attack": 0.002, "decay": 0.25, "volume": 0.5},
			{"wave": SINE, "frequency": 1318.5, "start": 0.09, "attack": 0.002, "decay": 0.3, "volume": 0.5},
		]},
		{"id": &"ui_close", "volume_db": -17.0, "min_gap": 0.2, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 2200.0, "cutoff_end": 600.0, "attack": 0.02, "decay": 0.15, "tremolo": 0.5, "tremolo_rate": 30.0, "volume": 0.6},
			{"wave": SINE, "frequency": 1318.5, "attack": 0.002, "decay": 0.2, "volume": 0.5},
			{"wave": SINE, "frequency": 1046.5, "start": 0.06, "attack": 0.002, "decay": 0.25, "volume": 0.5},
		]},
		{"id": &"page_turn", "volume_db": -20.0, "pitch_random": 2.0, "min_gap": 0.06, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 1500.0, "cutoff_end": 3000.0, "attack": 0.01, "decay": 0.08, "tremolo": 0.7, "tremolo_rate": 45.0},
		]},
		{"id": &"chart_open", "volume_db": -12.0, "min_gap": 0.3, "layers": [
			# Parchment unrolling.
			{"wave": NOISE, "filter": BP, "cutoff": 400.0, "cutoff_end": 1800.0, "attack": 0.05, "hold": 0.1, "decay": 0.25, "tremolo": 0.6, "tremolo_rate": 22.0},
			{"wave": RUMBLE, "filter": LP, "cutoff": 300.0, "attack": 0.02, "decay": 0.2, "volume": 0.3},
		]},
		{"id": &"ink_splat", "volume_db": -8.0, "min_gap": 0.1, "layers": [
			# A wet splat, then a happy two-note chime (G, D).
			{"wave": NOISE, "filter": LP, "cutoff": 3000.0, "cutoff_end": 600.0, "attack": 0.002, "decay": 0.15, "volume": 0.8},
			{"wave": SINE, "frequency": 220.0, "frequency_end": 90.0, "attack": 0.002, "decay": 0.08, "volume": 0.5},
			{"wave": SINE, "frequency": 1568.0, "start": 0.1, "attack": 0.002, "decay": 0.5, "volume": 0.4},
			{"wave": SINE, "frequency": 2349.3, "start": 0.16, "attack": 0.002, "decay": 0.6, "volume": 0.35},
		]},
		{"id": &"eco_point", "volume_db": -14.0, "min_gap": 0.15, "layers": [
			{"wave": SINE, "frequency": 1760.0, "attack": 0.002, "decay": 0.3, "volume": 0.6},
			{"wave": SINE, "frequency": 2637.0, "start": 0.07, "attack": 0.002, "decay": 0.4, "volume": 0.5},
			{"wave": TRI, "frequency": 3520.0, "start": 0.07, "attack": 0.002, "decay": 0.1, "volume": 0.15},
		]},
		{"id": &"toast", "volume_db": -18.0, "min_gap": 0.3, "layers": [
			{"wave": SINE, "frequency": 1318.5, "attack": 0.002, "decay": 0.12, "volume": 0.7},
			{"wave": SINE, "frequency": 1760.0, "start": 0.06, "attack": 0.002, "decay": 0.2, "volume": 0.6},
		]},
		# ------------------------------------------------------------------
		# The boat and you
		# ------------------------------------------------------------------
		{"id": &"bump", "volume_db": -3.0, "max_voices": 2, "min_gap": 0.15, "layers": [
			{"wave": SINE, "frequency": 90.0, "frequency_end": 38.0, "attack": 0.003, "decay": 0.35},
			{"wave": RUMBLE, "filter": LP, "cutoff": 500.0, "attack": 0.003, "decay": 0.3, "volume": 0.6},
			{"wave": NOISE, "filter": BP, "cutoff": 800.0, "resonance": 0.3, "attack": 0.002, "decay": 0.12, "tremolo": 0.7, "tremolo_rate": 30.0, "volume": 0.4},
			{"wave": TRI, "frequency": 210.0, "attack": 0.002, "decay": 0.12, "volume": 0.3},
		]},
		{"id": &"creak", "volume_db": -21.0, "pitch_random": 3.0, "max_voices": 2, "min_gap": 1.0,
				"positional": true, "near_distance": 3.0, "far_distance": 30.0, "layers": [
			# A slow wobbling buzz through a narrow filter: old wood complaining.
			{"wave": SAW, "frequency": 95.0, "vibrato": 0.6, "vibrato_rate": 7.0, "filter": BP, "cutoff": 750.0, "resonance": 0.75,
					"attack": 0.08, "hold": 0.15, "decay": 0.3, "tremolo": 0.4, "tremolo_rate": 18.0},
			{"wave": SAW, "frequency": 133.0, "vibrato": 0.4, "vibrato_rate": 5.0, "filter": BP, "cutoff": 1100.0, "resonance": 0.7,
					"start": 0.12, "attack": 0.06, "decay": 0.3, "volume": 0.5},
		]},
		{"id": &"sail_flap", "volume_db": -16.0, "pitch_random": 3.0, "max_voices": 2, "min_gap": 0.3, "layers": [
			{"wave": NOISE, "filter": LP, "cutoff": 1600.0, "attack": 0.01, "hold": 0.05, "decay": 0.2, "tremolo": 0.9, "tremolo_rate": 14.0},
			{"wave": RUMBLE, "filter": LP, "cutoff": 250.0, "attack": 0.01, "decay": 0.2, "volume": 0.5},
		]},
		{"id": &"footstep", "volume_db": -17.0, "pitch_random": 3.0, "max_voices": 3, "min_gap": 0.12, "layers": [
			{"wave": SINE, "frequency": 170.0, "frequency_end": 110.0, "attack": 0.001, "decay": 0.05},
			{"wave": NOISE, "filter": LP, "cutoff": 2200.0, "attack": 0.001, "decay": 0.025, "volume": 0.6},
			{"wave": TRI, "frequency": 340.0, "attack": 0.001, "decay": 0.03, "volume": 0.2},
		]},
		{"id": &"jump", "volume_db": -17.0, "min_gap": 0.2, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 500.0, "cutoff_end": 1500.0, "attack": 0.02, "decay": 0.1, "volume": 0.6},
			{"wave": SINE, "frequency": 140.0, "frequency_end": 100.0, "attack": 0.001, "decay": 0.04, "volume": 0.6},
		]},
		{"id": &"land", "volume_db": -12.0, "min_gap": 0.2, "layers": [
			{"wave": SINE, "frequency": 120.0, "frequency_end": 60.0, "attack": 0.001, "decay": 0.1},
			{"wave": NOISE, "filter": LP, "cutoff": 1500.0, "attack": 0.001, "decay": 0.05, "volume": 0.6},
		]},
		{"id": &"overboard", "volume_db": -4.0, "max_voices": 1, "min_gap": 1.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 1200.0, "cutoff_end": 300.0, "attack": 0.005, "decay": 0.9},
			{"wave": NOISE, "filter": LP, "cutoff": 8000.0, "cutoff_end": 1200.0, "attack": 0.003, "decay": 0.6, "volume": 0.8},
			# Bubbles: a chirp that restarts 9 times a second, pulsed on and off.
			{"wave": SINE, "frequency": 350.0, "frequency_end": 900.0, "repeat": 0.11, "start": 0.25, "attack": 0.01,
					"hold": 0.6, "decay": 0.3, "tremolo": 1.0, "tremolo_rate": 9.09, "volume": 0.4},
		]},
		{"id": &"tiller", "volume_db": -16.0, "min_gap": 0.2, "layers": [
			{"wave": TRI, "frequency": 260.0, "frequency_end": 200.0, "attack": 0.001, "decay": 0.07},
			{"wave": NOISE, "filter": BP, "cutoff": 1200.0, "attack": 0.001, "decay": 0.04, "volume": 0.4},
		]},
		{"id": &"boat_horn", "volume_db": -7.0, "max_voices": 1, "min_gap": 1.0, "echo": 0.35, "echo_feedback": 0.25, "tail": 0.8, "layers": [
			# A ship's horn: two buzzy notes a fifth apart through a soft filter.
			{"wave": SAW, "frequency": 110.0, "vibrato": 0.05, "vibrato_rate": 5.0, "filter": LP, "cutoff": 900.0, "attack": 0.08, "hold": 1.1, "decay": 0.5, "volume": 0.8, "drive": 0.3},
			{"wave": SAW, "frequency": 164.8, "vibrato": 0.05, "vibrato_rate": 5.3, "filter": LP, "cutoff": 900.0, "attack": 0.08, "hold": 1.1, "decay": 0.5, "volume": 0.6, "drive": 0.3},
			{"wave": SQUARE, "duty": 0.4, "frequency": 220.0, "filter": LP, "cutoff": 700.0, "attack": 0.1, "hold": 1.0, "decay": 0.5, "volume": 0.3},
		]},
		{"id": &"nitro", "volume_db": -6.0, "max_voices": 1, "min_gap": 0.5, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 300.0, "cutoff_end": 2500.0, "resonance": 0.3, "attack": 0.05, "hold": 0.2, "decay": 0.6},
			{"wave": RUMBLE, "filter": LP, "cutoff": 400.0, "attack": 0.05, "decay": 0.8, "volume": 0.6},
			{"wave": SINE, "frequency": 200.0, "frequency_end": 900.0, "attack": 0.02, "decay": 0.5, "volume": 0.15},
		]},
		{"id": &"ship_bell", "volume_db": -11.0, "max_voices": 1, "min_gap": 2.0, "layers": [
			# Two strikes ("ding-ding") of a bell: out-of-tune partials, long ring.
			{"wave": SINE, "frequency": 880.0, "attack": 0.001, "decay": 1.8},
			{"wave": SINE, "frequency": 2112.0, "attack": 0.001, "decay": 1.0, "volume": 0.4},
			{"wave": SINE, "frequency": 5192.0, "attack": 0.001, "decay": 0.3, "volume": 0.2},
			{"wave": SINE, "frequency": 880.0, "start": 0.45, "attack": 0.001, "decay": 1.8},
			{"wave": SINE, "frequency": 2112.0, "start": 0.45, "attack": 0.001, "decay": 1.0, "volume": 0.4},
			{"wave": NOISE, "filter": HP, "cutoff": 4000.0, "attack": 0.0005, "decay": 0.02, "volume": 0.3},
		]},
		# ------------------------------------------------------------------
		# Tools
		# ------------------------------------------------------------------
		{"id": &"tool_switch", "volume_db": -14.0, "min_gap": 0.08, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 2500.0, "attack": 0.001, "decay": 0.03, "volume": 0.6},
			{"wave": SINE, "frequency": 900.0, "frequency_end": 1400.0, "attack": 0.001, "decay": 0.04, "volume": 0.5},
			{"wave": TRI, "frequency": 600.0, "start": 0.04, "attack": 0.001, "decay": 0.05, "volume": 0.4},
		]},
		{"id": &"stick_snap", "volume_db": -14.0, "pitch_random": 2.0, "min_gap": 0.05, "layers": [
			{"wave": NOISE, "filter": HP, "cutoff": 2500.0, "attack": 0.0005, "decay": 0.02},
			{"wave": SINE, "frequency": 1500.0, "frequency_end": 700.0, "attack": 0.001, "decay": 0.03, "volume": 0.6},
			{"wave": TRI, "frequency": 2200.0, "attack": 0.001, "decay": 0.05, "volume": 0.2},
		]},
		{"id": &"net_swish", "volume_db": -12.0, "pitch_random": 2.0, "min_gap": 0.1, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 400.0, "cutoff_end": 1400.0, "attack": 0.05, "decay": 0.15},
		]},
		{"id": &"net_scoop", "volume_db": -8.0, "pitch_random": 2.0, "min_gap": 0.1,
				"positional": true, "near_distance": 4.0, "far_distance": 40.0, "layers": [
			{"wave": NOISE, "filter": LP, "cutoff": 4000.0, "cutoff_end": 800.0, "attack": 0.003, "decay": 0.25, "volume": 0.8},
			# Trash rattling about in the net.
			{"wave": NOISE, "filter": BP, "cutoff": 1200.0, "tremolo": 0.8, "tremolo_rate": 26.0, "start": 0.05, "attack": 0.01, "decay": 0.3, "volume": 0.5},
			{"wave": SINE, "frequency": 300.0, "frequency_end": 700.0, "attack": 0.002, "decay": 0.05, "volume": 0.4},
		]},
		{"id": &"magnet_pulse", "volume_db": -5.0, "max_voices": 2, "min_gap": 0.2,
				"positional": true, "near_distance": 6.0, "far_distance": 60.0, "layers": [
			# A wobbly "VWOOM", a zap and a rising shimmer.
			{"wave": SINE, "frequency": 140.0, "frequency_end": 55.0, "vibrato": 0.3, "vibrato_rate": 30.0, "attack": 0.005, "decay": 0.5},
			{"wave": SAW, "frequency": 280.0, "frequency_end": 110.0, "filter": LP, "cutoff": 1200.0, "tremolo": 0.5, "tremolo_rate": 40.0, "attack": 0.005, "decay": 0.4, "volume": 0.4},
			{"wave": NOISE, "filter": HP, "cutoff": 6000.0, "attack": 0.001, "decay": 0.12, "volume": 0.25},
			{"wave": SINE, "frequency": 1200.0, "frequency_end": 3000.0, "start": 0.05, "attack": 0.01, "decay": 0.25, "volume": 0.15},
		]},
		{"id": &"magnet_clinks", "volume_db": -15.0, "max_voices": 2, "min_gap": 0.2,
				"positional": true, "near_distance": 4.0, "far_distance": 40.0, "layers": [
			# A shower of cans clattering in, pulsed 16 times a second.
			{"wave": SINE, "frequency": 2800.0, "frequency_end": 3300.0, "repeat": 0.06, "tremolo": 1.0, "tremolo_rate": 16.6, "attack": 0.002, "hold": 0.3, "decay": 0.2, "volume": 0.5},
			{"wave": SINE, "frequency": 4100.0, "repeat": 0.09, "tremolo": 1.0, "tremolo_rate": 11.1, "attack": 0.002, "hold": 0.3, "decay": 0.2, "volume": 0.3},
		]},
		{"id": &"vacuum", "loop": true, "volume_db": -11.0, "max_voices": 1, "layers": [
			# Motor hum + rushing air + a hiss + a faint whistle.
			{"wave": SAW, "frequency": 118.0, "filter": LP, "cutoff": 800.0, "tremolo": 0.15, "tremolo_rate": 24.0, "volume": 0.5},
			{"wave": NOISE, "filter": BP, "cutoff": 1300.0, "resonance": 0.2, "tremolo": 0.2, "tremolo_rate": 4.0},
			{"wave": NOISE, "filter": HP, "cutoff": 5000.0, "volume": 0.25},
			{"wave": SINE, "frequency": 1800.0, "vibrato": 0.1, "vibrato_rate": 4.0, "volume": 0.08},
		]},
		{"id": &"vacuum_thup", "volume_db": -16.0, "pitch_random": 4.0, "max_voices": 6, "min_gap": 0.035, "layers": [
			{"wave": SINE, "frequency": 260.0, "frequency_end": 120.0, "attack": 0.001, "decay": 0.04},
			{"wave": NOISE, "filter": LP, "cutoff": 1500.0, "attack": 0.001, "decay": 0.03, "volume": 0.5},
		]},
		{"id": &"crane_motor", "loop": true, "volume_db": -15.0, "max_voices": 4,
				"positional": true, "near_distance": 5.0, "far_distance": 50.0, "layers": [
			{"wave": SAW, "frequency": 75.0, "filter": LP, "cutoff": 600.0, "tremolo": 0.2, "tremolo_rate": 12.0, "volume": 0.6},
			{"wave": SQUARE, "duty": 0.3, "frequency": 300.0, "filter": LP, "cutoff": 1200.0, "volume": 0.15},
			{"wave": NOISE, "filter": BP, "cutoff": 2000.0, "resonance": 0.5, "volume": 0.1},
		]},
		{"id": &"claw_clank", "volume_db": -6.0, "pitch_random": 2.0, "max_voices": 4, "min_gap": 0.1,
				"positional": true, "near_distance": 5.0, "far_distance": 50.0, "layers": [
			{"wave": SINE, "frequency": 410.0, "attack": 0.001, "decay": 0.4, "volume": 0.6},
			{"wave": SINE, "frequency": 1093.0, "attack": 0.001, "decay": 0.25, "volume": 0.4},
			{"wave": SINE, "frequency": 1730.0, "attack": 0.001, "decay": 0.15, "volume": 0.3},
			{"wave": NOISE, "filter": BP, "cutoff": 3000.0, "attack": 0.0005, "decay": 0.04, "volume": 0.7},
			{"wave": SINE, "frequency": 120.0, "frequency_end": 60.0, "attack": 0.001, "decay": 0.1, "volume": 0.6},
		]},
		{"id": &"conveyor", "loop": true, "volume_db": -17.0, "max_voices": 1,
				"positional": true, "near_distance": 3.0, "far_distance": 30.0, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 900.0, "resonance": 0.3, "tremolo": 0.7, "tremolo_rate": 18.0, "volume": 0.6},
			{"wave": SAW, "frequency": 60.0, "filter": LP, "cutoff": 300.0, "volume": 0.5},
			{"wave": TRI, "frequency": 180.0, "tremolo": 0.5, "tremolo_rate": 6.0, "volume": 0.15},
		]},
		# ------------------------------------------------------------------
		# The Recycler: one hum per model (loops, at the machine)
		# ------------------------------------------------------------------
		{"id": &"hum_rusty", "loop": true, "volume_db": -19.0, "max_voices": 1,
				"positional": true, "near_distance": 3.0, "far_distance": 35.0, "layers": [
			{"wave": SAW, "frequency": 55.0, "filter": LP, "cutoff": 400.0, "tremolo": 0.3, "tremolo_rate": 2.22, "volume": 0.6},
			{"wave": NOISE, "filter": BP, "cutoff": 300.0, "resonance": 0.5, "tremolo": 0.8, "tremolo_rate": 4.44, "volume": 0.3},
			{"wave": SQUARE, "duty": 0.2, "frequency": 110.0, "filter": LP, "cutoff": 700.0, "volume": 0.15},
		]},
		{"id": &"hum_shredder", "loop": true, "volume_db": -18.0, "max_voices": 1,
				"positional": true, "near_distance": 3.0, "far_distance": 40.0, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 600.0, "resonance": 0.3, "tremolo": 0.6, "tremolo_rate": 13.3, "volume": 0.7},
			{"wave": SAW, "frequency": 82.0, "filter": LP, "cutoff": 500.0, "volume": 0.5},
			{"wave": SAW, "frequency": 164.0, "filter": LP, "cutoff": 1000.0, "volume": 0.15},
		]},
		{"id": &"hum_steam", "loop": true, "volume_db": -18.0, "max_voices": 1,
				"positional": true, "near_distance": 3.0, "far_distance": 40.0, "layers": [
			{"wave": NOISE, "filter": HP, "cutoff": 2500.0, "tremolo": 0.5, "tremolo_rate": 1.33, "volume": 0.5},
			{"wave": SAW, "frequency": 65.0, "filter": LP, "cutoff": 400.0, "volume": 0.4},
			# Chuff-chuff of the pistons.
			{"wave": NOISE, "filter": BP, "cutoff": 400.0, "tremolo": 0.9, "tremolo_rate": 3.11, "volume": 0.4},
		]},
		{"id": &"hum_plasma", "loop": true, "volume_db": -18.0, "max_voices": 1,
				"positional": true, "near_distance": 3.0, "far_distance": 40.0, "layers": [
			{"wave": SINE, "frequency": 110.0, "vibrato": 0.05, "vibrato_rate": 3.11, "volume": 0.5},
			{"wave": SINE, "frequency": 220.0, "volume": 0.3},
			{"wave": SAW, "frequency": 55.0, "filter": LP, "cutoff": 300.0, "volume": 0.3},
			{"wave": SINE, "frequency": 1320.0, "tremolo": 0.8, "tremolo_rate": 7.11, "volume": 0.06},
		]},
		{"id": &"hum_black_hole", "loop": true, "volume_db": -14.0, "max_voices": 1,
				"positional": true, "near_distance": 4.0, "far_distance": 60.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 120.0},
			{"wave": SINE, "frequency": 41.0, "tremolo": 0.3, "tremolo_rate": 0.444, "volume": 0.6},
			{"wave": SINE, "frequency": 82.5, "vibrato": 0.5, "vibrato_rate": 0.444, "volume": 0.25},
			{"wave": NOISE, "filter": BP, "cutoff": 3000.0, "resonance": 0.8, "tremolo": 0.6, "tremolo_rate": 0.889, "volume": 0.05},
		]},
		{"id": &"steam_whistle", "volume_db": -13.0, "max_voices": 1, "min_gap": 6.0,
				"positional": true, "near_distance": 4.0, "far_distance": 60.0, "layers": [
			{"wave": SINE, "frequency": 880.0, "vibrato": 0.15, "vibrato_rate": 6.0, "noise_mix": 0.25, "attack": 0.05, "hold": 0.4, "decay": 0.3},
			{"wave": SINE, "frequency": 1108.7, "vibrato": 0.15, "vibrato_rate": 6.0, "noise_mix": 0.25, "attack": 0.05, "hold": 0.4, "decay": 0.3, "volume": 0.6},
		]},
		{"id": &"swallow", "volume_db": -8.0, "max_voices": 2, "min_gap": 0.3,
				"positional": true, "near_distance": 4.0, "far_distance": 50.0, "layers": [
			{"wave": SINE, "frequency": 300.0, "frequency_end": 40.0, "glide_curve": 0.5, "attack": 0.005, "decay": 0.5},
			{"wave": RUMBLE, "filter": LP, "cutoff": 600.0, "cutoff_end": 100.0, "attack": 0.01, "decay": 0.6, "volume": 0.7},
		]},
		# ------------------------------------------------------------------
		# The late game
		# ------------------------------------------------------------------
		{"id": &"drone_buzz", "loop": true, "volume_db": -19.0, "max_voices": 3,
				"positional": true, "near_distance": 3.0, "far_distance": 35.0, "layers": [
			# Two nearly-equal buzzes "beat" against each other, chopped by the rotors.
			{"wave": SAW, "frequency": 196.0, "filter": BP, "cutoff": 900.0, "resonance": 0.3, "tremolo": 0.4, "tremolo_rate": 37.8, "volume": 0.5},
			{"wave": SAW, "frequency": 199.5, "filter": BP, "cutoff": 1400.0, "resonance": 0.3, "tremolo": 0.4, "tremolo_rate": 40.9, "volume": 0.5},
			{"wave": NOISE, "filter": BP, "cutoff": 2500.0, "volume": 0.2},
		]},
		{"id": &"drone_launch", "volume_db": -15.0, "pitch_random": 3.0, "max_voices": 3, "min_gap": 0.08,
				"positional": true, "near_distance": 3.0, "far_distance": 40.0, "layers": [
			{"wave": SINE, "frequency": 300.0, "frequency_end": 900.0, "attack": 0.05, "decay": 0.3, "volume": 0.5},
			{"wave": NOISE, "filter": BP, "cutoff": 600.0, "cutoff_end": 2000.0, "attack": 0.05, "decay": 0.3, "volume": 0.5},
		]},
		{"id": &"drone_drop", "volume_db": -13.0, "pitch_random": 3.0, "max_voices": 3, "min_gap": 0.1,
				"positional": true, "near_distance": 3.0, "far_distance": 40.0, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 1500.0, "tremolo": 0.9, "tremolo_rate": 30.0, "attack": 0.005, "decay": 0.3, "volume": 0.7},
			{"wave": SINE, "frequency": 400.0, "frequency_end": 200.0, "attack": 0.002, "decay": 0.08, "volume": 0.4},
		]},
		{"id": &"booms_swish", "loop": true, "volume_db": -17.0, "max_voices": 1, "layers": [
			{"wave": NOISE, "filter": LP, "cutoff": 1800.0, "tremolo": 0.3, "tremolo_rate": 0.889},
			{"wave": NOISE, "filter": BP, "cutoff": 600.0, "tremolo": 0.5, "tremolo_rate": 2.22, "volume": 0.5},
		]},
		{"id": &"plough", "loop": true, "volume_db": -15.0, "max_voices": 1, "layers": [
			# Water heaving against the bow + trash knocking about.
			{"wave": RUMBLE, "filter": LP, "cutoff": 700.0, "tremolo": 0.3, "tremolo_rate": 1.33},
			{"wave": NOISE, "filter": BP, "cutoff": 1400.0, "resonance": 0.4, "tremolo": 0.8, "tremolo_rate": 9.33, "volume": 0.4},
		]},
		# Fireworks (the ending, Phase 9): a rising whistle, then a soft thud, a
		# bright crack and a long crackle.
		{"id": &"firework_launch", "volume_db": -15.0, "pitch_random": 3.0, "max_voices": 3, "min_gap": 0.15,
				"positional": true, "near_distance": 35.0, "far_distance": 260.0, "layers": [
			{"wave": SINE, "frequency": 620.0, "frequency_end": 1750.0, "vibrato": 0.35, "vibrato_rate": 13.0, "noise_mix": 0.12, "attack": 0.04, "hold": 0.45, "decay": 0.35, "volume": 0.45},
			{"wave": NOISE, "filter": BP, "cutoff": 1200.0, "cutoff_end": 4200.0, "resonance": 0.3, "attack": 0.02, "hold": 0.3, "decay": 0.5, "volume": 0.5},
			{"wave": SINE, "frequency": 140.0, "frequency_end": 60.0, "attack": 0.002, "decay": 0.12},
		]},
		{"id": &"firework_boom", "volume_db": -7.0, "pitch_random": 4.0, "max_voices": 5, "min_gap": 0.05,
				"positional": true, "near_distance": 35.0, "far_distance": 260.0, "layers": [
			{"wave": SINE, "frequency": 110.0, "frequency_end": 38.0, "attack": 0.002, "hold": 0.03, "decay": 0.4},
			{"wave": RUMBLE, "filter": LP, "cutoff": 1400.0, "cutoff_end": 160.0, "attack": 0.002, "decay": 0.8, "volume": 0.9},
			{"wave": NOISE, "filter": LP, "cutoff": 8000.0, "cutoff_end": 900.0, "attack": 0.001, "decay": 0.16, "volume": 0.6},
			{"wave": NOISE, "filter": HP, "cutoff": 5200.0, "attack": 0.05, "hold": 0.25, "decay": 1.1, "tremolo": 0.95, "tremolo_rate": 31.0, "volume": 0.2, "start": 0.28},
		]},
		{"id": &"charge_launch", "volume_db": -6.0, "pitch_random": 2.0, "max_voices": 4, "min_gap": 0.06,
				"positional": true, "near_distance": 5.0, "far_distance": 70.0, "layers": [
			# A mortar's "THOOMP".
			{"wave": SINE, "frequency": 120.0, "frequency_end": 55.0, "attack": 0.002, "decay": 0.18},
			{"wave": NOISE, "filter": LP, "cutoff": 2500.0, "cutoff_end": 400.0, "attack": 0.002, "decay": 0.2, "volume": 0.7},
			{"wave": NOISE, "filter": HP, "cutoff": 3000.0, "attack": 0.001, "decay": 0.05, "volume": 0.3},
		]},
		{"id": &"charge_plop", "volume_db": -10.0, "pitch_random": 3.0, "max_voices": 4, "min_gap": 0.06,
				"positional": true, "near_distance": 5.0, "far_distance": 60.0, "layers": [
			{"wave": SINE, "frequency": 250.0, "frequency_end": 120.0, "attack": 0.002, "decay": 0.1, "volume": 0.8},
			{"wave": NOISE, "filter": LP, "cutoff": 3000.0, "attack": 0.003, "decay": 0.15, "volume": 0.6},
		]},
		{"id": &"charge_boom", "volume_db": -2.0, "pitch_random": 2.0, "max_voices": 4, "min_gap": 0.08,
				"positional": true, "near_distance": 10.0, "far_distance": 120.0, "layers": [
			# A deep underwater thump, a rumble, then the geyser and falling water.
			{"wave": SINE, "frequency": 55.0, "frequency_end": 28.0, "attack": 0.005, "decay": 1.2},
			{"wave": RUMBLE, "filter": LP, "cutoff": 400.0, "cutoff_end": 80.0, "attack": 0.01, "hold": 0.1, "decay": 1.4, "volume": 0.9, "drive": 0.5},
			{"wave": NOISE, "filter": LP, "cutoff": 5000.0, "cutoff_end": 800.0, "start": 0.25, "attack": 0.05, "decay": 1.0, "volume": 0.6},
			{"wave": NOISE, "filter": HP, "cutoff": 3000.0, "start": 0.6, "attack": 0.05, "decay": 0.9, "tremolo": 0.7, "tremolo_rate": 19.0, "volume": 0.25},
		]},
		{"id": &"whirlpool", "volume_db": -3.0, "max_voices": 1, "min_gap": 1.0,
				"positional": true, "near_distance": 12.0, "far_distance": 120.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 300.0, "cutoff_end": 900.0, "attack": 0.4, "hold": 2.0, "decay": 1.0, "tremolo": 0.4, "tremolo_rate": 3.0},
			{"wave": NOISE, "filter": BP, "cutoff": 400.0, "cutoff_end": 1600.0, "resonance": 0.4, "attack": 0.5, "hold": 1.8, "decay": 1.0, "tremolo": 0.3, "tremolo_rate": 5.0, "volume": 0.6},
			{"wave": SINE, "frequency": 180.0, "frequency_end": 700.0, "vibrato": 0.4, "vibrato_rate": 4.0, "attack": 0.6, "hold": 1.6, "decay": 1.0, "volume": 0.12},
			# The final gulp.
			{"wave": SINE, "frequency": 400.0, "frequency_end": 50.0, "glide_curve": 0.5, "start": 3.0, "attack": 0.01, "decay": 0.5, "volume": 0.6},
		]},
		{"id": &"laser_charge", "volume_db": -7.0, "max_voices": 1, "min_gap": 0.5, "layers": [
			{"wave": SINE, "frequency": 200.0, "frequency_end": 2400.0, "glide_curve": 2.0, "tremolo": 0.6, "tremolo_rate": 30.0, "attack": 0.3, "decay": 0.1, "volume": 0.6},
			{"wave": SAW, "frequency": 100.0, "frequency_end": 600.0, "filter": LP, "cutoff": 2000.0, "attack": 0.3, "decay": 0.1, "volume": 0.3},
		]},
		{"id": &"laser_burn", "volume_db": -3.0, "max_voices": 1, "min_gap": 0.5, "layers": [
			{"wave": SAW, "frequency": 82.0, "drive": 1.5, "filter": LP, "cutoff": 2500.0, "tremolo": 0.4, "tremolo_rate": 60.0, "attack": 0.01, "hold": 0.5, "decay": 0.2, "volume": 0.8},
			{"wave": NOISE, "filter": HP, "cutoff": 2000.0, "tremolo": 0.8, "tremolo_rate": 25.0, "attack": 0.01, "hold": 0.5, "decay": 0.2, "volume": 0.5},
			{"wave": SINE, "frequency": 3300.0, "vibrato": 0.3, "vibrato_rate": 13.0, "attack": 0.01, "hold": 0.5, "decay": 0.2, "volume": 0.2},
			{"wave": RUMBLE, "filter": LP, "cutoff": 200.0, "attack": 0.01, "hold": 0.5, "decay": 0.4, "volume": 0.6},
		]},
		{"id": &"sonar_ping", "volume_db": -7.0, "max_voices": 1, "min_gap": 0.5, "echo": 0.42, "echo_feedback": 0.45, "tail": 1.5, "layers": [
			{"wave": SINE, "frequency": 1320.0, "attack": 0.003, "decay": 1.2},
			{"wave": SINE, "frequency": 2640.0, "attack": 0.003, "decay": 0.3, "volume": 0.15},
		]},
		{"id": &"beacon_blip", "volume_db": -17.0, "max_voices": 4, "min_gap": 0.1,
				"positional": true, "near_distance": 20.0, "far_distance": 200.0, "layers": [
			{"wave": SINE, "frequency": 1760.0, "attack": 0.002, "decay": 0.25},
			{"wave": SINE, "frequency": 2637.0, "attack": 0.002, "decay": 0.15, "volume": 0.3},
		]},
		# ------------------------------------------------------------------
		# Rewards and tricks
		# ------------------------------------------------------------------
		{"id": &"combo_up", "volume_db": -15.0, "min_gap": 0.1, "layers": [
			{"wave": SQUARE, "duty": 0.25, "filter": LP, "cutoff": 4000.0, "frequency": 1046.5, "jump": 7.0, "jump_time": 0.06, "attack": 0.002, "decay": 0.18, "volume": 0.5},
			{"wave": SINE, "frequency": 2093.0, "jump": 7.0, "jump_time": 0.06, "attack": 0.002, "decay": 0.18, "volume": 0.4},
		]},
		{"id": &"crit", "volume_db": -8.0, "max_voices": 2, "min_gap": 0.1, "layers": [
			{"wave": SINE, "frequency": 2793.0, "attack": 0.001, "decay": 0.5, "volume": 0.8},
			{"wave": SINE, "frequency": 4186.0, "attack": 0.001, "decay": 0.3, "volume": 0.5},
			{"wave": NOISE, "filter": HP, "cutoff": 6000.0, "attack": 0.0005, "decay": 0.03, "volume": 0.8},
			{"wave": SINE, "frequency": 180.0, "frequency_end": 60.0, "attack": 0.001, "decay": 0.12, "volume": 0.6},
		]},
		{"id": &"duck_squeak", "volume_db": -8.0, "max_voices": 2, "min_gap": 0.2, "layers": [
			# A rubber duck: a nasal buzz with a fast wobble, squeezed twice.
			{"wave": SQUARE, "duty": 0.2, "frequency": 900.0, "frequency_end": 1150.0, "glide_curve": 0.5, "vibrato": 0.4, "vibrato_rate": 18.0,
					"filter": BP, "cutoff": 1400.0, "resonance": 0.5, "noise_mix": 0.15, "attack": 0.01, "hold": 0.08, "decay": 0.1},
			{"wave": SQUARE, "duty": 0.2, "frequency": 1000.0, "frequency_end": 1250.0, "glide_curve": 0.5, "vibrato": 0.4, "vibrato_rate": 18.0,
					"filter": BP, "cutoff": 1500.0, "resonance": 0.5, "noise_mix": 0.15, "start": 0.22, "attack": 0.01, "hold": 0.08, "decay": 0.12},
		]},
		{"id": &"jackpot", "volume_db": -4.0, "max_voices": 1, "min_gap": 0.5, "layers": [
			{"wave": SQUARE, "duty": 0.2, "frequency": 900.0, "frequency_end": 1150.0, "glide_curve": 0.5, "vibrato": 0.4, "vibrato_rate": 18.0,
					"filter": BP, "cutoff": 1400.0, "resonance": 0.5, "attack": 0.01, "hold": 0.08, "decay": 0.1, "volume": 0.7},
			# A sparkling run up (G B D G).
			{"wave": SINE, "frequency": 1568.0, "start": 0.2, "attack": 0.002, "decay": 0.25, "volume": 0.5},
			{"wave": SINE, "frequency": 1975.5, "start": 0.27, "attack": 0.002, "decay": 0.25, "volume": 0.5},
			{"wave": SINE, "frequency": 2349.3, "start": 0.34, "attack": 0.002, "decay": 0.3, "volume": 0.5},
			{"wave": SINE, "frequency": 3136.0, "start": 0.41, "attack": 0.002, "decay": 0.7, "volume": 0.5},
			{"wave": NOISE, "filter": HP, "cutoff": 7000.0, "start": 0.2, "attack": 0.01, "decay": 0.8, "tremolo": 0.8, "tremolo_rate": 21.0, "volume": 0.25},
		]},
		{"id": &"perk_whoosh", "volume_db": -10.0, "max_voices": 2, "min_gap": 0.2, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 300.0, "cutoff_end": 2000.0, "resonance": 0.3, "attack": 0.05, "decay": 0.4},
			{"wave": SINE, "frequency": 300.0, "frequency_end": 1200.0, "attack": 0.02, "decay": 0.3, "volume": 0.2},
		]},
		{"id": &"confetti_pop", "volume_db": -10.0, "max_voices": 2, "min_gap": 0.1, "layers": [
			{"wave": NOISE, "filter": HP, "cutoff": 2000.0, "attack": 0.0005, "decay": 0.06},
			{"wave": SINE, "frequency": 600.0, "frequency_end": 1400.0, "attack": 0.001, "decay": 0.05, "volume": 0.6},
			{"wave": NOISE, "filter": HP, "cutoff": 6000.0, "start": 0.05, "attack": 0.01, "decay": 0.5, "tremolo": 0.9, "tremolo_rate": 31.0, "volume": 0.25},
		]},
		{"id": &"banner_slam", "volume_db": -5.0, "max_voices": 1, "min_gap": 0.3, "layers": [
			{"wave": SINE, "frequency": 80.0, "frequency_end": 40.0, "attack": 0.002, "decay": 0.4},
			{"wave": RUMBLE, "filter": LP, "cutoff": 300.0, "attack": 0.002, "decay": 0.4, "volume": 0.6},
			# A cymbal crash: high hiss with a long tail.
			{"wave": NOISE, "filter": HP, "cutoff": 4000.0, "attack": 0.001, "decay": 1.0, "volume": 0.35},
			{"wave": SINE, "frequency": 3200.0, "attack": 0.001, "decay": 0.8, "volume": 0.08},
		]},
		{"id": &"fanfare", "volume_db": -5.0, "max_voices": 1, "min_gap": 1.0, "echo": 0.24, "echo_feedback": 0.2, "tail": 0.5, "layers": [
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
		{"id": &"win_jingle", "volume_db": -4.0, "max_voices": 1, "min_gap": 2.0, "echo": 0.3, "echo_feedback": 0.25, "tail": 0.8, "layers": [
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
		{"id": &"cymbal", "volume_db": -11.0, "max_voices": 2, "min_gap": 0.2, "layers": [
			{"wave": NOISE, "filter": HP, "cutoff": 3500.0, "resonance": 0.1, "attack": 0.001, "decay": 1.6},
			{"wave": NOISE, "filter": BP, "cutoff": 6000.0, "resonance": 0.5, "attack": 0.001, "decay": 0.8, "volume": 0.4},
		]},
		# ------------------------------------------------------------------
		# Sea life (at the animals)
		# ------------------------------------------------------------------
		{"id": &"gull", "volume_db": -13.0, "pitch_random": 3.0, "max_voices": 3, "min_gap": 1.5,
				"positional": true, "near_distance": 8.0, "far_distance": 90.0, "layers": [
			# "Kyaa-kyaa-kyaa": a nasal falling cry, repeated, gapped by the tremolo.
			{"wave": SAW, "frequency": 1500.0, "frequency_end": 1050.0, "glide_curve": 0.7, "repeat": 0.24, "filter": BP, "cutoff": 1700.0,
					"resonance": 0.6, "vibrato": 0.3, "vibrato_rate": 25.0, "tremolo": 0.95, "tremolo_rate": 4.17, "noise_mix": 0.08,
					"attack": 0.02, "hold": 0.45, "decay": 0.15},
			{"wave": SQUARE, "duty": 0.15, "frequency": 1500.0, "frequency_end": 1050.0, "glide_curve": 0.7, "repeat": 0.24, "filter": BP,
					"cutoff": 2600.0, "resonance": 0.5, "tremolo": 0.95, "tremolo_rate": 4.17, "attack": 0.02, "hold": 0.45, "decay": 0.15, "volume": 0.3},
		]},
		{"id": &"whale_song", "volume_db": -6.0, "pitch_random": 2.0, "max_voices": 1, "min_gap": 8.0, "echo": 0.38, "echo_feedback": 0.4, "tail": 1.5,
				"positional": true, "near_distance": 20.0, "far_distance": 200.0, "layers": [
			{"wave": SINE, "frequency": 220.0, "frequency_end": 420.0, "glide_curve": 1.5, "vibrato": 0.25, "vibrato_rate": 3.0, "attack": 0.4, "hold": 0.8, "decay": 0.9},
			{"wave": SINE, "frequency": 440.0, "frequency_end": 840.0, "glide_curve": 1.5, "vibrato": 0.25, "vibrato_rate": 3.0, "attack": 0.4, "hold": 0.8, "decay": 0.9, "volume": 0.25},
			{"wave": SINE, "frequency": 300.0, "frequency_end": 160.0, "vibrato": 0.3, "vibrato_rate": 2.5, "start": 1.6, "attack": 0.3, "hold": 0.6, "decay": 0.8, "volume": 0.8},
		]},
		{"id": &"dolphin", "volume_db": -13.0, "pitch_random": 2.0, "max_voices": 2, "min_gap": 2.0,
				"positional": true, "near_distance": 6.0, "far_distance": 60.0, "layers": [
			{"wave": SINE, "frequency": 5200.0, "frequency_end": 8800.0, "glide_curve": 0.6, "repeat": 0.18, "vibrato": 0.4, "vibrato_rate": 9.0,
					"tremolo": 0.6, "tremolo_rate": 5.5, "attack": 0.01, "hold": 0.5, "decay": 0.1, "volume": 0.6},
			# Clicks.
			{"wave": NOISE, "filter": HP, "cutoff": 3000.0, "tremolo": 1.0, "tremolo_rate": 45.0, "start": 0.6, "attack": 0.005, "hold": 0.3, "decay": 0.05, "volume": 0.5},
		]},
		{"id": &"orca", "volume_db": -11.0, "pitch_random": 2.0, "max_voices": 2, "min_gap": 3.0,
				"positional": true, "near_distance": 8.0, "far_distance": 90.0, "layers": [
			{"wave": SAW, "frequency": 1300.0, "frequency_end": 900.0, "filter": BP, "cutoff": 1500.0, "resonance": 0.5, "vibrato": 0.2, "vibrato_rate": 7.0,
					"attack": 0.05, "hold": 0.2, "decay": 0.3},
			{"wave": SINE, "frequency": 2600.0, "frequency_end": 1800.0, "attack": 0.05, "hold": 0.2, "decay": 0.3, "volume": 0.2},
			{"wave": SAW, "frequency": 1000.0, "frequency_end": 1400.0, "filter": BP, "cutoff": 1500.0, "resonance": 0.5, "vibrato": 0.2, "vibrato_rate": 7.0,
					"start": 0.55, "attack": 0.05, "hold": 0.15, "decay": 0.3, "volume": 0.8},
		]},
		{"id": &"fish_flip", "volume_db": -19.0, "pitch_random": 4.0, "max_voices": 3, "min_gap": 0.3,
				"positional": true, "near_distance": 3.0, "far_distance": 30.0, "layers": [
			{"wave": NOISE, "filter": LP, "cutoff": 5000.0, "cutoff_end": 1500.0, "attack": 0.002, "decay": 0.1},
			{"wave": SINE, "frequency": 500.0, "frequency_end": 900.0, "attack": 0.001, "decay": 0.03, "volume": 0.4},
		]},
		{"id": &"breach", "volume_db": -3.0, "max_voices": 2, "min_gap": 0.5,
				"positional": true, "near_distance": 15.0, "far_distance": 150.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 1500.0, "cutoff_end": 150.0, "attack": 0.02, "hold": 0.2, "decay": 1.6},
			{"wave": NOISE, "filter": LP, "cutoff": 9000.0, "cutoff_end": 1000.0, "attack": 0.01, "decay": 1.2, "volume": 0.8},
			{"wave": NOISE, "filter": HP, "cutoff": 3500.0, "start": 0.4, "attack": 0.05, "decay": 1.5, "tremolo": 0.7, "tremolo_rate": 17.0, "volume": 0.3},
		]},
		# ------------------------------------------------------------------
		# Sea sounds the ambience scatters around
		# ------------------------------------------------------------------
		{"id": &"buoy_bell", "volume_db": -17.0, "pitch_random": 1.0, "max_voices": 1, "min_gap": 4.0, "echo": 0.5, "echo_feedback": 0.2, "tail": 1.0,
				"positional": true, "near_distance": 30.0, "far_distance": 250.0, "layers": [
			{"wave": SINE, "frequency": 587.3, "attack": 0.001, "decay": 2.5},
			{"wave": SINE, "frequency": 1408.0, "attack": 0.001, "decay": 1.5, "volume": 0.5},
			{"wave": SINE, "frequency": 3464.0, "attack": 0.001, "decay": 0.6, "volume": 0.25},
			{"wave": NOISE, "filter": HP, "cutoff": 4000.0, "attack": 0.0005, "decay": 0.02, "volume": 0.3},
		]},
		{"id": &"hull_slap", "volume_db": -19.0, "pitch_random": 3.0, "max_voices": 3, "min_gap": 0.25,
				"positional": true, "near_distance": 4.0, "far_distance": 30.0, "layers": [
			{"wave": NOISE, "filter": LP, "cutoff": 900.0, "attack": 0.01, "decay": 0.12},
			{"wave": SINE, "frequency": 140.0, "frequency_end": 90.0, "attack": 0.003, "decay": 0.06, "volume": 0.5},
		]},
		{"id": &"trash_knock", "volume_db": -23.0, "pitch_random": 6.0, "max_voices": 6, "min_gap": 0.05,
				"positional": true, "near_distance": 3.0, "far_distance": 25.0, "layers": [
			# Floating junk bumping together.
			{"wave": TRI, "frequency": 700.0, "frequency_end": 500.0, "attack": 0.001, "decay": 0.04},
			{"wave": NOISE, "filter": BP, "cutoff": 1600.0, "resonance": 0.6, "attack": 0.001, "decay": 0.02, "volume": 0.6},
		]},
		# ------------------------------------------------------------------
		# Chat events (Phase 8 uses these)
		# ------------------------------------------------------------------
		{"id": &"meteor_whoosh", "volume_db": -6.0, "max_voices": 2, "min_gap": 0.3, "layers": [
			{"wave": NOISE, "filter": BP, "cutoff": 3000.0, "cutoff_end": 300.0, "resonance": 0.4, "attack": 0.8, "decay": 0.3},
			{"wave": SINE, "frequency": 2400.0, "frequency_end": 200.0, "glide_curve": 1.5, "attack": 0.8, "decay": 0.2, "volume": 0.2},
			{"wave": RUMBLE, "filter": LP, "cutoff": 200.0, "cutoff_end": 600.0, "attack": 0.9, "decay": 0.2, "volume": 0.6},
		]},
		{"id": &"meteor_boom", "volume_db": -1.0, "max_voices": 2, "min_gap": 0.3,
				"positional": true, "near_distance": 15.0, "far_distance": 200.0, "layers": [
			{"wave": SINE, "frequency": 70.0, "frequency_end": 30.0, "attack": 0.002, "decay": 1.0},
			{"wave": NOISE, "filter": LP, "cutoff": 6000.0, "cutoff_end": 400.0, "attack": 0.002, "decay": 1.3, "drive": 1.0},
			{"wave": RUMBLE, "filter": LP, "cutoff": 300.0, "attack": 0.01, "decay": 2.0, "volume": 0.8},
			{"wave": NOISE, "filter": HP, "cutoff": 2500.0, "start": 0.3, "attack": 0.05, "decay": 1.2, "tremolo": 0.8, "tremolo_rate": 13.0, "volume": 0.3},
		]},
		{"id": &"tornado", "loop": true, "volume_db": -6.0, "max_voices": 1,
				"positional": true, "near_distance": 15.0, "far_distance": 150.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 600.0, "tremolo": 0.4, "tremolo_rate": 1.78},
			{"wave": NOISE, "filter": BP, "cutoff": 700.0, "resonance": 0.6, "tremolo": 0.5, "tremolo_rate": 0.889, "volume": 0.6},
			{"wave": SINE, "frequency": 340.0, "vibrato": 1.2, "vibrato_rate": 0.889, "volume": 0.08},
		]},
		# ------------------------------------------------------------------
		# Phase 8: chat events
		# ------------------------------------------------------------------
		{"id": &"alert_help", "volume_db": -7.0, "max_voices": 1, "min_gap": 0.4, "echo": 0.18, "echo_feedback": 0.25, "tail": 0.5, "layers": [
			# A bright "ta-da" arpeggio up G major with a sparkle on top.
			{"wave": TRI, "frequency": 784.0, "attack": 0.004, "decay": 0.25, "volume": 0.7},
			{"wave": TRI, "frequency": 987.8, "start": 0.07, "attack": 0.004, "decay": 0.25, "volume": 0.7},
			{"wave": TRI, "frequency": 1174.7, "start": 0.14, "attack": 0.004, "decay": 0.3, "volume": 0.7},
			{"wave": TRI, "frequency": 1568.0, "start": 0.21, "attack": 0.004, "hold": 0.1, "decay": 0.5, "volume": 0.8},
			{"wave": NOISE, "filter": HP, "cutoff": 7000.0, "start": 0.21, "attack": 0.01, "decay": 0.5, "tremolo": 0.9, "tremolo_rate": 29.0, "volume": 0.2},
		]},
		{"id": &"alert_sabotage", "volume_db": -6.0, "max_voices": 1, "min_gap": 0.4, "layers": [
			# A cartoon "uh-oh": two buzzy notes sliding down.
			{"wave": SQUARE, "duty": 0.35, "frequency": 330.0, "frequency_end": 311.0, "filter": LP, "cutoff": 1800.0, "attack": 0.01, "hold": 0.12, "decay": 0.08, "vibrato": 0.1, "vibrato_rate": 9.0},
			{"wave": SQUARE, "duty": 0.35, "frequency": 247.0, "frequency_end": 196.0, "glide_curve": 0.7, "filter": LP, "cutoff": 1500.0, "start": 0.24, "attack": 0.01, "hold": 0.25, "decay": 0.25, "vibrato": 0.2, "vibrato_rate": 7.0},
			{"wave": SAW, "frequency": 123.5, "frequency_end": 98.0, "filter": LP, "cutoff": 700.0, "start": 0.24, "attack": 0.02, "hold": 0.25, "decay": 0.25, "volume": 0.4},
		]},
		{"id": &"bomb_whistle", "volume_db": -9.0, "max_voices": 2, "min_gap": 0.3,
				"positional": true, "near_distance": 15.0, "far_distance": 160.0, "layers": [
			# The classic falling-bomb whistle.
			{"wave": SINE, "frequency": 2200.0, "frequency_end": 600.0, "glide_curve": 0.8, "vibrato": 0.05, "vibrato_rate": 11.0, "attack": 0.05, "hold": 0.8, "decay": 0.15},
			{"wave": NOISE, "filter": BP, "cutoff": 2400.0, "cutoff_end": 700.0, "resonance": 0.5, "attack": 0.1, "hold": 0.7, "decay": 0.15, "volume": 0.25},
		]},
		{"id": &"bubble_boom", "volume_db": -4.0, "max_voices": 2, "min_gap": 0.2,
				"positional": true, "near_distance": 12.0, "far_distance": 160.0, "layers": [
			# A soft boom, then a fizz of bubbles popping upward.
			{"wave": SINE, "frequency": 90.0, "frequency_end": 40.0, "attack": 0.003, "decay": 0.6},
			{"wave": NOISE, "filter": LP, "cutoff": 3000.0, "cutoff_end": 300.0, "attack": 0.003, "decay": 0.5, "volume": 0.6},
			{"wave": SINE, "frequency": 400.0, "frequency_end": 1400.0, "glide_curve": 0.4, "start": 0.1, "attack": 0.01, "hold": 0.6, "decay": 0.4, "tremolo": 1.0, "tremolo_rate": 17.0, "volume": 0.3},
			{"wave": SINE, "frequency": 650.0, "frequency_end": 1900.0, "glide_curve": 0.4, "start": 0.18, "attack": 0.01, "hold": 0.5, "decay": 0.4, "tremolo": 1.0, "tremolo_rate": 23.0, "volume": 0.25},
		]},
		{"id": &"whale_gulp", "volume_db": -5.0, "pitch_random": 2.0, "max_voices": 2, "min_gap": 0.4,
				"positional": true, "near_distance": 12.0, "far_distance": 140.0, "layers": [
			# A huge watery GULP.
			{"wave": SINE, "frequency": 210.0, "frequency_end": 55.0, "glide_curve": 0.6, "attack": 0.01, "hold": 0.08, "decay": 0.35},
			{"wave": NOISE, "filter": LP, "cutoff": 1400.0, "cutoff_end": 200.0, "attack": 0.01, "decay": 0.4, "volume": 0.5},
			{"wave": SINE, "frequency": 120.0, "frequency_end": 300.0, "start": 0.22, "attack": 0.01, "decay": 0.15, "volume": 0.35},
		]},
		{"id": &"tsunami_roar", "loop": true, "volume_db": -3.0, "max_voices": 1,
				"positional": true, "near_distance": 25.0, "far_distance": 260.0, "layers": [
			{"wave": RUMBLE, "filter": LP, "cutoff": 500.0, "tremolo": 0.3, "tremolo_rate": 0.889},
			{"wave": NOISE, "filter": LP, "cutoff": 2200.0, "tremolo": 0.35, "tremolo_rate": 1.78, "volume": 0.7},
			{"wave": NOISE, "filter": HP, "cutoff": 5000.0, "tremolo": 0.6, "tremolo_rate": 3.56, "volume": 0.2},
		]},
		{"id": &"seaplane", "loop": true, "volume_db": -9.0, "max_voices": 1,
				"positional": true, "near_distance": 12.0, "far_distance": 180.0, "layers": [
			# A little propeller engine: a buzzy drone chopped by the blades.
			{"wave": SAW, "frequency": 92.0, "filter": LP, "cutoff": 1200.0, "tremolo": 0.5, "tremolo_rate": 28.0, "drive": 0.4},
			{"wave": SQUARE, "duty": 0.3, "frequency": 184.0, "filter": LP, "cutoff": 900.0, "tremolo": 0.5, "tremolo_rate": 28.0, "volume": 0.35},
			{"wave": NOISE, "filter": BP, "cutoff": 1600.0, "resonance": 0.3, "tremolo": 0.6, "tremolo_rate": 28.0, "volume": 0.25},
		]},
		{"id": &"truck_crash", "volume_db": -2.0, "max_voices": 1, "min_gap": 0.5,
				"positional": true, "near_distance": 15.0, "far_distance": 200.0, "layers": [
			# Splash + crunching metal + a clang that rings on.
			{"wave": SINE, "frequency": 75.0, "frequency_end": 35.0, "attack": 0.002, "decay": 0.8},
			{"wave": NOISE, "filter": LP, "cutoff": 8000.0, "cutoff_end": 600.0, "attack": 0.002, "decay": 0.9, "drive": 0.8},
			{"wave": SQUARE, "duty": 0.2, "frequency": 233.0, "frequency_end": 180.0, "filter": BP, "cutoff": 1600.0, "resonance": 0.5, "attack": 0.002, "decay": 0.6, "drive": 0.6, "volume": 0.4},
			{"wave": TRI, "frequency": 1245.0, "start": 0.05, "attack": 0.001, "decay": 1.2, "vibrato": 0.3, "vibrato_rate": 6.0, "volume": 0.2},
			{"wave": NOISE, "filter": HP, "cutoff": 3000.0, "start": 0.2, "attack": 0.02, "decay": 0.8, "tremolo": 0.9, "tremolo_rate": 19.0, "volume": 0.3},
		]},
		{"id": &"cargo_horn", "volume_db": -4.0, "max_voices": 1, "min_gap": 2.0, "echo": 0.45, "echo_feedback": 0.3, "tail": 1.4,
				"positional": true, "near_distance": 40.0, "far_distance": 400.0, "layers": [
			# A ship's foghorn: two deep notes a fifth apart, long and buzzy.
			{"wave": SAW, "frequency": 65.4, "vibrato": 0.03, "vibrato_rate": 4.0, "filter": LP, "cutoff": 600.0, "attack": 0.15, "hold": 1.8, "decay": 0.7, "drive": 0.4},
			{"wave": SAW, "frequency": 98.0, "vibrato": 0.03, "vibrato_rate": 4.3, "filter": LP, "cutoff": 700.0, "attack": 0.15, "hold": 1.8, "decay": 0.7, "volume": 0.7, "drive": 0.4},
			{"wave": SQUARE, "duty": 0.45, "frequency": 130.8, "filter": LP, "cutoff": 500.0, "attack": 0.2, "hold": 1.7, "decay": 0.7, "volume": 0.3},
		]},
		{"id": &"shield_up", "volume_db": -10.0, "max_voices": 1, "min_gap": 1.0, "layers": [
			# The Chat Shield is charged: a shimmering rise.
			{"wave": SINE, "frequency": 523.3, "frequency_end": 1046.5, "glide_curve": 0.5, "attack": 0.02, "hold": 0.15, "decay": 0.4, "tremolo": 0.4, "tremolo_rate": 18.0},
			{"wave": TRI, "frequency": 1568.0, "start": 0.15, "attack": 0.01, "decay": 0.5, "volume": 0.4},
		]},
		{"id": &"shield_block", "volume_db": -4.0, "max_voices": 1, "min_gap": 0.4, "echo": 0.2, "echo_feedback": 0.3, "tail": 0.5, "layers": [
			# A big springy "BWOING" as the sabotage bounces off.
			{"wave": SINE, "frequency": 180.0, "frequency_end": 720.0, "glide_curve": 0.4, "vibrato": 0.6, "vibrato_rate": 14.0, "attack": 0.003, "hold": 0.15, "decay": 0.6},
			{"wave": TRI, "frequency": 360.0, "frequency_end": 1440.0, "glide_curve": 0.4, "vibrato": 0.6, "vibrato_rate": 14.0, "attack": 0.003, "hold": 0.15, "decay": 0.6, "volume": 0.4},
			{"wave": NOISE, "filter": HP, "cutoff": 3000.0, "attack": 0.001, "decay": 0.2, "volume": 0.4},
		]},
		{"id": &"sea_parts", "volume_db": -5.0, "max_voices": 1, "min_gap": 1.0, "echo": 0.3, "echo_feedback": 0.3, "tail": 1.0, "layers": [
			# A rushing whoosh and a rising "aaah".
			{"wave": NOISE, "filter": BP, "cutoff": 300.0, "cutoff_end": 3000.0, "resonance": 0.3, "attack": 0.3, "hold": 0.5, "decay": 0.8},
			{"wave": SAW, "frequency": 293.7, "frequency_end": 392.0, "filter": LP, "cutoff": 1500.0, "vibrato": 0.2, "vibrato_rate": 5.0, "attack": 0.4, "hold": 0.6, "decay": 0.8, "volume": 0.3},
			{"wave": SAW, "frequency": 370.0, "frequency_end": 493.9, "filter": LP, "cutoff": 1500.0, "vibrato": 0.2, "vibrato_rate": 5.3, "attack": 0.4, "hold": 0.6, "decay": 0.8, "volume": 0.25},
		]},
	]


## The band's instruments for res://data/audio/music.tres (MusicDef).
static func music() -> MusicDef:
	var m := MusicDef.new()
	# A plucked string (mandolin-ish): bright, rings about a second.
	m.pluck = _layer({"wave": PLUCK, "brightness": 0.62, "attack": 0.001, "decay": 1.1, "release": 0.05})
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
	return m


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
