class_name BoatDef
extends Resource
## One boat tier (Leaky Dinghy ... Horizon). Lives in res://data/boats/*.tres.

@export var boat_id: StringName = &"leaky_dinghy"
@export var display_name: String = "Leaky Dinghy"
@export_range(1, 10) var tier: int = 1
## Which procedural model builder to use (see scripts/entities/BoatModels.gd).
@export var model_builder: StringName = &"leaky_dinghy"

@export_group("Hull")
## Half the hull length (m), bow to stern. Used for the buoyancy sample points.
@export var hull_half_length: float = 1.7
## Half the hull width (m).
@export var hull_half_width: float = 0.74
## How high the boat origin sits above the local water surface (m).
@export var waterline_offset: float = 0.0

@export_group("Waterline (foam ring)")
## Where the hull meets the water, seen from above: half width and half length (m).
@export var waterline_half_width: float = 0.6
@export var waterline_half_length: float = 1.62
## How much the outline pinches in toward the pointy bow (0 = plain oval).
@export_range(0.0, 0.9, 0.01) var waterline_bow_pinch: float = 0.55
## Shifts the outline along the hull (m, + = toward the stern).
@export var waterline_center_offset: float = -0.08

@export_group("Buoyancy (bobbing)")
## How quickly the boat follows the waves up/down. Higher = stiffer.
@export_range(0.5, 20.0, 0.1) var heave_frequency: float = 3.2
## How quickly the boat tilts to match the waves.
@export_range(0.5, 20.0, 0.1) var tilt_frequency: float = 2.6
## 1 = critically damped (no overshoot). Lower = bouncier.
@export_range(0.1, 2.0, 0.01) var damping_ratio: float = 0.55
## Multiplies the pitch (nose up/down) taken from the waves.
@export_range(0.0, 3.0, 0.01) var pitch_scale: float = 1.15
## Multiplies the roll (side to side) taken from the waves.
@export_range(0.0, 3.0, 0.01) var roll_scale: float = 1.35
## Never tilt more than this (degrees).
@export_range(0.0, 45.0, 0.5) var max_tilt_deg: float = 14.0
## Little extra idle rocking so the boat never looks frozen (degrees).
@export_range(0.0, 10.0, 0.1) var idle_rock_deg: float = 1.2

@export_group("Deck layout")
## Where the recycler sits on deck (boat space: +X right, +Y up, bow toward -Z).
@export var recycler_mount: Vector3 = Vector3(0.0, 0.285, 0.98)
## Middle of the spot where grabbed trash piles up on deck.
@export var hold_pile_center: Vector3 = Vector3(-0.1, 0.075, 0.3)
## How far the pile spreads from its middle (m).
@export var hold_pile_radius: float = 0.2
## Where the deckhand stands (first person), next to the tiller.
@export var stand_position: Vector3 = Vector3(-0.2, 0.07, 1.42)
## Feet on deck in boat space, in hiring order. Older hulls have no crew berths.
@export var crew_stations: PackedVector3Array = PackedVector3Array()
## Where Claw Cranes can be bolted on (boat space). The first gets the Claw
## Crane; Extra Crane fills the rest (Phase 5.5). Empty = no crane (dinghy).
@export var crane_mounts := PackedVector3Array()
## Cranes on big ships are built bigger (longer jib, bigger claw).
@export var crane_scale: float = 1.0
## The Auto-Deposit Conveyor runs from the deck pile to the Recycler.
@export var conveyor_start: Vector3 = Vector3(-0.1, 0.09, 0.42)
@export var conveyor_end: Vector3 = Vector3(0.0, 0.09, 0.72)
## Cleaner Drones park on these pads (tier 4+ boats with a drone bay).
@export var drone_pads: PackedVector3Array = PackedVector3Array()
## Where the Sweeper Booms are hinged (the starboard one; port is mirrored).
@export var boom_mount: Vector3 = Vector3.ZERO
@export var has_boom_mounts: bool = false
## Phase 5.5: Depth Charge Rack spots on the starboard (right, +X) side, boat
## space; the port side mirrors them. Empty = no racks (tiers 1-2).
@export var charge_mounts := PackedVector3Array()
## The Mothership's satellite dish (the Orbital Laser's uplink).
@export var uplink_mount: Vector3 = Vector3.ZERO
@export var has_uplink: bool = false
## Bigger boats push the camera behind them further back (x distance).
@export_range(0.5, 6.0, 0.05) var camera_zoom: float = 1.0

