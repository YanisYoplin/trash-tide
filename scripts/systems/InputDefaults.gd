class_name InputDefaults
extends RefCounted
## The game's default controls (spec section 6).
##
## Every action is registered in Godot's InputMap at startup from these two
## tables, so gameplay code only ever asks "is 'deposit' pressed?" and never
## cares which key that is.
##
## Phase 9: the player's own keys (Settings.key_binds) are laid over these by
## apply(); a binding is written as "key:87" or "mouse:2". On-screen texts ask
## words("Press {key:open_shop}...") so they always name the right key, or the
## right button while a controller is in use.
## Physical keycodes are used so WASD stays in the same place on AZERTY etc.

const KEY_BINDINGS: Dictionary = {
	&"sail_forward": [KEY_W, KEY_UP],
	&"sail_back": [KEY_S, KEY_DOWN],
	&"sail_left": [KEY_A, KEY_LEFT],
	&"sail_right": [KEY_D, KEY_RIGHT],
	&"deposit": [KEY_E],
	&"tiller": [KEY_F],
	&"jump": [KEY_SPACE],
	&"toggle_view": [KEY_V],
	&"dash": [KEY_SHIFT],
	&"tool_1": [KEY_1],
	&"tool_2": [KEY_2],
	&"tool_3": [KEY_3],
	&"tool_4": [KEY_4],
	&"tool_5": [KEY_5],
	&"tool_6": [KEY_6],
	&"tool_7": [KEY_7],
	&"tool_8": [KEY_8],
	&"tool_9": [KEY_9],
	&"open_shop": [KEY_TAB],
	&"open_skills": [KEY_K],
	&"sonar_ping": [KEY_R],
	&"toggle_map": [KEY_M],
	&"voyage_summary": [KEY_N],
	&"pause": [KEY_ESCAPE],
	&"toggle_debug": [KEY_F1],
	&"toggle_stream_sim": [KEY_F2],
	&"toggle_cheats": [KEY_F3],
	&"toggle_fullscreen": [KEY_F11],
}

const MOUSE_BINDINGS: Dictionary = {
	&"grab": [MOUSE_BUTTON_LEFT],
	&"camera_orbit": [MOUSE_BUTTON_RIGHT],
	&"zoom_in": [MOUSE_BUTTON_WHEEL_UP],
	&"zoom_out": [MOUSE_BUTTON_WHEEL_DOWN],
}

const DEADZONE: float = 0.2

## What can be rebound in Settings > Controls, in menu order.
const REBINDABLE: Dictionary[StringName, String] = {
	&"grab": "Grab / use tool",
	&"deposit": "Empty hold (Recycler)",
	&"sail_forward": "Forward / sail faster",
	&"sail_back": "Back / slow down",
	&"sail_left": "Left / steer left",
	&"sail_right": "Right / steer right",
	&"jump": "Jump",
	&"tiller": "Take or leave the tiller",
	&"toggle_view": "First person / behind the boat",
	&"dash": "Nitro Gust",
	&"open_shop": "Shop",
	&"open_skills": "Sea Chart",
	&"sonar_ping": "Sonar Ping",
	&"toggle_map": "Big map",
	&"voyage_summary": "Results / New Ocean+",
	&"camera_orbit": "Turn the camera (behind the boat)",
	&"tool_1": "Tool 1",
	&"tool_2": "Tool 2",
	&"tool_3": "Tool 3",
	&"tool_4": "Tool 4",
	&"tool_5": "Tool 5",
	&"tool_6": "Tool 6",
	&"tool_7": "Tool 7",
	&"tool_8": "Tool 8",
	&"toggle_fullscreen": "Fullscreen",
}

