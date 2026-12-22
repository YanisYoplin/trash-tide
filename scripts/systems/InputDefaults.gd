class_name InputDefaults
extends RefCounted
## The game's default controls (spec section 6).
##
## Every action is registered in Godot's InputMap at startup from these two
## tables, so gameplay code only ever asks "is 'deposit' pressed?" and never
## cares which key that is. That makes rebinding (Settings, Phase 9) easy.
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


static func _reset_action(action: StringName) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, DEADZONE)
