class_name PadCursor
extends Control
## The controller gets a visible brass sight with an open centre. Both the
## drawing and the click use viewport coordinates, even in a scaled window.

var held: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _draw() -> void:
	var radius: float = 9.0 if held else 13.0
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, UiTheme.INK, 7.0, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, StoryBox.BRASS, 3.5, true)
	draw_circle(Vector2.ZERO, 3.0, UiTheme.INK)
	draw_circle(Vector2.ZERO, 1.8, UiTheme.CREAM)
	for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(side * (radius - 2.0), side * (radius + 6.0), UiTheme.INK, 5.0, true)
		draw_line(side * (radius - 2.0), side * (radius + 5.0), UiTheme.CREAM, 2.0, true)


func start() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	position = get_viewport_rect().get_center()
	if focused != null and focused.is_visible_in_tree():
		position = focused.get_global_rect().get_center()
	get_viewport().gui_release_focus()
	show()
	move_by(Vector2.ZERO)


func stop() -> void:
	if held:
		# Release buttons off the page. Don't drag sliders or the map all
		# the way to the top left when returning to directional controls.
		position = -Vector2.ONE
		click(false)
	hide()


func move_by(delta: Vector2) -> void:
	var old: Vector2 = position
	position = (old + delta).clamp(Vector2.ONE, get_viewport_rect().size - Vector2.ONE)
	var motion := InputEventMouseMotion.new()
	motion.device = -7
	motion.position = position
	motion.global_position = position
	motion.relative = position - old
	if held:
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(motion, true)


func click(down: bool) -> void:
	if down == held:
		return
	# In pointer mode, cycle a dropdown in place too. A popup would steal
	# the pointer from the game so the player couldn't close it again.
	var option := get_viewport().gui_get_hovered_control() as OptionButton
	if down and option != null:
		PadMenuNav.cycle(option, 1)
		return
	held = down
	queue_redraw()
	_mouse(MOUSE_BUTTON_LEFT, down)


func scroll(down: bool) -> void:
	var which: MouseButton = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	_mouse(which, true)
	_mouse(which, false)


func _mouse(which: MouseButton, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.device = -7
	ev.button_index = which
	ev.pressed = down
	ev.position = position
	ev.global_position = position
	if held:
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev, true)