## The controller (fixed layout). Sticks: left = walk / sail, right = look.
## The triggers and shoulder buttons are handled by GamepadInput.
const PAD_BUTTONS: Dictionary[StringName, int] = {
	&"jump": JOY_BUTTON_A,
	&"tiller": JOY_BUTTON_X,
	&"open_shop": JOY_BUTTON_Y,
	&"toggle_view": JOY_BUTTON_B,
	&"dash": JOY_BUTTON_LEFT_STICK,
	&"open_skills": JOY_BUTTON_DPAD_UP,
	&"sonar_ping": JOY_BUTTON_DPAD_RIGHT,
	&"toggle_map": JOY_BUTTON_DPAD_DOWN,
	&"voyage_summary": JOY_BUTTON_DPAD_LEFT,
	&"pause": JOY_BUTTON_START,
}
const PAD_NAMES: Dictionary[StringName, String] = {
	&"grab": "RT", &"deposit": "LT", &"jump": "A", &"tiller": "X", &"open_shop": "Y", &"toggle_view": "B",
	&"dash": "Left stick click", &"open_skills": "D-pad up", &"sonar_ping": "D-pad right",
	&"toggle_map": "D-pad down", &"voyage_summary": "D-pad left", &"pause": "Start",
}
const MOUSE_NAMES: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click", MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}

## True while the controller was the last thing touched (texts name its buttons).
static var using_pad: bool = false


## Every action name the game defines.
static func all_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for action: StringName in KEY_BINDINGS:
		out.append(action)
	for action: StringName in MOUSE_BINDINGS:
		out.append(action)
	return out


## (Re)creates every action with its default bindings. Safe to call twice.
static func register_defaults() -> void:
	for action: StringName in KEY_BINDINGS:
		_reset_action(action)
		var keys: Array = KEY_BINDINGS[action]
		for key: int in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = key as Key
			InputMap.action_add_event(action, ev)
	for action: StringName in MOUSE_BINDINGS:
		_reset_action(action)
		var buttons: Array = MOUSE_BINDINGS[action]
		for button: int in buttons:
			var ev := InputEventMouseButton.new()
			ev.button_index = button as MouseButton
			InputMap.action_add_event(action, ev)
	_register_pad()


static func _register_pad() -> void:
	for action: StringName in PAD_BUTTONS:
		var ev := InputEventJoypadButton.new()
		ev.device = -1 # any controller
		ev.button_index = PAD_BUTTONS[action] as JoyButton
		InputMap.action_add_event(action, ev)
	var stick: Dictionary[StringName, Vector2i] = {
		&"sail_forward": Vector2i(JOY_AXIS_LEFT_Y, -1), &"sail_back": Vector2i(JOY_AXIS_LEFT_Y, 1),
		&"sail_left": Vector2i(JOY_AXIS_LEFT_X, -1), &"sail_right": Vector2i(JOY_AXIS_LEFT_X, 1),
	}
	for action: StringName in stick:
		var ev := InputEventJoypadMotion.new()
		ev.device = -1
		ev.axis = stick[action].x as JoyAxis
		ev.axis_value = float(stick[action].y)
		InputMap.action_add_event(action, ev)
	# Godot's own menu actions also listen to the controller. Our menus use a
	# pointer instead (GamepadInput), so one press never counts twice.
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			for ev: InputEvent in InputMap.action_get_events(action):
				if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
					InputMap.action_erase_event(action, ev)


# =============================================================================
# The player's own keys (Phase 9)
# =============================================================================

## Puts the default keys back, then lays the player's choices over them.
static func apply(binds: Dictionary) -> void:
	register_defaults()
	for action: StringName in REBINDABLE:
		var code: String = str(binds.get(String(action), ""))
		var ev: InputEvent = event_from(code)
		if ev == null:
			continue
		# Your key replaces the main one; the arrow keys stay as spares for
		# steering, and the controller is untouched.
		var old: InputEvent = main_event(action)
		var spares: Array[InputEvent] = []
		for e: InputEvent in InputMap.action_get_events(action):
			if e != old:
				spares.append(e)
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, ev)
		for e: InputEvent in spares:
			InputMap.action_add_event(action, e)
	_drop_doubles()


