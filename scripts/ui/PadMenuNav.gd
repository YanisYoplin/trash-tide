class_name PadMenuNav
extends RefCounted
## Settings and utility panels use ordinary controls. Walk only the current
## page, in reading order, including rows that are outside the scroll window.
## Remember the row number: changing a setting can rebuild every control.

var _row: int = 0
var _items: Array[Control] = []
var _page: int = -1


func enter(panel: CanvasLayer) -> void:
	_row = 0
	_page = -1
	focus(panel)


func focus(panel: CanvasLayer) -> void:
	_items.clear()
	if panel is SettingsMenu:
		var menu := panel as SettingsMenu
		if _page != menu._tabs.current_tab:
			_page = menu._tabs.current_tab
			_row = 0
		_collect(menu._tabs.get_current_tab_control())
		_collect(menu._buttons)
	else:
		_collect(panel)
	if not _items.is_empty():
		if panel is PriceMenu:
			_row = _items.find((panel as PriceMenu)._done)
		elif panel is SettingsMenu:
			# Returning from a dialog restores its original button.
			var restored: Control = panel.get_viewport().gui_get_focus_owner()
			if restored != null and restored.has_focus(true) and _items.has(restored):
				_row = _items.find(restored)
		_select(_row)


func _collect(parent: Node) -> void:
	for child: Node in parent.get_children():
		var control := child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if control is BaseButton:
			if not (control as BaseButton).disabled and control.focus_mode != Control.FOCUS_NONE:
				_items.append(control)
		elif control is HSlider:
			if (control as HSlider).editable:
				_items.append(control)
		elif not control is LineEdit:
			_collect(control)


func _select(index: int) -> void:
	_row = clampi(index, 0, _items.size() - 1)
	var target: Control = _items[_row]
	if not target.has_meta(&"pad_ring"):
		# A child outline also works for sliders, which ignore button styles.
		var border := StyleBoxFlat.new()
		border.draw_center = false
		border.border_color = StoryBox.BRASS
		border.shadow_color = UiTheme.INK
		border.shadow_size = 2
		border.set_border_width_all(3)
		border.set_corner_radius_all(10)
		border.set_expand_margin_all(4.0)
		var ring := Panel.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_theme_stylebox_override(&"panel", border)
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		target.add_child(ring)
		ring.visible = false
		target.focus_entered.connect(ring.show)
		target.focus_exited.connect(ring.hide)
		target.set_meta(&"pad_ring", ring)
	target.grab_focus()
	(target.get_meta(&"pad_ring") as Panel).show()
	# Scroll after layout and only for the final row, even if a stick
	# moved several times before the next frame.
	_reveal.call_deferred(target)


func _reveal(target: Control) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree() or not target.has_focus(true):
		return
	var parent: Node = target.get_parent()
	while parent is Control:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(target)
			break
		parent = parent.get_parent()


func navigate(panel: CanvasLayer, button: int) -> void:
	var menu := panel as SettingsMenu
	if menu != null and button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		var tabs: TabContainer = menu._tabs
		var step: int = 1 if button == JOY_BUTTON_RIGHT_SHOULDER else -1
		tabs.current_tab = posmod(tabs.current_tab + step, tabs.get_tab_count())
		focus(panel)
		return
	var current: Control = panel.get_viewport().gui_get_focus_owner()
	if not is_instance_valid(current) or not _items.has(current) or not current.has_focus(true) \
			or not is_instance_valid(_items[0]) or not _items[0].is_visible_in_tree():
		focus(panel)
		# Don't click a control the player hasn't seen highlighted yet.
		if _items.is_empty() or button == JOY_BUTTON_A:
			return
		current = _items[_row]
	if button == JOY_BUTTON_DPAD_UP or button == JOY_BUTTON_DPAD_DOWN:
		var step: int = 1 if button == JOY_BUTTON_DPAD_DOWN else -1
		var next: int = _row + step
		# Up from the first setting is a shortcut to Resume / Back.
		if menu != null and next < 0:
			next = _items.find(menu._buttons.get_child(0))
		elif menu != null and current.get_parent() == menu._buttons:
			next = 0 if step > 0 else _items.find(menu._buttons.get_child(0)) - 1
		_select(next)
		AudioBus.play(&"ui_hover")
		return
	var by: int = int(button == JOY_BUTTON_DPAD_RIGHT) - int(button == JOY_BUTTON_DPAD_LEFT)
	if current is OptionButton and (by != 0 or button == JOY_BUTTON_A):
		cycle(current as OptionButton, by if by != 0 else 1)
	elif current is HSlider and by != 0:
		var slider := current as HSlider
		slider.value += slider.step * by
		# Mouse sliders apply on release, not while dragging.
		slider.drag_ended.emit(true)
		AudioBus.play(&"ui_hover")
	elif by != 0 and (menu == null or current.get_parent() == menu._buttons):
		var next: int = clampi(_row + by, 0, _items.size() - 1)
		if menu == null or _items[next].get_parent() == menu._buttons:
			_select(next)
			AudioBus.play(&"ui_hover")
	elif button == JOY_BUTTON_A and current is BaseButton:
		var action := current as BaseButton
		if not action.disabled:
			if action.toggle_mode:
				action.button_pressed = not action.button_pressed
			action.pressed.emit()
			# Editing a price can enable Reset; resetting disables it again.
			if panel is PriceMenu and (panel as PriceMenu).is_open():
				_items.clear()
				_collect(panel)
				_row = _items.find(action)
				if _row < 0:
					focus(panel)


## Don't open an OS popup: it would take input away from the gamepad.
static func cycle(option: OptionButton, by: int) -> void:
	if option.disabled:
		return
	for i: int in range(1, option.item_count + 1):
		var next: int = posmod(option.selected + i * by, option.item_count)
		if not option.is_item_disabled(next) and not option.is_item_separator(next):
			option.select(next)
			option.item_selected.emit(next)
			AudioBus.play(&"ui_click")
			return
