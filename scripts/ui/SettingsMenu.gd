extends CanvasLayer
## Esc menu: pauses the game and shows the Display, Graphics and Controls settings.
##
## Every control writes straight into the Settings autoload, which applies the
## change immediately and saves it. (Audio, Gameplay and Stream tabs join in
## later phases; key rebinding and the full menu are part of Phase 9.)

const POP_SECONDS: float = 0.28
const LABEL_WIDTH: float = 250.0
const CONTROL_WIDTH: float = 330.0

var _root: Control
var _dim: ColorRect
var _panel: PanelContainer
var _display_grid: GridContainer
var _graphics_grid: GridContainer
var _controls_grid: GridContainer
var _audio_grid: GridContainer
var _is_open: bool = false
## The game state before the menu opened (restored when it closes).
var _state_before: GameState.State = GameState.State.PLAYING
var _resolutions: Array[Vector2i] = []
var _presets: Array[QualityPreset] = []


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if _is_open:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _is_open


func open() -> void:
	_is_open = true
	_state_before = GameState.state
	_rebuild_rows()
	_root.visible = true
	get_tree().paused = true
	GameState.set_state(GameState.State.PAUSED)
	# Pop in with a little overshoot.
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.86, 0.86)
	_dim.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_dim, "modulate:a", 1.0, POP_SECONDS * 0.8)


func close() -> void:
	_is_open = false
	_root.visible = false
	get_tree().paused = false
	# Back to whatever was going on (playing, or the NEW BOAT! show).
	GameState.set_state(_state_before if _state_before != GameState.State.PAUSED else GameState.State.PLAYING)


# =============================================================================
# Building the UI
# =============================================================================

func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.07, 0.2, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(700, 0)
	# Phase 6: parchment in a wooden frame with a rope border and brass rivets.
	_panel.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD, 7, 18))
	center.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	_panel.add_child(col)

	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	var subtitle := Label.new()
	subtitle.theme_type_variation = &"SmallLabel"
	subtitle.text = "The trash will wait. It's very patient."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(subtitle)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 420)
	col.add_child(tabs)
	_display_grid = _make_tab(tabs, "Display")
	_graphics_grid = _make_tab(tabs, "Graphics")
	_audio_grid = _make_tab(tabs, "Audio")
	_controls_grid = _make_tab(tabs, "Controls")

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 18)
	col.add_child(buttons)
	var resume := Button.new()
	resume.text = "Resume"
	resume.custom_minimum_size = Vector2(200, 0)
	resume.pressed.connect(close)
	buttons.add_child(resume)
	var quit := Button.new()
	quit.text = "Quit to Desktop"
	quit.custom_minimum_size = Vector2(240, 0)
	quit.pressed.connect(func() -> void: get_tree().quit())
	buttons.add_child(quit)

	var footer := Label.new()
	footer.theme_type_variation = &"SmallLabel"
	footer.text = "Trash Tide v%s  ·  Esc to resume  ·  F1 performance  ·  F11 fullscreen" % \
			ProjectSettings.get_setting("application/config/version", "0.0.0")
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(footer)


func _make_tab(tabs: TabContainer, tab_title: String) -> GridContainer:
	# Each page scrolls (mouse wheel) when it has more rows than fit, so the
	# Resume / Quit buttons below always stay on screen.
	var scroll := ScrollContainer.new()
	scroll.name = tab_title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 10)
	margin.add_theme_constant_override(&"margin_right", 22)
	scroll.add_child(margin)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 12)
	margin.add_child(grid)
	return grid


func _rebuild_rows() -> void:
	for grid: GridContainer in [_display_grid, _graphics_grid, _audio_grid, _controls_grid]:
		for child: Node in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
	_build_display_rows()
	_build_graphics_rows()
	_build_audio_rows()
	_build_controls_rows()


