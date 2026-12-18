class_name WindDef
extends Resource
## The wind (res://data/wind.tres): which way it blows, how it wanders and
## gusts, how the sail trims to it, and how much it helps or slows your boat.

@export_group("Direction")
## Compass direction the wind blows TOWARD (degrees). 0 = toward the way the
## boat faces at the start, 90 = toward its right side (starboard).
@export_range(-180.0, 180.0, 1.0) var direction_deg: float = 35.0
## The wind slowly swings this many degrees either way...
@export_range(0.0, 90.0, 0.5) var wander_deg: float = 25.0
## ...over about this many seconds.
@export_range(10.0, 3600.0, 1.0) var wander_period: float = 240.0

@export_group("Strength")
## 0 = calm, 1 = a normal breeze, 2 = a gale.
@export_range(0.0, 2.0, 0.01) var strength: float = 1.0
## Gusts add up to this share on top of the breeze.
@export_range(0.0, 1.0, 0.01) var gust_amount: float = 0.3
## Seconds between gusts (roughly).
@export_range(1.0, 120.0, 0.5) var gust_period: float = 9.0
## Wind speed (m/s) at strength 1. The sail feels this minus the boat's own speed.
@export_range(0.5, 20.0, 0.1) var speed_ms: float = 5.0

@export_group("Boat speed")
## Top speed share when sailing straight into the wind. (Never zero: no
## sailing lessons needed to get home.)
@export_range(0.1, 1.5, 0.01) var upwind_speed: float = 0.7
## Wind from the side: the fastest way to sail, like a real boat.
@export_range(0.1, 1.5, 0.01) var beam_speed: float = 1.08
## Wind from straight behind.
@export_range(0.1, 1.5, 0.01) var downwind_speed: float = 0.95

@export_group("Sail trim")
## The sail flaps ("luffs") when the wind comes from within this many
## degrees of the bow.
@export_range(5.0, 80.0, 0.5) var luff_angle_deg: float = 30.0
## The boom never swings closer to the middle than this, or farther out.
@export_range(0.0, 45.0, 0.5) var boom_min_deg: float = 10.0
@export_range(30.0, 90.0, 0.5) var boom_max_deg: float = 80.0
## How springy the boom is: speed (swings per second) and damping (1 = no
## overshoot). Lower damping = it bangs across with a bounce when the wind
## switches sides.
@export_range(0.1, 5.0, 0.01) var boom_frequency: float = 0.9
@export_range(0.05, 2.0, 0.01) var boom_damping: float = 0.42
## How quickly the masthead pennant turns to point downwind (per second).
@export_range(0.5, 30.0, 0.1) var pennant_sharpness: float = 4.0
