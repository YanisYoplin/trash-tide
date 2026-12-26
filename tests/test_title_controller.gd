extends SceneTree
## Exercise the real Main, title, questions and gamepad router without a
## physical controller, a mouse click, a save on disk or a live chat.
## godot --headless --path . --script res://tests/test_title_controller.gd

var _failed: int = 0
var _checks: int = 0
var _answered: int = 0
var _starts: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0, true, false, true).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _button(which: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	event.pressed = down
	root.push_input(event)


func _tap(which: JoyButton) -> void:
	_button(which, true)
	_button(which, false)


func _tilt(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	root.push_input(event)


func _focused(caption: String) -> bool:
	var button := root.gui_get_focus_owner() as Button
	return button != null and button.is_visible_in_tree() and button.has_focus(true) and button.text == caption \
			and button.get_theme_stylebox(&"focus") is StyleBoxFlat


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	var saves: Node = root.get_node(^"SaveSystem")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on() or saves.enabled():
		printerr("Run with --headless and saves and chat disabled.")
		quit(1)
		return
	var state: Node = root.get_node(^"GameState")
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var world: Node = main.get_node(^"World")
	world.view.capture_allowed = false
	# Simulate the calibration interval; actual speed measurement needs a screen.
	main._speed_test._running = true
	_tap(JOY_BUTTON_START)
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(not paused and not main._menu.is_open(), "pause and back cannot interrupt calibration")
	main._speed_test._running = false
	# Exercise the real one-button dialog used at the end of the speed test.
	var dialog: GDScript = load("res://scripts/ui/StoryDialog.gd")
	var box: Node = dialog.call(&"ask", main._speed_test, "All set!", "Test graphics", "Great!", "", &"star")
	box.answered.connect(func(yes: bool) -> void: _answered += int(yes))
	_check(_focused("Great!"), "first launch focuses the speed-test acknowledgement")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(_answered == 1, "controller closes the message exactly once")
	main.show_title()
	main._title.new_game_wanted.connect(func() -> void: _starts += 1)
	_check(_focused("Set Sail!"), "fresh title selects Set Sail")
	_tilt(0.8)
	_tilt(0.95)
	_check(_focused("Settings"), "a single stick tilt moves only one row")
	_tap(JOY_BUTTON_A)
	_check(main._menu.is_open() and not main._title.can_choose(), "settings owns the controls")
	_tilt(0.0) # stick released in the other menu
	_tap(JOY_BUTTON_B)
	await process_frame
	await process_frame # the pointer menu sends a deferred pause action
	_check(_focused("Set Sail!"), "back from settings restores the default")
	_tilt(0.8)
	_tilt(0.0)
	_check(_focused("Settings"), "the first tilt after returning is not lost")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(main._credits.is_open() and not main._title.can_choose(), "credits owns the controls")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_B)
	# The credits keep consuming input until their fade-out finishes.
	while main._credits.is_open():
		await process_frame
	_check(_focused("Set Sail!") and _starts == 0, "no activation through credits")
	saves._protected = true
	_tap(JOY_BUTTON_A)
	_check(_focused("Cancel") and not state.is_playing(), "a protected save still asks first")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(_starts == 1 and not state.is_playing() and _focused("Set Sail!"), "safe choice returns to title")
	saves._protected = false
	_tap(JOY_BUTTON_A)
	_check(_starts == 2 and state.is_playing() and world.is_first_person() and InputDefaults.using_pad,
			"one press sails in first person with controller hints")
	await process_frame
	# Simulate an already-loaded voyage, not a new one with the same title.
	saves._loaded_ok = true
	main.show_title()
	_check(_focused("Continue"), "an existing voyage defaults to Continue")
	_button(JOY_BUTTON_A, true)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_button(JOY_BUTTON_A, false)
	_check(_focused("New Game") and get_first_node_in_group(&"story_dialog") == null,
			"changing selection while held cannot start over")
	_tap(JOY_BUTTON_A)
	_check(_focused("Keep my game"), "New Game opens a safe confirmation")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focused("Start over"), "the dialog, not the title, receives navigation")
	# A message above a destructive choice must get the press, never the box underneath.
	box = dialog.call(&"ask", main, "Notice", "A second message", "OK")
	box.answered.connect(func(yes: bool) -> void: _answered += int(yes))
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(_answered == 2 and _focused("Start over"), "only the topmost dialog receives confirmation")
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(_focused("New Game") and saves.has_loaded_game(), "back cancels even after choosing Start over")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	var unsafe_button := root.gui_get_focus_owner() as Button
	unsafe_button.grab_focus(true) # Like a mouse press that was dragged off the button.
	_check(not unsafe_button.has_focus(true), "simulate hidden mouse focus")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(_focused("New Game") and saves.has_loaded_game(), "invisible focus cannot choose Start over")
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_A)
	_check(state.is_playing() and world.is_first_person() and main._title == null, "Continue enters the voyage")
	main.queue_free()
	await process_frame
	print("Title controller: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(int(_failed > 0))
