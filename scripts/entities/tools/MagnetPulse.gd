class_name MagnetPulse
extends CleanupTool
## Tier 4: the Magnet Pulse. A big red horseshoe magnet sends out a pulse;
## every METAL piece in a wide circle (cans, barrels, carts, fridges) swirls
## through the air onto your deck. Everything else stays put.
## Numbers: data/tools/magnet_pulse.tres.


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	super(tool_def, bought)
