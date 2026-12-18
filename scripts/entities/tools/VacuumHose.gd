class_name VacuumHose
extends CleanupTool
## Tier 5: the Vacuum Hose. Hold the button: it sucks up trash from a cone
## in front of you, one piece after another, as long as you keep holding
## (and your hold has room). Hose wobble, whoosh.
## Numbers: data/tools/vacuum_hose.tres.


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	super(tool_def, bought)
