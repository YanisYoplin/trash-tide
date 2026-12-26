class_name SettingsMenu
extends CanvasLayer
## The pause menu also opens from the title screen. Settings take effect
## immediately and are saved separately, so resetting a voyage keeps them.
## On the Controls page choose a key or controller button, then press its
## replacement. If it was taken the two swap, within that device's layout.

## The menu was closed (the title screen comes back).
signal closed

const POP_SECONDS: float = 0.28
const LABEL_WIDTH: float = 250.0
const CONTROL_WIDTH: float = 330.0

var _root: Control
var _dim: ColorRect
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _footer: Label
var _buttons: HBoxContainer
var _tabs: TabContainer
var _game_grid: GridContainer
var _display_grid: GridContainer
var _graphics_grid: GridContainer
var _controls_grid: GridContainer
var _audio_grid: GridContainer
var _stream_grid: GridContainer
var _voyage_grid: GridContainer
var _stream_status: Label
var _status_wait: float = 0.0
var _is_open: bool = false
## The game state before the menu opened (restored when it closes).
var _state_before: GameState.State = GameState.State.PLAYING
var _resolutions: Array[Vector2i] = []
var _presets: Array[QualityPreset] = []
## Waiting for a new key for this action (&"" = not waiting), and its button.
var _waiting: StringName = &""
var _waiting_button: Button
## GamepadInput gives us first refusal on pad buttons while this is set.
var _waiting_pad: StringName = &""
var _pad_rows: Dictionary[StringName, Button] = {}
var _pad_note: Label
var _free_cursor: bool = false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	EventBus.settings_changed.connect(_sync_commands)
	EventBus.controls_changed.connect(_name_keys)
	_tabs.tab_changed.connect(_on_page_changed)
	Input.joy_connection_changed.connect(_on_pad_connection)


func _on_page_changed(_page: int) -> void:
	_cancel_binding()
	if not SaveSystem.enabled():
		_subtitle.text = "Test session. Nothing will be saved."
	else:
		_subtitle.text = "Everything saves by itself." if _state_before == GameState.State.TITLE else "The trash will wait. It's very patient."


func _name_keys() -> void:
	if InputDefaults.using_pad:
		_cancel_key_binding()
	# Refresh in place: a swap or a change of button style shouldn't lose focus.
	for action: StringName in _pad_rows:
		var row: Button = _pad_rows[action]
		var badge := row.get_node(^"Binding") as ShortcutBadge
		badge.set_action(action, "", true)
		badge.visible = action != _waiting_pad
		badge.reset_size()
		badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
		row.text = "Press a button…" if action == _waiting_pad else ""
		row.accessibility_name = _pad_label(action) + ": " + (badge.accessibility_name if badge.visible else row.text)
	if _pad_note != null:
		_pad_note.text = ("Left stick: move. Right stick: look. %s: grab or use tool. %s: unload. %s: pause.\n"
				+ "In menus, use the D-pad or left stick to select. Press %s for the cursor.") % [
				PadGlyphs.action_text(&"grab"), PadGlyphs.action_text(&"deposit"), PadGlyphs.action_text(&"pause"),
				PadGlyphs.button_text(JOY_BUTTON_RIGHT_STICK)]
	if is_binding_pad():
		_footer.text = "Press a controller button for %s. An assigned button swaps actions.\n%s or %s: cancel" % [
				_pad_label(_waiting_pad), PadGlyphs.action_text(&"pause"), InputDefaults.event_name(InputDefaults.main_event(&"pause"))]
		return
	if InputDefaults.using_pad and _free_cursor:
		_footer.text = "Left stick: point   ·   %s: click   ·   Right stick: scroll\n%s: return to highlight   ·   %s: back" % [
				PadGlyphs.button_text(JOY_BUTTON_A), PadGlyphs.button_text(JOY_BUTTON_RIGHT_STICK), PadGlyphs.button_text(JOY_BUTTON_B)]
		return
	if InputDefaults.using_pad:
		_footer.text = ("Left stick / D-pad: move   ·   Left / right: adjust   ·   %s / %s: tabs\n"
				+ "%s: select   ·   %s: back   ·   %s: free cursor   ·   Right stick: scroll") % [
				PadGlyphs.button_text(JOY_BUTTON_LEFT_SHOULDER), PadGlyphs.button_text(JOY_BUTTON_RIGHT_SHOULDER),
				PadGlyphs.button_text(JOY_BUTTON_A), PadGlyphs.button_text(JOY_BUTTON_B), PadGlyphs.button_text(JOY_BUTTON_RIGHT_STICK)]
		return
	var version: String = ProjectSettings.get_setting("application/config/version", "0.0.0")
	var debug_hint: String = "" if Settings.streamer_mode else "  ·  {key:toggle_debug} performance"
	_footer.text = InputDefaults.words("Trash Tide v" + version + "  ·  {key:pause} to go back" + debug_hint
			+ "  ·  {key:toggle_fullscreen} fullscreen")


