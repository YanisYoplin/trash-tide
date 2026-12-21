class_name SailingDef
extends Resource
## How sailing LOOKS and FEELS (res://data/sailing.tres): the wake behind the
## boat, spray off the bow, and what happens when you bump into trash.
## The boat's own speed and turning live in its BoatDef (data/boats/).

@export_group("Bumping into trash")
## Seconds before another bump can make a big fuss (a scrape along a wall
## shouldn't splash every frame).
@export_range(0.05, 2.0, 0.01) var bump_cooldown: float = 0.35
## Splash size at the point of impact, at full speed.
@export_range(0.0, 3.0, 0.01) var bump_splash: float = 1.1
## Size of the toon impact flash where the hull hits trash (Phase 6).
@export_range(0.0, 3.0, 0.01) var bump_flash: float = 0.6
## How much the view jolts (1 = the grab "nod"), at full speed.
@export_range(0.0, 4.0, 0.01) var bump_kick: float = 1.6
## Third-person camera shake (m) at full speed.
@export_range(0.0, 1.0, 0.005) var bump_shake: float = 0.22
## Trash near the impact bobs in a ring that spreads this far (m)...
@export_range(0.5, 20.0, 0.1) var wobble_radius: float = 4.5
## ...this high (m)...
@export_range(0.0, 0.5, 0.005) var wobble_height: float = 0.12
## ...for this many seconds.
@export_range(0.1, 5.0, 0.05) var wobble_time: float = 1.4

@export_group("Trash rocks as you sail by")
## Pieces this close to the hull (m) rock in the boat's bow wave...
@export_range(0.0, 6.0, 0.05) var pass_radius: float = 2.2
## ...bobbing up to this high (m) at full speed.
@export_range(0.0, 0.3, 0.005) var pass_bob: float = 0.06

@export_group("Wake (white V behind the boat)")
## A new wake point is dropped every this many meters sailed.
@export_range(0.05, 2.0, 0.01) var wake_spacing: float = 0.3
## The V's two foam lines start this far apart at the stern (m)...
@export_range(0.0, 3.0, 0.01) var wake_start_width: float = 0.9
## ...and spread apart this fast (m per second).
@export_range(0.0, 3.0, 0.01) var wake_spread: float = 0.8
## Each foam line's own thickness (m).
@export_range(0.02, 1.0, 0.01) var wake_line_width: float = 0.24
## Seconds a bit of wake lasts before it fades away.
@export_range(0.5, 20.0, 0.1) var wake_life: float = 4.5
## The wake shows fully from this speed (m/s); slower = fainter.
@export_range(0.1, 5.0, 0.05) var wake_full_speed: float = 1.4

@export_group("Bow spray")
## Spray droplets per second at full speed.
@export_range(0.0, 200.0, 1.0) var spray_rate: float = 46.0
## Spray starts above this speed (m/s).
@export_range(0.0, 5.0, 0.05) var spray_min_speed: float = 0.8
## Launch speed of the droplets (m/s): sideways and up.
@export_range(0.0, 6.0, 0.05) var spray_side_speed: float = 2.2
@export_range(0.0, 6.0, 0.05) var spray_up_speed: float = 1.7
## Size of a droplet (m).
@export_range(0.01, 0.3, 0.005) var spray_size: float = 0.07
## Seconds a droplet flies.
@export_range(0.1, 2.0, 0.01) var spray_life: float = 0.55
## How fast droplets fall back (m/s per second).
@export_range(0.0, 30.0, 0.1) var spray_gravity: float = 9.0

@export_group("Clean water sparkles")
## Stars that burst out of each bit of water the moment it turns clean.
@export_range(0, 12) var sparkle_stars: int = 5
## How far they fly out (m)...
@export_range(0.0, 3.0, 0.01) var sparkle_spread: float = 0.6
## ...and how long they last (s).
@export_range(0.1, 3.0, 0.05) var sparkle_life: float = 0.9

