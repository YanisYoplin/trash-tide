class_name SoundDef
extends Resource
## One sound effect: its recordings (files in res://audio/sfx/) plus how the game
## plays it. Lives in res://data/audio/sound_bank.tres (made by
## tools/make_default_data.gd). To use a sound of your own, open the bank in
## the Inspector, find the sound and drop your .wav into its Clips.

## The name the game asks for (e.g. &"splash", &"coin").
@export var id: StringName = &""
## The finished sound files. More than one = "takes" of the same sound: each
## play picks another one, so it never sounds like a machine gun.
@export var clips: Array[AudioStreamWAV] = []
## True = the clips are the same sound on higher and higher notes, and the
## game climbs them (grab after grab, level after level).
@export var climbs: bool = false
## A climbing sound can have several versions of every note, so the same note
## never sounds quite the same twice. The clips are all the notes, then all of
## them again, and so on, this many times.
@export_range(1, 8) var variants: int = 1
## A synthesizer recipe instead (used only when there are no clips): Synth
## renders it when the game starts.
@export var layers: Array[SoundLayer] = []

@export_group("Playing it")
## Loudness when played (decibels: 0 = as made, -6 = about half as loud,
## +6 = about twice as loud). Every sound is made at the same peak level, so
## this is where sounds are balanced against each other.
@export_range(-40.0, 12.0, 0.5) var volume_db: float = 0.0
## Each play is randomly up to this many semitones higher or lower, so
## repeats don't sound like a machine gun.
@export var pitch_random: float = 0.0
## The most copies playing at once (a new one replaces the oldest).
@export_range(1, 32) var max_voices: int = 4
## Seconds before the same sound may start again (extra requests are skipped).
@export var min_gap: float = 0.03
## When it plays many times in a row, each repeat gets this many decibels
## quieter (up to four steps), and it recovers in about a second. Keeps a
## busy ship from turning into noise. 0 = always the same.
@export_range(0.0, 6.0, 0.1) var crowd_db: float = 0.0
## True = it plays at a spot in the world (louder when you're close, and
## from the left or right speaker depending on where it is).
@export var positional: bool = false
## 3D only: within this many meters it plays at full volume...
@export var near_distance: float = 6.0
## ...and beyond this many meters it can't be heard.
@export var far_distance: float = 70.0
## Loops forever (motors, hums, the vacuum) until the game stops it.
@export var loop: bool = false
## True = it's part of the sea, so the "Sea and wind" volume sets its loudness
## (instead of "Sound effects").
@export var ambient: bool = false

@export_group("Echo")
## Seconds between echoes (0 = no echo). Long = a big space; short = a pipe.
@export var echo: float = 0.0
## How much of each echo comes back (0..0.9).
@export_range(0.0, 0.9, 0.01) var echo_feedback: float = 0.35
## Extra seconds added after the last layer so the echo can ring out.
@export var tail: float = 0.0


## Seconds the sound lasts (the longest layer, plus the echo tail).
func length() -> float:
	var end: float = 0.0
	for layer: SoundLayer in layers:
		end = maxf(end, layer.end_time())
	return end + tail
