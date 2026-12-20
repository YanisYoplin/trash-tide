extends Node
## Developer helper: automatic screenshots + benchmark. Never active in normal
## play; Main only adds it when the game is launched with these flags:
##
##   godot --path . -- --capture=C:/some/folder --shots=20:-17,0:50:12 --bench=10
##
##   --capture=DIR      save shot_00.png, shot_01.png ... into DIR
##   --shots=...        comma-separated camera views:
##                        Y:P    first person: yaw degrees : pitch degrees
##                        Y:P:D  third-person overview: yaw : pitch : distance (m)
##   --bench=SECONDS    afterwards, run uncapped (VSync off) from the first view
##                      and print FPS stats
##   --bench-sailing    ...while sailing in circles in a cleared bay (wake, spray
##                      and trash rocking all running)
##   --preset=ID        force a quality preset (potato/low/medium/high/ultra)
##   --overlay          show the F1 overlay in the screenshots
##   --menu             open the Esc pause/settings menu before the screenshots
##   --menu-tab=N       ...on tab N (0 = Display, 1 = Graphics, 2 = Controls)
##   --look-prompt      keep the "Click to look around" note in the screenshots
##   --cheats           show the F3 cheat panel in the screenshots
##   --tweak=FIELD:VAL  change one field of the active quality preset (e.g. msaa:0)
##   --autoplay         play a scripted look -> grab -> carry -> drop -> coins
##                      sequence and save auto_00.png ... (needs --capture)
##   --third-person     run --autoplay with the camera behind the boat instead
##   --sail             clear a lane, sail down it (first person, then V to the
##                      camera behind), turn, bump the end, show a flapping sail;
##                      saves sail_00.png ... and prints what happened
##   --coins=N          start with N coins (Phase 3)
##   --buy=ID[:LV],...  get shop upgrades for free first (e.g. scoop_net,conveyor_belt,
##                      bigger_pockets:5); tools land on the hotbar, boats swap in
##                      (the NEW BOAT! show is skipped)
##   --shop             open the shop before the screenshots (--shop-tab=N: 0 = Tools
##                      ... 4 = Automation)
##   --showcase         play the NEW BOAT! show for the next boat and save show_00.png ...
##   --tools            use every owned tool for real, first person (net, magnet, crane,
##                      vacuum...), then let the conveyor work; saves tool_NN_*.png and
##                      prints what each one took (combine with --buy=...)
##   --eco=N            start with N Eco Points (Phase 4)
##   --skills=all|ID,.. get sea-chart stops for free first
##   --clean=PCT        clean the PCT% of the trash nearest the boat first
##   --skill-tree       open the sea chart before the screenshots
##   --milestone=N      play milestone number N (0 = 0.1%) and save milestone_NN.png
##   --wildlife         clean a big bay, bring every animal, photograph each one
##   --deckhand         photograph the Deckhand doing every move
##   --perks            set off the sea chart's tricks one by one and photograph them
## The game quits by itself when done. Dev runs never grab the mouse.

const WARMUP_FRAMES: int = 150
const SETTLE_FRAMES: int = 40

var _out_dir: String = ""
## x = yaw, y = pitch, z = distance (negative = a first-person view).
var _shots: Array[Vector3] = []
var _bench_seconds: float = 0.0
var _show_overlay: bool = false
var _show_menu: bool = false
var _menu_tab: int = 0
var _look_prompt: bool = false
var _autoplay: bool = false
var _third_person: bool = false
var _sail: bool = false
var _bench_sailing: bool = false
var _show_cheats: bool = false
var _coins: float = 0.0
var _buys: PackedStringArray = []
var _show_shop: bool = false
var _shop_tab: int = 0
var _showcase: bool = false
var _tools: bool = false
var _eco: int = 0
var _skills: PackedStringArray = []
var _clean: float = 0.0
var _show_chart: bool = false
var _milestone: int = -1
var _wildlife: bool = false
var _deckhand: bool = false
var _perks: bool = false
var _late: bool = false
var _auto_index: int = 0
var _world: World


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	_run.call_deferred()


func _parse_args() -> void:
	# Never let a dev run change the player's saved settings.
	Settings.persist = false
	var tweaks: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_out_dir = arg.trim_prefix("--capture=")
		elif arg.begins_with("--shots="):
			for part: String in arg.trim_prefix("--shots=").split(","):
				var v: PackedStringArray = part.split(":")
				if v.size() == 3:
					_shots.append(Vector3(v[0].to_float(), v[1].to_float(), v[2].to_float()))
				elif v.size() == 2:
					_shots.append(Vector3(v[0].to_float(), v[1].to_float(), -1.0))
		elif arg.begins_with("--bench="):
			_bench_seconds = arg.trim_prefix("--bench=").to_float()
		elif arg.begins_with("--preset="):
			Settings.apply_preset(StringName(arg.trim_prefix("--preset=")))
		elif arg == "--overlay":
			_show_overlay = true
		elif arg == "--menu":
			_show_menu = true
		elif arg.begins_with("--menu-tab="):
			_show_menu = true
			_menu_tab = arg.trim_prefix("--menu-tab=").to_int()
		elif arg == "--look-prompt":
			_look_prompt = true
		elif arg == "--autoplay":
			_autoplay = true
		elif arg == "--third-person":
			_third_person = true
		elif arg == "--sail":
			_sail = true
		elif arg == "--bench-sailing":
			_bench_sailing = true
		elif arg == "--cheats":
			_show_cheats = true
		elif arg.begins_with("--coins="):
			_coins = arg.trim_prefix("--coins=").to_float()
		elif arg.begins_with("--buy="):
			_buys = arg.trim_prefix("--buy=").split(",", false)
		elif arg == "--shop":
			_show_shop = true
		elif arg.begins_with("--shop-tab="):
			_show_shop = true
			_shop_tab = arg.trim_prefix("--shop-tab=").to_int()
		elif arg == "--showcase":
			_showcase = true
		elif arg == "--tools":
			_tools = true
		elif arg.begins_with("--eco="):
			_eco = arg.trim_prefix("--eco=").to_int()
		elif arg.begins_with("--skills="):
			_skills = arg.trim_prefix("--skills=").split(",", false)
		elif arg.begins_with("--clean="):
			_clean = arg.trim_prefix("--clean=").to_float()
		elif arg == "--skill-tree":
			_show_chart = true
		elif arg.begins_with("--milestone="):
			_milestone = arg.trim_prefix("--milestone=").to_int()
		elif arg == "--wildlife":
			_wildlife = true
		elif arg == "--deckhand":
			_deckhand = true
		elif arg == "--perks":
			_perks = true
		elif arg == "--late":
			_late = true
		elif arg.begins_with("--tweak="):
			tweaks.append(arg.trim_prefix("--tweak="))
	_apply_tweaks(tweaks)


