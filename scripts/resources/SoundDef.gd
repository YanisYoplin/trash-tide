class_name SoundDef
extends Resource
## One sound effect (Phase 7): a stack of SoundLayers plus how the game plays
## it. Lives in res://data/audio/sound_bank.tres (made by
## tools/make_default_data.gd); Synth renders it when the game starts.

## The name the game asks for (e.g. &"splash", &"coin").
@export var id: StringName = &""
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
## True = it plays at a spot in the world (louder when you're close, and
## from the left or right speaker depending on where it is).
@export var positional: bool = false
## 3D only: within this many meters it plays at full volume...
@export var near_distance: float = 6.0
## ...and beyond this many meters it can't be heard.
@export var far_distance: float = 70.0
## Loops forever (motors, hums, the vacuum) until the game stops it.
@export var loop: bool = false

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
