class_name BoatDef
extends Resource
## One boat tier (Leaky Dinghy ... The Mothership). Lives in res://data/boats/*.tres.

@export var boat_id: StringName = &"leaky_dinghy"
@export var display_name: String = "Leaky Dinghy"
@export_range(1, 6) var tier: int = 1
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

@export_group("Sailing (used from Phase 2 on)")
@export var tool_slots: int = 1
@export var max_speed: float = 3.0
@export var acceleration: float = 1.6
@export var turn_rate_deg: float = 70.0