## Applies --tweak=field:value overrides to the active preset (in memory only).
func _apply_tweaks(tweaks: PackedStringArray) -> void:
	if tweaks.is_empty():
		return
	var preset: QualityPreset = Settings.get_active_preset()
	for t: String in tweaks:
		var kv: PackedStringArray = t.split(":")
		if kv.size() != 2 or not (kv[0] in preset):
			push_warning("[DevCapture] unknown tweak %s" % t)
			continue
		var old: Variant = preset.get(kv[0])
		var value: Variant = kv[1]
		if old is bool:
			value = kv[1] == "true"
		elif old is int:
			value = kv[1].to_int()
		elif old is float:
			value = kv[1].to_float()
		preset.set(kv[0], value)
		print("[DevCapture] tweak %s = %s" % [kv[0], value])
	Settings.apply_preset(Settings.preset_id)


func _run() -> void:
	_world = get_tree().root.find_child("World", true, false) as World
	if _world == null:
		push_warning("[DevCapture] no World found.")
		get_tree().quit()
		return
	_world.view.capture_allowed = false
	_world.hud.look_prompt_enabled = _look_prompt
	_world.hud.set_first_person(true)
	if _show_cheats:
		var cheats := get_tree().root.find_child("CheatPanel", true, false) as CanvasLayer
		if cheats != null:
			cheats.visible = true
	if _show_overlay:
		var overlay := get_tree().root.find_child("DebugOverlay", true, false) as CanvasLayer
		if overlay != null:
			overlay.visible = true
	await _frames(WARMUP_FRAMES)
	await _apply_buys()
	if _coins > 0.0:
		GameState.add_coins(_coins)
	if _eco > 0:
		GameState.add_eco_points(_eco)
	for n: SkillNodeDef in GameState.skills.def.nodes:
		if _skills.has("all") or _skills.has(String(n.id)):
			GameState.grant_skill(n)
	if _clean > 0.0:
		await _clean_to(_clean)
	if _show_chart:
		_world.skill_screen.open()
	if _showcase and _out_dir != "":
		await _run_showcase()
	if _show_shop:
		_world.shop_screen.show_tab(_shop_tab)
		_world.shop_screen.open()
	if _show_menu:
		var menu: Node = get_tree().root.find_child("SettingsMenu", true, false)
		if menu != null and menu.has_method(&"open"):
			menu.call(&"open")
			var found: Array[Node] = menu.find_children("*", "TabContainer", true, false)
			if not found.is_empty():
				var tabs := found[0] as TabContainer
				tabs.current_tab = clampi(_menu_tab, 0, tabs.get_tab_count() - 1)
	if _shots.is_empty():
		var d: FirstPersonDef = _world.first_person_def
		_shots.append(Vector3(d.yaw_default, d.pitch_default, -1.0))
	if _out_dir != "":
		DirAccess.make_dir_recursive_absolute(_out_dir)
		for i: int in _shots.size():
			_view(_shots[i])
			await _frames(SETTLE_FRAMES)
			_save("shot_%02d.png" % i)
	if _autoplay and _out_dir != "":
		if _third_person:
			await _run_autoplay_overview()
		else:
			await _run_autoplay()
	if _tools and _out_dir != "":
		await _run_tools()
	if _milestone >= 0 and _out_dir != "":
		await _run_milestone()
	if _wildlife and _out_dir != "":
		await _run_wildlife()
	if _deckhand and _out_dir != "":
		await _run_deckhand()
	if _perks and _out_dir != "":
		await _run_perks()
	if _late and _out_dir != "":
		await _run_late()
	if _sail and _out_dir != "":
		await _run_sail()
	if _bench_seconds > 0.0:
		_view(_shots[0])
		if _bench_sailing:
			_start_circling()
		await _bench()
	get_tree().quit()


## --buy: free upgrades. Boats swap straight in (no show) so screenshots are calm.
func _apply_buys() -> void:
	for item: String in _buys:
		var bits: PackedStringArray = item.split(":")
		var u: UpgradeDef = _world.shop.find(StringName(bits[0]))
		if u == null:
			push_warning("[DevCapture] no upgrade '%s'" % bits[0])
			continue
		GameState.grant(u, bits[1].to_int() if bits.size() > 1 else 1)
		if u.grants_boat != null:
			await _frames(2)
			_world.showcase.skip()
	await _frames(SETTLE_FRAMES)


