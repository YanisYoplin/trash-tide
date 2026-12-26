class_name GamepadInput
extends Node
## Gameplay uses the player's bindings. Menus always use the same physical
## controls, even when the player swaps the button that opened the menu.

const STICK_DEADZONE: float = 0.18
const TRIGGER_ON: float = 0.45
const TRIGGER_OFF: float = 0.3
const LOOK_SPEED: float = 170.0 # degrees per second
const POINTER_SPEED: float = 0.95 # viewport heights per second
const SCROLL_EVERY: float = 0.09
const MOUSE_WAITS: int = 1200 # Ignore small mouse nudges just after a pad input.

var world: World:
	set(next):
		world = next
		if next.is_node_ready():
			_world_ready()
		else:
			next.ready.connect(_world_ready, CONNECT_ONE_SHOT)
var menu: SettingsMenu
var _device: int = 0
var _pulled: Dictionary[StringName, bool] = {}
var _pad_at: int = -10000
var _scroll_wait: float = 0.0
var _prices: PriceMenu
var _credits: CreditsScreen
var _cheats: CheatPanel
var _panel: CanvasLayer
var _rows := PadMenuNav.new()
var _cursor := PadCursor.new()
var _direction: int = -1
var _repeat: float = 0.0
var _tilt := Vector2.ZERO
var _from_stick: bool = false


func _ready() -> void:
	name = "GamepadInput"
	process_mode = Node.PROCESS_MODE_ALWAYS
	var overlay := CanvasLayer.new()
	overlay.layer = 96 # above menus but below questions
	add_child(overlay)
	overlay.add_child(_cursor)
	Input.joy_connection_changed.connect(_connection)
	# Main creates these two layers after the controller.
	_find_panels.call_deferred()


# New Ocean+ replaces the world, including the optional debug panel.
func _world_ready() -> void:
	_cheats = world.get_node_or_null(^"CheatPanel") as CheatPanel


func _find_panels() -> void:
	_prices = get_tree().get_first_node_in_group(&"price_menu") as PriceMenu
	_credits = get_tree().get_first_node_in_group(&"credits") as CreditsScreen


func _exit_tree() -> void:
	InputDefaults.using_pad = false
	_restore_mouse()


