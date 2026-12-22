class_name DevShip
extends Node
## Developer checks for Phase 9 (saving, title, ending, credits, speed test).
## DevCapture adds it when one of these flags is given:
##   --save-test     plays a bit, saves to a separate test file, rebuilds the
##                   world from it and compares; then damages the file on
##                   purpose and checks that a backup is loaded instead
##   --title         the title screen, with and without a saved game
##   --ending        the 100% ending: dance, golden hour, fireworks, stats
##   --credits       the credits from top to bottom
##   --settings      every settings page, a key change, a pretend controller
##                   (look, trigger, menu pointer) and the speed test
## Never touches the player's real save: it uses its own file name.

const TEST_PATH: String = "user://dev_save_test.dat"
const STAGE: StringName = &"dev_ship_stage"
const BEFORE: StringName = &"dev_ship_before"

var world: World
var out_dir: String = ""
var _ok: int = 0
var _bad: int = 0


## Which part of a test that rebuilds the world we're in (0 = just started).
static func stage() -> int:
	return SaveSystem.get_meta(STAGE, 0)


func _next_stage(n: int) -> void:
	SaveSystem.set_meta(STAGE, n)


func _check(ok: bool, what: String) -> void:
	if ok:
		_ok += 1
	else:
		_bad += 1
	print("[Save test] %s %s" % ["ok   " if ok else "WRONG", what])


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


## The numbers that must survive a save.
func _fingerprint() -> Dictionary:
	var f: TrashField = world.field
	var g: Dictionary = GameState.save_state()
	var b: Boat = world.boat_node()
	var levels: Dictionary = g["levels"]
	levels.sort()
	return {
		"alive": hash(f.alive), "types": hash(f.type_override), "left": f.remaining, "gone": f.removed,
		"count": hash(f.count), "chunks": hash(f.chunk_counts), "cells": f.trash_cells,
		"coins": g["coins"], "eco": g["eco"], "levels": str(levels), "slots": str(g["slots"]),
		"skills": str(g["skills"]), "milestones": g["milestones"], "ducks": g["ducks"],
		"boat": String(b.boat_def.boat_id), "at": Vector2(b.global_position.x, b.global_position.z).snappedf(0.01),
		"recycler": String(world.recycler.def.id), "hold": world.hold_pile.count(),
		"hold_capacity": GameState.hold_capacity, "helped": world.stream.stats.helped,
		"cranes": world.cranes.size(), "tips": str(g["tips"]),
	}


func _compare(before: Dictionary, after: Dictionary, what: String) -> void:
	for key: String in before:
		_check(before[key] == after[key], "%s: %s (%s)" % [what, key, str(after[key]).left(60)])


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(file))
	print("[Ship] saved ", file)


## --title
func title_shots() -> void:
	var main: Node = get_tree().current_scene
	world.day_cycle.hold_at = -1.0
	main.call(&"show_title")
	await _seconds(2.0)
	await _save("title_new.png")
	await _seconds(0.3)
	(main.get(&"_title") as Node).queue_free()
	SaveSystem._loaded_ok = true
	main.call(&"show_title")
	await _seconds(2.0)
	await _save("title_continue.png")
	await _seconds(0.3)
	StoryDialog.ask(main, "While you were away...",
			"You were gone for 2 h 5 min. The Night Shift kept the Recycler running and earned you\n\n48,210 coins!",
			"Collect!", "", &"moon")
	EventBus.toast_requested.emit("Your save was damaged, so we loaded a backup. Phew!", &"warning")
	await _seconds(0.8)
	await _save("title_away.png")
	await _seconds(0.3)