## A key you gave to one action no longer works as another action's spare.
static func _drop_doubles() -> void:
	var taken: Dictionary[String, StringName] = {}
	for action: StringName in REBINDABLE:
		taken[code_of(main_event(action))] = action
	for action: StringName in REBINDABLE:
		var main: InputEvent = main_event(action)
		for e: InputEvent in InputMap.action_get_events(action):
			var code: String = code_of(e)
			if e != main and code != "" and taken.has(code) and taken[code] != action:
				InputMap.action_erase_event(action, e)


## The first keyboard key or mouse button of an action (null = none).
static func main_event(action: StringName) -> InputEvent:
	if InputMap.has_action(action):
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventKey or e is InputEventMouseButton:
				return e
	return null


## "key:87" for the W key, "mouse:2" for the right button, "" for anything else.
static func code_of(ev: InputEvent) -> String:
	var k := ev as InputEventKey
	if k != null:
		var key: int = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return "key:%d" % key if key != KEY_NONE else ""
	var m := ev as InputEventMouseButton
	return "mouse:%d" % m.button_index if m != null else ""


static func event_from(code: String) -> InputEvent:
	var number: int = code.get_slice(":", 1).to_int()
	if number <= 0:
		return null
	if code.begins_with("key:"):
		var k := InputEventKey.new()
		k.physical_keycode = number as Key
		return k
	if code.begins_with("mouse:") and number <= MOUSE_BUTTON_XBUTTON2:
		var m := InputEventMouseButton.new()
		m.button_index = number as MouseButton
		return m
	return null


## Keys that can't be given away (they always do their own job).
static func is_reserved(code: String) -> bool:
	return code in ["", "key:%d" % KEY_ESCAPE, "key:%d" % KEY_F1, "key:%d" % KEY_F2, "key:%d" % KEY_F3,
			"mouse:%d" % MOUSE_BUTTON_WHEEL_UP, "mouse:%d" % MOUSE_BUTTON_WHEEL_DOWN]


## Gives `action` a new key and returns the new list of changed keys. If
## another action already had that key, the two swap, so nothing is ever left
## without one.
static func rebind(binds: Dictionary, action: StringName, code: String) -> Dictionary:
	var out: Dictionary = binds.duplicate()
	if is_reserved(code) or event_from(code) == null:
		return out
	var before: String = code_of(main_event(action))
	for other: StringName in REBINDABLE:
		if other != action and code_of(main_event(other)) == code:
			out[String(other)] = before
	out[String(action)] = code
	return out


# =============================================================================
# Naming keys on screen
# =============================================================================

## What to press for an action, in words: "Tab", "Left click", or "Y" on a
## controller.
static func hint(action: StringName) -> String:
	if using_pad and PAD_NAMES.has(action):
		return PAD_NAMES[action]
	return event_name(main_event(action))


static func event_name(ev: InputEvent) -> String:
	var k := ev as InputEventKey
	if k != null:
		var key: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if DisplayServer.get_name() != "headless":
			# The letter printed on this keyboard (Z on a French one, W on ours).
			var printed: Key = DisplayServer.keyboard_get_keycode_from_physical(key)
			if printed != KEY_NONE:
				key = printed
		return "Esc" if key == KEY_ESCAPE else OS.get_keycode_string(key)
	var m := ev as InputEventMouseButton
	return MOUSE_NAMES.get(m.button_index, "Mouse %d" % m.button_index) if m != null else "nothing"


## Fills in the keys: words("Press {key:open_shop}!") -> "Press Tab!".
## {key:move} names all four walking keys.
static func words(text: String) -> String:
	var out: String = text
	var at: int = out.find("{key:")
	while at >= 0:
		var end: int = out.find("}", at)
		if end < 0:
			break
		var action := StringName(out.substr(at + 5, end - at - 5))
		out = out.substr(0, at) + (_move_keys() if action == &"move" else hint(action)) + out.substr(end + 1)
		at = out.find("{key:", at) # the next one, up to its }
	return out


static func _move_keys() -> String:
	if using_pad:
		return "Left stick"
	return "%s %s %s %s" % [hint(&"sail_forward"), hint(&"sail_left"), hint(&"sail_back"), hint(&"sail_right")]


static func _reset_action(action: StringName) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, DEADZONE)
