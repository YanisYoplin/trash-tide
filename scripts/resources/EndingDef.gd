class_name EndingDef
extends Resource
## The ending (spec section 18): fireworks and the golden hour over the win
## dance, the stats screen, the camera's slow orbit (also used behind the
## title screen) and how the credits scroll. res://data/ending.tres

@export_group("Fireworks")
## Seconds between rockets during the dance, and on the stats screen.
@export var rocket_every: float = 0.5
@export var rocket_every_calm: float = 1.5
## The show starts this long after the banner slams down (s).
@export var rockets_from: float = 1.2
## How far from the boat they go up, and how high they burst (m).
@export var rocket_distance_min: float = 40.0
@export var rocket_distance_max: float = 85.0
@export var rocket_height_min: float = 13.0
@export var rocket_height_max: float = 29.0
## Seconds to climb, seconds the sparks last, how wide a burst gets (m).
@export var rocket_climb: float = 0.9
@export var burst_seconds: float = 2.6
@export var burst_size_min: float = 9.0
@export var burst_size_max: float = 15.0
## Sparks in one burst.
@export var sparks: int = 120

@export_group("Golden hour")
## The sky glides to this time of day during the dance (0.6 = just before
## sunset), over this many seconds.
@export_range(0.0, 1.0, 0.001) var sky_time: float = 0.6
@export var sky_glide_seconds: float = 12.0

@export_group("Camera")
## The slow circle round your boat behind the title and the stats screen:
## seconds per lap, degrees looking down, meters away (x the boat's size).
@export var orbit_seconds: float = 80.0
## Where the title's camera starts (degrees round the boat, 0 = behind it).
@export var orbit_start: float = -140.0
@export var orbit_pitch: float = 11.0
@export var orbit_distance: float = 9.0
## Title only: how far the boat sits right of the middle (x the distance).
@export var title_shift: float = 0.22

@export_group("Skipping")
## You can skip the dance after this long (s).
@export var skip_after: float = 2.5

@export_group("Credits")
## How fast the credits scroll (their own pixels per second), and how many
## times faster while you hold the button.
@export var crawl_speed: float = 120.0
@export var crawl_fast: float = 6.0
## Seconds the last line stays up.
@export var hold_end_seconds: float = 6.0
