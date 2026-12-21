class_name VacuumHose
extends CleanupTool
## Tier 5: the Vacuum Hose. Hold the button: a steady stream of trash shoots
## up the hose from a cone in front of you, straight into the Recycler (so a
## full hold never stops it). Vacuum Power makes the cone bigger AND the
## suction much stronger (CleanupTool.suction_rate). Hose wobble, whoosh.
## Numbers: data/tools/vacuum_hose.tres.

## Most pieces one gulp may take: this many seconds' worth of suction (a slow
## frame catches up instead of losing suction).
const GULP_SECONDS: float = 0.25


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	super(tool_def, bought)


func max_pieces() -> int:
	return maxi(ceili(suction_rate() * GULP_SECONDS), 1)
