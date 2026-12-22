class_name SaveDef
extends Resource
## How often a voyage is checkpointed (spec §19). Milestones, leaving the
## window and quitting also save, even if the clock hasn't run out yet.

@export_range(1.0, 600.0) var autosave_seconds: float = 30.0
