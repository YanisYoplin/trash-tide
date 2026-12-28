extends CanvasLayer
## F1 debug overlay: FPS, 1% lows, a frame-time graph, CPU/GPU timings,
## draw calls and more (spec section 20).
##
## Frame times are recorded into a fixed ring buffer every frame (no memory
## allocated per frame). The text is rebuilt only 4 times a second.

const HISTORY: int = 1024 ## Frames kept for the 1% low calculation.
const GRAPH_FRAMES: int = 240 ## Frames shown in the graph.
const GRAPH_SIZE := Vector2(360, 90)
const GRAPH_MAX_MS: float = 25.0
const TARGET_144_MS: float = 1000.0 / 144.0
const TARGET_60_MS: float = 1000.0 / 60.0
const REFRESH_SECONDS: float = 0.25

var _frame_ms := PackedFloat32Array()
var _sorted := PackedFloat32Array()
var _graph_points := PackedVector2Array()
var _head: int = 0
var _filled: int = 0
var _last_usec: int = 0
var _refresh_timer: float = 0.0
var _gpu_ms_avg: float = 0.0
var _cpu_ms_avg: float = 0.0

var _panel: PanelContainer
var _label: Label
var _graph: Control


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_frame_ms.resize(HISTORY)
	_sorted.resize(HISTORY)
	_graph_points.resize(GRAPH_FRAMES)
	_build_ui()
	visible = false
	EventBus.settings_changed.connect(_on_settings_changed)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_last_usec = Time.get_ticks_usec()


func _on_settings_changed(section: StringName, _key: StringName) -> void:
	if section == &"stream" and Settings.streamer_mode:
		visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		# Streamer Mode hides debug screens from the viewers.
		visible = not visible and not Settings.streamer_mode
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# Real (unscaled) frame time, so slow-motion effects don't skew the numbers.
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_usec) / 1000.0
	_last_usec = now
	_frame_ms[_head] = ms
	_head = (_head + 1) % HISTORY
	_filled = mini(_filled + 1, HISTORY)
	var rid: RID = get_viewport().get_viewport_rid()
	_gpu_ms_avg = lerpf(_gpu_ms_avg, RenderingServer.viewport_get_measured_render_time_gpu(rid), 0.05)
	_cpu_ms_avg = lerpf(_cpu_ms_avg, RenderingServer.viewport_get_measured_render_time_cpu(rid), 0.05)
	if not visible:
		return
	_refresh_timer += delta
	if _refresh_timer >= REFRESH_SECONDS:
		_refresh_timer = 0.0
		_refresh_text()
		_graph.queue_redraw()


## Average FPS over the history window.
func average_fps() -> float:
	if _filled == 0:
		return 0.0
	var total: float = 0.0
	for i: int in _filled:
		total += _frame_ms[i]
	return 1000.0 / maxf(total / float(_filled), 0.001)


## "1% low": the FPS of the slowest 1% of recent frames.
func one_percent_low_fps() -> float:
	if _filled < 10:
		return 0.0
	_sorted.resize(_filled)
	for i: int in _filled:
		_sorted[i] = _frame_ms[i]
	_sorted.sort()
	var idx: int = clampi(int(float(_filled) * 0.99), 0, _filled - 1)
	return 1000.0 / maxf(_sorted[idx], 0.001)


