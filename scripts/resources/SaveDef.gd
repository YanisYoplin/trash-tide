class_name SaveDef
extends Resource
## How often a voyage is checkpointed (spec §19). Milestones, leaving the
## window and quitting also save, even if the clock hasn't run out yet.

@export_range(1.0, 600.0) var autosave_seconds: float = 30.0

## Only for the old TTIDE income receipt. New saves use OfflineIncomeDef.
@export_group("Phase 9 import")
@export var offline_max_hours: float = 2.0
@export var offline_min_minutes: float = 3.0
