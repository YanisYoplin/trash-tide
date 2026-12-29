extends Resource
## The shop sets charge, reach, load and jumps. These settings control how
## those jumps spread across the water and how long each spark stays visible.

@export_range(1.0, 8.0) var patch_radius: float = 4.5
@export_range(1.0, 18.0) var preferred_jump: float = 9.0
@export_range(0.05, 0.5) var jump_seconds: float = 0.14
@export_range(0.1, 2.0) var rest_seconds: float = 0.55
@export_range(0.05, 0.5) var bolt_seconds: float = 0.23
@export var spark_height: float = 0.55
@export var flash_size: float = 1.35
@export var pulse_db: float = -5.0
## Every zap is heard up to this many seconds late, at random, so a chain of
## jumps never falls into a beat. (How loud it is: "zap" in the sound bank.)
@export_range(0.0, 0.12) var zap_late: float = 0.05
