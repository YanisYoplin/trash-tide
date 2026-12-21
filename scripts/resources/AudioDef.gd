class_name AudioDef
extends Resource
## How the game plays sound (Phase 7): res://data/audio/audio.tres.
## The sounds themselves are in sound_bank.tres (SoundBankDef); the music's
## tunes in music.tres (MusicDef).

@export_group("Mixer")
## Flat (non-positional) sound effects that can play at once: menu clicks,
## coins, the plip... (a new one past this replaces the oldest).
@export_range(8, 128) var voices_2d: int = 48
## Sounds placed in the world that can play at once (splashes, booms...).
@export_range(4, 64) var voices_3d: int = 24
## How fast looping sounds (the vacuum, the Recycler's hum...) fade in and
## out: share of full volume per second.
@export var loop_fade_speed: float = 5.0
## 3D sounds are heard from the camera, but never from further than this many
## meters from the boat (the camera behind the boat is far away; this keeps
## the deck sounds close).
@export var listener_max_distance: float = 6.0
## The loudest a 3D sound gets when you're right next to it (decibels).
@export var max_db_3d: float = 0.0
## Music and ambience are made live on a background thread, this many samples
## per second (32000 = everything up to 16,000 Hz).
@export var stream_mix_rate: int = 32000
## Seconds of music/ambience made ahead (more = safer from hiccups, but the
## music reacts that much later).
@export_range(0.05, 1.0, 0.01) var stream_buffer: float = 0.25

@export_group("Ambience: the sea")
## Waves washing: the loudness (0..1) when the boat is still...
@export_range(0.0, 1.0, 0.01) var sea_level: float = 0.55
## ...how much louder it gets at full speed (added).
@export_range(0.0, 1.0, 0.01) var sea_speed_boost: float = 0.25
## Seconds per slow swell of the waves (the wash rises and falls).
@export var sea_swell_period: float = 7.0
## Water rushing past the hull, at full speed (0 when still).
@export_range(0.0, 1.0, 0.01) var hull_rush_level: float = 0.6
## The wind: loudness in the calmest air...
@export_range(0.0, 1.0, 0.01) var wind_min: float = 0.12
## ...and in the strongest gusts (the wind's strength comes from Wind).
@export_range(0.0, 1.0, 0.01) var wind_max: float = 0.45
## The wind's whistle pitch (Hz) in calm and in strong air.
@export var wind_low_hz: float = 380.0
@export var wind_high_hz: float = 900.0
## At night the sea and wind are this much quieter (0..1, 0.7 = 70% as loud).
@export_range(0.0, 1.0, 0.01) var night_level: float = 0.7
## Seconds between distant sea sounds (gulls, a buoy bell, trash knocking):
## a random time between these two.
@export var critter_gap_min: float = 4.0
@export var critter_gap_max: float = 11.0
## How far away (meters) those sounds are placed around you.
@export var critter_distance_min: float = 12.0
@export var critter_distance_max: float = 45.0
## Seconds between wood creaks on the old boats (tiers 1-3).
@export var creak_gap_min: float = 6.0
@export var creak_gap_max: float = 16.0
## How much quieter the ambience gets while a menu is open (0..1).
@export_range(0.0, 1.0, 0.01) var menu_duck: float = 0.5
## Underwater (Man overboard!): everything is muffled to this cutoff (Hz).
@export var underwater_cutoff: float = 500.0
## Seconds the overboard muffle lasts.
@export var underwater_time: float = 1.3

@export_group("Game sounds")
## Each grab in a combo plays the "plip" one step higher, climbing this
## ladder (semitones above the first plip; notes of the music's key).
@export var plip_steps: PackedFloat32Array = PackedFloat32Array([0.0, 2.0, 5.0, 7.0, 9.0, 12.0, 14.0, 17.0, 19.0, 21.0, 24.0])
## The Recycler's hum when it has nothing to do (0..1; 1 while crunching).
@export_range(0.0, 1.0, 0.01) var hum_idle: float = 0.4
## Its pitch while crunching (1 = as made).
@export var hum_busy_pitch: float = 1.06
## The sail flaps (old boats only) when it luffs more than this (0..1)...
@export_range(0.0, 1.0, 0.01) var sail_flap_luff: float = 0.45
## ...once every this many seconds.
@export var sail_flap_gap: float = 0.9
## Floating trash knocks together when at least this many pieces are within
## knock_radius meters of the boat...
@export var knock_min_pieces: int = 25
@export var knock_radius: float = 7.0
## ...a knock every this many seconds (random between the two).
@export var knock_gap_min: float = 0.5
@export var knock_gap_max: float = 1.6
## Little waves slapping the hull: seconds between slaps (random)...
@export var slap_gap_min: float = 1.2
@export var slap_gap_max: float = 3.5
## ...and they fade out as the boat speeds up (share of top speed where
## they're gone; the hull rush takes over).
@export_range(0.05, 1.0, 0.01) var slap_fade_speed: float = 0.5
## The plough sound fades this fast (share per second) after the last shove.
@export var plough_fade: float = 2.5
## Drone buzz loudness per drone in the air (it tops out at 1).
@export_range(0.0, 1.0, 0.01) var drone_level_each: float = 0.3
