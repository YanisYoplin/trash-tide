extends SceneTree
## godot --headless --path . --script res://tests/test_keyboard_play.gd
## Exercise Main's actual input routing without a controller, saves or live chat.

var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0, true, false, true).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _key(code: Key, down: bool) -> void:
	# push_input alone doesn't update the held keys that walking polls each tick.
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _move(at: Vector2, by: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = by
	root.push_input(motion, true)


func _mouse(at: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.global_position = at
	event.pressed = down
	root.push_input(event, true)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_mouse(at, button, true)
	_mouse(at, button, false)


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on() \
			or root.get_node(^"SaveSystem").enabled() or not Input.get_connected_joypads().is_empty():
		printerr("Run headless with no saves, chats or connected controllers.")
		quit(1)
		return
	var state: Node = root.get_node(^"GameState")
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var world: Node = main.get_node(^"World")
	var view: Node = world.view
	var walker: Node = world.walker
	var center: Vector2 = root.get_visible_rect().get_center()
	if OS.get_cmdline_user_args().has("--playtest"):
		_check(not view.is_captured() and not main.has_node(^"DevCapture") and world.boat_node().read_input,
				"hands-on mode waits for a click, with no camera script and sailing enabled")
	else:
		main.show_title()
		await process_frame
		await process_frame
		var start: Control = root.gui_get_focus_owner()
		var button: Vector2 = start.get_global_rect().get_center()
		_move(button, Vector2.ZERO)
		_click(button)
		await process_frame
	_check(state.is_playing() and world.is_first_person() and not InputDefaults.using_pad,
			"start in first person with keyboard hints")
	# Alt-Tab releases the pointer. Regaining it shouldn't also use a tool.
	view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not view.is_captured(), "switching windows releases the mouse")
	_move(center, Vector2.ZERO)
	_click(center)
	_check(view.is_captured() and state.hold.is_empty(), "click through the HUD to start looking")
	var yaw: float = view.yaw
	var pitch: float = view.pitch
	_move(center, Vector2(50, 30))
	_check(view.yaw < yaw and view.pitch < pitch, "mouse turns right and down")

	_tap(KEY_F)
	_check(not walker.at_tiller, "F leaves the tiller")
	var start_pos: Vector3 = walker.pos
	_tap(KEY_F2)
	Input.action_press(&"sail_forward")
	walker._physics_process(1.0 / 60.0)
	Input.action_release(&"sail_forward")
	_check(view.panel_open() and walker.pos == start_pos, "the simulator cursor cannot walk the deck")
	_tap(KEY_F2)
	_key(KEY_W, true)
	for i: int in 6:
		await physics_frame
	_key(KEY_W, false)
	_check(walker.pos.z < start_pos.z and not Input.is_action_pressed(&"sail_forward"), "W walks toward the bow and releases")
	_tap(KEY_F)
	_check(walker.at_tiller, "F takes the tiller again")

	_tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	_check(paused and main._menu.is_open() and not view.is_captured(), "Escape pauses and releases the mouse")
	yaw = view.yaw
	_move(center, Vector2(60, 0))
	_tap(KEY_F)
	_check(view.yaw == yaw and walker.at_tiller, "pause blocks looking and leaving the tiller")
	_tap(KEY_ESCAPE)
	await process_frame
	_check(not paused and state.is_playing() and view.is_captured(), "Escape resumes and restores mouse look")
	_tap(KEY_TAB)
	await process_frame
	_check(world.shop_screen.is_open() and not paused and not view.is_captured(), "Tab opens the live shop")
	_tap(KEY_ESCAPE)
	await process_frame
	_check(not world.shop_screen.is_open() and state.is_playing() and not paused and view.is_captured(),
			"Escape closes only the shop and restores mouse look")

	# Aim with mouse deltas, not a direct grab or a camera teleport.
	var player: Node = world.player_control
	var field: TrashField = world.field
	var targets: Array[Vector2i] = []
	field.gather_capsule(player.reach_segment(), player.reach_radius(), 16, -1, targets)
	var sensitivity: float = deg_to_rad(view.def.degrees_per_pixel) * settings.mouse_sensitivity
	for piece: Vector2i in targets:
		var p: Vector2 = field.slot_position(piece.x, piece.y)
		var point := Vector3(p.x, 0.0, p.y) + WaveMath.displacement(p.x, p.y, WaveMath.shader_time)
		var angles: Vector2 = LookMath.angles_toward(view._level.inverse() * (point - view.camera.global_position))
		_move(center, (Vector2(view.yaw, view.pitch) - angles) / sensitivity)
		await process_frame
		if player.aim() == &"grab":
			break
	_check(player.aim() == &"grab", "mouse can aim at reachable trash after both menus")
	var before: int = field.remaining
	_click(center)
	_check(field.remaining == before - 1 and state.hold.size() == 1, "left click grabs exactly one piece")
	view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_click(center, MOUSE_BUTTON_RIGHT)
	_check(view.is_captured() and state.hold.size() == 1, "first right click after switching windows only restores look")
	_mouse(center, MOUSE_BUTTON_RIGHT, true)
	_check(state.hold.is_empty(), "right button unloads immediately at the tiller")
	_mouse(center, MOUSE_BUTTON_RIGHT, false)
	state.hold_push(0)
	world.hold_pile.add_piece(0, 0.0, 0.0, 1.0, 1.0)
	_tap(KEY_E)
	_check(state.hold.is_empty(), "E still unloads at the tiller")

	# In a debug session, opening the cheat panel gives the pointer back.
	var cheats := world.get_node_or_null(^"CheatPanel") as CanvasLayer
	if cheats != null:
		_tap(KEY_F3)
		_check(cheats.visible and not view.is_captured(), "F3 releases the mouse for debug buttons")
		_click(center)
		_check(not view.is_captured() and not player._grab_held and state.hold.is_empty(),
				"clicking beside a debug panel doesn't steal the mouse or collect trash")
		_tap(KEY_F2)
		_tap(KEY_F3)
		_check(not cheats.visible and not view.is_captured(), "the simulator still needs the pointer")
		_tap(KEY_F2)
		_check(view.is_captured(), "closing the last debug panel restores look without an extra click")
		_tap(KEY_F3)
		_tap(KEY_F3)
		_check(view.is_captured(), "closing cheats alone restores look")
	_tap(KEY_V)
	_check(not world.is_first_person() and not view.is_captured(), "chase camera frees the pointer")
	_mouse(center, MOUSE_BUTTON_LEFT, true)
	_check(player._grab_held, "the chase camera starts a held grab")
	_tap(KEY_F2)
	_mouse(center, MOUSE_BUTTON_LEFT, false)
	Input.action_press(&"sail_right")
	world.boat_node().sail_step(1.0 / 60.0)
	Input.action_release(&"sail_right")
	_check(not player._can_act() and world.boat_node().steer == 0.0, "the simulator cursor cannot use tools or steer")
	_tap(KEY_F2)
	_check(not player._grab_held and player._can_act(), "closing the simulator cannot restart a held tool")
	state.hold_push(0)
	world.hold_pile.add_piece(0, 0.0, 0.0, 1.0, 1.0)
	var rig: Node = player.camera_rig
	var angle: float = rig._look_yaw
	_mouse(center, MOUSE_BUTTON_RIGHT, true)
	_move(center + Vector2(40, 0), Vector2(40, 0))
	_check(rig._look_yaw != angle and state.hold.size() == 1, "right drag turns without dumping the hold")
	_move(center, Vector2(-40, 0))
	_mouse(center, MOUSE_BUTTON_RIGHT, false)
	_check(state.hold.size() == 1, "drag back to the start doesn't become a click")
	_mouse(center, MOUSE_BUTTON_RIGHT, true)
	_tap(KEY_F2)
	_tap(KEY_F2)
	_mouse(center, MOUSE_BUTTON_RIGHT, false)
	_check(state.hold.size() == 1, "opening the simulator cancels a pending click")
	_mouse(center, MOUSE_BUTTON_RIGHT, true)
	rig.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_mouse(center, MOUSE_BUTTON_RIGHT, false)
	_check(state.hold.size() == 1, "switching away cancels a pending click")
	angle = rig._look_yaw
	_mouse(center, MOUSE_BUTTON_RIGHT, true)
	_move(center + Vector2.ONE, Vector2.ONE)
	_mouse(center + Vector2.ONE, MOUSE_BUTTON_RIGHT, false)
	_check(state.hold.is_empty() and rig._look_yaw == angle, "a slightly shaky click unloads without moving the camera")
	_tap(KEY_V)
	_check(world.is_first_person() and view.is_captured(), "returning to the deck restores look")

	# Reproduce switching back to the keyboard after unplugging a pad in a menu.
	for down: bool in [true, false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_Y
		pad.pressed = down
		root.push_input(pad)
	await process_frame
	_check(world.shop_screen.is_open() and InputDefaults.using_pad, "simulated controller owns the shop")
	Input.joy_connection_changed.emit(0, false)
	_check(not InputDefaults.using_pad, "disconnect immediately restores keyboard controls")
	_tap(KEY_ESCAPE)
	await process_frame
	yaw = view.yaw
	_move(center, Vector2(-40, 0))
	_check(state.is_playing() and view.yaw > yaw, "Escape and mouse look still work after disconnect")
	var boat: Node = world.boat_node()
	_key(KEY_W, true)
	_key(KEY_D, true)
	await physics_frame
	await physics_frame
	_check(boat.throttle > 0.0 and boat.steer > 0.0, "W and D drive the tiller after disconnect")
	_key(KEY_W, false)
	_key(KEY_D, false)
	await physics_frame
	_check(boat.throttle == 0.0 and boat.steer == 0.0, "releasing both keys stops steering")
	await _test_chase_pilot(world, state, settings)
	main.queue_free()
	await process_frame
	print("Keyboard and mouse: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(int(_failed > 0))


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad_tap(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event)


func _test_chase_pilot(world: Node, state: Node, settings: Node) -> void:
	var boat: Node = world.boat_node()
	var walker: Node = world.walker
	var pilot: Autopilot = boat.autopilot
	var badge: Control = world.hud._steering_switch
	var status: Label = world.hud._steering
	var upgrade: UpgradeDef = world.shop.find(&"autopilot")
	_tap(KEY_F)
	_tap(KEY_V)
	_tap(KEY_F)
	await process_frame
	await process_frame
	_check(boat.at_helm and walker.at_tiller and not badge.is_visible_in_tree(), "chase view without Autopilot stays manual")

	state.grant(upgrade, 1)
	_key(KEY_W, true)
	await physics_frame
	await physics_frame
	_tap(KEY_F)
	var throttle: float = pilot.held_throttle
	await physics_frame
	_key(KEY_W, false)
	_tap(KEY_V)
	_tap(KEY_V)
	await process_frame
	await process_frame
	_check(not boat.at_helm and throttle > 0.0 and pilot.held_throttle == throttle and is_equal_approx(boat.throttle, throttle),
			"Cruise keeps the captured speed across camera changes even when engaged while holding W")
	_check(badge.is_visible_in_tree() and status.text == "CRUISE" and badge.accessibility_name == "Take over: F",
			"chase shows current Cruise mode separately from taking over")
	_tap(KEY_F)
	_check(boat.at_helm and walker.at_tiller, "F takes manual control in chase view")

	state.grant(upgrade, 1)
	_tap(KEY_V)
	_tap(KEY_F)
	_key(KEY_W, true)
	for i: int in 6:
		await physics_frame
	var feet: Vector3 = walker.pos
	var goal: Vector2 = pilot.target
	_tap(KEY_V)
	_tap(KEY_SPACE)
	await physics_frame
	await physics_frame
	_key(KEY_W, false)
	_check(goal.is_finite() and pilot.target == goal and not boat.at_helm and world.minimap._target() == goal,
			"V preserves the real Trash Seeker route and a held walking key cannot cancel it")
	_check(walker.on_ground and walker.pos == feet and feet != walker.tiller_spot(), "no jumping or walking from chase view")
	var rig: Node = world.player_control.camera_rig
	var distance: float = rig._distance_goal
	var center: Vector2 = root.get_visible_rect().get_center()
	_click(center, MOUSE_BUTTON_WHEEL_UP)
	_mouse(center, MOUSE_BUTTON_RIGHT, true)
	_move(center, Vector2(60, 0))
	_mouse(center, MOUSE_BUTTON_RIGHT, false)
	_check(rig._look_yaw != 0.0 and rig._distance_goal < distance and not boat.at_helm, "orbit and zoom without taking over")
	var pieces: Array[Vector2i] = []
	var player: Node = world.player_control
	world.field.gather_capsule(player.reach_segment(), player.reach_radius(), 1, -1, pieces)
	_check(not pieces.is_empty() and player.grab(pieces[0]) and state.hold.size() == 1, "grab from the hull while seeking")
	_tap(KEY_E)
	_check(state.hold.is_empty() and not boat.at_helm, "unload without taking over")
	_tap(KEY_F2)
	_key(KEY_D, true)
	_tap(KEY_F2)
	await physics_frame
	_key(KEY_D, false)
	_check(not boat.at_helm, "closing the simulator with a direction held cannot steal the tiller")
	_tap(KEY_V)
	_check(not walker.at_tiller and walker.pos == feet and world.is_first_person(), "back on deck where you left off")
	_tap(KEY_V)
	_key(KEY_A, true)
	await physics_frame
	await physics_frame
	_key(KEY_A, false)
	_check(boat.at_helm and walker.at_tiller and boat.steer < 0.0 and not world.minimap._target().is_finite(),
			"a fresh steering key takes over and clears the route")

	await process_frame
	_check(status.is_visible_in_tree() and status.text == "MANUAL" and badge.accessibility_name == "Start Auto: F",
			"manual takeover shows the exact action to start seeking again")
	_pad_tap(JOY_BUTTON_X)
	_stick(JOY_AXIS_RIGHT_X, 0.8)
	_stick(JOY_AXIS_RIGHT_X, 0.0)
	_stick(JOY_AXIS_LEFT_X, InputDefaults.DEADZONE * 0.5)
	await process_frame
	await process_frame
	_check(not boat.at_helm and status.text == "AUTO · Trash Seeker" and badge.accessibility_name.begins_with("Take over:"),
			"pad look and stick drift leave seeking on")
	_stick(JOY_AXIS_LEFT_X, 0.8)
	await physics_frame
	await physics_frame
	_check(boat.at_helm and boat.steer > 0.0, "left stick takes over and steers")
	_pad_tap(JOY_BUTTON_X)
	await process_frame
	_stick(JOY_AXIS_LEFT_X, 0.9)
	_check(not boat.at_helm, "a stick still held after engaging the pilot is not a fresh turn")
	_stick(JOY_AXIS_LEFT_X, 0.0)
	_pad_tap(JOY_BUTTON_X)
	settings.rebind_pad(&"tiller", JOY_BUTTON_B)
	_pad_tap(JOY_BUTTON_B)
	_check(not boat.at_helm and not world.is_first_person(), "rebound tiller engages seeking in chase view")
	_pad_tap(JOY_BUTTON_X)
	_check(not boat.at_helm and world.is_first_person(), "rebound camera returns to deck without interrupting seeking")
	settings.reset_pad_binds()