func _connection(device: int, connected: bool) -> void:
	if not connected and _device == device:
		_use_pad(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_stop_repeat()


func _playing() -> bool:
	return GameState.is_playing() and not get_tree().paused and StoryDialog.active == null \
			and not world.stream_panel.visible and (_cheats == null or not _cheats.visible)


# Credits consume their own events, but still need to switch the hints.
func track_device(event: InputEvent) -> void:
	if event.device == -7:
		return # Our own free cursor, not a switch back to the mouse.
	var button := event as InputEventJoypadButton
	var stick := event as InputEventJoypadMotion
	if button != null or (stick != null and absf(stick.axis_value) > TRIGGER_ON):
		_device = event.device
		_pad_at = Time.get_ticks_msec()
		PadGlyphs.set_device(_device)
		_use_pad(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		_use_pad(false)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 3.0 \
			and (not _playing() or Time.get_ticks_msec() - _pad_at > MOUSE_WAITS):
		_use_pad(false)


func _input(event: InputEvent) -> void:
	track_device(event)
	var button := event as InputEventJoypadButton
	var stick := event as InputEventJoypadMotion
	if button == null and stick == null:
		return
	var choices: MenuChoices = _menu_choices()
	if choices != null:
		_sync_panel(null)
		get_viewport().set_input_as_handled()
		_navigate(choices, button, stick)
		return
	if _playing():
		if button != null and button.pressed:
			if button.is_action_pressed(&"previous_tool"):
				_step_tool(-1)
			elif button.is_action_pressed(&"next_tool"):
				_step_tool(1)
		return # Gameplay actions go on to the world.
	if not InputDefaults.using_pad:
		return
	var active: CanvasLayer = _active_panel()
	var entering: bool = active != _panel
	_sync_panel(active)
	if _panel == null:
		return
	get_viewport().set_input_as_handled()
	# Switching from the mouse must never spend coins, buy a skill or
	# change an option before the player has seen the highlight.
	if entering and button != null and button.button_index == JOY_BUTTON_A and not menu.is_binding_pad():
		return
	if _panel == menu and menu.is_binding_pad():
		_stop_repeat()
		if button != null:
			menu.handle_pad_binding(button)
	elif button != null:
		_panel_button(button)
	elif not _cursor.visible and stick.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_tilt[stick.axis] = stick.axis_value
		var axis: int = _tilt.abs().max_axis_index()
		if absf(_tilt[axis]) < TRIGGER_OFF:
			if _from_stick:
				_stop_repeat()
		elif absf(_tilt[axis]) > TRIGGER_ON:
			var move: int = (JOY_BUTTON_DPAD_RIGHT if _tilt.x > 0 else JOY_BUTTON_DPAD_LEFT) if axis == 0 \
					else (JOY_BUTTON_DPAD_DOWN if _tilt.y > 0 else JOY_BUTTON_DPAD_UP)
			if move != _direction:
				_begin_move(move, true)


func _menu_choices() -> MenuChoices:
	if StoryDialog.active != null:
		return StoryDialog.active.choices
	if GameState.state == GameState.State.TITLE:
		var title := get_tree().get_first_node_in_group(&"title_screen") as TitleScreen
		if title != null and title.can_choose():
			return title.choices
	if GameState.state == GameState.State.POST_GAME and world.win.screen.can_choose():
		return world.win.screen.choices
	return null


func _navigate(choices: MenuChoices, button: InputEventJoypadButton, stick: InputEventJoypadMotion) -> void:
	if stick != null:
		if stick.axis == (JOY_AXIS_LEFT_X if choices.horizontal else JOY_AXIS_LEFT_Y):
			choices.tilt(stick.axis_value)
	elif button.button_index == JOY_BUTTON_A:
		choices.confirm(button.pressed)
	elif button.pressed:
		if button.button_index == JOY_BUTTON_B or button.is_action_pressed(&"pause"):
			if StoryDialog.active != null:
				StoryDialog.active.cancel()
			elif GameState.state == GameState.State.POST_GAME:
				world.win.keep_sailing()
		elif button.button_index == (JOY_BUTTON_DPAD_LEFT if choices.horizontal else JOY_BUTTON_DPAD_UP):
			choices.move(-1)
		elif button.button_index == (JOY_BUTTON_DPAD_RIGHT if choices.horizontal else JOY_BUTTON_DPAD_DOWN):
			choices.move(1)


func _active_panel() -> CanvasLayer:
	if StoryDialog.active != null or (_credits != null and _credits.is_open()):
		return null
	if _prices != null and _prices.is_open():
		return _prices
	if world.stream_panel.visible:
		return world.stream_panel
	if _cheats != null and _cheats.visible:
		return _cheats
	if menu.is_open():
		return menu
	if world.shop_screen.is_open():
		return world.shop_screen
	if world.skill_screen.is_open():
		return world.skill_screen
	return null


func _sync_panel(panel: CanvasLayer) -> void:
	if panel == _panel:
		return
	_stop_repeat()
	if _panel == menu:
		menu.pad_cursor(false)
	_cursor.stop()
	_panel = panel
	if panel == null:
		return
	if panel == world.shop_screen:
		world.shop_screen.pad_focus()
	elif panel == world.skill_screen:
		world.skill_screen.pad_focus()
	elif panel == menu or panel == _prices:
		_rows.enter(panel)
	else:
		_cursor.start() # Debug and simulator panels use the pointer.


func _toggle_cursor() -> void:
	_stop_repeat()
	if _cursor.visible:
		_cursor.stop()
	else:
		_cursor.start()
		if _panel == world.skill_screen:
			_cursor.position = world.skill_screen.pad_cursor_origin()
	if _panel == world.shop_screen:
		world.shop_screen.pad_cursor(_cursor.visible)
	elif _panel == world.skill_screen:
		world.skill_screen.pad_cursor(_cursor.visible)
		if _cursor.visible:
			_cursor.move_by(Vector2.ZERO) # Hover the stop under the newly enabled cursor.
	else:
		if _panel == menu:
			menu.pad_cursor(_cursor.visible)
		if not _cursor.visible:
			_rows.focus(_panel)
	AudioBus.play(&"ui_hover")


func _panel_button(button: InputEventJoypadButton) -> void:
	var key: int = button.button_index
	if not button.pressed:
		if key == _direction:
			_stop_repeat()
		if key == JOY_BUTTON_A and _cursor.held:
			_cursor.click(false)
		return
	if key == JOY_BUTTON_B or key == JOY_BUTTON_START:
		var closing: CanvasLayer = _panel
		_sync_panel(null)
		if closing == world.stream_panel or closing == _cheats:
			closing.hide()
		else:
			closing.call(&"close")
		return
	if key == JOY_BUTTON_RIGHT_STICK and _panel != world.stream_panel and _panel != _cheats:
		_toggle_cursor()
		return
	if _cursor.visible:
		if key == JOY_BUTTON_A:
			_cursor.click(true)
		elif _panel == world.shop_screen and not _cursor.held:
			# Keep shop shortcuts, but don't change an order while a click is down.
			world.shop_screen.pad_navigate(key)
		return
	if key in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		_begin_move(key, false)
	else:
		_stop_repeat()
		_send(key)


func _send(key: int) -> void:
	if _panel == world.shop_screen:
		world.shop_screen.pad_navigate(key)
	elif _panel == world.skill_screen:
		world.skill_screen.pad_navigate(key)
	else:
		_rows.navigate(_panel, key)


func _begin_move(key: int, from_stick: bool) -> void:
	_direction = key
	_from_stick = from_stick
	_repeat = world.feel.pad_repeat_delay
	_send(key)


func _stop_repeat() -> void:
	_direction = -1
	_tilt = Vector2.ZERO
	_from_stick = false


func _use_pad(on: bool) -> void:
	if InputDefaults.using_pad == on:
		return
	InputDefaults.using_pad = on
	if not on:
		_sync_panel(null)
		_restore_mouse()
	EventBus.controls_changed.emit()


func _restore_mouse() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	_trigger(&"grab", JOY_AXIS_TRIGGER_RIGHT)
	_trigger(&"deposit", JOY_AXIS_TRIGGER_LEFT)
	if not InputDefaults.using_pad:
		return
	var real: float = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	var right: Vector2 = _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if right != Vector2.ZERO:
		_pad_at = Time.get_ticks_msec()
	if _playing():
		_sync_panel(null)
		_restore_mouse()
		if right != Vector2.ZERO:
			var turn: Vector2 = right * deg_to_rad(LOOK_SPEED) * Settings.pad_look_speed * real
			if Settings.pad_invert_y:
				turn.y = -turn.y
			world.look_by(turn)
		return
	_sync_panel(_active_panel())
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if _panel == null or menu.is_binding_pad():
		return
	if _cursor.visible:
		var left: Vector2 = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		if left != Vector2.ZERO:
			_cursor.move_by(left * get_viewport().get_visible_rect().size.y * POINTER_SPEED * Settings.pad_cursor_speed * real)
	else:
		if (_panel == menu or _panel == _prices) and get_viewport().gui_get_focus_owner() == null:
			_rows.focus(_panel) # Option/check changes rebuild the settings rows.
		if _direction >= 0:
			_repeat -= real
			if _repeat <= 0.0:
				_repeat = world.feel.pad_repeat_every
				_send(_direction)
	_scroll_wait -= real
	if absf(right.y) > TRIGGER_OFF and _scroll_wait <= 0.0:
		_scroll_wait = SCROLL_EVERY / absf(right.y)
		if _cursor.visible:
			_cursor.scroll(right.y > 0.0)
		elif _direction < 0:
			_send(JOY_BUTTON_DPAD_DOWN if right.y > 0.0 else JOY_BUTTON_DPAD_UP)


func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	return curve(Vector2(Input.get_joy_axis(_device, x), Input.get_joy_axis(_device, y)))


static func curve(raw: Vector2) -> Vector2:
	var far: float = raw.length()
	if far <= STICK_DEADZONE:
		return Vector2.ZERO
	var u: float = minf((far - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 1.0)
	return raw / far * u * u * (1.6 - 0.6 * u)


## A trigger is a half-axis: turn it into one clean press and one release.
func _trigger(action: StringName, axis: JoyAxis) -> void:
	var v: float = Input.get_joy_axis(_device, axis)
	var was: bool = _pulled.get(action, false)
	var now: bool = v > (TRIGGER_OFF if was else TRIGGER_ON)
	if now != was:
		_pulled[action] = now
		if not now or _playing():
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = now
			Input.parse_input_event(ev)


## The next tool on the hotbar (skipping empty slots).
func _step_tool(by: int) -> void:
	var p: Progress = GameState.progress
	var n: int = p.slots.size()
	for k: int in range(1, n):
		var i: int = posmod(p.active_slot + by * k, n)
		if p.slots[i] != null:
			GameState.select_tool(i)
			return