func _refresh_text() -> void:
	var vp := get_viewport()
	var win_size: Vector2i = get_window().size
	var preset: QualityPreset = Settings.effective_preset()
	var cap_text: String = "unlimited" if Settings.fps_cap == 0 else str(Settings.fps_cap)
	var lines: PackedStringArray = [
		"TRASH TIDE  v%s   [F1]" % ProjectSettings.get_setting("application/config/version", "?"),
		"FPS %5.0f   avg %5.0f   1%% low %5.0f" % [Engine.get_frames_per_second(), average_fps(), one_percent_low_fps()],
		"frame %5.2f ms   cpu(render) %5.2f ms   gpu %5.2f ms" % [_frame_ms[(_head - 1 + HISTORY) % HISTORY], _cpu_ms_avg, _gpu_ms_avg],
		"script %5.2f ms   physics %5.2f ms" % [
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0],
		"draw calls %d   primitives %s   objects %d" % [
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			_short(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))],
		"VRAM %.0f MB   nodes %d" % [
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))],
		"%dx%d x%.2f  %s   vsync %s   cap %s" % [win_size.x, win_size.y, vp.scaling_3d_scale,
			Settings.UPSCALER_NAMES[Settings.upscaler], Settings.VSYNC_NAMES[Settings.vsync], cap_text],
		"preset %s%s   msaa %s" % [preset.display_name, " (custom)" if Settings.preset_modified else "",
			Settings.MSAA_NAMES[Settings.msaa]],
		"%s" % RenderingServer.get_video_adapter_name(),
		"wave time %.1f s   lifetime play %s" % [WaveMath.sim_time, _clock(GameState.play_time_seconds)],
	]
	var trash := get_tree().get_first_node_in_group(&"trash_renderer") as TrashRenderer
	if trash != null and trash.field != null:
		var f: TrashField = trash.field
		lines.append("trash %s / %s pieces drawn   near %.0f m   chunks %d   dirty %d/frame   tidied %d" % [
			Economy.group_digits(trash.stat_instances), Economy.group_digits(preset.trash_instance_budget),
			trash.stat_near_radius, trash.stat_chunks, trash.stat_dirty_peak, trash.stat_compactions])
		lines.append("grid %s left   %s removed   %s cells with trash   %s" % [
			Economy.group_digits(f.remaining), Economy.group_digits(f.removed),
			Economy.group_digits(f.trash_cells), Economy.format_percent(f.removed, f.total_trash)])
		trash.stat_dirty_peak = 0
	var world := get_tree().get_first_node_in_group(&"world") as World
	if world != null and world.crew != null and GameState.progress != null:
		var p: Progress = GameState.progress
		var evolved: int = int(GearEvolution.active(GearEvolution.CRANE, p)) + int(GearEvolution.active(GearEvolution.CHARGES, p)) \
				+ int(GearEvolution.active(GearEvolution.DRONES, p)) + int(GearEvolution.active(GearEvolution.BOOMS, p))
		lines.append("%s   crew %d/%d   crew catches this session %s   evolved %d/4   mastery %d" % [
				p.boat.display_name, world.crew.count(), p.boat.crew_stations.size(),
				Economy.group_digits(world.crew.pieces_collected), evolved, GameState.mastery.total_rank()])
	_add_audio_line(lines)
	_add_stream_line(lines)
	_add_pace_lines(lines)
	_label.text = "\n".join(lines)


## Pacing (spec sections 12 + 20): each target from data/pace.tres, its
## target time, and when it really happened in this run ("--" = not yet;
## "!" = it's already late).
## Phase 7: the sound bank, how many sounds have played, the tune, and how hard the
## music thread works (share of one CPU core, off the game's frame).
func _add_audio_line(lines: PackedStringArray) -> void:
	var made: String = "making..."
	if AudioBus.is_ready():
		made = "%d (%d takes) in %.0f ms" % [AudioBus.bank.takes.size(), AudioBus.bank.take_count(), AudioBus.bank.build_ms]
	var total: int = 0
	for id: StringName in AudioBus.played:
		total += AudioBus.played[id]
	var world := get_tree().get_first_node_in_group(&"world") as World
	var load_text: String = "off"
	if world != null and world.music != null and world.music.band != null:
		load_text = "\"%s\" %.1f%% of a core" % [world.music.song_title(), world.music.thread_load() * 100.0]
	lines.append("audio  sfx %s   played %d   music %s" % [made, total, load_text])


## Phase 8: the chat: where it comes from, the queue, events running, and the
## never-trapped checks (how slow the slowest was, how much room was left).
func _add_stream_line(lines: PackedStringArray) -> void:
	var world := get_tree().get_first_node_in_group(&"world") as World
	if world == null or world.stream == null:
		return
	var m: StreamManager = world.stream
	var ev: ChatEvents = m.events
	var chats := PackedStringArray()
	for a: StreamAdapter in m.status_adapters():
		chats.append("%s: %s" % [a.label(), a.status_text])
	lines.append("chat  %s" % "  |  ".join(chats))
	var per := PackedStringArray()
	for platform: String in m.stats.by_platform:
		per.append("%s %s" % [m.def.platform_tag(platform), Economy.group_digits(m.stats.by_platform[platform])])
	lines.append("      got %d   waiting %d   merged %d   running %d/%d   models built in %.0f ms   pieces by platform: %s" % [
			m.received, m.queue.waiting.size(), m.queue.merges, ev.running(), m.def.max_running, ev.prebuild_ms,
			", ".join(per) if not per.is_empty() else "-"])
	lines.append("      follows %d   likes %d   waiting %d + %d" % [m.social.follows, m.social.likes,
			m.social.waiting_follows(), m.social.waiting_likes()])
	lines.append("      all oceans: helped %s  dumped %s  shield hits %d   |   trap checks %d (max %.1f ms)  moved %d  trimmed %d  sea parted %d" % [
			Economy.group_digits(m.stats.helped), Economy.group_digits(m.stats.dumped), m.stats.blocked,
			ev.checks, ev.check_ms_max, ev.moved, ev.trimmed, ev.rescues])


