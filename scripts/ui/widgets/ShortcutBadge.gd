class_name ShortcutBadge
extends Control
## A shortcut in the footer, or just its keycap beside a row of tools.
## Draw the four shapes and the D-pad direction with lines. Neither bundled
## font includes these symbols, and the HUD must work without system fonts.

const HEIGHT: float = 32.0
const FACE_RADIUS: float = 15.0
const TEXT_SIZE: int = 20
const KEY_SIZE: int = 19
const GAP: float = 7.0
const FILL := Color("173c42")
const BRASS := Color("ffcf65")
const DIRECTIONS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]

var title_color: Color = UiTheme.CREAM
var _key: String
var _title: String
var _button: int = -1
var _face: bool = false
var _direction: Vector2 = Vector2.ZERO
var _key_width: float
var _font_size: int
var _box := UiTheme.panel_box(FILL, BRASS, 2, 8)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_box.shadow_size = 3
	_box.shadow_offset = Vector2(0, 1)


## Measure only on a binding/device change, not during recharge animations.
func set_action(action: StringName, title: String = "", controller_only: bool = false) -> void:
	_title = title
	_key = PadGlyphs.action_text(action) if controller_only else InputDefaults.hint(action)
	accessibility_name = title + ": " + _key if not title.is_empty() else _key
	# Mouse and extra-long keyboard bindings should not crowd the next title.
	_key = _key.replace("Left click", "LMB").replace("Right click", "RMB").replace("Middle click", "MMB")
	_key = _key.replace("Keypad ", "KP ").replace("PrintScreen", "PrtSc")
	_button = InputDefaults.pad_button(action) if controller_only or InputDefaults.using_pad else -1
	_face = _button >= JOY_BUTTON_A and _button <= JOY_BUTTON_Y
	_direction = Vector2.ZERO
	if _button >= JOY_BUTTON_DPAD_UP and _button <= JOY_BUTTON_DPAD_RIGHT:
		_direction = DIRECTIONS[_button - JOY_BUTTON_DPAD_UP]
		_key = "D-pad"
	_font_size = KEY_SIZE
	var font: Font = UiTheme.body_font(900)
	var limit: float = 60.0 if title.is_empty() else 120.0
	var width: float = 0.0 if _face else font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x
	while width > limit and _font_size > 13:
		_font_size -= 1
		width = font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x
	if _direction != Vector2.ZERO:
		width += 21.0
	_key_width = HEIGHT if _face else maxf(HEIGHT, ceilf(width) + 14.0)
	var total: float = _key_width
	if not title.is_empty():
		total += GAP + font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	custom_minimum_size = Vector2(ceilf(total), HEIGHT)
	queue_redraw()


func _draw() -> void:
	var center := Vector2(_key_width * 0.5, HEIGHT * 0.5)
	var font: Font = UiTheme.body_font(900)
	if _face:
		draw_circle(center, FACE_RADIUS + 1.0, BRASS, true, -1.0, true)
		draw_circle(center, FACE_RADIUS - 1.0, FILL, true, -1.0, true)
	else:
		draw_style_box(_box, Rect2(Vector2.ZERO, Vector2(_key_width, HEIGHT)))
	if _face and _key == PadGlyphs.PS_FACES[_button]:
		_draw_face(center)
	else:
		var width: float = _key_width
		if _direction != Vector2.ZERO:
			var tip := Vector2(width - 15.0, center.y)
			var wing: Vector2 = _direction.orthogonal() * 6.0
			draw_line(tip - _direction * 8.0, tip + _direction * 7.0, UiTheme.CREAM, 3.0, true)
			draw_line(tip + wing, tip + _direction * 7.0, UiTheme.CREAM, 3.0, true)
			draw_line(tip - wing, tip + _direction * 7.0, UiTheme.CREAM, 3.0, true)
			width -= 21.0
		var baseline: float = center.y + (font.get_ascent(_font_size) - font.get_descent(_font_size)) * 0.5
		draw_string(font, Vector2(0, baseline), _key, HORIZONTAL_ALIGNMENT_CENTER, width, _font_size, UiTheme.CREAM)
	if not _title.is_empty():
		var at := Vector2(_key_width + GAP, center.y + (font.get_ascent(TEXT_SIZE) - font.get_descent(TEXT_SIZE)) * 0.5)
		draw_string_outline(font, at, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, 7, UiTheme.INK)
		draw_string(font, at, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, title_color)


func _draw_face(c: Vector2) -> void:
	match _button:
		JOY_BUTTON_A:
			draw_line(c - Vector2(6, 6), c + Vector2(6, 6), UiTheme.CREAM, 3.0, true)
			draw_line(c - Vector2(6, -6), c + Vector2(6, -6), UiTheme.CREAM, 3.0, true)
		JOY_BUTTON_B:
			draw_circle(c, 7.5, UiTheme.CREAM, false, 2.6, true)
		JOY_BUTTON_X:
			draw_rect(Rect2(c - Vector2(6.5, 6.5), Vector2(13, 13)), UiTheme.CREAM, false, 2.6, true)
		JOY_BUTTON_Y:
			var top := c + Vector2(0, -8)
			var left := c + Vector2(-8, 6)
			var right := c + Vector2(8, 6)
			draw_line(left, top, UiTheme.CREAM, 2.6, true)
			draw_line(top, right, UiTheme.CREAM, 2.6, true)
			draw_line(left, right, UiTheme.CREAM, 2.6, true)
