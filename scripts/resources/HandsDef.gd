class_name HandsDef
extends Resource
## The deckhand's hands in first person: where they rest, how they reach out,
## grab, carry and drop trash.
##
## Positions are in CAMERA space (meters): +X = right, +Y = up, -Z = straight
## ahead. They describe the RIGHT hand; the left hand is a mirror image.

@export_group("Size")
## Chibi hands are a bit oversized (1 = adult-sized).
@export_range(0.5, 2.5, 0.01) var hand_scale: float = 1.25
## Natural shoulder-to-wrist length (m). Reaching farther than this makes the
## arm stretch like rubber (and get thinner).
@export_range(0.2, 1.5, 0.01) var arm_length: float = 0.55
## How much a stretched arm thins out (0 = not at all, 1 = keeps its volume).
@export_range(0.0, 1.0, 0.01) var stretch_thinning: float = 0.6

@export_group("Poses (camera space, right hand)")
@export var shoulder: Vector3 = Vector3(0.27, -0.47, 0.06)
@export var idle_wrist: Vector3 = Vector3(0.24, -0.265, -0.38)
## Roll of the hand around the forearm (degrees): 0 = palm down, 90 = palm
## facing inward (left, for the right hand), 180 = palm up.
@export_range(-180.0, 180.0, 1.0) var idle_roll: float = 38.0
## How curled the fingers are while resting (0 = flat, 1 = fist).
@export_range(0.0, 1.0, 0.01) var idle_curl: float = 0.3
## Small pieces are carried in the right hand, palm up, here.
@export var carry_wrist: Vector3 = Vector3(0.15, -0.275, -0.44)
@export_range(-180.0, 180.0, 1.0) var carry_roll: float = 150.0
## Big pieces are hugged with both hands. Their middle goes this high and this
## far to the side; their near face this far ahead (z).
@export var carry_big_center: Vector3 = Vector3(0.0, -0.36, -0.6)
## Gap (m) between a big piece's side and each hand.
@export_range(0.0, 0.2, 0.005) var carry_big_grip_gap: float = 0.015
## How the carried piece is turned (degrees: yaw, then a tilt toward you).
@export var carry_yaw: float = 35.0
@export var carry_tilt: float = 18.0
## How a hugged big piece is turned (degrees: yaw, then a tilt toward you).
@export var carry_big_yaw: float = 8.0
@export var carry_big_tilt: float = 10.0

@export_group("Timing (seconds)")
## Reaching out: a base time plus extra per meter of distance.
@export_range(0.05, 2.0, 0.01) var reach_time: float = 0.16
@export_range(0.0, 1.0, 0.005) var reach_time_per_meter: float = 0.05
@export_range(0.01, 1.0, 0.01) var close_time: float = 0.07
@export_range(0.05, 2.0, 0.01) var pull_time: float = 0.28
## Moving the trash over the Recycler's funnel, then letting go.
@export_range(0.05, 2.0, 0.01) var drop_move_time: float = 0.2
@export_range(0.01, 1.0, 0.01) var release_time: float = 0.08
@export_range(0.05, 2.0, 0.01) var return_time: float = 0.28
## "Too far!": the arm stretches out, falls short, and boings back.
@export_range(0.1, 2.0, 0.01) var fall_short_time: float = 0.55
## "Hands full!": a little wiggle of whatever you're carrying.
@export_range(0.05, 2.0, 0.01) var shake_time: float = 0.35

@export_group("Feel")
## Finger bend (degrees) when open and when gripping.
@export_range(-30.0, 60.0, 1.0) var finger_open_degrees: float = 6.0
@export_range(30.0, 130.0, 1.0) var finger_closed_degrees: float = 96.0
## Overshoot when the hand snaps back with trash (0 = none).
@export_range(0.0, 3.0, 0.05) var pull_overshoot: float = 1.3
## Hands lag behind fast mouse turns (m per radian/second), up to this far.
@export_range(0.0, 0.1, 0.001) var look_sway: float = 0.012
@export_range(0.0, 0.2, 0.001) var look_sway_limit: float = 0.045
@export_range(0.5, 40.0, 0.1) var look_sway_sharpness: float = 12.0
## Gentle up-and-down while resting / carrying (m).
@export_range(0.0, 0.05, 0.001) var bob_amount: float = 0.007
## Height (m) above the Recycler's funnel where you let go of trash.
@export_range(0.0, 1.0, 0.01) var drop_height: float = 0.14
## Big pieces aren't lifted all the way over the funnel (they'd fill your view):
## the hands carry them this share of the way, then toss them in.
@export_range(0.0, 1.0, 0.01) var big_drop_share: float = 0.45
## How much farther than your reach a "too far" swipe stretches (m).
@export_range(0.0, 2.0, 0.01) var fall_short_extra: float = 0.35
## How far the hand stays above a piece's center while grabbing it (m).
@export_range(0.0, 0.3, 0.005) var grab_height: float = 0.03
