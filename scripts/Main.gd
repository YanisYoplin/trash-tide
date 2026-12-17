extends Node
## Main: the root of the running game (scenes/Main.tscn).
##
## Holds the 3D World plus the UI layers (vignette, pause/settings menu, debug
## overlay). The boot splash and title screen join in later phases; for now
## the game goes straight to PLAYING.

const DEV_CAPTURE_SCRIPT: GDScript = preload("res://scripts/dev/DevCapture.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # so F11 works even while paused
	GameState.set_state(GameState.State.PLAYING)
	# Developer screenshot / benchmark mode (only with command-line flags).
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture") or arg.begins_with("--bench"):
			var dev: Node = DEV_CAPTURE_SCRIPT.new()
			dev.name = "DevCapture"
			add_child(dev)
			break


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
