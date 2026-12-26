class_name AudioDef
extends Resource
## How the game plays sound (Phase 7): res://data/audio/audio.tres.
## The sounds themselves are in sound_bank.tres (SoundBankDef); the music's
## tunes in music.tres (MusicDef).

@export_group("Mixer")
## Flat (non-positional) sound effects that can play at once: menu clicks,
## coins, the plip... (a new one past this replaces the oldest).
@export_range(8, 128) var voices_2d: int = 48
## Waves of the sea that can roll at once.
@export_range(2, 32) var voices_sea: int = 6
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
## The sound effects are gently squeezed together above this loudness
## (decibels), so quiet crackles stay clear next to big booms.
@export var squeeze_from_db: float = -18.0
## How hard (1 = not at all, 4 = a lot).
@export_range(1.0, 10.0, 0.1) var squeeze_ratio: float = 2.2
## Made up afterward (decibels).
@export var squeeze_gain_db: float = 1.5
## The music is made live on a background thread, this many samples
## per second (32000 = everything up to 16,000 Hz).
@export var stream_mix_rate: int = 32000
## Seconds of music made ahead (more = safer from hiccups, but the
## music reacts that much later).
@export_range(0.05, 1.0, 0.01) var stream_buffer: float = 0.25

@export_group("Ambience: the sea")
## (How loud each sea sound is lives with it in the sound bank: sea_wave,
## sea_bed, sea_wash, sea_wind.) Seconds between one wave rolling in and the
## next: a random time between these two (a wave lasts about 6 seconds)...
@export var wave_gap_min: float = 3.8
@export var wave_gap_max: float = 5.8
## ...and after this many waves the sea takes a breath, this many seconds longer.
@export_range(1, 20) var wave_set_size: int = 4
@export var wave_lull: float = 3.0
## Each wave is up to this many decibels softer than the loudest ones.
@export var wave_db_random: float = 5.0
## At full speed the waves are this much softer (decibels): the water along
## the hull takes over.
@export var wave_sailing_db: float = -4.0
## The water along the hull starts at this share of the boat's top speed and
## is at its loudest at full speed.
@export_range(0.0, 1.0, 0.01) var wash_from_speed: float = 0.12
## The breeze is silent below this wind strength (1 = a normal breeze)...
@export var wind_from: float = 1.0
## ...and at its loudest at this one (the strongest gusts).
@export var wind_full: float = 1.8
## At night the sea is this much quieter (0..1, 0.7 = 70% as loud)...
@export_range(0.0, 1.0, 0.01) var night_level: float = 0.7
## ...and the waves come this much slower.
@export var wave_night_slower: float = 1.25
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
## Grabbing several pieces at once plays a quick run of pops, this many
## seconds apart...
@export var grab_run_gap: float = 0.042
## ...and at most this many (the rest are silent).
@export_range(1, 30) var grab_run_max: int = 9
## At most this many kinds of trash rattle in one run (bottle, can, crate...).
@export_range(1, 10) var grab_kinds_max: int = 3
## A coin rings this many seconds after the crunch that paid it.
@export var coin_wait: float = 0.07
## A payout drops this many coin "dings" at most, this many seconds apart.
@export_range(1, 10) var coin_run_max: int = 2
@export var coin_run_gap: float = 0.055
## A fast Recycler pays several times a second: it only dings this often
## (seconds), so a busy ship stays pleasant for hours.
@export var coin_lump_gap: float = 0.6
## Coins ding higher and higher while they keep coming; after this many quiet
## seconds they start again at the bottom.
@export var coin_streak_time: float = 1.6
## A payout for at least this many pieces at once also pours a handful of coins.
@export var coin_pour_pieces: int = 14
## The Black Hole pays all the time, so its coins ding this much softer
## (decibels), and a big payout is one deep bell ("void_pay") instead.
@export var quiet_coin_db: float = -9.0
## The Recycler's hum when it has nothing to do (0..1; 1 while crunching).
@export_range(0.0, 1.0, 0.01) var hum_idle: float = 0.4
## Its pitch while crunching (1 = as made).
@export var hum_busy_pitch: float = 1.06
## Each bite drags the machine down to this pitch for a moment (it groans,
## then spins back up)...
@export var hum_bite_pitch: float = 0.82
## ...recovering this fast (share per second).
@export var hum_bite_recover: float = 4.5
## Loudness of the crunching when a fast Recycler eats in lumps (decibels).
@export var lump_crush_db: float = -3.0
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
## they're gone; the water along the hull takes over).
@export_range(0.05, 1.0, 0.01) var slap_fade_speed: float = 0.5
## The plough sound fades this fast (share per second) after the last shove.
@export var plough_fade: float = 2.5
## Drone buzz loudness per drone in the air (it tops out at 1).
@export_range(0.0, 1.0, 0.01) var drone_level_each: float = 0.3
## Each piece a drone picks up pops this loud (decibels; it's far away).
@export var drone_pop_db: float = -9.0

@export_group("Buying things")
## Seconds after the pop before the bells start...
@export var chime_wait: float = 0.09
## ...and between one bell and the next.
@export var chime_gap: float = 0.075
## Bells for buying one level, and at most (buying many levels at once).
@export_range(1, 11) var chime_notes: int = 3
@export_range(1, 11) var chime_notes_max: int = 7
## An upgrade near its last level starts this many bells higher up.
@export_range(0, 10) var chime_climb: int = 4
## How loud the cash register is under a big buy or a maxed upgrade (decibels;
## ordinary levels just go pip-POP).
@export var register_db: float = -5.0