func _sync_commands(section: StringName, key: StringName) -> void:
	if _is_open and section == &"stream" and key == &"free_chat_commands":
		_refresh_later()


func _process(delta: float) -> void:
	if not _is_open:
		return
	_status_wait -= delta
	if _status_wait <= 0.0:
		_status_wait = 0.5
		_update_stream_status()


# Only GamepadInput routes controller buttons. Handle keyboard and mouse here.
func _input(event: InputEvent) -> void:
	if not _is_open or (_waiting == &"" and _waiting_pad == &"") or not event.is_pressed():
		return
	var is_key: bool = event is InputEventKey
	var is_click: bool = event is InputEventMouseButton and event.device != -7 # Not the pad's pointer.
	if is_binding_pad():
		if is_key or is_click:
			get_viewport().set_input_as_handled()
			if is_click or event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
				_cancel_binding()
		return
	if not is_key and not is_click:
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	var action: StringName = _waiting
	_cancel_key_binding()
	if not event.is_action_pressed(&"pause"): # Esc = never mind
		var code: String = InputDefaults.code_of(event)
		if InputDefaults.is_reserved(code):
			EventBus.toast_requested.emit("%s is already busy with something else." % InputDefaults.event_name(event), &"warning")
		else:
			Settings.rebind(action, code)
			AudioBus.play(&"plip")
	_refresh_later()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused and not _is_open:
		return # A victory screen or another modal owns the pause.
	if event.is_action_pressed(&"pause"):
		if is_binding_pad():
			_cancel_binding()
		elif _is_open:
			close()
		elif _may_open():
			open()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _is_open


func pad_cursor(on: bool) -> void:
	if _free_cursor != on:
		_free_cursor = on
		_name_keys()


func is_binding_pad() -> bool:
	return _is_open and _waiting_pad != &""


## GamepadInput calls this instead of navigating. Ignore the release that may
## follow opening a row. Start cancels so even the usual Back button is usable.
func handle_pad_binding(event: InputEventJoypadButton) -> void:
	if not is_binding_pad():
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	if event.button_index == JOY_BUTTON_START:
		_cancel_binding()
		return
	if InputDefaults.is_pad_reserved(event.button_index):
		EventBus.toast_requested.emit("That button is reserved. Try another one.", &"warning")
		return
	var action: StringName = _waiting_pad
	var other: StringName = &""
	for candidate: StringName in InputDefaults.PAD_REBINDABLE:
		if candidate != action and InputDefaults.pad_button(candidate) == event.button_index:
			other = candidate
			break
	_cancel_binding()
	Settings.rebind_pad(action, event.button_index)
	var message: String = "%s: %s" % [_pad_label(action), PadGlyphs.action_text(action)]
	if other != &"":
		message += "   ·   %s: %s" % [_pad_label(other), PadGlyphs.action_text(other)]
	# Keep the confirmation here, not over the ocean or the next menu.
	_subtitle.text = message
	AudioBus.play(&"plip")


func _cancel_key_binding() -> void:
	if _waiting != &"" and is_instance_valid(_waiting_button):
		_waiting_button.text = InputDefaults.event_name(InputDefaults.main_event(_waiting))
	_waiting = &""
	_waiting_button = null


func _cancel_binding() -> void:
	_cancel_key_binding()
	if _waiting_pad != &"":
		_waiting_pad = &""
		_name_keys()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel_binding()


func _on_pad_connection(_device: int, connected: bool) -> void:
	if not connected and is_binding_pad():
		_cancel_binding()
		EventBus.toast_requested.emit("Controller disconnected. Button unchanged.", &"warning")


## The ending and the title screen have their own buttons (the title opens
## this itself).
func _may_open() -> bool:
	return GameState.state != GameState.State.TITLE and GameState.state != GameState.State.WIN_SEQUENCE \
			and GameState.state != GameState.State.POST_GAME and GameState.state != GameState.State.BOOT


func open() -> void:
	if _is_open:
		return
	_is_open = true
	_state_before = GameState.state
	var at_title: bool = _state_before == GameState.State.TITLE
	_title.text = "SETTINGS" if at_title else "PAUSED"
	_on_page_changed(_tabs.current_tab)
	_rebuild_buttons(at_title)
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
	_cancel_binding()
	_is_open = false
	_root.visible = false
	get_tree().paused = false
	# Back to whatever was going on (playing, or the NEW BOAT! show).
	GameState.set_state(_state_before if _state_before != GameState.State.PAUSED else GameState.State.PLAYING)
	closed.emit()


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
	_panel.custom_minimum_size = Vector2(820, 0)
	# Phase 6: parchment in a wooden frame with a rope border and brass rivets.
	_panel.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD, 7, 18))
	center.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	_panel.add_child(col)

	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	_title = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	var subtitle := Label.new()
	subtitle.theme_type_variation = &"SmallLabel"
	_subtitle = subtitle
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(subtitle)

	var tabs := TabContainer.new()
	col.add_child(tabs)
	_tabs = tabs
	_game_grid = _make_tab(tabs, "Game")
	_display_grid = _make_tab(tabs, "Display")
	_graphics_grid = _make_tab(tabs, "Graphics")
	_audio_grid = _make_tab(tabs, "Audio")
	_controls_grid = _make_tab(tabs, "Controls")
	_stream_grid = _make_tab(tabs, "Stream")
	_voyage_grid = _make_tab(tabs, "Voyage")

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 14)
	col.add_child(buttons)
	_buttons = buttons

	var footer := Label.new()
	footer.theme_type_variation = &"SmallLabel"
	_footer = footer
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(footer)
	# At large text sizes, give the two-line controller help room by shortening
	# only the scrolling area. Leave the title and bottom buttons on screen.
	_root.resized.connect(_fit_tabs)
	_fit_tabs()


