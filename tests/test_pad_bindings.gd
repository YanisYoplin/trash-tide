extends SceneTree
## Real InputMap events, hints and a private settings file. No controller needed.
## godot --headless --path . --script res://tests/test_pad_bindings.gd

var _failed: int = 0
var _updates: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _matches(button: JoyButton, action: StringName) -> bool:
	var event := InputEventJoypadButton.new()
	event.device = 2 # InputMap should accept any connected controller.
	event.button_index = button
	event.pressed = true
	return event.is_action_pressed(action)


func _check_layout() -> void:
	var seen: Array[int] = []
	for action: StringName in InputDefaults.PAD_BUTTONS:
		var button: int = InputDefaults.pad_button(action)
		_check(not seen.has(button), "%s has its own button" % action)
		seen.append(button)
		var count: int = 0
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadButton:
				count += 1
		_check(count == 1 and _matches(button as JoyButton, action), "%s has one matching input" % action)
	_check(_matches(JOY_BUTTON_START, &"pause"), "Start still pauses")


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	if settings.get(&"persist"):
		printerr("Run headless with player settings writes disabled.")
		quit(1)
		return
	var bus: Node = root.get_node(^"EventBus")
	bus.connect(&"controls_changed", func() -> void: _updates += 1)
	_check_layout()
	_check(_matches(JOY_BUTTON_LEFT_SHOULDER, &"previous_tool") and _matches(JOY_BUTTON_RIGHT_SHOULDER, &"next_tool"),
			"both tool buttons are ordinary actions")
	_check(InputDefaults.pad_button(&"unknown") == -1, "unknown action has no button")
	settings.call(&"rebind_pad", &"jump", JOY_BUTTON_START)
	settings.call(&"rebind_pad", &"tiller", JOY_BUTTON_GUIDE)
	settings.call(&"rebind_pad", &"pause", JOY_BUTTON_B)
	settings.call(&"rebind_pad", &"missing", JOY_BUTTON_A)
	_check(_updates == 0 and settings.get(&"pad_binds") == {}, "reserved and unknown choices do nothing")
	Input.action_press(&"jump")
	settings.call(&"rebind_pad", &"open_shop", JOY_BUTTON_A)
	_check(not Input.is_action_pressed(&"jump"), "the old owner cannot get stuck held after a swap")
	_check(_updates == 1 and settings.get(&"pad_binds") == {"open_shop": JOY_BUTTON_A, "jump": JOY_BUTTON_Y},
			"one swap notifies the HUD once and stores only changed buttons")
	_check(_matches(JOY_BUTTON_A, &"open_shop") and _matches(JOY_BUTTON_Y, &"jump")
			and not _matches(JOY_BUTTON_Y, &"open_shop"), "new buttons work and old events disappear")
	InputDefaults.using_pad = true
	_check(InputDefaults.words("{key:open_shop}/{key:jump}") == "%s/%s" % [
			PadGlyphs.button_text(JOY_BUTTON_A), PadGlyphs.button_text(JOY_BUTTON_Y)], "hints follow the swap")
	settings.call(&"rebind_pad", &"open_shop", JOY_BUTTON_Y)
	_check(settings.get(&"pad_binds") == {}, "reversing a swap removes both overrides")
	settings.call(&"rebind_pad", &"previous_tool", JOY_BUTTON_DPAD_LEFT)
	settings.call(&"rebind_pad", &"next_tool", JOY_BUTTON_RIGHT_STICK)
	settings.call(&"rebind_pad", &"dash", JOY_BUTTON_LEFT_SHOULDER)
	settings.call(&"rebind", &"jump", "key:%d" % KEY_J)
	_check(_matches(JOY_BUTTON_DPAD_LEFT, &"previous_tool") and _matches(JOY_BUTTON_RIGHT_STICK, &"next_tool")
			and _matches(JOY_BUTTON_LEFT_STICK, &"voyage_summary"), "keyboard changes keep chained swaps and spare buttons")
	_check_layout()
	var before: int = _updates
	settings.call(&"set_value", &"gameplay", &"pad_glyphs", 2)
	_check(_updates == before + 1, "glyph changes refresh the hints")
	settings.call(&"set_value", &"gameplay", &"pad_cursor_speed", 1.75)
	_round_trip(settings)
	settings.call(&"reset_pad_binds")
	_check_layout()
	InputDefaults.using_pad = false
	_check(InputDefaults.hint(&"jump") == "J" and _matches(JOY_BUTTON_RIGHT_SHOULDER, &"next_tool")
			and settings.get(&"pad_binds") == {}, "controller reset leaves keyboard settings alone")
	print("Controller bindings: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)


func _round_trip(settings: Node) -> void:
	var path: String = OS.get_user_data_dir().path_join("test_pad_bindings.cfg")
	var copy: Node = (settings.get_script() as GDScript).new()
	_check(copy.get(&"pad_cursor_speed") == 1.0 and copy.get(&"pad_glyphs") == 0, "defaults for older settings")
	_check(settings.call(&"save_to", path) == OK and copy.call(&"load_from", path, false), "settings round trip")
	_check(copy.get(&"pad_binds") == settings.get(&"pad_binds") and copy.get(&"pad_cursor_speed") == 1.75
			and copy.get(&"pad_glyphs") == 2, "saved buttons, menu speed and glyphs survive reload")
	var broken := ConfigFile.new()
	broken.set_value("controls", "pad_binds", {"jump": JOY_BUTTON_START, "pause": JOY_BUTTON_A,
			"open_shop": "bad", "missing": 1, "tiller": -1, "dash": JOY_BUTTON_MAX})
	broken.set_value("gameplay", "pad_glyphs", 99)
	broken.set_value("gameplay", "pad_cursor_speed", -10)
	_check(broken.save(path) == OK and copy.call(&"load_from", path, false), "bad values don't prevent loading")
	_check(copy.get(&"pad_binds") == {} and copy.get(&"pad_glyphs") == 3 and copy.get(&"pad_cursor_speed") == 0.25,
			"bad bindings are discarded and options are clamped")
	DirAccess.remove_absolute(path)
	copy.free()
