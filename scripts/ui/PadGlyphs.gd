class_name PadGlyphs
extends RefCounted
## Godot reports button positions, not the letters printed on the plastic.
## Use the last pad touched, unless the player chose a style in Settings.

# These match the order of the Button style choices (0 = Auto).
const XBOX: int = 1
const PLAYSTATION: int = 2
const NINTENDO: int = 3
const FAMILIES: Array[String] = ["Auto", "Xbox", "PlayStation", "Nintendo"]
# South, east, west, north. The gameplay badges draw the shapes themselves.
const PS_FACES: Array[String] = ["✕", "○", "□", "△"]
const XBOX_FACES: Array[String] = ["A", "B", "X", "Y"]
const SWITCH_FACES: Array[String] = ["B", "A", "Y", "X"]

static var _device: int = -1
static var _detected: int = XBOX
static var _watching: bool = false


## A DualSense Edge can appear simply as "Wireless Controller". Prefer the
## USB maker, then check both the operating system and Godot's mapped names.
static func detect_family(device_name: String, vendor_id: int = 0) -> int:
	if vendor_id == 0x054c:
		return PLAYSTATION
	if vendor_id == 0x057e:
		return NINTENDO
	var model: String = device_name.to_lower().replace(" ", "").replace("-", "")
	if "dualsense" in model or "dualshock" in model or "playstation" in model \
			or "ps5" in model or "ps4" in model or "ps3" in model:
		return PLAYSTATION
	if "nintendo" in model or "switch" in model or "joycon" in model:
		return NINTENDO
	return XBOX


static func _read_device(device: int) -> int:
	if device < 0 or not Input.get_connected_joypads().has(device):
		return XBOX # Includes scripted input without a real controller.
	var info: Dictionary = Input.get_joy_info(device)
	var names: String = Input.get_joy_name(device) + " " + str(info.get("raw_name", ""))
	return detect_family(names, int(info.get("vendor_id", 0)))


static func _watch_pads() -> void:
	if _watching:
		return
	_watching = true
	Input.joy_connection_changed.connect(_connection_changed)
	# The Controls menu may be opened with a mouse before the first pad press.
	var devices: Array[int] = Input.get_connected_joypads()
	if not devices.is_empty():
		_device = devices[0]
		_detected = _read_device(_device)


static func _connection_changed(device: int, connected: bool) -> void:
	if connected and (_device < 0 or _device == device):
		# A simulated press may already have used this number.
		_device = -1
		set_device(device)
	elif not connected and device == _device:
		# Device numbers are recycled, even for a different type of pad.
		var devices: Array[int] = Input.get_connected_joypads()
		devices.erase(device)
		set_device(-1 if devices.is_empty() else devices[0])


## Don't query names or USB details for every stick motion. GamepadInput
## already announces the keyboard-to-controller switch; this also covers
## moving directly from one kind of pad to another.
static func set_device(device: int) -> void:
	_watch_pads()
	if _device == device:
		return
	_device = device
	var previous: int = _detected
	_detected = _read_device(device)
	if previous != _detected and _style_override() == 0:
		var bus: Node = _autoload(^"EventBus")
		if bus != null and bus.has_signal(&"controls_changed"):
			bus.emit_signal(&"controls_changed")


## InputDefaults also runs in standalone tests, before the autoloads exist.
static func _autoload(path: NodePath) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(path) if tree != null and tree.root != null else null


static func _style_override() -> int:
	var settings: Node = _autoload(^"Settings")
	return int(settings.get(&"pad_glyphs")) if settings != null and &"pad_glyphs" in settings else 0


static func _family() -> int:
	_watch_pads()
	var choice: int = _style_override()
	return choice if choice >= XBOX and choice <= NINTENDO else _detected


static func family_name() -> String:
	return FAMILIES[_family()]


static func button_text(button: int) -> String:
	var family: int = _family()
	var ps: bool = family == PLAYSTATION
	var swap: bool = family == NINTENDO
	if button >= JOY_BUTTON_A and button <= JOY_BUTTON_Y:
		if ps:
			return PS_FACES[button]
		return SWITCH_FACES[button] if swap else XBOX_FACES[button]
	match button:
		JOY_BUTTON_BACK: return "Create" if ps else ("-" if swap else "View")
		JOY_BUTTON_GUIDE: return "Home"
		JOY_BUTTON_START: return "Options" if ps else ("+" if swap else "Menu")
		JOY_BUTTON_LEFT_STICK: return "L3" if ps else "LS click"
		JOY_BUTTON_RIGHT_STICK: return "R3" if ps else "RS click"
		JOY_BUTTON_LEFT_SHOULDER: return "L1" if ps else ("L" if swap else "LB")
		JOY_BUTTON_RIGHT_SHOULDER: return "R1" if ps else ("R" if swap else "RB")
		JOY_BUTTON_DPAD_UP: return "D-pad up"
		JOY_BUTTON_DPAD_DOWN: return "D-pad down"
		JOY_BUTTON_DPAD_LEFT: return "D-pad left"
		JOY_BUTTON_DPAD_RIGHT: return "D-pad right"
		JOY_BUTTON_MISC1: return "Mute" if ps else ("Capture" if swap else "Share")
		JOY_BUTTON_TOUCHPAD: return "Touchpad"
		JOY_BUTTON_PADDLE1, JOY_BUTTON_PADDLE2, JOY_BUTTON_PADDLE3, JOY_BUTTON_PADDLE4:
			return "Paddle %d" % (button - JOY_BUTTON_PADDLE1 + 1)
	return "Button %d" % button if button >= 0 else "Unbound"


## Triggers are axes, not buttons. For everything else use the live mapping
## directly, never hint() or words() (they call back into this class).
static func action_text(action: StringName) -> String:
	if action == &"grab" or action == &"deposit":
		var right: bool = action == &"grab"
		match _family():
			PLAYSTATION: return "R2" if right else "L2"
			NINTENDO: return "ZR" if right else "ZL"
		return "RT" if right else "LT"
	return button_text(InputDefaults.pad_button(action))