## --tools: every tool you own, used for real through the same buttons a player
## presses (first person), then the conveyor gets a few seconds to work.
func _run_tools() -> void:
	var w: World = _world
	var shown: int = 0
	_view(Vector3(w.first_person_def.yaw_default, w.first_person_def.pitch_default, -1.0))
	for t: ToolDef in GameState.progress.owned_tools.duplicate():
		if t.kind == &"hands" or t.passive:
			continue # (drones and booms work on their own: see --late)
		GameState.equip_tool(t, 0)
		await _seconds(0.9)
		var used := CleanupTool.create(t, GameState.progress)
		# (The vacuum has no arm reach: it sucks from a cone in front of the nozzle.)
		var reach: float = maxf(used.reach(), used.area_radius() * 0.6)
		var target: Vector2i = _nearest_piece(reach * 0.8, 0.0)
		if t.metal_only:
			target = _nearest_metal(reach * 0.8)
		if target.x < 0:
			print("[DevCapture] tools: %s: nothing in reach" % t.display_name)
			continue
		await _look_at_piece(target)
		var removed: int = w.field.removed
		var hold_before: int = GameState.hold.size()
		_save("tool_%02d_%s_aim.png" % [shown, t.id])
		if t.hold_to_use:
			var press := InputEventAction.new()
			press.action = &"grab"
			press.pressed = true
			Input.parse_input_event(press)
			await _seconds(0.6)
			_save("tool_%02d_%s_use.png" % [shown, t.id])
			await _seconds(0.9)
			var release := InputEventAction.new()
			release.action = &"grab"
			release.pressed = false
			Input.parse_input_event(release)
		else:
			await _tap(&"grab")
			await _seconds(t.strike_time * 0.8)
			_save("tool_%02d_%s_use.png" % [shown, t.id])
			await _seconds(t.strike_time * 0.4 + t.recover_time * 0.6)
			_save("tool_%02d_%s_after.png" % [shown, t.id])
			await _seconds(t.recover_time * 0.6)
		print("[DevCapture] tools: %s took %d pieces (hold %d -> %d, combo x%.1f)" % [
				t.display_name, w.field.removed - removed, hold_before, GameState.hold.size(),
				GameState.combo.multiplier()])
		shown += 1
	# The conveyor carries the deck pile into the Recycler by itself.
	var held: int = GameState.hold.size()
	var coins: float = GameState.coins
	await _seconds(3.0)
	_save("tool_%02d_conveyor.png" % shown)
	print("[DevCapture] tools: conveyor: hold %d -> %d in 3 s, coins %.0f -> %.0f" % [
			held, GameState.hold.size(), coins, GameState.coins])


func _nearest_metal(max_dist: float) -> Vector2i:
	var f: TrashField = _world.field
	var found: Array[Vector2i] = []
	var seg: Vector4 = _world.player_control.reach_segment()
	var hull_r: float = _world.player_control.boat.boat_def.waterline_half_width
	f.gather_capsule(seg, hull_r + max_dist, 1, f.metal_mask(), found)
	return found[0] if not found.is_empty() else Vector2i(-1, -1)


# =============================================================================
# Phase 4: milestones, wildlife, the Deckhand, the sea chart's tricks
# =============================================================================

## --clean: removes the nearest trash until `percent` of it is gone, and skips
## the banners that would pile up.
func _clean_to(percent: float) -> void:
	var f: TrashField = _world.field
	var here: Vector3 = (_world.get_node(^"Boat") as Boat).global_position
	var want: int = int(ceil(float(f.total_trash) * percent / 100.0)) - f.removed
	if want > 0:
		f.clear_nearest(Vector2(here.x, here.z), want, 1000.0)
	_world.hud.refresh_progress()
	await _frames(3)
	_world.milestone_show.skip_all()
	print("[DevCapture] cleaned to %.2f%%, %d Eco Points, %d milestones passed" % [
			GameState.percent_cleaned, GameState.eco_points, GameState.milestones.reached])


## --milestone=N: the banner, a few frames saved (real seconds after it starts).
func _run_milestone() -> void:
	_world.preview_milestone(_milestone)
	while not _world.milestone_show.is_playing():
		await get_tree().process_frame
	var marks: Array[float] = [0.08, 0.3, 0.75, 1.6, 2.8]
	var started: int = Time.get_ticks_msec()
	for i: int in marks.size():
		while float(Time.get_ticks_msec() - started) / 1000.0 < marks[i]:
			await get_tree().process_frame
		_save("milestone_%02d.png" % i)
		if i == 0:
			print("[DevCapture] milestone: time scale during the slam = %.2f" % Engine.time_scale)
	while _world.milestone_show.is_playing():
		await get_tree().process_frame
	print("[DevCapture] milestone: time scale afterwards = %.2f" % Engine.time_scale)


## A free camera for close-ups. Returns it already switched on.
func _closeup_camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 45.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_world.add_child(cam)
	cam.make_current()
	return cam