func _add_pace_lines(lines: PackedStringArray) -> void:
	var world := get_tree().get_first_node_in_group(&"world") as World
	if world == null or world.pace_def == null:
		return
	# Repeat oceans keep the gear but reset purchase times. Compare actual
	# cleanup to this ocean's clock, not a new captain's shopping schedule.
	if GameState.ocean_number > 1 and world.field != null:
		var elapsed: float = GameState.ocean_time_seconds
		lines.append("Ocean %d   cleanup time %s   %.2fx base coins" % [
				GameState.ocean_number, _clock(elapsed), GameState.ocean_multiplier()])
		if GameState.fleet.count() > 0 and world.fleet != null:
			var sailing: int = 0
			var landed: int = 0
			for i: int in world.fleet.landed.size():
				sailing += int(world.fleet.active(i))
				landed += world.fleet.landed[i]
			lines.append("   Fleet %d/%d at sea   %s pieces this session" % [
				sailing, GameState.fleet.count(), Economy.group_digits(landed)])
		var rental: UpgradeDef = GameState.progress.active_charter()
		if rental != null:
			lines.append("   %s Lv %d until next ocean" % [rental.display_name, GameState.progress.level(rental.id)])
		if elapsed > 0.0:
			lines.append("   ocean avg  %.1f removed/s (incl. help)   %s coins/s (incl. Night Shift)" % [
					float(world.field.removed) / elapsed, _short((GameState.lifetime_coins - GameState.ocean_start_coins) / elapsed)])
		return
	var pace: PaceDef = world.pace_def
	var now: float = GameState.play_time_seconds
	var parts: PackedStringArray = []
	for i: int in mini(pace.target_ids.size(), pace.target_minutes.size()):
		var target: float = pace.target_minutes[i] * 60.0
		var label: String = pace.target_labels[i] if i < pace.target_labels.size() else String(pace.target_ids[i])
		var got: String = "--"
		if GameState.milestone_times.has(pace.target_ids[i]):
			var at: float = GameState.milestone_times[pace.target_ids[i]]
			got = "%s (%s%s)" % [_clock(at), "+" if at >= target else "-", _clock(absf(at - target))]
		elif now > target:
			got = "! late"
		parts.append("%s %s/%s" % [label, _clock(target), got])
	lines.append("pace  play %s" % _clock(now))
	for k: int in range(0, parts.size(), 2):
		lines.append("   " + "    ".join(parts.slice(k, k + 2)))


static func _clock(seconds: float) -> String:
	var s: int = int(seconds)
	return "%d:%02d" % [floori(seconds / 60.0), s % 60]


static func _short(v: float) -> String:
	if v >= 1_000_000.0:
		return "%.2fM" % (v / 1_000_000.0)
	if v >= 1000.0:
		return "%.1fK" % (v / 1000.0)
	return str(int(v))


func _build_ui() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.12, 0.78)
	sb.border_color = Color(0.4, 0.75, 1.0, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10.0)
	_panel.add_theme_stylebox_override(&"panel", sb)
	_panel.position = Vector2(12, 12)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_label = Label.new()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Menlo", "DejaVu Sans Mono", "monospace"])
	_label.add_theme_font_override(&"font", mono)
	_label.add_theme_font_size_override(&"font_size", 14)
	_label.add_theme_color_override(&"font_color", Color(0.85, 0.95, 1.0))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_label)
	_graph = Control.new()
	_graph.custom_minimum_size = GRAPH_SIZE
	_graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_graph.draw.connect(_draw_graph)
	box.add_child(_graph)


func _draw_graph() -> void:
	var w: float = GRAPH_SIZE.x
	var h: float = GRAPH_SIZE.y
	_graph.draw_rect(Rect2(Vector2.ZERO, GRAPH_SIZE), Color(0.0, 0.0, 0.0, 0.35))
	var y144: float = h - TARGET_144_MS / GRAPH_MAX_MS * h
	var y60: float = h - TARGET_60_MS / GRAPH_MAX_MS * h
	_graph.draw_line(Vector2(0, y144), Vector2(w, y144), Color(0.3, 1.0, 0.5, 0.5), 1.0)
	_graph.draw_line(Vector2(0, y60), Vector2(w, y60), Color(1.0, 0.6, 0.2, 0.5), 1.0)
	var count: int = mini(_filled, GRAPH_FRAMES)
	if count < 2:
		return
	for i: int in count:
		var idx: int = (_head - count + i + HISTORY) % HISTORY
		var ms: float = minf(_frame_ms[idx], GRAPH_MAX_MS)
		_graph_points[i] = Vector2(float(i) / float(GRAPH_FRAMES - 1) * w, h - ms / GRAPH_MAX_MS * h)
	_graph.draw_polyline(_graph_points.slice(0, count), Color(0.55, 0.85, 1.0), 1.5, true)