func _build_display_rows() -> void:
	var g := _display_grid
	_add_option(g, "Window mode", Settings.WINDOW_MODE_NAMES, Settings.window_mode,
			_on_option.bind(&"display", &"window_mode"))

	# Window sizes that fit on this screen.
	var screen_size: Vector2i = DisplayServer.screen_get_size(get_window().current_screen)
	_resolutions.clear()
	var res_names := PackedStringArray()
	var res_selected: int = 0
	for r: Vector2i in Settings.RESOLUTION_CHOICES:
		if r.x <= screen_size.x and r.y <= screen_size.y:
			if r == Settings.resolution:
				res_selected = _resolutions.size()
			_resolutions.append(r)
			res_names.append("%d × %d" % [r.x, r.y])
	if _resolutions.is_empty():
		_resolutions.append(Settings.resolution)
		res_names.append("%d × %d" % [Settings.resolution.x, Settings.resolution.y])
	var res_option := _add_option(g, "Window size", res_names, res_selected, _on_resolution)
	res_option.disabled = Settings.window_mode != Settings.WindowMode.WINDOWED

	var monitor_names := PackedStringArray(["Current monitor"])
	for i: int in DisplayServer.get_screen_count():
		var s: Vector2i = DisplayServer.screen_get_size(i)
		monitor_names.append("Monitor %d  (%d × %d)" % [i + 1, s.x, s.y])
	_add_option(g, "Monitor", monitor_names, Settings.monitor + 1, _on_monitor)

	_add_option(g, "VSync", Settings.VSYNC_NAMES, Settings.vsync, _on_option.bind(&"display", &"vsync"))

	var cap_names := PackedStringArray()
	var cap_selected: int = Settings.FPS_CAP_CHOICES.size() - 1
	for i: int in Settings.FPS_CAP_CHOICES.size():
		var cap: int = Settings.FPS_CAP_CHOICES[i]
		cap_names.append("Unlimited" if cap == 0 else "%d fps" % cap)
		if cap == Settings.fps_cap:
			cap_selected = i
	_add_option(g, "FPS cap", cap_names, cap_selected, _on_fps_cap)

	_add_slider(g, "3D render scale", 50.0, 100.0, 5.0, Settings.render_scale * 100.0, "%d%%",
			_on_percent.bind(&"display", &"render_scale"))
	_add_option(g, "Upscaler", Settings.UPSCALER_NAMES, Settings.upscaler,
			_on_option.bind(&"display", &"upscaler"))
	_add_slider(g, "UI scale", 75.0, 150.0, 5.0, Settings.ui_scale * 100.0, "%d%%",
			_on_percent.bind(&"display", &"ui_scale"))


func _build_graphics_rows() -> void:
	var g := _graphics_grid
	_presets = Settings.get_sorted_presets()
	var names := PackedStringArray()
	var selected: int = 0
	for i: int in _presets.size():
		names.append(_presets[i].display_name)
		if _presets[i].preset_id == Settings.preset_id:
			selected = i
	if Settings.preset_modified:
		names.append("Custom (based on %s)" % Settings.get_active_preset().display_name)
		selected = names.size() - 1
	_add_option(g, "Quality preset", names, selected, _on_preset)
	_add_option(g, "MSAA", Settings.MSAA_NAMES, Settings.msaa, _on_option.bind(&"graphics", &"msaa"))
	_add_option(g, "Screen-space AA", Settings.SCREEN_AA_NAMES, Settings.screen_space_aa,
			_on_option.bind(&"graphics", &"screen_space_aa"))
	_add_check(g, "Shadows", Settings.shadows, _on_check.bind(&"graphics", &"shadows"))
	_add_check(g, "Glow on bright things", Settings.glow, _on_check.bind(&"graphics", &"glow"))
	_add_check(g, "Screen vignette", Settings.vignette, _on_check.bind(&"graphics", &"vignette"))
	_add_option(g, "Time of day", Settings.TIME_OF_DAY_NAMES, Settings.time_of_day,
			_on_option.bind(&"graphics", &"time_of_day"))
	_add_check(g, "Wind streaks", Settings.wind_streaks, _on_check.bind(&"graphics", &"wind_streaks"))
	_add_check(g, "Outlines on small trash", Settings.small_trash_outlines,
			_on_check.bind(&"graphics", &"small_trash_outlines"))
	var budget_names := PackedStringArray()
	for n: int in Settings.TRASH_BUDGET_CHOICES:
		budget_names.append("%s pieces" % _thousands(n))
	_add_option(g, "Trash drawn up close", budget_names,
			_closest_int(Settings.TRASH_BUDGET_CHOICES, Settings.trash_budget), _on_budget)
	var wildlife_names := PackedStringArray()
	for i: int in Settings.WILDLIFE_CHOICES.size():
		wildlife_names.append("%s (%d%%)" % [Settings.WILDLIFE_NAMES[i], roundi(Settings.WILDLIFE_CHOICES[i] * 100.0)])
	_add_option(g, "Wildlife", wildlife_names,
			_closest_float(Settings.WILDLIFE_CHOICES, Settings.wildlife_amount), _on_wildlife)
	_add_option(g, "Foam detail", Settings.FOAM_DETAIL_NAMES, Settings.foam_detail,
			_on_option.bind(&"graphics", &"foam_detail"))
	var note := Label.new()
	note.theme_type_variation = &"SmallLabel"
	note.text = "Ocean detail and cloud count follow the preset."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.add_child(Control.new())
	g.add_child(note)