## --wildlife: every animal in a clean bay, each photographed close by.
func _run_wildlife() -> void:
	var w: World = _world
	w.field.clear_nearest(Vector2.ZERO, 1 << 30, 60.0)
	w.hud.refresh_progress()
	w.set_first_person(false)
	await _frames(3)
	w.milestone_show.skip_all()
	for r: StringName in [&"fish", &"gulls", &"turtles", &"dolphins", &"orcas", &"whale"]:
		w.wildlife.preview(r)
		w.wildlife.welcome(r)
	w.hud.visible = false
	var cam: Camera3D = _closeup_camera()
	var dist: Dictionary[StringName, float] = {&"fish": 3.5, &"gulls": 4.5, &"turtles": 3.0,
			&"dolphins": 9.0, &"orcas": 11.0, &"whale": 22.0}
	for r: StringName in dist:
		if r == &"whale":
			w.wildlife.breach_now()
		for shot: int in 4:
			var end: int = Time.get_ticks_msec() + (700 if r == &"whale" else 450)
			while Time.get_ticks_msec() < end:
				var p: Vector3 = w.wildlife.where_is(r)
				if p != Vector3.INF:
					cam.global_position = p + Vector3(0.55, 0.42, 0.72).normalized() * dist[r]
					cam.look_at(p + Vector3.UP * (2.0 if r == &"whale" else 0.1))
				await get_tree().process_frame
			_save("life_%s_%d.png" % [r, shot])
		print("[DevCapture] wildlife: %s at %s" % [r, w.wildlife.where_is(r)])
	cam.queue_free()
	_view(Vector3(25.0, 22.0, 16.0))
	await _seconds(1.0)
	_save("life_zoo.png")
	w.hud.visible = true


## --deckhand: every move, from in front and behind.
func _run_deckhand() -> void:
	var w: World = _world
	w.set_first_person(false)
	w.hud.visible = false
	var boat := w.get_node(^"Boat") as Boat
	var cam: Camera3D = _closeup_camera()
	var moves: Array[Deckhand.Move] = [Deckhand.Move.IDLE, Deckhand.Move.REACH, Deckhand.Move.TOSS, Deckhand.Move.WIPE,
			Deckhand.Move.CHEER, Deckhand.Move.FLINCH, Deckhand.Move.PANIC, Deckhand.Move.DANCE]
	var names: PackedStringArray = ["idle", "reach", "toss", "wipe", "cheer", "flinch", "panic", "dance"]
	for i: int in moves.size():
		if moves[i] == Deckhand.Move.REACH:
			w.deckhand.reach_for(boat.global_transform * Vector3(-2.4, 0.0, -0.6))
		else:
			w.deckhand.play(moves[i])
		for shot: int in 2:
			var end: int = Time.get_ticks_msec() + (220 if moves[i] == Deckhand.Move.REACH else 420)
			while Time.get_ticks_msec() < end:
				var bt: Transform3D = boat.get_global_transform_interpolated()
				var at: Vector3 = bt * (boat.boat_def.stand_position + Vector3(0.0, 0.62, 0.0))
				cam.global_position = bt * (boat.boat_def.stand_position + Vector3(-1.3, 1.25, 2.2))
				cam.look_at(at)
				await get_tree().process_frame
			_save("hand_%02d_%s_%d.png" % [i, names[i], shot])
	cam.queue_free()
	_view(Vector3(150.0, 18.0, 5.0))
	w.deckhand.play(Deckhand.Move.IDLE)
	await _seconds(0.8)
	_save("hand_front.png")
	_view(Vector3(20.0, 30.0, 8.0))
	await _seconds(0.8)
	_save("hand_chase.png")
	w.hud.visible = true


## --perks: sets off the sea chart's tricks (combine with --skills=all and --buy=...).
func _run_perks() -> void:
	var w: World = _world
	var boat := w.get_node(^"Boat") as Boat
	_view(Vector3(w.first_person_def.yaw_default, -24.0, -1.0))
	await _seconds(0.3)
	var before: int = w.field.removed
	w.perks.open_whirlpool()
	_view(Vector3(40.0, 48.0, 13.0))
	for i: int in 4:
		await _seconds(0.5)
		_save("perk_whirl_%d.png" % i)
	await _seconds(1.6)
	print("[DevCapture] perks: whirlpool swallowed %d pieces" % (w.field.removed - before))
	# Nitro down a clean lane that ends in trash: gust, then ram scoop.
	w.field.clear_nearest(Vector2(0.0, -8.0), 1 << 30, 9.0)
	w.hud.refresh_progress()
	boat.read_input = false
	boat.throttle = 1.0
	_view(Vector3(w.first_person_def.yaw_default, -10.0, -1.0))
	await _seconds(1.0)
	var cruise: float = boat.forward_speed()
	await _tap(&"dash")
	await _seconds(0.5)
	_save("perk_nitro.png")
	print("[DevCapture] perks: cruising %.2f m/s, nitro %.2f m/s" % [cruise, boat.forward_speed()])
	before = w.field.removed
	var bumps: int = boat.bumps
	var end: int = Time.get_ticks_msec() + 9000
	while boat.bumps == bumps and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	await _seconds(0.25)
	_save("perk_ram.png")
	await _seconds(1.5)
	print("[DevCapture] perks: ram scoop + sticky hull took %d pieces in %d bumps" % [
			w.field.removed - before, boat.bumps - bumps])
	boat.throttle = 0.0
	if w.crane != null:
		before = w.field.removed
		_view(Vector3(40.0, 35.0, 12.0))
		await _seconds(6.0)
		_save("perk_autocrane.png")
		print("[DevCapture] perks: crane autopilot took %d pieces in 6 s" % (w.field.removed - before))
	boat.read_input = true


