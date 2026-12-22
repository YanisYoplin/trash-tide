extends Node
## Main: the root of the running game (scenes/Main.tscn).
##
## Holds the 3D World plus the UI layers (vignette, pause/settings menu, debug
## overlay, toasts, credits) and walks through the start of the game:
##
##   BOOT   the splash screen warms up every shader (first start only)
##   TITLE  the title screen over your own ocean (TitleScreen)
##   PLAYING  Continue, New Game, or a new ocean
##
## New Game and New Ocean+ rebuild this whole scene; SaveSystem remembers what
## to do next. Dev runs (screenshots, benchmarks) go straight into the game.

const DEV_CAPTURE_SCRIPT: GDScript = preload("res://scripts/dev/DevCapture.gd")

var _splash: BootSplash
var _title: TitleScreen
var _credits: CreditsScreen
var _speed_test: SpeedTest

@onready var _world: World = $World
@onready var _menu: SettingsMenu = $SettingsMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # so F11 works even while paused
	# We save before closing, so the window's X must wait for us.
	get_tree().auto_accept_quit = false
	add_child(Toasts.new())
	var pad := GamepadInput.new()
	pad.world = _world
	add_child(pad)
	_speed_test = SpeedTest.new()
	add_child(_speed_test)
	_speed_test.setup(_world)
	_credits = CreditsScreen.new()
	add_child(_credits)
	_credits.setup(load(CreditsScreen.DEF_PATH) as CreditsDef, _world.ending_def)
	_credits.closed.connect(_on_credits_closed)
	_menu.closed.connect(_on_menu_closed)
	DevFlow.start_if_asked(get_tree())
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
			SaveSystem.curtain.lift()
			return
	if SaveSystem.started_before:
		# The world was rebuilt: the shaders are warm already.
		if SaveSystem.skip_title:
			SaveSystem.skip_title = false
			_start_playing()
		else:
			show_title()
		SaveSystem.curtain.lift()
		return
	GameState.set_state(GameState.State.BOOT)
	_splash = BootSplash.new()
	_splash.name = "BootSplash"
	add_child(_splash)
	_splash.done.connect(_on_splash_done)
	_start_warmup.call_deferred()


## The world is built by now: show its materials to the graphics card.
func _start_warmup() -> void:
	_splash.start_warmup(_world, get_viewport().get_camera_3d())


func _on_splash_done() -> void:
	_splash = null
	if not Settings.speed_test_done and not SaveSystem.dev_run:
		# The very first start: which graphics can this computer handle?
		GameState.set_state(GameState.State.TITLE)
		_world.show_title_view()
		await _speed_test.run()
	show_title()


# =============================================================================
# The title screen
# =============================================================================

func show_title() -> void:
	GameState.set_state(GameState.State.TITLE)
	_world.show_title_view()
	_title = TitleScreen.new()
	_title.setup(_summary())
	add_child(_title)
	_title.continue_wanted.connect(_on_continue)
	_title.new_game_wanted.connect(_on_new_game)
	_title.settings_wanted.connect(func() -> void:
		_title.set_shown(false)
		_menu.open())
	_title.credits_wanted.connect(func() -> void:
		_title.set_shown(false)
		_credits.open(_world.stream.stats, _world.music))
	_title.quit_wanted.connect(SaveSystem.quit_game)
	if SaveSystem.notice != "":
		EventBus.toast_requested.emit(SaveSystem.notice, &"warning")
		SaveSystem.notice = ""


## The saved game in one line, for under the Continue button.
func _summary() -> String:
	if not SaveSystem.has_loaded_game():
		return ""
	var bits: PackedStringArray = []
	if GameState.ocean_number > 1:
		bits.append("Ocean %d" % GameState.ocean_number)
	bits.append("%s clean" % Economy.format_percent(_world.field.removed, _world.field.total_trash))
	bits.append(GameState.progress.boat.display_name)
	bits.append(WinScreen.long_time(GameState.play_time_seconds))
	return "  ·  ".join(bits)


func _on_menu_closed() -> void:
	if _title != null:
		_title.set_shown(true)


func _on_credits_closed() -> void:
	if _title != null and GameState.state == GameState.State.TITLE:
		_title.set_shown(true)


func _on_continue() -> void:
	# The Night Shift worked while you were gone.
	var pay: float = SaveSystem.away_pay()
	if pay < 1.0:
		_start_playing()
		return
	SaveSystem.away_income = 0.0 # only pays once
	var box := StoryDialog.ask(self, "While you were away...",
			"You were gone for %s. The Night Shift kept the Recycler running and earned you\n\n%s coins!" % [
			OfflinePay.time_text(SaveSystem.away_seconds), Economy.group_digits(int(pay))], "Collect!", "", &"moon")
	box.answered.connect(func(_yes: bool) -> void:
		GameState.add_coins(pay, false)
		AudioBus.play(&"ka_ching")
		_start_playing())


func _on_new_game() -> void:
	if not SaveSystem.has_loaded_game():
		_start_playing()
		return
	var box := StoryDialog.ask(self, "Start over?",
			"You have a game going (%s).\nA new game puts it aside and starts from the very beginning." % _summary(),
			"Start over", "Keep my game", &"sail")
	box.answered.connect(func(yes: bool) -> void:
		if yes:
			SaveSystem.curtain.cover("One million pieces of trash...", SaveSystem.start_new_game))


func _start_playing() -> void:
	if _title != null:
		_title.queue_free()
		_title = null
	_world.start_playing()


# =============================================================================
# The window
# =============================================================================

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			SaveSystem.quit_game()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			# You switched to another window: pause (Settings > Game).
			if Settings.pause_on_focus_loss and GameState.is_playing() and not SaveSystem.dev_run \
					and is_node_ready() and not _menu.is_open():
				_menu.open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
