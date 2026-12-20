class_name PaceDef
extends Resource
## The pacing curve (spec section 12): WHEN things should happen for an
## average player, plus the "average player" the pace simulator plays as
## (tools/pace_sim.gd). The F1 overlay shows how your run compares.
## res://data/pace.tres

@export_group("Targets")
## What happens (an upgrade id from the shop, "first_sail" = the first time
## you sail into water you cleaned yourself, or "clean_90.0" / "clean_100.0"
## = that much of the ocean is clean).
@export var target_ids: Array[StringName] = [
	&"bigger_pockets", &"scoop_net", &"first_sail", &"conveyor_belt", &"fishing_skiff", &"claw_crane",
	&"cleaner_drones", &"vacuum_hose", &"sweeper_booms", &"whirlpool_generator", &"mothership",
	&"orbital_laser", &"clean_90.0", &"clean_100.0",
]
## Minutes into the game it should happen.
@export var target_minutes: PackedFloat32Array = PackedFloat32Array([1.0, 5.0, 10.0, 20.0, 35.0, 35.0,
	60.0, 90.0, 90.0, 150.0, 150.0, 180.0, 195.0, 240.0])
## Names the F1 overlay shows.
@export var target_labels: PackedStringArray = PackedStringArray([
	"Bigger Pockets", "Scoop Net", "First sail", "Conveyor Belt", "Fishing Skiff", "Claw Crane",
	"Cleaner Drones", "Vacuum Hose", "Sweeper Booms", "Whirlpool", "Mothership",
	"Orbital Laser", "90% clean", "100% clean",
])
## How far you must sail from the start for "first sail" to count (m).
@export var first_sail_distance: float = 3.0

@export_group("Average player (pace simulator)")
## Seconds to aim at the next piece of trash.
@export var aim_time: float = 0.35
## Seconds for a trip to the Recycler and back (turn, click, turn back).
@export var deposit_trip_time: float = 1.8
## Seconds spent in the shop per visit.
@export var shop_time: float = 4.0
## Seconds to decide where to sail and get going.
@export var sail_think_time: float = 2.5
## Share of top speed the player really sails at (turning, bumping...).
@export_range(0.1, 1.0, 0.01) var sail_speed_share: float = 0.55
## The player buys small upgrades while saving for the next big goal, as
## long as they cost less than this share of what the goal still needs.
@export_range(0.0, 1.0, 0.01) var spend_share: float = 0.3
## Big goals, in the order the average player saves up for them.
@export var goal_ids: Array[StringName] = [
	&"bigger_pockets", &"grabber_stick", &"scoop_net", &"conveyor_belt", &"fishing_skiff",
	&"claw_crane", &"shredder", &"trawler", &"cleaner_drones", &"cleanup_barge", &"magnet_pulse",
	&"steam_recycler", &"vacuum_hose", &"eco_galleon", &"sweeper_booms", &"plasma_recycler",
	&"mothership", &"whirlpool_generator", &"orbital_laser", &"black_hole_recycler",
]
## How long the simulator plays (minutes): long enough to clean everything.
@export var sim_minutes: float = 300.0