func _fit_tabs() -> void:
	_tabs.custom_minimum_size.y = clampf(_root.size.y - 300.0, 240.0, 460.0)


func _rebuild_buttons(at_title: bool) -> void:
	for child: Node in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	_bottom_button("Back" if at_title else "Resume", close)
	if at_title:
		return
	_bottom_button("Credits", _on_credits)
	# Main owns the final checkpoint, including the window's close button.
	_bottom_button("Title screen", func() -> void: get_tree().call_group(&"game_root", &"quit_to_title"))
	_bottom_button("Quit without saving" if SaveSystem.is_protected() else "Quit",
			func() -> void: get_tree().call_group(&"game_root", &"quit_game"))


func _bottom_button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(164, 0)
	b.pressed.connect(func() -> void: action.call())
	_buttons.add_child(b)


func _on_credits() -> void:
	var credits := get_tree().get_first_node_in_group(&"credits") as CreditsScreen
	var m := get_tree().get_first_node_in_group(&"stream_manager") as StreamManager
	if credits != null:
		credits.open(m.stats if m != null else null, _music())


func _music() -> MusicDirector:
	var w := get_tree().get_first_node_in_group(&"world") as World
	return w.music if w != null else null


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
	_cancel_binding()
	_stream_status = null
	_pad_rows.clear()
	_pad_note = null
	for grid: GridContainer in [_game_grid, _display_grid, _graphics_grid, _audio_grid, _controls_grid, _stream_grid, _voyage_grid]:
		for child: Node in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
	_build_game_rows()
	_build_display_rows()
	_build_graphics_rows()
	_build_audio_rows()
	_build_controls_rows()
	_build_stream_rows()
	_build_voyage_rows()
	_name_keys()


func _build_voyage_rows() -> void:
	var g: GridContainer = _voyage_grid
	_row_label(g, "Ocean %d" % GameState.ocean_number)
	_row_label(g, "Trash pays %.2fx coins" % GameState.ocean_multiplier())
	_row_label(g, "Lifetime cleanup")
	_row_label(g, "%s pieces" % Economy.group_digits(GameState.pieces_collected))
	_row_label(g, "Lifetime earnings")
	_row_label(g, "%s coins" % Economy.format_big(GameState.lifetime_coins))
	_row_label(g, "Autosave")
	var status: String = "Off for this test"
	if SaveSystem.enabled():
		status = "Off to protect existing saves" if SaveSystem.is_protected() else \
				"Every %d s  ·  %d backups" % [SaveSystem.RULES.autosave_seconds, SaveSystem.BACKUP_COUNT]
	_row_label(g, status)
	var reset: Button = _add_button(g, "Start over", "Reset all progress…", _on_erase)
	reset.disabled = not SaveSystem.enabled() or (_state_before == GameState.State.TITLE and not SaveSystem.has_save())
	_add_note(g, "To keep your gear, finish the ocean and choose New Ocean+ instead.")


func _reset_voyage() -> void:
	if not SaveSystem.enabled() or not SaveSystem.reset_save():
		StoryDialog.ask(self, "Couldn't clear your saves.", "Check folder permissions and try again.", "OK")
		return
	# reset_save detached the old voyage. Rebuild everything, including the title.
	TimeScale.reset()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _save_now() -> void:
	if SaveSystem.enabled() and not SaveSystem.is_protected() and SaveSystem.save_now():
		EventBus.toast_requested.emit("Voyage saved!", &"good")
	else:
		StoryDialog.ask(self, "Voyage not saved.", "Check free disk space and folder permissions, then try again.", "OK")


