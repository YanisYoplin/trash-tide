extends Node
## Main: the root of the running game (scenes/Main.tscn).
##
## Holds the 3D World plus the UI layers (vignette, pause/settings menu, debug
## overlay). Phase 6: the game starts in BOOT behind the boot splash, which
## warms up every shader, then fades into PLAYING. (The title screen joins in
## Phase 9.) Dev runs (screenshots, benchmarks) skip the splash.

const DEV_CAPTURE_SCRIPT: GDScript = preload("res://scripts/dev/DevCapture.gd")

var _splash: BootSplash


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # so F11 works even while paused
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dev: bool = false
	for arg: String in args:
		if arg.begins_with("--capture") or arg.begins_with("--bench"):
			dev = true
	if dev:
		# Developer screenshot / benchmark mode (only with command-line flags).
		var capture: Node = DEV_CAPTURE_SCRIPT.new()
		capture.name = "DevCapture"
		add_child(capture)
		if not args.has("--splash"):
			GameState.set_state(GameState.State.PLAYING)
			return
	GameState.set_state(GameState.State.BOOT)
	_splash = BootSplash.new()
	_splash.name = "BootSplash"
	add_child(_splash)
	_splash.done.connect(_on_splash_done)
	_start_warmup.call_deferred()


## The world is built by now: show its materials to the graphics card.
func _start_warmup() -> void:
	var world: Node = get_node_or_null(^"World")
	_splash.start_warmup(world if world != null else self, get_viewport().get_camera_3d())


func _on_splash_done() -> void:
	_splash = null
	GameState.set_state(GameState.State.PLAYING)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