## --settings
func settings_shots() -> void:
	var menu: SettingsMenu = get_tree().current_scene.get_node(^"SettingsMenu")
	menu.open()
	for t: int in 6:
		menu._tabs.current_tab = t
		await _seconds(0.35)
		await _save("settings_%d.png" % t)
	menu._tabs.current_tab = 4
	(menu._tabs.get_child(4) as ScrollContainer).scroll_vertical = 380
	# Give the shop the R key: Sonar should get Tab in return.
	menu._waiting = &"open_shop"
	_key(KEY_R)
	await _seconds(0.4)
	_expect("R opens the shop now", InputDefaults.hint(&"open_shop") == "R")
	_expect("Sonar got Tab in return", InputDefaults.hint(&"sonar_ping") == "Tab")
	await _save("settings_keys.png")
	menu.close()
	await _seconds(0.2)
	_key(KEY_R)
	await _seconds(0.4)
	_expect("pressing R opened the shop", GameState.state == GameState.State.SHOP)
	await _save("settings_shop.png")
	_key(KEY_R)
	await _seconds(0.2)
	_expect("pressing R closed it", GameState.is_playing())
	Settings.rebind(&"grab", "")
	_expect("keys back to normal", InputDefaults.hint(&"open_shop") == "Tab")
	# A pretend controller.
	var yaw: float = world.view.yaw
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _seconds(0.5)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_expect("right stick looks (turned %.0f degrees)" % rad_to_deg(angle_difference(world.view.yaw, yaw)),
			absf(angle_difference(world.view.yaw, yaw)) > 0.5)
	_expect("hints name the controller", InputDefaults.hint(&"open_shop") == "Y")
	var got: int = GameState.pieces_collected + GameState.hold.size()
	await _save("settings_pad.png")
	await _seconds(0.5) # saving a picture stalls the game for a moment
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _seconds(0.1)
	_expect("trigger = grab held", Input.is_action_pressed(&"grab"))
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _seconds(0.1)
	_expect("trigger let go", not Input.is_action_pressed(&"grab"))
	_expect("(pieces before %d, after %d)" % [got, GameState.pieces_collected + GameState.hold.size()], true)
	_pad(JOY_BUTTON_Y)
	await _seconds(0.3)
	_expect("Y opens the shop", GameState.state == GameState.State.SHOP)
	_pad(JOY_BUTTON_B)
	await _seconds(0.3)
	_expect("B closes it", GameState.is_playing())
	_expect("B didn't switch the camera", world.is_first_person())
	_pad(JOY_BUTTON_START)
	await _seconds(0.3)
	_expect("Start opens the menu", menu.is_open())
	_pad(JOY_BUTTON_B)
	await _seconds(0.3)
	_expect("B closes the menu", not menu.is_open())
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_key(KEY_CTRL)
	await _seconds(0.1)
	_expect("keyboard hints again", InputDefaults.hint(&"open_shop") == "Tab")
	# The speed test (results are only used for this run).
	var test := get_tree().get_first_node_in_group(&"speed_test") as SpeedTest
	var t0: int = Time.get_ticks_msec()
	test.run(true)
	await _seconds(0.9)
	await _save("settings_speedtest.png")
	while test.is_running():
		await _seconds(0.05)
	print("[Ship] speed test took %.1f s, picked %s" % [float(Time.get_ticks_msec() - t0) * 0.001, Settings.preset_id])
	_expect("playing again after the speed test", GameState.is_playing())
	EventBus.toast_requested.emit("Running a bit slow? Try the Medium preset in Settings > Graphics.", &"info")
	await _seconds(0.6)
	await _save("settings_toast.png")


func _expect(what: String, good: bool) -> void:
	print("[Ship] %s  %s" % ["ok  " if good else "WRONG", what])


func _key(key: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)


func _pad(which: JoyButton) -> void:
	for down: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = which
		ev.pressed = down
		Input.parse_input_event(ev)


