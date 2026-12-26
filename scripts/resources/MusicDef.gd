class_name MusicDef
extends Resource
## The music (Phase 7, spec section 16): res://data/audio/music.tres.
##
## An upbeat sea shanty that writes itself (ShantyComposer) and is played
## live (MusicEngine) by a little band: an accordion-ish squeezebox, a bass,
## a plucked string melody, a stomp-and-clap kit and a fiddle. It starts with
## just the squeezebox and bass and gains a player at each cleaning step.
##
## Pitches are MIDI note numbers (60 = middle C, 67 = the G above it, +12 =
## an octave up).

@export_group("Tunes")
## The song book. The first tune opens every voyage; after that the band picks
## one it hasn't played lately (night tunes after dark, the others by day).
@export var songs: Array[ShantyDef] = []
## Seconds of only waves between two tunes.
@export var song_gap: float = 5.0
## The home note of the win dance (55 = G); it also sets how low the bass goes.
@export var key_root: int = 55
## Night tunes are sung this many semitones lower.
@export_range(0, 12) var night_lower: int = 7
## The melody stays between these two notes.
@export var melody_low: int = 64
@export var melody_high: int = 86
## The fiddle's line stays between these.
@export var fiddle_low: int = 74
@export var fiddle_high: int = 93

@export_group("Band members")
## % cleaned at which each player joins: [plucked melody, drums, fiddle].
## (The squeezebox and bass play from the start.)
@export var join_percent: PackedFloat32Array = PackedFloat32Array([25.0, 50.0, 75.0])
## Seconds a new player takes to fade in.
@export var join_fade: float = 6.0
## Each player's loudness (0..1).
@export_range(0.0, 1.0, 0.01) var squeezebox_volume: float = 0.3
@export_range(0.0, 1.0, 0.01) var bass_volume: float = 0.55
@export_range(0.0, 1.0, 0.01) var melody_volume: float = 0.5
@export_range(0.0, 1.0, 0.01) var drums_volume: float = 0.5
@export_range(0.0, 1.0, 0.01) var fiddle_volume: float = 0.3
## The whole band's loudness (0..1), before the Music volume setting.
@export_range(0.0, 1.0, 0.01) var band_volume: float = 0.6

@export_group("Squeezebox (accordion pad)")
## Its tone: higher = brighter and reedier (Hz).
@export var squeeze_cutoff: float = 1400.0
## Its two reeds are this far out of tune with each other (cents; 100 = a
## semitone). A little = the warm "wobbly" accordion sound.
@export var squeeze_detune: float = 9.0
## The bellows pulse: depth (0..1). It pulses on every quick step, giving the
## "oom-pah-pah" swing even before the drums join.
@export_range(0.0, 1.0, 0.01) var squeeze_pulse: float = 0.35

@export_group("Fiddle")
@export var fiddle_cutoff: float = 2600.0
## Vibrato: how far (semitones) and how fast; it creeps in after
## fiddle_vibrato_delay seconds on a held note.
@export var fiddle_vibrato: float = 0.25
@export var fiddle_vibrato_rate: float = 5.5
@export var fiddle_vibrato_delay: float = 0.18
## Seconds it slides between notes.
@export var fiddle_glide: float = 0.03

@export_group("Instrument sounds")
## The plucked melody (one note; it's made at every pitch it needs).
@export var pluck: SoundLayer
## ...and the soft harp that takes over in the night tunes.
@export var soft_pluck: SoundLayer
## The bass (one note, made at every pitch).
@export var bass: SoundLayer
## The drum kit: a deck stomp, a hand clap, a shaker and a tambourine.
@export var stomp: SoundDef
@export var clap: SoundDef
@export var shaker: SoundDef
@export var tambourine: SoundDef

@export_group("Moods")
## While a menu is open the music dips by this much (0..1 of its volume)...
@export_range(0.0, 1.0, 0.01) var menu_level: float = 0.55
## ...and sounds muffled, as if from the next room (Hz).
@export var menu_cutoff: float = 1100.0
## During a milestone show the band drops back under the fanfare (0..1).
@export_range(0.0, 1.0, 0.01) var show_level: float = 0.45
## The band changes to its night tunes when it's this dark (0 day .. 1 night).
@export_range(0.0, 1.0, 0.01) var night_from: float = 0.6
## At night the drums play softer (0..1 of their volume).
@export_range(0.0, 1.0, 0.01) var night_drums: float = 0.6
## When the sea is 100% clean the band swells this much louder (0..1 extra).
@export_range(0.0, 1.0, 0.01) var win_swell: float = 0.25

@export_group("Win dance")
## The dance tune is in 4/4 at the dance's own tempo (WildlifeDef.dance_bpm)
## and written from this seed.
@export var dance_seed: int = 2026