## --showcase: the NEW BOAT! show for the next boat, a few frames saved.
func _run_showcase() -> void:
	var next: UpgradeDef = null
	for u: UpgradeDef in _world.shop.upgrades:
		if u.grants_boat != null and u.grants_boat.tier == GameState.progress.boat_tier() + 1:
			next = u
	if next == null:
		return
	GameState.grant(next, 1)
	var marks: Array[float] = [0.12, 0.45, 0.9, 1.5, 2.05]
	var started: int = Time.get_ticks_msec()
	for i: int in marks.size():
		while float(Time.get_ticks_msec() - started) / 1000.0 < marks[i]:
			await get_tree().process_frame
		_save("show_%02d.png" % i)
	while _world.showcase.is_playing():
		await get_tree().process_frame
	await _frames(SETTLE_FRAMES)
	print("[DevCapture] showcase: boat is now %s, %d tool slots" % [
			(_world.get_node(^"Boat") as Boat).boat_def.display_name, GameState.progress.slots.size()])


## Switch to a view from --shots.
func _view(s: Vector3) -> void:
	var first: bool = s.z < 0.0
	_world.set_first_person(first)
	if first:
		_world.view.snap_to(s.x, s.y)
	else:
		(_world.get_node(^"CameraRig") as CameraRig).snap_to(s.x, s.y, s.z)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


## Wait real time (the game may run at 144+ frames per second).
func _seconds(s: float) -> void:
	var end: int = Time.get_ticks_msec() + int(s * 1000.0)
	await get_tree().process_frame
	while Time.get_ticks_msec() < end:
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


# =============================================================================
# Autoplay (first person): a scripted little play session, photographed at
# the key moments. It "presses" the real buttons, so it tests what you'd do.
# =============================================================================

func _run_autoplay() -> void:
	var w: World = _world
	var pc: PlayerControl = w.player_control
	var hd: HandsDef = w.hands_def
	_view(Vector3(w.first_person_def.yaw_default, w.first_person_def.pitch_default, -1.0))
	await _frames(SETTLE_FRAMES)
	# 1. Look at the nearest piece: it lifts and glows, the crosshair snaps on.
	var target: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0)
	if target.x < 0:
		push_warning("[DevCapture] autoplay: nothing within reach.")
		return
	await _look_at_piece(target)
	_save_auto("hover")
	print("[DevCapture] autoplay: hovered=%s aim=%s" % [pc.hovered(), pc.aim()])
	# 2. Click: the hand shoots out, grabs, and pulls it aboard.
	await _tap(&"grab")
	await _seconds(hd.reach_time * 0.7)
	_save_auto("reach")
	await _seconds(hd.reach_time * 0.5 + hd.close_time + hd.pull_time * 0.35)
	_save_auto("pull")
	await _seconds(hd.pull_time * 0.8 + 0.3)
	_save_auto("carry")
	print("[DevCapture] autoplay: carrying=%s hold=%d" % [w.hands.is_carrying(), GameState.hold.size()])
	# 3. Try to grab another one: your hands are full.
	var other: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0)
	if other.x >= 0:
		await _look_at_piece(other)
		await _tap(&"grab")
		await _frames(12)
		_save_auto("hands_full")
	# 4. Turn to the Recycler (first glance away: the green arrow shows the way).
	w.view.snap_to(w.first_person_def.yaw_default + 40.0, 0.0)
	await _frames(20)
	_save_auto("arrow")
	w.view.look_at_point(w.recycler.hopper_world_position())
	await _frames(20)
	_save_auto("aim_recycler")
	print("[DevCapture] autoplay: aim at recycler = %s" % pc.aim())
	# 5. Click: drop it in, crunch, coins.
	await _tap(&"grab")
	await _seconds(hd.drop_move_time * 0.7)
	_save_auto("drop")
	await _seconds(hd.drop_move_time * 0.3 + w.feel.drop_fall_time + 0.25)
	_save_auto("crunch")
	await _seconds(0.5)
	_save_auto("coins")
	# 6. Something big: both hands hug it aboard, then into the funnel it goes.
	var big: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.95, 0.0, 1)
	if big.x >= 0:
		await _wait_hands_free()
		await _look_at_piece(big)
		var big_name: String = w.field.types[w.field.slot_type(big.x, big.y)].display_name
		await _tap(&"grab")
		await _seconds(hd.reach_time + hd.close_time + hd.pull_time + 0.4)
		_save_auto("hug")
		print("[DevCapture] autoplay: hugging a %s, carrying=%s" % [big_name, w.hands.is_carrying()])
		w.view.look_at_point(w.recycler.hopper_world_position())
		await _frames(10)
		await _tap(&"grab")
		await _seconds(hd.drop_move_time * 0.8)
		_save_auto("hug_drop")
		await _seconds(1.0)
	else:
		print("[DevCapture] autoplay: no big piece within reach")
	# 7. Too far: click a piece outside the circle; the arm falls short.
	var far: Vector2i = _nearest_piece(9.0, w.shop.starting_tool.reach + 1.0)
	if far.x >= 0:
		await _look_at_piece(far)
		await _tap(&"grab")
		await _seconds(w.hands_def.fall_short_time * 0.4)
		_save_auto("too_far")
		await _seconds(1.0)
	# 8. A busy minute: grab, turn, drop, again and again.
	var cycles: int = 0
	for i: int in 14:
		var t: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.95, 0.0)
		if t.x < 0:
			break
		await _wait_hands_free()
		await _look_at_piece(t)
		await _tap(&"grab")
		await _seconds(0.25)
		w.view.look_at_point(w.recycler.hopper_world_position())
		await _frames(4)
		await _tap(&"grab")
		cycles += 1
	await _seconds(1.5)
	_view(Vector3(w.first_person_def.yaw_default, w.first_person_def.pitch_default, -1.0))
	await _frames(SETTLE_FRAMES)
	_save_auto("after_cleaning")
	_view(Vector3(0.0, 50.0, 12.0))
	await _frames(SETTLE_FRAMES)
	_save_auto("overview")
	print("[DevCapture] autoplay: %d cycles, %d removed, %.0f coins, %s cleaned" % [
			cycles, w.field.removed, GameState.coins,
			Economy.format_percent(w.field.removed, w.field.total_trash)])