## Phase 9: your save, and options about how the game behaves.
func _build_game_rows() -> void:
	var g := _game_grid
	if _state_before != GameState.State.TITLE:
		_row_label(g, "Your game")
		var info := Label.new()
		info.text = "Ocean %d, %.2f%% clean." % [GameState.ocean_number, GameState.percent_cleaned]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
		g.add_child(info)
		var save_button: Button = _add_button(g, "Save", "Save now", _save_now)
		save_button.disabled = not SaveSystem.enabled() or SaveSystem.is_protected()
		if GameState.won and GameState.ocean_complete():
			_add_button(g, "The ocean is clean!", "See your results", _on_results)
	_add_check(g, "Pause when you switch windows", Settings.pause_on_focus_loss,
			_on_check.bind(&"gameplay", &"pause_on_focus_loss"))
	var popups := _add_option(g, "Pop-up text", Settings.POPUPS_NAMES, Settings.popups,
			_on_option.bind(&"gameplay", &"popups"))
	popups.tooltip_text = "Big moments only hides routine payouts and perks. Off also hides jackpots and tutorial tips. Important notices and gifts always show."
	_add_slider(g, "Screen shake", 0.0, 200.0, 10.0, Settings.screen_shake * 100.0, "%d%%",
			_on_percent.bind(&"gameplay", &"screen_shake"))
	_add_check(g, "Colorblind-friendly chat colors", Settings.colorblind_palette,
			_on_check.bind(&"gameplay", &"colorblind_palette"))
	if not SaveSystem.enabled():
		_add_note(g, "Saving is off for this test.")
		return
	_add_button(g, "Save files", "Open the folder", func() -> void:
		OS.shell_open(ProjectSettings.globalize_path("user://")))
	if SaveSystem.is_protected():
		_add_note(g, "Saving is off to protect your existing voyage. See the Voyage page for reset options.")
	else:
		_add_note(g, "The game saves every %d seconds, at milestones and when you quit. It keeps %d older copies. To reset progress, see Voyage." % [
				roundi(SaveSystem.RULES.autosave_seconds), SaveSystem.BACKUP_COUNT])


func _on_speed_test() -> void:
	var test := get_tree().get_first_node_in_group(&"speed_test") as SpeedTest
	if test != null:
		close()
		test.run()


func _on_results() -> void:
	var w := get_tree().get_first_node_in_group(&"world") as World
	close()
	if w != null:
		w.show_win_summary()


## Two questions, because there's no way back.
func _on_erase() -> void:
	var box := StoryDialog.ask(self, "Erase your save?",
			"Your ocean, boats, tools, coins and Sea Chart will all be gone.\nYour settings stay.",
			"Erase it", "No, keep it")
	box.answered.connect(func(yes: bool) -> void:
		if yes:
			_really_erase.call_deferred())


