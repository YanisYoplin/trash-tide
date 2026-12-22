class_name WildlifeDef
extends Resource
## Wildlife that returns to clean water (spec sections 12 and 14.5): how
## many of each animal, how fast they swim, how often they leap. Lives in
## data/wildlife.tres. Animals only ever appear where the water is clean.

@export_group("Where they appear")
## Animals appear this far from the boat (m), and leave beyond despawn_distance.
@export var spawn_min_distance: float = 9.0
@export var spawn_max_distance: float = 32.0
@export var despawn_distance: float = 60.0
## Seconds between tries to find clean water for an animal that's away.
@export var respawn_seconds: float = 1.0

@export_group("Fish (1%)")
@export var fish_schools: int = 4
@export var fish_per_school: int = 16
@export var fish_speed: float = 1.5
## How big a fish is (m) and how spread out a school is (m).
@export var fish_length: float = 0.5
@export var school_spread: float = 1.4
## Seconds between little fish hops, per school.
@export var fish_hop_every: Vector2 = Vector2(1.5, 4.0)

@export_group("Seagulls (5%)")
@export var gulls: int = 5
@export var gull_height: float = 7.5
@export var gull_circle: float = 9.0
@export var gull_speed: float = 5.0
## Chance per second that a circling gull lands on the boat.
@export var gull_land_chance: float = 0.03
## How long a gull sits on the boat (s).
@export var gull_perch_seconds: Vector2 = Vector2(7.0, 14.0)

@export_group("Sea turtles (10%)")
@export var turtles: int = 3
@export var turtle_speed: float = 0.6
@export var turtle_length: float = 0.85

@export_group("Dolphins (25%)")
@export var dolphins: int = 4
@export var dolphin_speed: float = 6.0
@export var dolphin_leap_every: Vector2 = Vector2(1.8, 4.5)
@export var dolphin_leap_height: float = 1.6
@export var dolphin_leap_seconds: float = 1.15

@export_group("Orcas (50%)")
@export var orcas: int = 2
@export var orca_speed: float = 3.8
## Seconds between coming up for air.
@export var orca_surface_every: Vector2 = Vector2(3.5, 7.0)

@export_group("Humpback whale (75%)")
## Seconds between breaches (the whale needs a big patch of clean water).
@export var whale_breach_every: Vector2 = Vector2(30.0, 65.0)
@export var whale_distance: Vector2 = Vector2(24.0, 46.0)
@export var whale_breach_seconds: float = 5.0
## How much clean water the whale needs around it (m).
@export var whale_clear_radius: float = 9.0

@export_group("Glowing waves (90%) and the rainbow (99%)")
## How strongly the clean sea glows (bioluminescence) once unlocked.
@export var glow_strength: float = 1.0
@export var rainbow_strength: float = 0.85
## Seconds the glow and rainbow take to fade in.
@export var fade_in_seconds: float = 6.0

@export_group("Win dance (100%, Phase 5.5)")
## The beat everyone dances to (beats a minute; 8 bars of 4 beats). The
## music (Phase 7) will play at this tempo.
@export var dance_bpm: float = 120.0
## Seconds after the 100% banner slams down before the first beat.
@export var dance_lead_in: float = 1.8
## How far out from the hull each ring dances (m).
@export var dance_fish_gap: float = 1.8
## The second row of fish, this much further out (m).
@export var dance_row_spacing: float = 0.8
@export var dance_turtle_gap: float = 3.2
@export var dance_dolphin_gap: float = 5.2
@export var dance_orca_gap: float = 8.5
@export var dance_gull_gap: float = 2.5
@export var dance_whale_gap: float = 16.0
## How high the gulls circle (m).
@export var dance_gull_height: float = 7.0
## How high the fish hop and the dolphins leap, and how far a leap goes (m).
@export var dance_hop_height: float = 0.55
@export var dance_leap_height: float = 2.2
@export var dance_leap_length: float = 3.0
## How far the rings sail round the boat in the conga (laps).
@export var dance_conga_turns: float = 0.5
## The camera during the dance: how far out (x the outer ring's size), how
## steeply it looks down (degrees) and how far it circles round (laps).
@export var dance_camera_distance: float = 1.3
## Where the camera starts (degrees round the boat, 0 = behind it).
@export var dance_camera_start: float = -120.0
@export var dance_camera_pitch: float = 30.0
## ...and how steeply at the end, sinking from this share of the dance on.
@export var dance_camera_pitch_end: float = 7.0
@export_range(0.0, 1.0, 0.01) var dance_camera_sink_from: float = 0.3
@export var dance_camera_turns: float = 0.3