## Wait (up to 2 s) until a hand is free to grab again.
func _wait_hands_free() -> void:
	var end: int = Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < end:
		if _world.hands.can_take():
			return
		await get_tree().process_frame


## Turn the first-person view toward a piece and give the aim a moment.
func _look_at_piece(t: Vector2i) -> void:
	var p: Vector2 = _world.field.slot_position(t.x, t.y)
	var d: Vector3 = WaveMath.displacement(p.x, p.y, WaveMath.shader_time)
	_world.view.look_at_point(Vector3(p.x + d.x, d.y, p.y + d.z))
	await _frames(6)


## Press and release a button, just like a player would.
func _tap(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(1)


# =============================================================================
# Autoplay (third person, --third-person): grabbed trash flies onto the deck.
# =============================================================================

func _run_autoplay_overview() -> void:
	var w: World = _world
	var pc: PlayerControl = w.player_control
	_view(Vector3(25.0, 38.0, 6.5))
	await _frames(SETTLE_FRAMES)
	var target: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0)
	w.trash_renderer.set_hover(target.x, target.y)
	await _frames(20)
	_save_auto("hover")
	w.trash_renderer.set_hover(-1, -1)
	pc.grab(target)
	await _frames(int(w.feel.grab_flight_time * 60.0 * 0.45))
	_save_auto("grab_midflight")
	await _frames(60)
	_save_auto("grab_landed")
	pc.grab(_nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0))
	await _frames(10)
	_save_auto("hold_full")
	pc.deposit()
	await _frames(int(w.feel.deposit_flight_time * 60.0 * 0.5))
	_save_auto("deposit_hop")
	await _frames(int(w.feel.deposit_flight_time * 60.0 * 0.5) + 22)
	_save_auto("coins_flying")
	await _frames(70)
	_save_auto("coins_landed")
	print("[DevCapture] autoplay: %d removed, %.0f coins" % [w.field.removed, GameState.coins])


## The piece closest to where you stand among those between `min_dist` and
## `max_dist` meters from the boat's edge, as (cell, slot).
## `size_filter`: -1 = any, 0 = small only, 1 = big only.
func _nearest_piece(max_dist: float, min_dist: float, size_filter: int = -1) -> Vector2i:
	var f: TrashField = _world.field
	var c: Vector3 = _world.view.feet_position()
	var seg: Vector4 = _world.player_control.reach_segment()
	var hull_r: float = _world.player_control.boat.boat_def.waterline_half_width
	var center: Vector2i = f.world_to_cell(c.x, c.z)
	var r: int = int(ceil(max_dist)) + 4
	var best := Vector2i(-1, -1)
	var best_d: float = INF
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var cell := Vector2i(center.x + dx, center.y + dz)
			if not f.in_bounds(cell):
				continue
			var ci: int = f.index_of(cell)
			for s: int in TrashField.SLOTS:
				if not f.is_slot_alive(ci, s):
					continue
				if size_filter >= 0:
					var small: bool = f.types[f.slot_type(ci, s)].is_small
					if small != (size_filter == 0):
						continue
				var p: Vector2 = f.slot_position(ci, s)
				var from_hull: float = HullShape.distance_to_segment(p, seg) - hull_r
				if from_hull > max_dist or from_hull < min_dist:
					continue
				var d: float = p.distance_to(Vector2(c.x, c.z))
				if d < best_d:
					best_d = d
					best = Vector2i(ci, s)
	return best


