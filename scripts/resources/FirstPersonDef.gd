class_name FirstPersonDef
extends Resource
## How the first-person view feels: where the deckhand stands on the boat,
## how their head rides the waves, and how they lean in to grab trash.
## (Mouse sensitivity, field of view and how much the view sways are player
## settings in the Esc menu; these are the designer's numbers underneath.)

@export_group("Where you stand")
## Your feet, in the boat's own space (+X = starboard/right, -Z = toward the bow).
## Default: at the stern, just beside the tiller, with the Recycler in front.
@export var stand_position: Vector3 = Vector3(-0.2, 0.07, 1.42)
## Eye height above your feet (m). The deckhand is short and chibi.
@export_range(0.5, 2.5, 0.01) var eye_height: float = 1.22

@export_group("Looking around")
## Degrees the view turns per pixel of mouse movement (at 100% sensitivity).
@export_range(0.005, 0.5, 0.001) var degrees_per_pixel: float = 0.08
## How far down / up you can look (degrees; negative = down).
@export_range(-89.0, 0.0, 0.5) var pitch_min: float = -84.0
@export_range(0.0, 89.0, 0.5) var pitch_max: float = 80.0
## The view when the game starts (degrees). Yaw 0 = facing the bow,
## positive yaw turns left.
@export_range(-180.0, 180.0, 0.5) var yaw_default: float = 20.0
@export_range(-89.0, 89.0, 0.5) var pitch_default: float = -17.0

@export_group("Sea legs")
## Share of the boat's rocking your head follows at 100% "Camera sway" (0..1).
## Your feet always ride the deck; your head balances a bit more upright.
@export_range(0.0, 1.0, 0.01) var sway_follow: float = 0.7
## How quickly your head catches up with the boat's tilt (higher = stiffer).
@export_range(0.5, 40.0, 0.1) var head_sharpness: float = 7.0
## Gentle breathing bob (m) and its speed (breaths per second).
@export_range(0.0, 0.05, 0.001) var breathe_amount: float = 0.006
@export_range(0.05, 2.0, 0.01) var breathe_rate: float = 0.22

@export_group("Reaching")
## How far (m) you lean toward trash you're grabbing, and how much you dip.
@export_range(0.0, 1.0, 0.01) var lean_distance: float = 0.26
@export_range(0.0, 1.0, 0.01) var lean_drop: float = 0.1
@export_range(0.5, 40.0, 0.1) var lean_sharpness: float = 9.0
## A little nod (degrees) when you grab or drop something.
@export_range(0.0, 10.0, 0.1) var kick_degrees: float = 1.6
@export_range(0.5, 40.0, 0.1) var kick_recover: float = 10.0
## Farthest (m, from your eyes) you can be to drop trash into the Recycler.
@export_range(0.5, 5.0, 0.05) var interact_distance: float = 1.6

@export_group("Camera")
## Closest distance (m) the camera draws: small, so your hands never get cut off.
@export_range(0.01, 0.5, 0.005) var near_clip: float = 0.03
