class_name SoundLayer
extends Resource
## One voice of a synthesized sound effect (Phase 7, spec section 16).
##
## A SoundDef stacks one or more layers (say, a low thud + a metal ring + a
## puff of noise = a "clunk"). Synth turns them into audio when the game
## starts: no sound files, every sound is made from these numbers.
##
## Words used below:
##   * seconds for every time, Hz for pitch (cycles per second; 440 = the A
##     above middle C, double it = one octave up)
##   * semitones for musical steps (12 = one octave)

## The basic tone:
##   SINE = pure and soft (whistles, bells), TRIANGLE = soft but a bit hollow,
##   SAW = bright and buzzy (brass, motors), SQUARE = hollow and retro (beeps),
##   NOISE = hiss (splashes, wind, steam), RUMBLE = deep noise (waves, booms),
##   PLUCK = a plucked string (each note rings out and fades by itself).
enum Wave { SINE, TRIANGLE, SAW, SQUARE, NOISE, RUMBLE, PLUCK }
## Tone shaping: LOW_PASS keeps the lows (muffled), HIGH_PASS keeps the highs
## (thin, airy), BAND_PASS keeps a band around the cutoff (nasal, whistly).
enum Filter { NONE, LOW_PASS, HIGH_PASS, BAND_PASS }

@export var wave: Wave = Wave.SINE
## When this layer starts, counted from the start of the whole sound.
@export var start: float = 0.0
## How loud this layer is next to the others (1 = full).
@export_range(0.0, 2.0, 0.01) var volume: float = 1.0

@export_group("Pitch")
## Starting pitch (Hz). For NOISE / RUMBLE it does nothing (use the filter).
@export var frequency: float = 440.0
## The pitch it glides to by the end of the layer (or of each repeat).
## 0 = stays at `frequency`.
@export var frequency_end: float = 0.0
## Shape of the glide: 1 = even, under 1 = most of the move happens early,
## over 1 = most of it happens late.
@export var glide_curve: float = 1.0
## After `jump_time` seconds the pitch jumps this many semitones (a coin's
## "ka-CHING" is a jump of +5 or +7).
@export var jump: float = 0.0
@export var jump_time: float = 0.0
## Restart the glide and the jump every this many seconds (chirps, trills,
## a seagull's "kya-kya-kya"). 0 = never.
@export var repeat: float = 0.0
## Wobble the pitch up and down by this many semitones (a singing wobble).
@export var vibrato: float = 0.0
## Wobbles per second.
@export var vibrato_rate: float = 6.0

@export_group("Loudness over time")
## Seconds to fade in from silence (tiny = a click, long = a swell).
@export var attack: float = 0.005
## Seconds at full volume.
@export var hold: float = 0.0
## Seconds to fall from full volume down to `sustain_level`.
@export var decay: float = 0.15
## The level it settles at after the decay (0 = it fades right out).
@export_range(0.0, 1.0, 0.01) var sustain_level: float = 0.0
## Seconds it stays at the sustain level.
@export var sustain: float = 0.0
## Seconds to fade to silence at the end.
@export var release: float = 0.03
## Pulse the volume up and down: depth (0 = off, 1 = all the way to silence)...
@export_range(0.0, 1.0, 0.01) var tremolo: float = 0.0
## ...and pulses per second (fast = a buzz or a rattle).
@export var tremolo_rate: float = 8.0

@export_group("Color")
## SQUARE only: share of each cycle spent "up" (0.5 = hollow, 0.12 = nasal).
@export_range(0.02, 0.98, 0.01) var duty: float = 0.5
## Mix some hiss into the tone (0 = clean, 1 = all hiss). Breathy whistles, grit.
@export_range(0.0, 1.0, 0.01) var noise_mix: float = 0.0
@export var filter: Filter = Filter.NONE
## Filter cutoff (Hz) at the start of the layer...
@export var cutoff: float = 2000.0
## ...and where it sweeps to by the end (0 = stays put). A sweep down sounds
## like something moving away or sinking; a sweep up, like a "whoosh" rising.
@export var cutoff_end: float = 0.0
## How much the filter rings around its cutoff (0 = smooth, 1 = whistly).
@export_range(0.0, 1.0, 0.01) var resonance: float = 0.2
## Soft distortion (0 = clean, 1 = crunchy, 3 = fuzzy).
@export_range(0.0, 4.0, 0.01) var drive: float = 0.0
## Lo-fi: hold each sample this many times per second (0 = off). 4000 = crunchy.
@export var crush: float = 0.0
## PLUCK only: 0 = dull (a muted thump), 1 = bright (a ringing string).
@export_range(0.0, 1.0, 0.01) var brightness: float = 0.5


## Seconds this layer lasts, from its own start.
func duration() -> float:
	return attack + hold + decay + sustain + release


## Seconds from the start of the sound to the end of this layer.
func end_time() -> float:
	return start + duration()
