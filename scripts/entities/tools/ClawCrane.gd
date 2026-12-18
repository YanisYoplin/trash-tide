class_name ClawCrane
extends CleanupTool
## Tier 3: the Claw Crane. A crane bolted to the deck (it needs a Fishing
## Skiff or bigger) swings out, drops its claw on a big clump of trash, hauls
## it up and dumps it straight into the Recycler's hopper: no trip to the hold.
## The crane machine itself is DeckCrane. Numbers: data/tools/claw_crane.tres.


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	super(tool_def, bought)