func _really_erase() -> void:
	var box := StoryDialog.ask(self, "Permanently erase progress?",
			"This also deletes all %d backups. There is no undo." % SaveSystem.BACKUP_COUNT,
			"Erase and restart", "No, keep it")
	box.answered.connect(func(yes: bool) -> void:
		if yes:
			_reset_voyage.call_deferred())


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

	_add_option(g, "Stop screen tearing (VSync)", Settings.VSYNC_NAMES, Settings.vsync, _on_option.bind(&"display", &"vsync"))

	var cap_names := PackedStringArray()
	var cap_selected: int = Settings.FPS_CAP_CHOICES.size() - 1
	for i: int in Settings.FPS_CAP_CHOICES.size():
		var cap: int = Settings.FPS_CAP_CHOICES[i]
		cap_names.append("Unlimited" if cap == 0 else "%d fps" % cap)
		if cap == Settings.fps_cap:
			cap_selected = i
	_add_option(g, "FPS cap", cap_names, cap_selected, _on_fps_cap)

	_add_slider(g, "3D sharpness (lower = faster)", 50.0, 100.0, 5.0, Settings.render_scale * 100.0, "%d%%",
			_on_percent.bind(&"display", &"render_scale"))
	_add_option(g, "Sharpening method (when sharpness is under 100%)", Settings.UPSCALER_NAMES, Settings.upscaler,
			_on_option.bind(&"display", &"upscaler"))
	_add_slider(g, "Menu and text size", 75.0, 150.0, 5.0, Settings.ui_scale * 100.0, "%d%%",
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
	_add_button(g, "Find the best preset", "Speed test (5 seconds)", _on_speed_test)
	_add_option(g, "Smooth edges (MSAA)", Settings.MSAA_NAMES, Settings.msaa, _on_option.bind(&"graphics", &"msaa"))
	_add_option(g, "Extra edge smoothing (FXAA / SMAA)", Settings.SCREEN_AA_NAMES, Settings.screen_space_aa,
			_on_option.bind(&"graphics", &"screen_space_aa"))
	_add_check(g, "Shadows", Settings.shadows, _on_check.bind(&"graphics", &"shadows"))
	_add_check(g, "Glow on bright things", Settings.glow, _on_check.bind(&"graphics", &"glow"))
	_add_check(g, "Dark screen corners", Settings.vignette, _on_check.bind(&"graphics", &"vignette"))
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
	note.text = "The band plays live and gets bigger as the sea gets cleaner!"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.add_child(Control.new())
	g.add_child(note)


func _build_controls_rows() -> void:
	var g := _controls_grid
	_heading(g, "Controller")
	_add_option(g, "Button style", PackedStringArray(PadGlyphs.FAMILIES),
			Settings.pad_glyphs, func(index: int) -> void: Settings.set_value(&"gameplay", &"pad_glyphs", index))
	_add_slider(g, "Cursor speed", 25.0, 300.0, 5.0, Settings.pad_cursor_speed * 100.0, "%d%%",
			_on_percent.bind(&"gameplay", &"pad_cursor_speed"))
	_add_slider(g, "Look speed", 20.0, 300.0, 5.0, Settings.pad_look_speed * 100.0, "%d%%",
			_on_percent.bind(&"controls", &"pad_look_speed"))
	_add_check(g, "Invert look up/down", Settings.pad_invert_y, _on_check.bind(&"controls", &"pad_invert_y"))
	_pad_note = _add_note(g, "")
	_heading(g, "Gameplay buttons")
	_add_note(g, "Choose an action, then press a button. If it's taken, the two actions swap. Menu controls stay the same.")
	for action: StringName in InputDefaults.PAD_REBINDABLE:
		var b: Button = _add_button(g, _pad_label(action), "", _begin_pad_binding.bind(action))
		b.name = "Pad_" + String(action)
		# Use the same high-contrast artwork as the HUD, even on a computer
		# whose fonts can't show the four PlayStation symbols.
		b.custom_minimum_size.y = ShortcutBadge.HEIGHT + 16.0
		var badge := ShortcutBadge.new()
		badge.name = "Binding"
		b.add_child(badge)
		b.accessibility_description = "Change the controller button for %s" % _pad_label(action)
		_pad_rows[action] = b
	_add_button(g, "Controller buttons", "Reset to defaults…", _ask_reset_pad)
	_heading(g, "Camera")
	_add_slider(g, "Field of view", 60.0, 100.0, 1.0, Settings.field_of_view, "%d°",
			_on_value.bind(&"gameplay", &"field_of_view"))
	_add_slider(g, "Camera sway with the waves", 0.0, 100.0, 5.0, Settings.camera_sway * 100.0, "%d%%",
			_on_percent.bind(&"gameplay", &"camera_sway"))
	_add_note(g, "Feeling seasick? Turn camera sway down to keep the horizon steady, and screen shake (on the Game page) to 0% to turn it off.")
	_heading(g, "Mouse and keyboard")
	_add_slider(g, "Mouse sensitivity", 10.0, 300.0, 5.0, Settings.mouse_sensitivity * 100.0, "%d%%",
			_on_percent.bind(&"gameplay", &"mouse_sensitivity"))
	_add_check(g, "Invert mouse up/down", Settings.invert_mouse_y,
			_on_check.bind(&"gameplay", &"invert_mouse_y"))
	_add_note(g, "Click a key, then press its replacement. Keys already in use swap places.")
	if InputDefaults.right_click_unloads():
		var orbit_button: String = InputDefaults.event_name(InputDefaults.main_event(&"camera_orbit"))
		_add_note(g, "%s to unload. Behind the boat, drag instead to turn the camera." % orbit_button)
	for action: StringName in InputDefaults.REBINDABLE:
		_add_key(g, InputDefaults.REBINDABLE[action], action)
	var reset_keys: Button = _add_button(g, "All keys", "Back to normal", func() -> void:
		Settings.rebind(&"grab", "")
		_refresh_later())
	reset_keys.focus_mode = Control.FOCUS_NONE
	_add_note(g, "The arrow keys steer too, and the mouse wheel zooms from behind the boat.")


static func _pad_label(action: StringName) -> String:
	match action:
		&"previous_tool": return "Previous tool"
		&"next_tool": return "Next tool"
		_: return InputDefaults.REBINDABLE[action]


func _begin_pad_binding(action: StringName) -> void:
	_cancel_key_binding()
	_waiting_pad = action
	_pad_rows[action].grab_focus()
	_name_keys()


func _ask_reset_pad() -> void:
	var box := StoryDialog.ask(self, "Reset controller buttons?",
			"Restore the original gameplay buttons. Your keys, speeds and button style stay the same.",
			"Reset buttons", "Keep mine")
	box.answered.connect(func(yes: bool) -> void:
		if yes:
			Settings.reset_pad_binds()
			_subtitle.text = "Controller buttons reset.")


func _heading(grid: GridContainer, text: String) -> void:
	var l := Label.new()
	l.theme_type_variation = &"HeaderLabel"
	l.text = text
	l.clip_text = false
	grid.add_child(l)
	grid.add_child(Control.new())


## One key: a button with its name; click it, then press the new key.
func _add_key(grid: GridContainer, text: String, action: StringName) -> void:
	_row_label(grid, text)
	var b := Button.new()
	b.text = InputDefaults.event_name(InputDefaults.main_event(action))
	b.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	b.focus_mode = Control.FOCUS_NONE # so Space goes to the action, not the button
	b.pressed.connect(func() -> void:
		_cancel_binding()
		_waiting = action
		_waiting_button = b
		b.text = "Press a key…  (%s: cancel)" % InputDefaults.event_name(InputDefaults.main_event(&"pause")))
	grid.add_child(b)


func _add_button(grid: GridContainer, text: String, button_text: String, action: Callable) -> Button:
	_row_label(grid, text)
	var b := Button.new()
	b.text = button_text
	b.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	b.pressed.connect(func() -> void: action.call())
	grid.add_child(b)
	return b


## Phase 8: which chats to read (any mix, all at once), the chat rules, and
## Streamer Mode. Each chat that is on shows its setup steps.
func _build_stream_rows() -> void:
	var g := _stream_grid
	_heading(g, "Chat events")
	_add_check(g, "Team Tides", Settings.team_tides, _on_check.bind(&"stream", &"team_tides"))
	_add_note(g, "Likes build Help; follows build Sabotage, even with balloons off. Gifts boost their side. Fill a meter to send a team event.\n"
			+ "Open a vote in the chat simulator. Viewers type !boost or !storm to double Help or Sabotage points, even with free chat commands off.")
	_add_slider(g, "Gap between event starts", 0.0, Settings.MAX_EVENT_GAP, 1.0, Settings.event_gap, "%d s",
			_on_value.bind(&"stream", &"event_gap"))
	_add_slider(g, "Event power (both sides)", Settings.MIN_EVENT_POWER * 100.0, Settings.MAX_EVENT_POWER * 100.0,
			5.0, Settings.event_power * 100.0, "%d%%", _on_percent.bind(&"stream", &"event_power"))
	_add_slider(g, "Sabotage difficulty", Settings.MIN_EVENT_POWER * 100.0, Settings.MAX_EVENT_POWER * 100.0,
			5.0, Settings.dump_power * 100.0, "%d%%", _on_percent.bind(&"stream", &"dump_power"))
	_add_note(g, "At 0 s, events can start together. 100% is normal. Lower Sabotage difficulty for smaller dumps without weakening Help. Prices and solo play stay the same.")
	_heading(g, "Connect chats")
	_add_note(g, "Switch on every chat you stream to: they all work at once, and each alert and leaderboard row shows the viewer's platform.")
	# --- Twitch (read straight from Twitch) --------------------------------------
	_add_check(g, "Twitch", Settings.twitch_on, _on_check.bind(&"stream", &"twitch_on"))
	if Settings.twitch_on:
		_add_line(g, "Twitch channel", Settings.twitch_channel, "your channel name",
				_on_text.bind(&"stream", &"twitch_channel"))
		_add_button(g, "Event prices", "Set Bit prices...", _open_prices.bind(&"twitch_on"))
		_add_note(g, "Reads your chat anonymously: no login, nothing is ever posted. Cheers, subs, gift subs and optional free commands (F2) all count.")
	# --- TikTok LIVE (through a bridge app) --------------------------------------
	_add_check(g, "TikTok LIVE", Settings.tiktok_on, _on_check.bind(&"stream", &"tiktok_on"))
	if Settings.tiktok_on:
		_add_line(g, "TikTok bridge address", Settings.tiktok_url, "ws://127.0.0.1:21213/",
				_on_text.bind(&"stream", &"tiktok_url"))
		_add_button(g, "Event prices", "Set coin prices...", _open_prices.bind(&"tiktok_on"))
		_add_note(g, "How to set it up:\n"
				+ "1. On this PC, run a TikTok LIVE app that passes your live events on through a WebSocket (TikFinity's desktop app does, or use Social Stream Ninja below).\n"
				+ "2. Turn on its WebSocket API and connect it to your TikTok name.\n"
				+ "3. Copy the address it shows into the box above (TikFinity's is usually ws://127.0.0.1:21213/).\n"
				+ "4. Go live: gifts (a gift streak counts once, when it ends), subs and optional free commands (F2) typed in your TikTok chat reach the sea.")
	# --- Social Stream Ninja (many platforms in one) -----------------------------
	_add_check(g, "YouTube, Kick, Facebook... (Social Stream Ninja)", Settings.social_on,
			_on_check.bind(&"stream", &"social_on"))
	if Settings.social_on:
		var session: LineEdit = _add_line(g, "Session ID", Settings.social_session, "the part after session= in its links",
				_on_text.bind(&"stream", &"social_session"))
		session.secret = true
		_add_button(g, "Event prices", "Set each platform's prices...", _open_prices.bind(&"social_on"))
		_add_note(g, "How to set it up:\n"
				+ "1. Install Social Stream Ninja (free) and open your live chats in it: TikTok, YouTube, Kick, Facebook, Instagram...\n"
				+ "2. In its settings, turn on \"Enable remote API control of extension\" and \"Send chat messages to API server\".\n"
				+ "3. Copy your session ID (the part after session= in its dock link) into the box above. Keep it private: it's a key to your chat feed.\n"
				+ "This one goes through Social Stream Ninja's relay on the internet. Super Chats, gifts, donations, members and optional free commands (F2) all count.")
	# --- Streamer.bot (YouTube and Kick) -----------------------------------------
	_add_check(g, "YouTube & Kick (Streamer.bot)", Settings.streamerbot_on, _on_check.bind(&"stream", &"streamerbot_on"))
	if Settings.streamerbot_on:
		_add_line(g, "Streamer.bot address", Settings.streamerbot_url, "ws://127.0.0.1:8080/",
				_on_text.bind(&"stream", &"streamerbot_url"))
		_add_button(g, "Event prices", "Set YouTube & Kick prices...", _open_prices.bind(&"streamerbot_on"))
		_add_note(g, "How to set it up:\n"
				+ "1. In Streamer.bot, connect your YouTube and/or Kick account.\n"
				+ "2. Under Servers/Clients > WebSocket Server, start the server (it starts at 127.0.0.1, port 8080).\n"
				+ "3. Keep the address above unless you changed it there.\n"
				+ "Super Chats, Super Stickers, memberships, Kicks, subs and optional free commands (F2) come through. Twitch comes from the Twitch switch, so nothing counts twice.")
	# --- Any other bridge ----------------------------------------------------------
	_add_check(g, "Another chat app (advanced)", Settings.custom_on, _on_check.bind(&"stream", &"custom_on"))
	if Settings.custom_on:
		_add_line(g, "Bridge address", Settings.websocket_url, "ws://127.0.0.1:8765/",
				_on_text.bind(&"stream", &"websocket_url"))
		var platform: LineEdit = _add_line(g, "Its platform", Settings.custom_platform, "e.g. Facebook",
				_on_text.bind(&"stream", &"custom_platform"))
		# Its currency depends on the platform, so ask about prices after Enter.
		platform.text_submitted.connect(func(typed: String) -> void:
			if not typed.strip_edges().is_empty():
				_prompt_prices(&"custom_on"))
		_add_button(g, "Event prices", "Set prices...", _open_prices.bind(&"custom_on"))
		_add_option(g, "Message format", Settings.WS_FORMAT_NAMES, Settings.websocket_format,
				_on_option.bind(&"stream", &"websocket_format"))
		if Settings.websocket_format == Settings.WsFormat.CUSTOM:
			for field: Array in [["Viewer name field", &"ws_user_field"], ["Amount field", &"ws_amount_field"],
					["Repeat count field", &"ws_count_field"], ["Help/sabotage field", &"ws_kind_field"],
					["Gift name field", &"ws_type_field"], ["Message field", &"ws_message_field"],
					["Platform field", &"ws_platform_field"]]:
				_add_line(g, field[0], str(Settings.get(field[1])), "(not used)", _on_text.bind(&"stream", field[1]))
		_add_note(g, "Any app that sends JSON over a WebSocket. Simple format: {\"user\": \"Bob\", \"kind\": \"help\", \"amount\": 100, \"platform\": \"facebook\"}. Fields with dots go deeper: data.nickname. Messages that don't name a platform get the one typed above. On YouTube, the amount is in dollars.")
	# --- Rules for every chat ------------------------------------------------------
	if Settings.any_chat_on():
		_add_check(g, "Free chat commands (F2)", Settings.free_chat_commands,
				_on_check.bind(&"stream", &"free_chat_commands"))
		var manager := get_tree().get_first_node_in_group(&"stream_manager") as StreamManager
		if manager != null:
			for kind: StringName in [&"help", &"sabotage"]:
				var commands := PackedStringArray()
				for event: StreamEventDef in manager.def.events_of(kind):
					commands.append(event.chat_command)
				_add_note(g, ("Help: " if kind == &"help" else "Sabotage: ") + "  ".join(commands))
		_add_check(g, "New followers drop trash", Settings.follow_trash, _on_check.bind(&"stream", &"follow_trash"))
		_add_check(g, "Likes drop trash", Settings.like_trash, _on_check.bind(&"stream", &"like_trash"))
		_add_note(g, "Set how much trash each like or follow adds to a balloon in Event prices. Follows count once per viewer. Twitch has no likes, and its follows only come through Streamer.bot or Social Stream Ninja.")
		_add_slider(g, "Each viewer waits", 0.0, 300.0, 5.0, Settings.command_cooldown, "%d s",
				_on_value.bind(&"stream", &"command_cooldown"))
		_add_option(g, "Gifts with no \"clean\" or \"dump\"", Settings.KIND_NAMES, Settings.default_kind,
				_on_option.bind(&"stream", &"default_kind"))
		_add_line(g, "Gifts that sabotage", Settings.sabotage_gifts, "e.g. Skull, Rose",
				_on_text.bind(&"stream", &"sabotage_gifts"))
		_add_note(g, "\"clean\" or \"dump\" in the message, or a gift on the list, picks a side. The event prices above decide which event a gift buys.")
		_row_label(g, "Connections")
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
		_stream_status = Label.new()
		_stream_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_stream_status)
		var again := Button.new()
		again.text = "Reconnect"
		again.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		again.pressed.connect(_on_reconnect)
		row.add_child(again)
		g.add_child(row)
		_update_stream_status()
	else:
		_add_note(g, "No chat switched on: press F2 in the game to send pretend chat events (and try Chaos Mode).")
		_add_button(g, "Event prices", "Set prices...", _open_prices.bind(&""))
	_add_check(g, "Pause chat events", Settings.chat_paused, _on_check.bind(&"stream", &"chat_paused"))
	_add_line(g, "Blocked words in names", Settings.blocked_words, "comma, separated",
			_on_text.bind(&"stream", &"blocked_words"))
	_add_check(g, "Top helpers / saboteurs", Settings.show_leaderboard,
			_on_check.bind(&"stream", &"show_leaderboard"))
	_add_check(g, "Streamer Mode", Settings.streamer_mode, _on_check.bind(&"stream", &"streamer_mode"))
	if Settings.streamer_mode:
		_add_slider(g, "Bigger HUD", 100.0, 200.0, 5.0, Settings.streamer_hud_scale * 100.0, "%d%%",
				_on_percent.bind(&"stream", &"streamer_hud_scale"))
		_add_option(g, "Keep clear for a webcam", Settings.WEBCAM_NAMES, Settings.webcam_corner,
				_on_option.bind(&"stream", &"webcam_corner"))
		if Settings.webcam_corner != Settings.WebcamCorner.NONE:
			_add_slider(g, "Webcam width", 10.0, 50.0, 1.0, Settings.webcam_width * 100.0, "%d%%",
					_on_percent.bind(&"stream", &"webcam_width"))
			_add_slider(g, "Webcam height", 10.0, 60.0, 1.0, Settings.webcam_height * 100.0, "%d%%",
					_on_percent.bind(&"stream", &"webcam_height"))
		_add_option(g, "Capture window", Settings.CAPTURE_NAMES, Settings.capture_size,
				_on_option.bind(&"stream", &"capture_size"))
	_add_note(g, "Streamer Mode: bigger HUD text, a corner kept free for your webcam, debug panels hidden, and an optional borderless window exactly the size your recorder captures.")