@export_group("Sailing")
## How many tools fit on the hotbar (keys 1..N).
@export var tool_slots: int = 1
## Top speed under full sail (m/s). The wind changes it a bit (see wind.tres).
@export_range(0.1, 30.0, 0.05) var max_speed: float = 3.0
## Top speed backing up (m/s): a quick paddle with the oar.
@export_range(0.0, 10.0, 0.05) var reverse_speed: float = 0.9
## Speeding up (m/s gained per second).
@export_range(0.05, 20.0, 0.05) var acceleration: float = 1.6
## Slowing down by itself when you let go of W/S (m/s lost per second).
@export_range(0.0, 20.0, 0.05) var coast_drag: float = 0.65
## Braking with S while still moving forward (m/s lost per second).
@export_range(0.05, 20.0, 0.05) var brake: float = 2.8
## Fastest turn, once moving (degrees per second).
@export_range(1.0, 360.0, 1.0) var turn_rate_deg: float = 62.0
## Turning on the spot while standing still (degrees per second).
@export_range(0.0, 360.0, 1.0) var turn_rate_still_deg: float = 26.0
## The full turn rate kicks in at this speed (m/s).
@export_range(0.05, 10.0, 0.05) var turn_full_speed: float = 1.2
## Turning inertia: how quickly the turn follows the tiller (per second).
@export_range(0.5, 40.0, 0.1) var turn_response: float = 4.5
## Grip of the keel against sliding sideways (per second): lower = drifty turns.
@export_range(0.1, 40.0, 0.1) var keel_grip: float = 5.0
## How far the tiller swings when you steer (degrees).
@export_range(0.0, 60.0, 0.5) var tiller_swing_deg: float = 32.0
## How quickly the tiller follows your hand (higher = snappier).
@export_range(1.0, 40.0, 0.5) var tiller_sharpness: float = 10.0

@export_group("Sailing feel")
## Lean into turns (degrees, at full speed and full turn).
@export_range(0.0, 30.0, 0.1) var turn_bank_deg: float = 6.0
## The bow lifts while speeding up (degrees, at full acceleration).
@export_range(0.0, 20.0, 0.1) var accel_pitch_deg: float = 2.6
## The bow rides a little higher at top speed (degrees).
@export_range(0.0, 20.0, 0.1) var speed_pitch_deg: float = 1.4

@export_group("Hitting trash")
## The hull's waterline is checked against the trash grid. The check points
## are pulled in by this much (m), so the boat fits a 2-cell-wide channel.
@export_range(0.0, 0.4, 0.005) var footprint_inset: float = 0.08
## Bounce back off trash (0 = dead stop, 1 = full bounce).
@export_range(0.0, 1.0, 0.01) var bump_bounce: float = 0.3
## Bumps slower than this (m/s) just stop the boat, without the big fuss.
@export_range(0.0, 5.0, 0.01) var bump_min_speed: float = 0.35

@export_group("Ploughing (Phase 5.5)")
## The hull shoves trash aside instead of stopping, if a 1 m cell holds at
## most this many pieces (32 = any trash at all; 0 = never ploughs).
@export_range(0, 32) var plough_max_cell: int = 6
## Most pieces it can shove aside per second.
@export_range(0.0, 3000.0, 1.0) var plough_rate: float = 20.0
## Share of top speed kept while shoving trash.
@export_range(0.05, 1.0, 0.01) var plough_speed_keep: float = 0.3
## After shoving, the boat stays slowed down this long (s).
@export_range(0.0, 2.0, 0.01) var plough_slow_seconds: float = 0.4
## Shoved trash lands at least this far (m) out from the hull's side.
@export_range(0.0, 3.0, 0.05) var plough_clearance: float = 0.5
## How far out (cells) it looks for room to put the trash.
@export_range(1, 16) var plough_reach_cells: int = 5
## How far ahead of the hull (m) trash starts moving out of the way.
@export_range(0.0, 2.0, 0.05) var plough_lookahead: float = 0.3