func _axis(which: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = which
	ev.axis_value = value
	Input.parse_input_event(ev)


## --ending
func ending_shots() -> void:
	world.day_cycle.hold_at = -1.0
	var stats: StreamStats = world.stream.stats
	for k: int in 5:
		stats.credit({"kind": "help", "user": ["SeaStar_99", "bottleboi", "captain_kelp", "Mia", "tide.rider"][k],
				"source": ["twitch", "tiktok", "youtube", "kick", "facebook"][k]}, 9000 - k * 1700)
		stats.credit({"kind": "sabotage", "user": ["TrashGoblin", "xX_litter_Xx", "kevin", "dumpster_dan", "Raccoon"][k],
				"source": ["tiktok", "twitch", "kick", "youtube", "tiktok"][k]}, 6000 - k * 1100)
	GameState.golden_ducks = 41
	GameState.play_time_seconds = 13263.0
	GameState.won = true
	world.field.clear_nearest(Vector2.ZERO, 1 << 30, 60.0)
	for r: StringName in [&"fish", &"gulls", &"turtles", &"dolphins", &"orcas", &"whale", &"rainbow"]:
		world.wildlife.preview(r)
	await _seconds(0.3)
	world.milestone_show.skip_all()
	world.preview_milestone(GameState.milestones.count() - 1)
	for t: int in 6:
		await _seconds(2.6)
		await _save("ending_%d.png" % t)
	while world.wildlife.is_dancing():
		await _seconds(0.1)
	await _seconds(1.2)
	await _save("ending_stats_a.png")
	await _seconds(4.5)
	await _save("ending_stats_b.png")
	# The buttons: credits over the stats and back, then New Ocean+ (say no).
	world.win.screen.credits_wanted.emit()
	await _seconds(1.2)
	var credits := get_tree().get_first_node_in_group(&"credits") as CreditsScreen
	_expect("the credits open from the stats screen", credits.is_open())
	_key(KEY_ESCAPE)
	await _seconds(1.0)
	_expect("Esc goes back to the stats", not credits.is_open() and world.win.screen.is_open())
	world.win.screen.new_ocean_wanted.emit()
	await _seconds(0.8)
	await _save("ending_new_ocean.png")
	await _seconds(0.3)
	_key(KEY_ESCAPE)
	await _seconds(0.4)
	_expect("Esc = not yet", get_tree().get_first_node_in_group(&"story_dialog") == null and world.win.screen.is_open())
	print("[Ship] rockets launched: %d, state %s" % [world.win.fireworks.launched, GameState.State.keys()[GameState.state]])
	world.win.keep_sailing()
	await _seconds(1.0)
	await _save("ending_after.png")
	print("[Ship] after: state %s, first person %s, hud %s" % [GameState.State.keys()[GameState.state],
			world.is_first_person(), world.hud.visible])
	# Closed the game right at 100%, before the ending? It plays on the next start.
	GameState.won = false
	GameState.percent_cleaned = 100.0
	world.start_playing()
	await _seconds(3.5)
	_expect("a missed ending plays after loading", GameState.state == GameState.State.WIN_SEQUENCE)
	_key(KEY_ESCAPE)
	await _seconds(1.5)
	_expect("Esc skips the dance to the stats", world.win.screen.is_open())
	_expect("...and the ocean counts as cleaned", GameState.won and GameState.oceans_cleaned == 1)
	await _save("ending_skipped.png")


## --credits
func credits_shots() -> void:
	world.stream.stats.credit({"kind": "help", "user": "SeaStar_99", "source": "twitch"}, 9120)
	world.stream.stats.credit({"kind": "sabotage", "user": "TrashGoblin", "source": "tiktok"}, 5400)
	GameState.pieces_collected = 1000000
	GameState.golden_ducks = 41
	var c := get_tree().get_first_node_in_group(&"credits") as CreditsScreen
	c.open(world.stream.stats, world.music)
	await _seconds(1.0)
	var page: float = c._page.size.y
	print("[Ship] credits: %d jobs, page %d px, about %d s" % [c.def.job_count(), int(page),
			int((page + CreditsScreen.PAGE.y * 0.35) / c.ending.crawl_speed)])
	var shares: Array[float] = [0.08, 0.16, 0.24, 0.42, 0.6, 0.78, 0.86, 0.95]
	for i: int in shares.size():
		c.jump_to(shares[i])
		await _seconds(0.25)
		await _save("credits_%d.png" % i)
	c.jump_to(1.0)
	await _seconds(2.0)
	await _save("credits_end.png")


## Runs one stage; the world is rebuilt between stages. True when all done.
func save_test() -> bool:
	match stage():
		0:
			SaveSystem.path = TEST_PATH
			SaveSystem.enabled = true
			SaveSystem._put_aside()
			world.stream.stats.credit({"kind": &"help", "user": "Test Viewer", "amount": 5, "source": "sim"}, 1234)
			for ty: int in 3:
				world.hold_pile.add_piece(ty, 1.0, 0.3, 1.0, 1.4)
				GameState.hold.append(ty)
			# Shove some trash about, so moved pieces are in the save too.
			var f: TrashField = world.field
			for k: int in 200:
				f.add_piece(80 * f.size + 60 + k % 20, 3)
			world.field.clear_nearest(Vector2(3.0, -2.0), 4000, 14.0)
			world.boat_node().place(3.0, -2.0, 0.7)
			await _seconds(0.3)
			GameState.set_state(GameState.State.PAUSED) # nothing may change now
			get_tree().paused = true
			await _seconds(0.1)
			SaveSystem.save_now()
			while SaveSystem.last_saved_msec == 0:
				await _seconds(0.05)
			print("[Save test] save: %.2f ms on the main thread, %.0f ms on another, %.0f KB" % [
					SaveSystem.stat_main_ms, SaveSystem.stat_work_ms, SaveSystem.stat_kb])
			SaveSystem.set_meta(BEFORE, _fingerprint())
			# A second save makes the first one a backup.
			SaveSystem._last_backup_msec = -1
			SaveSystem.save_now(true)
			_check(FileAccess.file_exists(SaveCodec.backup_path(TEST_PATH, 1)), "a backup was made")
			_next_stage(1)
			SaveSystem._rebuild_world(true)
			return false
		1:
			get_tree().paused = true
			_compare(SaveSystem.get_meta(BEFORE), _fingerprint(), "reloaded")
			_check(SaveSystem.has_loaded_game(), "the title would offer Continue")
			# Scribble over the middle of the file.
			var bytes: PackedByteArray = FileAccess.get_file_as_bytes(TEST_PATH)
			@warning_ignore("integer_division")
			var middle: int = bytes.size() / 2
			bytes[middle] = bytes[middle] ^ 0xFF
			var out := FileAccess.open(TEST_PATH, FileAccess.WRITE)
			out.store_buffer(bytes)
			out.close()
			_next_stage(2)
			SaveSystem._rebuild_world(true)
			_say()
			return false
		2:
			get_tree().paused = true
			_compare(SaveSystem.get_meta(BEFORE), _fingerprint(), "from the backup")
			_check(SaveSystem.notice.contains("backup"), "the player is told: \"%s\"" % SaveSystem.notice)
			_next_stage(3)
			SaveSystem.start_new_ocean()
			_say()
			return false
		3:
			_check(GameState.ocean_number == 2, "New Ocean+: this is ocean %d" % GameState.ocean_number)
			_check(is_equal_approx(GameState.coin_bonus, 2.0), "coins are worth x%.0f" % GameState.coin_bonus)
			_check(world.field.size > 384, "it's bigger: %d cells across, %s pieces" % [
					world.field.size, Economy.group_digits(world.field.total_trash)])
			_check(GameState.coins == 0.0 and GameState.progress.boat.tier == 1, "a fresh start")
	SaveSystem._put_aside()
	for p: String in [SaveSystem.old_game_path(), SaveSystem.broken_path()]:
		if SaveSystem.path == TEST_PATH and FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_say()
	return true


func _say() -> void:
	print("[Save test] this part: %d ok, %d wrong" % [_ok, _bad])
