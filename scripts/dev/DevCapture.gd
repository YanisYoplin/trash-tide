extends Node
## Developer helper: automatic screenshots + benchmark. Never active in normal
## play; Main only adds it when the game is launched with these flags:
##
##   godot --path . -- --capture=C:/some/folder --shots=0:50:12,140:20:18 --bench=10
##
##   --capture=DIR      save shot_00.png, shot_01.png ... into DIR
##   --shots=Y:P:D,...  camera views: yaw degrees : pitch degrees : distance meters
##   --bench=SECONDS    afterwards, run uncapped (VSync off) and print FPS stats
##   --preset=ID        force a quality preset (potato/low/medium/high/ultra)
##   --overlay          show the F1 overlay in the screenshots
##   --menu             open the Esc pause/settings menu before the screenshots
## The game quits by itself when done.

const WARMUP_FRAMES: int = 150
const SETTLE_FRAMES: int = 40

var _out_dir: String = ""
var _shots: Array[Vector3] = []
var _bench_seconds: float = 0.0
var _show_overlay: bool = false
var _show_menu: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	_run.call_deferred()


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_out_dir = arg.trim_prefix("--capture=")
		elif arg.begins_with("--shots="):
			for part: String in arg.trim_prefix("--shots=").split(","):
				var v: PackedStringArray = part.split(":")
				if v.size() == 3:
					_shots.append(Vector3(v[0].to_float(), v[1].to_float(), v[2].to_float()))
		elif arg.begins_with("--bench="):
			_bench_seconds = arg.trim_prefix("--bench=").to_float()
		elif arg.begins_with("--preset="):
			Settings.apply_preset(StringName(arg.trim_prefix("--preset=")))
		elif arg == "--overlay":
			_show_overlay = true
		elif arg == "--menu":
			_show_menu = true


func _run() -> void:
	if _show_overlay:
		var overlay := get_tree().root.find_child("DebugOverlay", true, false) as CanvasLayer
		if overlay != null:
			overlay.visible = true
	await _frames(WARMUP_FRAMES)
	if _show_menu:
		var menu: Node = get_tree().root.find_child("SettingsMenu", true, false)
		if menu != null and menu.has_method(&"open"):
			menu.call(&"open")
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if _out_dir != "":
		DirAccess.make_dir_recursive_absolute(_out_dir)
		if _shots.is_empty():
			_shots.append(Vector3(0.0, 50.0, 12.0))
		for i: int in _shots.size():
			var s: Vector3 = _shots[i]
			if rig != null:
				rig.snap_to(s.x, s.y, s.z)
			await _frames(SETTLE_FRAMES)
			var img: Image = get_viewport().get_texture().get_image()
			var path: String = _out_dir.path_join("shot_%02d.png" % i)
			var err: Error = img.save_png(path)
			print("[DevCapture] saved %s (%s)" % [path, error_string(err)])
	if _bench_seconds > 0.0:
		if rig != null and not _shots.is_empty():
			rig.snap_to(_shots[0].x, _shots[0].y, _shots[0].z)
		await _bench()
	get_tree().quit()


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _frames(90)
	var times := PackedFloat32Array()
	times.resize(200000)
	var count: int = 0
	var start: int = Time.get_ticks_usec()
	var last: int = start
	var limit: int = int(_bench_seconds * 1_000_000.0)
	var gpu_total: float = 0.0
	var rid: RID = get_viewport().get_viewport_rid()
	while Time.get_ticks_usec() - start < limit and count < times.size():
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times[count] = float(now - last) / 1000.0
		gpu_total += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		count += 1
		last = now
	times.resize(count)
	var total: float = 0.0
	for t: float in times:
		total += t
	times.sort()
	var avg_ms: float = total / float(maxi(count, 1))
	var p99_ms: float = times[clampi(int(float(count) * 0.99), 0, count - 1)]
	print("[DevCapture] BENCH preset=%s frames=%d avg_fps=%.1f one_percent_low_fps=%.1f avg_ms=%.3f p99_ms=%.3f gpu_ms=%.3f draw_calls=%d primitives=%d" % [
		Settings.preset_id, count, 1000.0 / avg_ms, 1000.0 / p99_ms, avg_ms, p99_ms,
		gpu_total / float(maxi(count, 1)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
