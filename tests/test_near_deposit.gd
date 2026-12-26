extends SceneTree
## godot --headless --path . --script res://tests/test_near_deposit.gd
## Use the real deck, input map, HUD and flights. Step animations by hand so
## the Recycler never crunches a queued item between the press and our check.

var _failed: int = 0
var _checks: int = 0
var _deposited: int = 0
var _refusal: StringName


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _right_click() -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = down
		event.position = root.get_visible_rect().get_center()
		root.push_input(event, true)


func _run() -> void:
	quit(1) # Also fail if a scene or script can't load.
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.get(&"persist") or settings.call(&"any_chat_on"):
		printerr("Run this isolated test with --headless.")
		return
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.call(&"start_playing")
	var state: Node = root.get_node(^"GameState")
	var bus: Node = root.get_node(^"EventBus")
	bus.connect(&"trash_deposited", func(n: int, _coins: float) -> void: _deposited += n)
	bus.connect(&"action_refused", func(why: StringName, _at: Vector3) -> void: _refusal = why)
	var player: Node = world.get(&"player_control")
	var view: Node = world.get(&"view")
	var cam: Camera3D = view.get(&"camera")
	var machine: Node = world.get(&"recycler")
	var hopper: Vector3 = machine.call(&"hopper_world_position")
	var hud: Node = world.get(&"hud")
	var prompt: Label = hud.get(&"_look_label")
	var hint: Label = hud.get(&"_hint_label")
	var hands: DeckhandHands = world.get(&"hands")
	var field: TrashField = world.get(&"field")
	var targets: Array[Vector2i] = []
	if field.gather_capsule(player.call(&"reach_segment"), player.call(&"reach_radius"), 1, -1, targets) == 0:
		printerr("No reachable starting trash.")
		return
	var piece: Vector2i = targets[0]
	var ty: int = field.slot_type(piece.x, piece.y)
	_expect(player.call(&"grab", piece) and hands.is_holding(), "real hand grab starts")
	view.call(&"snap_to", 0.0, 0.0)
	player.call(&"_process", 0.0)
	hud.call(&"_process", 0.0)
	_expect(player.call(&"aim") != &"drop" and player.call(&"can_deposit_here"), "level view at dinghy tiller needs no aiming")
	_press(&"grab")
	_expect(_deposited == 0 and state.get(&"hold") == PackedInt32Array([ty]), "off-target grab never unloads")
	_expect((hud.get(&"_look_box") as Control).visible and "Right click or E to unload" in prompt.text,
			"nearby shortcut and key share one hint")
	InputDefaults.apply({"deposit": "key:%d" % KEY_P})
	bus.emit_signal(&"controls_changed")
	_expect("P to unload" in prompt.text, "live key change")
	settings.set(&"pad_glyphs", PadGlyphs.PLAYSTATION)
	InputDefaults.using_pad = true
	bus.emit_signal(&"controls_changed")
	_expect("L2 to unload" in prompt.text, "live controller change")

	# The dedicated button stays available even if you're watching the water.
	view.call(&"snap_to", 180.0, -65.0)
	hud.call(&"_process", 0.0)
	_expect(player.call(&"can_deposit_here") and "L2" in prompt.text, "no need to turn around")
	view.call(&"snap_to", 0.0, 0.0)
	var helm: Transform3D = cam.global_transform
	var fp: FirstPersonDef = view.get(&"def")
	cam.global_position = hopper + Vector3.BACK * (fp.interact_distance + 0.01)
	cam.look_at(hopper)
	hud.call(&"_process", 0.0)
	_press(&"deposit")
	_expect(_refusal == &"look_at_recycler" and "L2" in hint.text, "out of reach shows the correct binding")
	_expect(not player.call(&"can_deposit_here") and _deposited == 0, "even perfect aim cannot unload remotely")
	_refusal = &""
	_right_click()
	_expect(_refusal == &"look_at_recycler" and _deposited == 0, "right click respects the same reach limit")
	cam.global_transform = helm
	var walker: Node = world.get(&"walker")
	walker.set(&"_overboard", 0.0)
	_press(&"deposit")
	_expect(_deposited == 0, "cannot unload while overboard")
	walker.set(&"_overboard", -1.0)
	var cap: int = machine.call(&"capacity")
	for i: int in cap:
		machine.call(&"accept", 0)
	_expect(not machine.call(&"has_room"), "hopper full for the conveyor")
	_press(&"deposit")
	_press(&"deposit")
	_expect(_deposited == 1 and _refusal == &"hold_empty" and hands.is_holding() and machine.call(&"waiting") == cap,
			"deposit during reach commits once, without skipping the hand animation")
	for step: int in 3:
		hands.advance(1.0)
	# Turn away just as the hands finish fetching the catch. It should
	# go down out of view, not through the camera on its way to the hopper.
	cam.look_at(cam.global_position + (cam.global_position - hopper))
	hands.advance(hands.def.drop_move_time * 0.9)
	var movement: Vector3 = hands._piece_xf.origin - hands._carry_xf.origin
	_expect(movement.y < 0.0 and is_zero_approx(movement.z), "backward drop stays in front until release")
	for step: int in 3:
		hands.advance(1.0)
	world.get(&"juice").call(&"_process", 1.0)
	_expect(hands.is_idle() and machine.call(&"waiting") == cap + 1 and machine.get(&"queue")[cap] == ty,
			"manual drop reaches the full queue once")

	var pile: HoldPile = world.get(&"hold_pile")
	state.call(&"hold_push", ty)
	pile.add_piece(ty, 0.0, 0.0, 1.0, 2.0)
	view.call(&"look_at_point", hopper)
	player.call(&"_process", 0.0)
	_expect(player.call(&"aim") == &"drop", "aimed hopper still lights up")
	_press(&"grab")
	world.get(&"juice").call(&"_process", 1.0)
	_expect(_deposited == 2 and pile.count() == 0 and machine.call(&"waiting") == cap + 2
			and machine.get(&"queue_combo")[cap + 1] == 2.0, "aimed click still unloads the pile with its combo")
	# The keyboard binding itself must work too, not just its label. Look
	# past the hopper again, this time carrying a piece on the deck.
	InputDefaults.using_pad = false
	bus.emit_signal(&"controls_changed")
	state.call(&"hold_push", ty)
	pile.add_piece(ty, 0.0, 0.0, 1.0, 1.5)
	view.call(&"snap_to", 180.0, 0.0)
	player.call(&"_process", 0.0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_P
	key.pressed = true
	root.push_input(key)
	world.get(&"juice").call(&"_process", 1.0)
	_expect(_deposited == 3 and pile.count() == 0 and machine.call(&"waiting") == cap + 3
			and machine.get(&"queue_combo")[cap + 2] == 1.5, "rebound key unloads off-target with combo intact")
	state.call(&"hold_push", ty)
	pile.add_piece(ty, 0.0, 0.0, 1.0, 1.5)
	var binds: Dictionary = InputDefaults.rebind({"deposit": "key:%d" % KEY_P}, &"jump", "mouse:%d" % MOUSE_BUTTON_RIGHT)
	InputDefaults.apply(binds)
	_right_click()
	_expect(_deposited == 3 and InputDefaults.deposit_hint() == "P", "a custom right-button action takes priority")
	InputDefaults.apply({})
	_right_click()
	world.get(&"juice").call(&"_process", 1.0)
	_expect(_deposited == 4 and pile.count() == 0 and machine.call(&"waiting") == cap + 4
			and machine.get(&"queue_combo")[cap + 3] == 1.5, "right click behind the hopper unloads exactly once with combo")
	print("Nearby deposit: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)
