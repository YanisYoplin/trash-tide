class_name DeckDef
extends Resource
## Walking around the deck, the tiller and the Autopilot (Phase 5.5).
## One file for every boat: data/deck.tres. (Where you can walk on each boat
## comes from its model: BoatModels.deck_map.)

@export_group("Walking")
## Top walking speed (m/s).
@export_range(0.5, 8.0, 0.05) var walk_speed: float = 2.8
## How quickly you reach that speed, and stop again (m/s per second).
@export_range(1.0, 60.0, 0.5) var acceleration: float = 16.0
## How wide you are: you keep this far from walls and things on deck (m).
@export_range(0.05, 0.5, 0.01) var body_radius: float = 0.12
## The highest ledge you can just walk up onto (a seat, a step) (m).
@export_range(0.05, 0.6, 0.01) var step_height: float = 0.22
## How fast your feet slide up a step (m/s), so the view doesn't pop.
@export_range(0.5, 20.0, 0.1) var step_smoothing: float = 6.0
## Jump: take-off speed (m/s) and how hard you come back down (m/s^2).
@export_range(1.0, 10.0, 0.1) var jump_speed: float = 4.8
@export_range(2.0, 40.0, 0.5) var gravity: float = 14.0
## Share of the Recycler's outline you bump into (the rest overhangs you).
@export_range(0.3, 1.0, 0.01) var gear_footprint: float = 0.65
## A jump vaults over any rail up to this high above where you jumped (m).
@export_range(0.2, 3.0, 0.05) var vault_height: float = 1.3
## A jump clears the rail once your feet are within this of its top (m).
@export_range(0.0, 0.5, 0.01) var rail_clearance: float = 0.15
## How much you can steer in the air (0 = not at all, 1 = like walking).
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.5
## Head bob while walking: how far (m) and how long one step is (m).
@export_range(0.0, 0.1, 0.002) var head_bob: float = 0.03
@export_range(0.2, 3.0, 0.05) var stride: float = 0.9

@export_group("Reaching")
## Your arms reach this much further than a tool's own reach, measured from
## where you stand (hand tools; the crane and big tools reach from the boat).
@export_range(0.0, 2.0, 0.05) var arm_bonus: float = 0.6

@export_group("The tiller")
## How close you must stand to the tiller to take it (m).
@export_range(0.3, 3.0, 0.05) var tiller_reach: float = 1.0
## Seconds to step over and take the tiller.
@export_range(0.05, 1.0, 0.01) var tiller_glide: float = 0.25

@export_group("Overboard")
## Splash! Seconds of "Man overboard!" before you're back on deck.
@export_range(0.2, 3.0, 0.05) var overboard_seconds: float = 0.9

@export_group("Autopilot")
## Cruise Control: how hard it steers back to the heading you left it on
## (steer per radian off course).
@export_range(0.1, 10.0, 0.1) var cruise_hold_gain: float = 1.8
## Trash Seeker: local search first (m), then the rest of the ocean.
@export_range(5.0, 120.0, 1.0) var seek_radius: float = 40.0
## Pivot before setting sail when the next catch is off to the side or behind.
@export_range(5.0, 90.0, 1.0) var seek_turn_deg: float = 55.0
## With booms, aim this many seconds of sailing beyond their tips so a
## just-cleared lane doesn't send us straight back to a stray behind us.
@export_range(0.0, 5.0, 0.1) var seek_lookahead: float = 1.2
## Keep enough pressure on a blocked bow to run the booms while creeping.
@export_range(0.11, 1.0, 0.01) var seek_sweep_min: float = 0.25
## How often the pilot checks for a better patch (seconds).
@export_range(0.1, 5.0, 0.05) var seek_every: float = 0.75
## It sails at this share of full throttle toward trash ...
@export_range(0.1, 1.0, 0.05) var seek_throttle: float = 0.7
## ... slows down so it could always stop in time, planning with this share
## of the boat's brakes (BoatDef.brake) ...
@export_range(0.1, 1.0, 0.05) var seek_brake_share: float = 0.5
## ... (but never below this share of its sailing throttle while far off) ...
@export_range(0.0, 1.0, 0.05) var seek_min_throttle: float = 0.1
## ... and brakes with this much reverse throttle when it's going more than
## seek_speed_slack m/s too fast (never enough to sail backwards) ...
@export_range(0.0, 1.0, 0.01) var seek_brake_throttle: float = 0.05
@export_range(0.0, 2.0, 0.05) var seek_speed_slack: float = 0.3
## ... and stops when the trash is this close to the side of the hull (m),
## so it floats right next to you.
@export_range(0.0, 5.0, 0.05) var seek_stop_gap: float = 0.9
## Extra room outside the hull when passing a single piece on the way to a patch (m).
@export_range(0.0, 3.0, 0.05) var seek_pass_margin: float = 0.65
## Turn first rather than driving straight into the piece while turning.
@export_range(1.0, 45.0, 1.0) var seek_pass_turn_deg: float = 10.0
