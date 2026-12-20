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

@export_group("Tools (Phase 3, camera space)")
## Where your right hand holds each tool when resting, and which way the
## tool points from there.
@export var stick_grip: Vector3 = Vector3(0.3, -0.31, -0.4)
@export var stick_aim: Vector3 = Vector3(0.32, -0.02, -1.0)
@export var net_grip: Vector3 = Vector3(0.28, -0.34, -0.36)
@export var net_aim: Vector3 = Vector3(0.22, 0.38, -1.0)
@export var magnet_grip: Vector3 = Vector3(0.2, -0.27, -0.44)
@export var magnet_aim: Vector3 = Vector3(0.05, 0.12, -1.0)
@export var vacuum_grip: Vector3 = Vector3(0.17, -0.34, -0.34)
## The vacuum points at this spot (camera space): just under the crosshair.
@export var vacuum_focus: Vector3 = Vector3(0.0, -0.3, -3.0)
@export var remote_grip: Vector3 = Vector3(0.22, -0.31, -0.38)
@export var remote_aim: Vector3 = Vector3(0.05, 0.9, -0.6)
## How the fist turns around a pole (degrees; 90 = thumb up).
@export_range(-180.0, 180.0, 1.0) var pole_roll: float = 90.0
## Seconds to lower one tool and raise the next.
@export_range(0.05, 1.0, 0.01) var tool_swap_time: float = 0.16
## How far the tool drops out of view while swapping (m).
@export_range(0.0, 1.5, 0.01) var tool_swap_drop: float = 0.55
## The magnet's forward thrust (m).
@export_range(0.0, 1.0, 0.01) var magnet_thrust: float = 0.22
## The net lifts this high on its way back (m).
@export_range(0.0, 1.0, 0.01) var net_scoop_lift: float = 0.3
## Vacuum hose wobble while sucking (m) and its speed (cycles per second).
@export_range(0.0, 0.1, 0.001) var vacuum_wobble: float = 0.012
@export_range(0.5, 30.0, 0.1) var vacuum_wobble_rate: float = 11.0
## Pincer jaw angles (degrees): open and closed.
@export_range(0.0, 60.0, 0.5) var jaw_open: float = 24.0
@export_range(0.0, 30.0, 0.5) var jaw_closed: float = 3.0

@export_group("Cheer (Phase 4 milestones)")
## Fists up in front of you (camera space, right hand), pumping up and down.
@export var cheer_wrist: Vector3 = Vector3(0.2, -0.02, -0.4)
## How far each pump goes (m) and how many pumps per second.
@export_range(0.0, 0.2, 0.005) var cheer_pump: float = 0.07
@export_range(0.5, 8.0, 0.1) var cheer_rate: float = 3.2
## Fist roll while cheering (degrees, see idle_roll).
@export_range(-180.0, 180.0, 1.0) var cheer_roll: float = 70.0
## How long it takes to throw the fists up / drop them again (s).
@export_range(0.05, 1.0, 0.01) var cheer_raise_time: float = 0.18