## The price menu for one chat's platforms (&"" = every platform).
func _open_prices(switch: StringName, first_time: bool = false) -> void:
	var menu := get_tree().get_first_node_in_group(&"price_menu") as PriceMenu
	if menu == null:
		return
	if switch != &"" and not Settings.prices_shown.has(String(switch)):
		var seen: PackedStringArray = Settings.prices_shown.duplicate()
		seen.append(String(switch))
		Settings.set_value(&"stream", &"prices_shown", seen)
	menu.open(menu.prices.platforms_of(switch, Settings.custom_platform), first_time)


## Pops the price menu up by itself, once for each kind of chat.
func _prompt_prices(switch: StringName) -> void:
	if not Settings.prices_shown.has(String(switch)):
		_open_prices(switch, true)


## The chat connection's state ("Connected to #channel", "Retrying in 8 s"...).
func _update_stream_status() -> void:
	if _stream_status == null or not is_instance_valid(_stream_status):
		return
	var m := get_tree().get_first_node_in_group(&"stream_manager") as StreamManager
	if m == null:
		_stream_status.text = "Not running"
		return
	var lines := PackedStringArray()
	for a: StreamAdapter in m.status_adapters():
		lines.append("%s: %s" % [a.label(), a.status_text])
	_stream_status.text = "\n".join(lines)


