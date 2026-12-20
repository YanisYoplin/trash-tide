class_name MilestonesDef
extends Resource
## Where Eco Points come from (spec section 11): the % milestones, in order,
## plus every golden duck you find. Lives in data/milestones.tres.

@export var milestones: Array[MilestoneDef] = []
## Eco Points for each golden duck (the floating ones and Lucky Duck finds).
@export var duck_eco_points: int = 1

@export_group("The show")
## How slow the world runs while the banner slams in (1 = normal speed).
@export_range(0.05, 1.0, 0.01) var slow_motion_scale: float = 0.3
## How long the slow motion lasts, in real seconds.
@export var slow_motion_seconds: float = 0.5
## How long the banner stays up (real seconds).
@export var banner_seconds: float = 3.2
## Confetti flakes thrown per milestone.
@export var confetti: int = 220
## The "thud" when the banner lands: how hard the first-person view kicks, and
## how much the camera behind the boat shakes.
@export var thud_kick: float = 2.5
@export var thud_shake: float = 0.35