func _save(file_name: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(file_name)
	var err: Error = img.save_png(path)
	print("[DevCapture] saved %s (%s)" % [path, error_string(err)])


func _save_auto(label: String) -> void:
	_save("auto_%02d_%s.png" % [_auto_index, label])
	_auto_index += 1


# =============================================================================
# Sailing run (--sail): clears a lane, then sails it with the real boat code
# (only the "keys" are pressed by this script).
# =============================================================================

## Lane: this long (m) straight ahead (-Z) from the start, this wide (radius, m).
const LANE_LENGTH: float = 34.0
const LANE_RADIUS: float = 3.2
const LANE_STEP: float = 1.5


func _run_sail() -> void:
	var w: World = _world
	var boat: Boat = w.player_control.boat
	var f: TrashField = w.field
	boat.read_input = false
	# 1. Clean a lane ahead (the water fades from murky to blue, stars pop).
	var z: float = 0.0
	while z > -LANE_LENGTH:
		f.clear_nearest(Vector2(0.0, z), TrashField.SLOTS * 64, LANE_RADIUS)
		z -= LANE_STEP
	# ...with a pocket off to the right at the far end, for the turn.
	f.clear_nearest(Vector2(4.0, -LANE_LENGTH + 4.0), TrashField.SLOTS * 64, LANE_RADIUS)
	w.hud.refresh_progress()
	_view(Vector3(25.0, 52.0, 16.0))
	await _seconds(0.3)
	_save_sail("fresh_clean")
	await _seconds(1.6)
	_save_sail("shoreline")
	# 2. First person: full sail ahead.
	_view(Vector3(w.first_person_def.yaw_default, -8.0, -1.0))
	boat.throttle = 1.0
	await _seconds(3.0)
	_save_sail("fp_sailing")
	print("[DevCapture] sail: speed after 3 s = %.2f m/s, z = %.1f" % [boat.forward_speed(), boat.global_position.z])
	# 3. V: glide out to the camera behind the boat.
	w.set_first_person(false, true)
	await _seconds(0.25)
	_save_sail("glide")
	await _seconds(1.4)
	_save_sail("chase_wake")
	# 4. A little turn (the boat leans into it), then straight again.
	boat.steer = 0.6
	await _seconds(0.9)
	_save_sail("turn_bank")
	boat.steer = -0.6
	await _seconds(0.9)
	boat.steer = 0.0
	# 5. Keep going until the trash at the end of the lane stops the boat.
	var bumps0: int = boat.bumps
	var end: int = Time.get_ticks_msec() + 15000
	while boat.bumps == bumps0 and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	await _seconds(0.05)
	_save_sail("bump")
	await _seconds(0.35)
	_save_sail("wobble")
	print("[DevCapture] sail: bumped=%s at z = %.1f (lane ends at %.1f), speed now %.2f" % [
			boat.bumps > bumps0, boat.global_position.z, -LANE_LENGTH, boat.forward_speed()])
	boat.throttle = 0.0
	# 6. Pointed straight into the wind: the sail can't fill and flaps.
	var into: Vector2 = -w.wind.direction_at(WaveMath.sim_time)
	boat.place(0.0, -LANE_LENGTH * 0.5, atan2(-into.x, -into.y))
	_view(Vector3(70.0, 14.0, 7.0))
	await _seconds(1.2)
	_save_sail("sail_flapping")
	print("[DevCapture] sail: luff into the wind = %.2f, bumps total %d" % [boat.sail_luff, boat.bumps])
	boat.read_input = true


func _save_sail(label: String) -> void:
	_save("sail_%02d_%s.png" % [_auto_index, label])
	_auto_index += 1


## Bay radius (m) and tiller for --bench-sailing.
const BENCH_BAY_RADIUS: float = 18.0
const BENCH_STEER: float = 0.35


func _start_circling() -> void:
	var boat: Boat = _world.player_control.boat
	_world.field.clear_nearest(Vector2.ZERO, 1 << 30, BENCH_BAY_RADIUS)
	_world.hud.refresh_progress()
	boat.read_input = false
	boat.throttle = 1.0
	boat.steer = BENCH_STEER


# =============================================================================
# Phase 5: --late (the late game, photographed: boats 4-6, every Recycler,
# drones, booms, whirlpool, laser, Sonar Ping, light pillars, the big map)
# =============================================================================

func _run_late() -> void:
	var w: World = _world
	var boat := w.get_node(^"Boat") as Boat
	w.set_first_person(false)
	# Boats 4-6, from behind and from the side.
	var dist: Dictionary[StringName, float] = {&"cleanup_barge": 20.0, &"eco_galleon": 26.0, &"mothership": 34.0}
	for id: StringName in dist:
		await _grant_quietly(id)
		w.milestone_show.skip_all()
		_view(Vector3(35.0, 22.0, dist[id]))
		await _seconds(1.2)
		_save("late_boat_%s_0.png" % id)
		_view(Vector3(115.0, 14.0, dist[id] * 0.8))
		await _seconds(1.0)
		_save("late_boat_%s_1.png" % id)
		print("[DevCapture] late: %s, %d tool slots, %d drone pads" % [boat.boat_def.display_name,
				GameState.progress.slots.size(), boat.boat_def.drone_pads.size()])
	# Every Recycler, close up on the Mothership's bridge.
	w.hud.visible = false
	var cam: Camera3D = _closeup_camera()
	for id: StringName in [&"shredder", &"steam_recycler", &"plasma_recycler", &"black_hole_recycler"]:
		await _grant_quietly(id)
		var end: int = Time.get_ticks_msec() + 1500
		while Time.get_ticks_msec() < end:
			var bt: Transform3D = boat.get_global_transform_interpolated()
			var at: Vector3 = w.recycler.global_position + Vector3.UP * 0.55
			cam.global_position = at + bt.basis * Vector3(1.7, 0.75, -1.9)
			cam.look_at(at)
			await get_tree().process_frame
		_save("late_recycler_%s.png" % id)
	cam.queue_free()
	w.hud.visible = true
	# The Black Hole gets a haul to swallow (spaghetti!).
	var hole_before: int = GameState.pieces_recycled
	var bp: Vector3 = boat.global_position
	var near := PackedInt32Array()
	var types := PackedInt32Array()
	var keys := PackedInt32Array()
	w.field.cells_in_circle(Vector2(bp.x, bp.z), 30.0, near)
	for i: int in near:
		if types.size() >= 40:
			break
		w.field.take_from_cell(i, Vector2(bp.x, bp.z), INF, 40 - types.size(), types, keys)
	w.big_tools.haul(types, bp, &"drones", 0.0)
	for k: int in mini(types.size(), 16):
		w.big_tools.show_flight(keys[k], types[k], 0.05 * float(k), 0.9, 2.0, 0.0)
	_view(Vector3(160.0, 26.0, 9.0))
	await _seconds(0.55)
	_save("late_spaghetti.png")
	await _seconds(1.5)
	print("[DevCapture] late: the Black Hole recycled %d pieces" % (GameState.pieces_recycled - hole_before))
	# Drones.
	await _grant_quietly(&"cleaner_drones")
	await _grant_quietly(&"drone_count", 3)
	var removed: int = w.field.removed
	_view(Vector3(30.0, 32.0, 40.0))
	await _seconds(2.5)
	_save("late_drones_0.png")
	await _seconds(2.5)
	_save("late_drones_1.png")
	print("[DevCapture] late: %d drones (%d busy) took %d pieces in 5 s" % [w.drones.count(), w.drones.busy_count(),
			w.field.removed - removed])
	# The whirlpool and the laser, through the hotbar (the player's buttons).
	await _grant_quietly(&"whirlpool_generator")
	await _grant_quietly(&"orbital_laser")
	for kind: StringName in [&"whirlpool", &"laser"]:
		var t: ToolDef = GameState.progress.tool_of_kind(kind)
		GameState.equip_tool(t, 0)
		var used := CleanupTool.create(t, GameState.progress)
		var target: Vector2i = _nearest_piece(minf(used.reach() * 0.7, 45.0), 12.0)
		if target.x < 0:
			print("[DevCapture] late: %s: nothing in reach" % kind)
			continue
		var spot: Vector2 = w.field.slot_position(target.x, target.y)
		removed = w.field.removed
		w.set_first_person(true)
		await _seconds(0.6)
		await _look_at_piece(target)
		await _tap(&"grab")
		w.hud.visible = false
		cam = _closeup_camera()
		var hit := Vector3(spot.x, 0.0, spot.y)
		var from: Vector3 = boat.global_position
		cam.global_position = hit + (from - hit).normalized() * 22.0 + Vector3.UP * (16.0 if kind == &"whirlpool" else 24.0)
		cam.look_at(hit + Vector3.UP * (0.0 if kind == &"whirlpool" else 6.0))
		var marks: Array[float] = []
		marks.assign([0.25, 0.6, 1.0, 1.6, 2.4, 3.4] if kind == &"whirlpool" else [0.2, 0.45, 0.7, 1.0, 1.4])
		var started: int = Time.get_ticks_msec()
		for i: int in marks.size():
			while float(Time.get_ticks_msec() - started) / 1000.0 < marks[i]:
				await get_tree().process_frame
			_save("late_%s_%d.png" % [kind, i])
		await _seconds(1.0)
		cam.queue_free()
		w.hud.visible = true
		print("[DevCapture] late: %s took %d pieces" % [kind, w.field.removed - removed])
	# Sweeper Booms, sailing into the trash.
	await _grant_quietly(&"sweeper_booms")
	w.set_first_person(false)
	boat.read_input = false
	boat.throttle = 1.0
	removed = w.field.removed
	_view(Vector3(25.0, 28.0, 30.0))
	await _seconds(3.0)
	_save("late_booms_0.png")
	_view(Vector3(-150.0, 30.0, 26.0))
	await _seconds(2.5)
	_save("late_booms_1.png")
	boat.throttle = 0.0
	boat.read_input = true
	print("[DevCapture] late: booms took %d pieces in 5.5 s at %.1f m/s" % [w.field.removed - removed, boat.forward_speed()])
	# The end game: Sonar Ping at 98.5%, then the light pillars.
	await _clean_to(98.5)
	_view(Vector3(0.0, 55.0, 90.0))
	await _seconds(0.5)
	var pinged: bool = w.sonar.ping()
	await _seconds(0.5)
	_save("late_sonar_0.png")
	await _seconds(1.5)
	_save("late_sonar_1.png")
	var marks2 := PackedVector3Array()
	w.sonar.beacons(marks2)
	print("[DevCapture] late: Sonar ping %s, %d beacons" % ["sent" if pinged else "REFUSED", marks2.size()])
	w.minimap.toggle()
	await _seconds(0.6)
	_save("late_map_big.png")
	w.minimap.toggle()
	var f: TrashField = w.field
	var here: Vector3 = boat.global_position
	f.clear_nearest(Vector2(here.x, here.z), f.remaining - 900, 1000.0)
	w.hud.refresh_progress()
	await _frames(3)
	w.milestone_show.skip_all()
	_view(Vector3(0.0, 40.0, 120.0))
	await _seconds(2.0)
	_save("late_pillars.png")
	print("[DevCapture] late: %d pieces left, %d light pillars (one per spot)" % [f.remaining, w.sonar.pillar_count()])
	# A real pillar, seen from far away and from close by (they never shrink to a hairline).
	var last: Vector2i = _nearest_piece(1000.0, 0.0)
	if last.x >= 0:
		var spot2: Vector2 = f.slot_position(last.x, last.y)
		var at := Vector3(spot2.x, 12.0, spot2.y)
		var away: Vector3 = (Vector3(here.x, 0.0, here.z) - Vector3(spot2.x, 0.0, spot2.y)).normalized()
		w.hud.visible = false
		cam = _closeup_camera()
		for d: float in [180.0, 60.0]:
			cam.global_position = at + away * d + Vector3.UP * d * 0.35
			cam.look_at(at)
			await _seconds(0.4)
			_save("late_pillars_%dm.png" % int(d))
		cam.queue_free()
		w.hud.visible = true


## Grants an upgrade for free; a new boat swaps straight in (no show).
func _grant_quietly(id: StringName, levels: int = 1) -> void:
	var u: UpgradeDef = _world.shop.find(id)
	if u == null:
		push_warning("[DevCapture] no upgrade '%s'" % id)
		return
	GameState.grant(u, levels)
	if u.grants_boat != null:
		await _frames(2)
		_world.showcase.skip()
	await _frames(SETTLE_FRAMES)