## Phase 7: the four volume sliders (spec section 16) and quiet-in-background.
func _build_audio_rows() -> void:
	var g := _audio_grid
	_add_slider(g, "Master volume", 0.0, 100.0, 5.0, Settings.volume_master * 100.0, "%d%%",
			_on_percent.bind(&"audio", &"volume_master"))
	_add_slider(g, "Music", 0.0, 100.0, 5.0, Settings.volume_music * 100.0, "%d%%",
			_on_percent.bind(&"audio", &"volume_music"))
	_add_slider(g, "Sound effects", 0.0, 100.0, 5.0, Settings.volume_sfx * 100.0, "%d%%",
			_on_percent.bind(&"audio", &"volume_sfx"))
	_add_slider(g, "Sea and wind", 0.0, 100.0, 5.0, Settings.volume_ambient * 100.0, "%d%%",
			_on_percent.bind(&"audio", &"volume_ambient"))
	_add_check(g, "Mute when the game is in the background", Settings.mute_in_background,
			_on_check.bind(&"audio", &"mute_in_background"))
	var note := Label.new()
	note.theme_type_variation = &"SmallLabel"
	note.text = "Every sound and every note of music is made by the game itself, from numbers, when it starts. The band gets bigger as the sea gets cleaner!"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.add_child(Control.new())
	g.add_child(note)


func _build_controls_rows() -> void:
	var g := _controls_grid
	_add_slider(g, "Mouse sensitivity", 10.0, 300.0, 5.0, Settings.mouse_sensitivity * 100.0, "%d%%",
			_on_percent.bind(&"gameplay", &"mouse_sensitivity"))
	_add_check(g, "Invert mouse up/down", Settings.invert_mouse_y,
			_on_check.bind(&"gameplay", &"invert_mouse_y"))
	_add_slider(g, "Field of view", 60.0, 100.0, 1.0, Settings.field_of_view, "%d°",
			_on_value.bind(&"gameplay", &"field_of_view"))
	_add_slider(g, "Camera sway with the waves", 0.0, 100.0, 5.0, Settings.camera_sway * 100.0, "%d%%",
			_on_percent.bind(&"gameplay", &"camera_sway"))
	_add_slider(g, "Screen shake", 0.0, 200.0, 10.0, Settings.screen_shake * 100.0, "%d%%",
			_on_percent.bind(&"gameplay", &"screen_shake"))
	_add_option(g, "Pop-up text", Settings.POPUPS_NAMES, Settings.popups,
			_on_option.bind(&"gameplay", &"popups"))
	var note := Label.new()
	note.theme_type_variation = &"SmallLabel"
	note.text = "Feeling seasick? Turn camera sway down to keep the horizon steady, and screen shake to 0% to turn it off."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.add_child(Control.new())
	g.add_child(note)


