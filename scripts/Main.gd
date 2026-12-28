extends Node
## The first visit warms the shaders, tunes the graphics and opens the title.
## Returning to the title reloads the saved world; New Ocean+ replaces only
## the water and the objects on it, keeping gear and live chat connected.

const DEV_CAPTURE_SCRIPT: GDScript = preload("res://scripts/dev/DevCapture.gd")

static var _warmed: bool = false
static var _skip_title: bool = false
static var _next_rig_preview: bool = false
var _splash: BootSplash
var _title: TitleScreen
var _credits: CreditsScreen
var _speed_test: SpeedTest
var _pad: GamepadInput
var _curtain: Curtain
var _changing: bool = false
var _playing: bool = false

@onready var _world: World = $World
@onready var _menu: SettingsMenu = $SettingsMenu


func _enter_tree() -> void:
	# World is ready before Main. Don't let an unopened Continue earn coins,
	# spend the offline receipt or overwrite a save behind the title screen.
	add_to_group(&"game_root")
	SaveSystem.rig_preview = _next_rig_preview
	_next_rig_preview = false
	SaveSystem.defer_until_play = SaveSystem.enabled()
	GameState.set_state(GameState.State.BOOT)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	_world.new_ocean_requested.connect(_request_ocean, CONNECT_DEFERRED)
	_curtain = SaveSystem.get_node_or_null(^"Curtain") as Curtain
	if _curtain == null:
		_curtain = Curtain.new()
		SaveSystem.add_child(_curtain)
	add_child(Toasts.new())
	_pad = GamepadInput.new()
	_pad.world = _world
	_pad.menu = _menu
	add_child(_pad)
	_speed_test = SpeedTest.new()
	add_child(_speed_test)
	_speed_test.setup(_world)
	_credits = CreditsScreen.new()
	_credits.pad_input = _pad
	add_child(_credits)
	_credits.setup(load(CreditsScreen.DEF_PATH) as CreditsDef, _world.ending_def)
	_credits.closed.connect(_on_credits_closed)
	add_child(PriceMenu.new()) # Settings > Stream and F2 find it by its group
	_menu.closed.connect(_on_menu_closed)
	DevFlow.start_if_asked(get_tree())
	var args: PackedStringArray = OS.get_cmdline_user_args()
	# A hands-on test is a fresh, unsaved voyage, never a camera script.
	# Wait for a click rather than taking the pointer from another window.
	if SaveSystem.rig_preview:
		_open_rig_kit()
		_curtain.lift()
		return
	get_window().title = ProjectSettings.get_setting("application/config/name")
	if Settings.is_playtest(args):
		get_window().title = "Trash Tide | Playtest (not saved)"
		if not _warmed:
			_warmed = true # Returning to port later should still open the title.
			if args.has("--rig-test"):
				_open_rig_kit()
			else:
				_start_playing(false)
			return
	for arg: String in args:
		if arg.begins_with("--capture") or arg.begins_with("--bench"):
			get_window().title = "Trash Tide | Automated test (not playable)"
			var capture: Node = DEV_CAPTURE_SCRIPT.new()
			capture.name = "DevCapture"
			add_child(capture)
			if not args.has("--splash"):
				GameState.set_state(GameState.State.PLAYING)
				return
			break
	if DisplayServer.get_name() == "headless":
		GameState.set_state(GameState.State.PLAYING)
		return
	if _warmed:
		if _skip_title:
			_skip_title = false
			_start_playing()
		else:
			show_title()
		_curtain.lift()
		return
	_splash = BootSplash.new()
	_splash.name = "BootSplash"
	add_child(_splash)
	_splash.done.connect(_on_splash_done)
	_splash.start_warmup.call_deferred(_world, get_viewport().get_camera_3d())


## F3 uses the same funded start as --rig-test, but for one scene only.
## Checkpoint before leaving. The title will load that voyage, not the kit.
func preview_rig() -> void:
	if _changing or not CheatPanel.allowed() or not GameState.is_playing() or SaveSystem.rig_preview:
		return
	var message: String = "Try the Horizon with 15B coins. Test progress won't be saved."
	if SaveSystem.enabled() and not SaveSystem.is_protected():
		message += "\nWe'll save this voyage first. Return to the title and choose Continue to get it back."
	else:
		message += "\nThis voyage is not being saved. Switching will discard it."
	get_tree().paused = true
	StoryDialog.ask(self, "Try Ocean 10?", message, "Try Ocean 10", "Cancel").answered.connect(_confirm_rig)


func _confirm_rig(yes: bool) -> void:
	if not yes or _changing or not _checkpoint():
		get_tree().paused = false
		return
	_changing = true
	_next_rig_preview = true
	_curtain.cover("Sailing to Ocean 10...", _reload.bind(false))