func _on_reconnect() -> void:
	var m := get_tree().get_first_node_in_group(&"stream_manager") as StreamManager
	if m != null:
		m.reconnect_now()
	_update_stream_status()


## A text box: the setting changes when you press Enter or click away.
func _add_line(grid: GridContainer, text: String, value: String, hint: String, on_commit: Callable) -> LineEdit:
	_row_label(grid, text)
	var le := LineEdit.new()
	le.text = value
	le.placeholder_text = hint
	le.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	var commit := func() -> void: on_commit.call(le.text)
	var submitted := func(_t: String) -> void: commit.call()
	le.text_submitted.connect(submitted)
	le.focus_exited.connect(commit)
	grid.add_child(le)
	return le


## A small wrapped note across the right column.
func _add_note(grid: GridContainer, text: String) -> Label:
	var note := Label.new()
	note.theme_type_variation = &"SmallLabel"
	note.text = text
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(CONTROL_WIDTH, 0)
	grid.add_child(Control.new())
	grid.add_child(note)
	return note


func _on_text(value: String, section: StringName, key: StringName) -> void:
	if str(Settings.get(key)) == value:
		return
	Settings.set_value(section, key, value)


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
	# Team Tides and the Controls toggles don't change other rows. Keep focus.
	if key not in [&"team_tides", &"free_chat_commands", &"pad_invert_y", &"invert_mouse_y"]:
		_refresh_later()
	# A chat was just switched on: ask what its events should cost. The other
	# bridge waits until we know its platform.
	if on and PriceMenu.SWITCHES.has(key) and (key != &"custom_on" or not Settings.custom_platform.is_empty()):
		_prompt_prices(key)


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
	readout.text = fmt % roundi(slider.value)
	readout.custom_minimum_size = Vector2(64, 0)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show_value := func(v: float) -> void:
		readout.text = fmt % int(v)
	slider.value_changed.connect(show_value)
	# Apply when the drag ends (resizing the UI mid-drag would fight the mouse).
	# PadMenuNav sends this same signal after a left/right step.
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
