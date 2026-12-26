class_name SpeedTest
extends CanvasLayer
## Finds the prettiest quality preset your computer can run at the speed of
## your monitor (spec section 21). It runs once, the first time the game
## starts, and again from Settings > Graphics. It takes about 5 seconds: the
## frame limit comes off, the sea is timed on High, and then on a better or a
## cheaper preset if there's speed to spare or not enough.
##
## The same node keeps an eye on the speed while you play: if it stays low for
## 10 seconds, a message suggests a lower preset (once per session).

signal finished

const DEF_PATH: String = "res://data/speed_test.tres"

var def: SpeedTestDef
var world: World

var _root: Control
var _bar: ProgressBar
var _running: bool = false
var _state_before: GameState.State = GameState.State.TITLE
var _slow_for: float = 0.0
var _warned: bool = false


func setup(the_world: World) -> void:
	world = the_world
	def = load(DEF_PATH) as SpeedTestDef
	if def == null:
		def = SpeedTestDef.new()
	name = "SpeedTest"
	layer = 97
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"speed_test")
	visible = false


func is_running() -> bool:
	return _running


# Don't open a pause menu behind the first-launch result. Back normally
# becomes a pause action in GamepadInput, so catch it here too.
func _input(event: InputEvent) -> void:
	if not _running:
		return
	var pad := event as InputEventJoypadButton
	if event.is_action(&"pause") or (pad != null and pad.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()


## Times the presets, picks one, says so. `quiet` = no result box (dev runs).
func run(quiet: bool = false) -> Dictionary[StringName, float]:
	var measured: Dictionary[StringName, float] = {}
	if _running:
		return measured
	_running = true
	_state_before = GameState.state
	GameState.set_state(GameState.State.CINEMATIC)
	_build()
	visible = true
	var hud_was: bool = world.hud.visible
	world.hud.visible = false
	var before: StringName = Settings.preset_id
	var ids: Array[StringName] = []
	for p: QualityPreset in Settings.get_sorted_presets():
		ids.append(p.preset_id)
	var goal: float = def.goal(DisplayServer.screen_get_refresh_rate(get_window().current_screen), 0)
	var steps: int = 0
	var id: StringName = Settings.DEFAULT_PRESET
	var fair: bool = true
	while id != &"" and fair:
		steps += 1
		_bar.max_value = 4.0
		_bar.value = float(steps)
		Settings.apply_preset(id)
		_uncap()
		await _wait(def.settle_seconds)
		var frames: int = 0
		var start: int = Time.get_ticks_usec()
		while Time.get_ticks_usec() - start < int(def.measure_seconds * 1e6):
			await get_tree().process_frame
			frames += 1
		measured[id] = float(frames) / (float(Time.get_ticks_usec() - start) * 1e-6)
		# Minimized or behind another window: the numbers mean nothing.
		fair = get_window().mode != Window.MODE_MINIMIZED and (DisplayServer.window_is_focused() or not Settings.persist)
		id = def.next_to_try(ids, id, measured, goal)
	var picked: StringName = def.choose(ids, measured, goal, Settings.DEFAULT_PRESET) if fair else before
	Settings.apply_preset(picked)
	Settings.speed_test_done = fair or Settings.speed_test_done
	Settings.save()
	visible = false
	_root.queue_free()
	_running = false
	world.hud.visible = hud_was
	GameState.set_state(_state_before)
	print("Speed test: goal %.0f fps, %s -> %s" % [goal, measured, picked])
	if not quiet and fair:
		var nice: String = Settings.presets[picked].display_name
		var fps: float = measured[picked]
		var box := StoryDialog.ask(self, "All set!",
				("We picked %s graphics for this computer: the sea ran at %d frames a second (your screen shows %d).\n\n"
				+ "You can change this any time in Settings > Graphics.") % [nice, roundi(fps), roundi(goal)],
				"Great!", "", &"star")
		await box.answered
	finished.emit()
	return measured


## No frame limit while timing.
func _uncap() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_bottom = -90.0
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override(&"separation", 14)
	_root.add_child(col)
	col.add_child(UiTheme.big_label("Tuning the ocean for your computer...", 46, UiTheme.CREAM, 13))
	col.add_child(UiTheme.big_label("This takes about five seconds.", 24, UiTheme.CREAM, 8))
	var row := CenterContainer.new()
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(480, 26)
	_bar.show_percentage = false
	row.add_child(_bar)
	col.add_child(row)


# =============================================================================
# Running slow?
# =============================================================================

func _process(delta: float) -> void:
	if _warned or _running or not Settings.persist or not GameState.is_playing() or get_tree().paused \
			or not DisplayServer.window_is_focused():
		_slow_for = 0.0
		return
	var goal: float = def.goal(DisplayServer.screen_get_refresh_rate(get_window().current_screen), Settings.fps_cap)
	if Engine.get_frames_per_second() >= goal * def.slow_share:
		_slow_for = 0.0
		return
	_slow_for += delta / maxf(Engine.time_scale, 0.01)
	if _slow_for >= def.slow_seconds:
		_warned = true
		var list: Array[QualityPreset] = Settings.get_sorted_presets()
		var i: int = list.find(Settings.get_active_preset())
		if i > 0:
			EventBus.toast_requested.emit("Running a bit slow? Try the %s preset in Settings > Graphics." % list[i - 1].display_name, &"info")
