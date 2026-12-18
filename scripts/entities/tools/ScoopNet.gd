class_name ScoopNet
extends CleanupTool
## Tier 2: the Scoop Net. Swing it into the water and it scoops up every
## piece in a small circle (up to its limit), then dumps them on deck.
## The first "ooh". "Net Size" in the shop makes the circle bigger.
## Numbers: data/tools/scoop_net.tres.


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	super(tool_def, bought)
