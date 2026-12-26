class_name GamepadInput
extends Node
## Everything a controller does beyond plain buttons (Phase 9, a child of Main):
##
##   * while playing: the right stick looks around, the triggers grab and
##     deposit, the shoulder buttons step through your tools
##   * title and questions: left stick or D-pad selects, A confirms
##   * other menus: the left stick moves the mouse pointer, A clicks, B goes
##     back and the right stick scrolls
##   * it notices whether you last used the controller or the keyboard/mouse,
##     so the hints on screen name the right button
##
## The simple buttons and the left stick are ordinary input actions
## (InputDefaults). With no controller plugged in this does nothing.

const STICK_DEADZONE: float = 0.18
const TRIGGER_ON: float = 0.45
const TRIGGER_OFF: float = 0.3
## Looking around at full stick: degrees per second (x Settings.pad_look_speed).
const LOOK_SPEED: float = 170.0
## The menu pointer at full stick: screen heights per second.
const POINTER_SPEED: float = 0.95
const SCROLL_EVERY: float = 0.09
## A nudged mouse doesn't count until the controller has been still this long (ms).
const MOUSE_WAITS: int = 1200

var world: World

var _device: int = 0
var _pulled: Dictionary[StringName, bool] = {}
var _scroll_wait: float = 0.0
var _pointer := Vector2.ZERO
var _warped_at: int = -10000
var _pad_at: int = -10000


func _ready() -> void:
	name = "GamepadInput"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	InputDefaults.using_pad = false


func _playing() -> bool:
	return GameState.is_playing() and not get_tree().paused and StoryDialog.active == null


func _input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	var stick := event as InputEventJoypadMotion
	if button != null or (stick != null and absf(stick.axis_value) > TRIGGER_ON):
		_device = event.device
		_pad_at = Time.get_ticks_msec()
		_use_pad(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		if event.device != -7: # -7 = a click we made ourselves
			_use_pad(false)
	elif event is InputEventMouseMotion and Time.get_ticks_msec() - maxi(_warped_at, _pad_at) > MOUSE_WAITS \
			and (event as InputEventMouseMotion).relative.length() > 3.0:
		_use_pad(false)
	if button != null or stick != null:
		var choices: MenuChoices = _menu_choices()
		if choices != null:
			get_viewport().set_input_as_handled()
			_navigate(choices, button, stick)
			return
	if button == null:
		return
	if _playing():
		if button.pressed and button.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_step_tool(-1)
		elif button.pressed and button.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_step_tool(1)
	elif button.button_index == JOY_BUTTON_A:
		_click(button.pressed)
		get_viewport().set_input_as_handled()
	elif button.button_index == JOY_BUTTON_B:
		if button.pressed:
			_press_action.call_deferred(&"pause", true)
			_press_action.call_deferred(&"pause", false)
		get_viewport().set_input_as_handled()


## One owner for both navigation and confirm. A question always wins over
## the title beneath it, even on the frame the question closes.
func _menu_choices() -> MenuChoices:
	if StoryDialog.active != null:
		return StoryDialog.active.choices
	if GameState.state == GameState.State.TITLE:
		var title := get_tree().get_first_node_in_group(&"title_screen") as TitleScreen
		if title != null and title.can_choose():
			return title.choices
	return null


func _navigate(choices: MenuChoices, button: InputEventJoypadButton, stick: InputEventJoypadMotion) -> void:
	if stick != null:
		if stick.axis != (JOY_AXIS_LEFT_X if choices.horizontal else JOY_AXIS_LEFT_Y):
			return
		choices.tilt(stick.axis_value)
	elif button.button_index == JOY_BUTTON_A:
		choices.confirm(button.pressed)
	elif button.pressed:
		if button.button_index == JOY_BUTTON_B or button.is_action_pressed(&"pause"):
			if StoryDialog.active != null:
				StoryDialog.active.cancel()
		elif button.button_index == (JOY_BUTTON_DPAD_LEFT if choices.horizontal else JOY_BUTTON_DPAD_UP):
			choices.move(-1)
		elif button.button_index == (JOY_BUTTON_DPAD_RIGHT if choices.horizontal else JOY_BUTTON_DPAD_DOWN):
			choices.move(1)


func _use_pad(on: bool) -> void:
	if InputDefaults.using_pad == on:
		return
	InputDefaults.using_pad = on
	EventBus.controls_changed.emit()


func _process(delta: float) -> void:
	_trigger(&"grab", JOY_AXIS_TRIGGER_RIGHT)
	_trigger(&"deposit", JOY_AXIS_TRIGGER_LEFT)
	if not InputDefaults.using_pad:
		return
	if _menu_choices() != null:
		return # Don't move the mouse under the focused button.
	var real: float = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	var right: Vector2 = _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if right != Vector2.ZERO:
		_pad_at = Time.get_ticks_msec()
	if _playing():
		if right != Vector2.ZERO:
			var turn: Vector2 = right * deg_to_rad(LOOK_SPEED) * Settings.pad_look_speed * real
			if Settings.pad_invert_y:
				turn.y = -turn.y
			world.look_by(turn)
		return
	# A menu is up: the left stick is the mouse.
	var left: Vector2 = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if left != Vector2.ZERO and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		var win: Window = get_window()
		var size := Vector2(win.size)
		if Time.get_ticks_msec() - _warped_at > 300:
			_pointer = Vector2(DisplayServer.mouse_get_position() - win.position)
		_pointer = (_pointer + left * size.y * POINTER_SPEED * real).clamp(Vector2.ONE, size - Vector2.ONE * 2.0)
		_warped_at = Time.get_ticks_msec()
		Input.warp_mouse(_pointer)
	_scroll_wait -= real
	if absf(right.y) > 0.3 and _scroll_wait <= 0.0:
		_scroll_wait = SCROLL_EVERY / absf(right.y)
		var wheel: MouseButton = MOUSE_BUTTON_WHEEL_DOWN if right.y > 0.0 else MOUSE_BUTTON_WHEEL_UP
		_mouse(wheel, true)
		_mouse(wheel, false)


## A stick with a round dead zone; the first bit of travel is gentle.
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
			_press_action(action, now)


func _press_action(action: StringName, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _click(pressed: bool) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		_mouse(MOUSE_BUTTON_LEFT, pressed)


func _mouse(which: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.device = -7
	ev.button_index = which
	ev.pressed = pressed
	ev.position = Vector2(DisplayServer.mouse_get_position() - get_window().position)
	ev.global_position = ev.position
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