func _open_rig_kit() -> void:
	get_window().title = "Trash Tide | Ocean 10 test (not saved)"
	_start_playing(false)
	_world.set_first_person(false)
	_world.shop_screen.show_tab(UpgradeDef.Category.TOOLS)
	_world.shop_screen.open()


func _on_splash_done() -> void:
	_splash = null
	_warmed = true
	if has_node(^"DevCapture"):
		GameState.set_state(GameState.State.PLAYING)
		return
	if not Settings.speed_test_done and SaveSystem.enabled():
		GameState.set_state(GameState.State.TITLE)
		_world.show_title_view()
		await _speed_test.run()
	show_title()


func show_title(preview_continue: bool = false) -> void:
	GameState.set_state(GameState.State.TITLE)
	_world.show_title_view()
	_title = TitleScreen.new()
	_title.setup(_summary() if SaveSystem.has_loaded_game() or preview_continue else "")
	add_child(_title)
	_title.continue_wanted.connect(_start_playing)
	_title.new_game_wanted.connect(_on_new_game)
	_title.settings_wanted.connect(func() -> void:
		_title.set_shown(false)
		_menu.open())
	_title.credits_wanted.connect(func() -> void:
		_title.set_shown(false)
		_credits.open(_world.stream.stats, _world.music))
	_title.quit_wanted.connect(quit_game)
	if not SaveSystem._notice.is_empty():
		EventBus.toast_requested.emit(SaveSystem._notice, &"warning")
		SaveSystem._notice = ""


func _summary() -> String:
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


func _on_new_game() -> void:
	if not SaveSystem.has_loaded_game():
		if SaveSystem.is_protected():
			StoryDialog.ask(self, "Save protected", "We couldn't open your voyage. To keep it safe, this session won't save. You can reset progress in Settings > Voyage.", "Play without saving", "Cancel").answered.connect(func(yes: bool) -> void:
				if yes:
					_start_playing())
		else:
			_start_playing()
		return
	var box := StoryDialog.ask(self, "Start over?",
			"You have a game going (%s).\nA new game puts it aside and starts from the very beginning." % _summary(),
			"Start over", "Keep my game", &"sail")
	box.answered.connect(func(yes: bool) -> void:
		if yes and not _changing:
			if not SaveSystem.start_new_game():
				StoryDialog.ask(self, "Couldn't start over.", "We couldn't put your save aside. Check disk space and permissions.", "OK")
				return
			_changing = true
			_curtain.cover("One million pieces of trash...", _reload.bind(true)))


func _start_playing(capture_mouse: bool = true) -> void:
	if _title != null:
		_title.queue_free()
		_title = null
	_playing = true
	_world.start_playing(capture_mouse)
	SaveSystem.begin_play()


func _checkpoint() -> bool:
	if not _playing or not SaveSystem.enabled() or SaveSystem.is_protected():
		return true
	if SaveSystem.save_now():
		return true
	StoryDialog.ask(self, "Voyage not saved.", "Check free disk space and folder permissions, then try again.", "OK")
	return false


func quit_game() -> void:
	if _checkpoint():
		get_tree().quit()


func quit_to_title() -> void:
	if _changing or not _checkpoint():
		return
	_changing = true
	_curtain.cover("Returning to port...", _reload.bind(false))


func _reload(play: bool) -> void:
	_skip_title = play
	get_tree().paused = false
	TimeScale.reset()
	get_tree().reload_current_scene()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			quit_game()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if Settings.pause_on_focus_loss and GameState.simulation_running() and SaveSystem.enabled() \
					and not get_tree().paused and not _menu.is_open():
				_menu.open()


func _request_ocean() -> void:
	if _changing or GameState.state != GameState.State.POST_GAME or not GameState.ocean_complete():
		return
	_changing = true
	if DisplayServer.get_name() == "headless":
		_new_ocean()
	else:
		_curtain.cover("A whole new ocean...", _new_ocean)


## Retire every old camera and tool, but hand the live chat to the next sea.
func _new_ocean() -> void:
	if GameState.state != GameState.State.POST_GAME or not GameState.ocean_complete():
		_changing = false
		_curtain.lift()
		return
	var old: World = _world
	var scene := load("res://scenes/World.tscn") as PackedScene
	var next := scene.instantiate() as World
	next.name = old.name
	next.fresh_ocean = true
	next.new_ocean_requested.connect(_request_ocean, CONNECT_DEFERRED)
	var capture_allowed: bool = old.view.capture_allowed
	next.stream = old.stream
	next.stream.leave_ocean()
	var index: int = old.get_index()
	old.free()
	GameState.set_state(GameState.State.BOOT)
	GameState.start_new_ocean()
	TimeScale.reset()
	_world = next
	_pad.world = next
	_speed_test.world = next
	add_child(next)
	move_child(next, index)
	next.view.capture_allowed = capture_allowed
	get_tree().paused = false
	next.start_playing()
	_changing = false
	_curtain.lift()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