func _refresh_later() -> void:
	_rebuild_rows.call_deferred()


# =============================================================================
# Callbacks (bound with the settings section + key they change)
# =============================================================================

func _on_option(index: int, section: StringName, key: StringName) -> void:
	Settings.set_value(section, key, index)
	_refresh_later()


func _on_budget(index: int) -> void:
	Settings.set_value(&"graphics", &"trash_budget", Settings.TRASH_BUDGET_CHOICES[index])
	_refresh_later()


func _on_wildlife(index: int) -> void:
	Settings.set_value(&"graphics", &"wildlife_amount", Settings.WILDLIFE_CHOICES[index])
	_refresh_later()


static func _closest_int(choices: Array[int], value: int) -> int:
	var best: int = 0
	for i: int in choices.size():
		if absi(choices[i] - value) < absi(choices[best] - value):
			best = i
	return best


static func _closest_float(choices: Array[float], value: float) -> int:
	var best: int = 0
	for i: int in choices.size():
		if absf(choices[i] - value) < absf(choices[best] - value):
			best = i
	return best


## 50000 -> "50,000".
static func _thousands(n: int) -> String:
	var s: String = str(n)
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _on_check(on: bool, section: StringName, key: StringName) -> void:
	Settings.set_value(section, key, on)
	_refresh_later()


func _on_percent(value: float, section: StringName, key: StringName) -> void:
	Settings.set_value(section, key, value / 100.0)


func _on_value(value: float, section: StringName, key: StringName) -> void:
	Settings.set_value(section, key, value)


func _on_resolution(index: int) -> void:
	if index >= 0 and index < _resolutions.size():
		Settings.set_value(&"display", &"resolution", _resolutions[index])


func _on_monitor(index: int) -> void:
	Settings.set_value(&"display", &"monitor", index - 1)


func _on_fps_cap(index: int) -> void:
	Settings.set_value(&"display", &"fps_cap", Settings.FPS_CAP_CHOICES[index])


func _on_preset(index: int) -> void:
	if index < _presets.size():
		Settings.apply_preset(_presets[index].preset_id)
	_refresh_later()


# =============================================================================
# Row helpers
# =============================================================================

func _row_label(grid: GridContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	grid.add_child(l)


func _add_option(grid: GridContainer, text: String, items: PackedStringArray, selected: int,
		on_select: Callable) -> OptionButton:
	_row_label(grid, text)
	var ob := OptionButton.new()
	for item: String in items:
		ob.add_item(item)
	ob.select(clampi(selected, 0, maxi(items.size() - 1, 0)))
	ob.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	ob.item_selected.connect(on_select)
	grid.add_child(ob)
	return ob


func _add_slider(grid: GridContainer, text: String, min_value: float, max_value: float,
		step_value: float, value: float, fmt: String, on_change: Callable) -> void:
	_row_label(grid, text)
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step_value
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := Label.new()
	readout.text = fmt % int(value)
	readout.custom_minimum_size = Vector2(64, 0)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show_value := func(v: float) -> void:
		readout.text = fmt % int(v)
	slider.value_changed.connect(show_value)
	# Apply when the drag ends (resizing the UI mid-drag would fight the mouse).
	var apply_value := func(changed: bool) -> void:
		if changed:
			on_change.call(slider.value)
	slider.drag_ended.connect(apply_value)
	row.add_child(slider)
	row.add_child(readout)
	grid.add_child(row)


func _add_check(grid: GridContainer, text: String, value: bool, on_toggle: Callable) -> void:
	_row_label(grid, text)
	var cb := CheckBox.new()
	cb.text = "On" if value else "Off"
	cb.button_pressed = value
	var relabel := func(on: bool) -> void:
		cb.text = "On" if on else "Off"
	cb.toggled.connect(relabel)
	cb.toggled.connect(on_toggle)
	grid.add_child(cb)
