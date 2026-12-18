class_name GrabberStick
extends CleanupTool
## Tier 1: the Grabber Stick. A wooden pole with a red pincer on the end:
## still one piece per click, but it reaches further and snaps faster. The
## pincer pinches a piece and flicks it onto the deck (ToolHands shows it).
## Numbers: data/tools/grabber_stick.tres.


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	super(tool_def, bought)
