class_name MenuChoices
extends RefCounted
## A short row or column of choices. Keep the actual button focused so the
## gold ring, keyboard and controller all point to the same action.

var buttons: Array[Button] = []
var horizontal: bool = false
var _held: Button
var _stick_step: int = 0


func add(button: Button) -> void:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = StoryBox.BRASS_DARK if horizontal else StoryBox.BRASS
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(17)
	ring.set_expand_margin_all(6.0)
	button.add_theme_stylebox_override(&"focus", ring)
	buttons.append(button)


func focus_first() -> void:
	reset_input()
	buttons[0].grab_focus()


func reset_input() -> void:
	_held = null
	_stick_step = 0


## One step per tilt. Each menu has its own latch so releasing the stick
## on another screen doesn't swallow the next tilt here.
func tilt(value: float) -> void:
	var direction: int = int(signf(value))
	if absf(value) < GamepadInput.TRIGGER_OFF:
		_stick_step = 0
	elif absf(value) > GamepadInput.TRIGGER_ON and _stick_step != direction:
		_stick_step = direction
		move(direction)


func move(by: int) -> void:
	var i: int = buttons.find(_selected())
	var next: int = clampi(i + by, 0, buttons.size() - 1)
	if next != i:
		buttons[next].grab_focus()
		AudioBus.play(&"ui_hover")


## Like a mouse click, both halves of the press must land on the same
## button. In particular, releasing a button can't accept a new dialog.
func confirm(down: bool) -> void:
	var button: Button = _selected()
	if down:
		_held = button
	elif _held != null:
		var same: bool = _held == button
		_held = null
		if same and not button.disabled and button.is_visible_in_tree():
			button.pressed.emit()


func _selected() -> Button:
	var current := buttons[0].get_viewport().gui_get_focus_owner() as Button
	# A cancelled mouse click can leave an invisible focus on Start over.
	if current == null or not buttons.has(current) or not current.has_focus(true):
		focus_first()
		return buttons[0]
	return current
