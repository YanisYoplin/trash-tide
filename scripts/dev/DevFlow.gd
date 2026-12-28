class_name DevFlow
extends Node
## A robot player for the parts around the game (Phase 9, developer only). It
## starts the real game like a player would and presses the real buttons:
## first start -> speed test -> title -> Set Sail -> play -> title -> Continue
## -> optional debug kit -> New Game -> reset -> quit. Works in the exported game too.
##
##   APPDATA=<a scratch folder named ...flow_test...> game -- --flow-test=<folder for pictures>
##
## It refuses to run on a normal player's folder, so it can't touch a real save.

const FLAG: String = "--flow-test="

var out_dir: String = ""
var _wrong: int = 0


## Main calls this at every start; it does nothing without the flag.
static func start_if_asked(tree: SceneTree) -> void:
	if tree.root.has_node(^"DevFlow"):
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(FLAG):
			if not OS.get_user_data_dir().contains("flow_test"):
				push_warning("The flow test only runs with a scratch APPDATA folder.")
				return
			var flow := DevFlow.new()
			flow.name = "DevFlow"
			flow.out_dir = arg.trim_prefix(FLAG)
			flow.process_mode = Node.PROCESS_MODE_ALWAYS
			tree.root.add_child.call_deferred(flow)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var first: bool = not FileAccess.file_exists("user://settings.cfg")
	var t0: int = Time.get_ticks_msec()
	if first:
		_say("first start: a settings file isn't there yet", true)
		await _until(func() -> bool: return _button("Great!") != null, 40.0)
		_say("speed test picked %s after %.1f s" % [Settings.preset_id, float(Time.get_ticks_msec() - t0) * 0.001],
				_button("Great!") != null)
		await _picture("flow_speedtest.png")
		_press("Great!")
	await _until(func() -> bool: return _on_title() and _button("Quit") != null, 40.0)
	await _wait(1.6)
	_say("the title screen is up", _on_title())
	# Opening the game and looking at the title must not start a voyage.
	_say("nothing sails or saves behind the title", SaveSystem.defer_until_play and not SaveSystem._playing
			and _world()._at_port and (not first or not SaveSystem.has_save()))
	await _picture("flow_title.png")
	if not first:
		_say("Continue is offered (second start)", _button("Continue") != null)
		_press("Quit")
		return
	_say("no Continue button without a save", _button("Continue") == null)
	_press("Set Sail!")
	await _wait(1.0)
	_say("playing in first person", GameState.is_playing() and _world().is_first_person())
	GameState.add_coins(12345.0)
	_world().field.clear_nearest(Vector2.ZERO, 3000, 40.0)
	var left: int = _world().field.remaining
	await _wait(0.5)
	# Another window comes to the front: the game pauses itself.
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.4)
	_say("switching windows pauses the game", GameState.state == GameState.State.PAUSED)
	await _picture("flow_paused.png")
	_press("Title screen")
	await _until(func() -> bool: return _on_title() and _button("Continue") != null, 20.0)
	await _wait(1.4)
	_say("back at the title, with Continue", _button("Continue") != null)
	await _picture("flow_continue.png")
	_press("Continue")
	await _wait(1.0)
	_say("playing again", GameState.is_playing())
	_say("the sea is as you left it (%d pieces)" % _world().field.remaining, _world().field.remaining == left)
	_say("coins came back (%d)" % int(GameState.coins), GameState.coins >= 12345.0)
	if CheatPanel.allowed():
		await _try_rig(left)
	# New Game asks first, then starts over and keeps the old one aside.
	get_tree().call_group(&"game_root", &"quit_to_title")
	await _until(func() -> bool: return _on_title() and _button("New Game") != null, 20.0)
	await _wait(1.2)
	_press("New Game")
	await _wait(0.6)
	await _picture("flow_newgame.png")
	_press("Start over")
	await _until(func() -> bool: return GameState.is_playing() and not (SaveSystem.get_node(^"Curtain") as Curtain).is_up(), 20.0)
	_say("a new game starts at a full sea", _world().field.removed == 0 and GameState.coins < 1.0)
	_say("the old game was put aside", FileAccess.file_exists(SaveSystem.old_game_path()))
	await _try_reset()
	print("[Flow] %s" % ("everything worked" if _wrong == 0 else "%d things went WRONG" % _wrong))
	get_tree().call_group(&"game_root", &"quit_game")


## Check the actual cheat button, cancel path and saved voyage, not just
## the command-line shortcut that starts directly in the funded shop.
func _try_rig(left: int) -> void:
	var event := InputEventAction.new()
	event.action = &"toggle_cheats"
	event.pressed = true
	get_viewport().push_input(event)
	await _wait(0.3)
	await _picture("flow_cheats.png")
	_press("Ocean 10 kit")
	_press("Cancel")
	# Let the old dialog and its buttons leave the tree before trying again.
	await _until(func() -> bool: return StoryDialog.active == null, 2.0)
	_say("cancel stays on the dinghy", StoryDialog.active == null and not get_tree().paused
			and GameState.ocean_number == 1 and SaveSystem.enabled())
	GameState.add_coins(100.0)
	var coins: float = GameState.coins
	_press("Ocean 10 kit")
	_press("Try Ocean 10")
	await _until(func() -> bool: return SaveSystem.rig_preview and _world() != null and _world().shop_screen.is_open(), 20.0)
	await _wait(1.0)
	_say("temporary Ocean 10 kit", GameState.ocean_number == 10 and GameState.progress.boat.tier == 10
			and GameState.coins >= 15000000000.0 and GameState.progress.active_tool().kind == &"cutter"
			and not _world().is_first_person() and not SaveSystem.enabled() and not SaveSystem.save_now())
	await _picture("flow_rig.png")
	_world().shop_screen.close()
	get_viewport().push_input(event)
	await _wait(0.3)
	_press("Back to title")
	await _until(func() -> bool: return _on_title() and _button("Continue") != null, 20.0)
	await _wait(1.0)
	_press("Continue")
	await _wait(0.5)
	_say("Continue restores the pre-cheat checkpoint", SaveSystem.enabled() and GameState.is_playing()
			and GameState.ocean_number == 1 and GameState.progress.boat.tier == 1
			and _world().field.remaining == left and is_equal_approx(GameState.coins, coins))


## Exercise both confirmations in Settings > Voyage. Only the robot's own
## scratch folder can reach this point. Leave a new save for the second run.
func _try_reset() -> void:
	GameState.add_coins(500.0)
	_say("checkpoint before reset", SaveSystem.save_now())
	var menu := get_tree().current_scene.get_node(^"SettingsMenu") as SettingsMenu
	menu.open()
	menu._tabs.current_tab = menu._tabs.get_node(^"Voyage").get_index()
	await _wait(0.4)
	await _picture("flow_reset.png")
	var reset: Button = _button("Reset all progress…")
	_say("Voyage reset is available", reset != null and not reset.disabled)
	if reset == null or reset.disabled:
		return
	_press("Reset all progress…")
	_press("Erase it")
	await _until(func() -> bool: return _button("Erase and restart") != null, 2.0)
	_press("Erase and restart")
	await _until(func() -> bool: return _on_title() and _button("Set Sail!") != null, 20.0)
	_say("reset clears the save and its backups", not SaveSystem.has_save() and _button("Continue") == null)
	_press("Set Sail!")
	await _wait(0.5)
	_say("reset starts Ocean 1 with empty pockets", GameState.is_playing() and GameState.ocean_number == 1
			and GameState.progress.boat.tier == 1 and GameState.coins == 0.0 and _world().field.removed == 0)


func _world() -> World:
	return get_tree().get_first_node_in_group(&"world") as World


func _on_title() -> bool:
	# The buttons exist while the tide still covers them. Like a player,
	# wait until the title accepts input before trying to press one.
	var title := get_tree().get_first_node_in_group(&"title_screen") as TitleScreen
	return title != null and title.can_choose()


func _say(what: String, good: bool) -> void:
	if not good:
		_wrong += 1
	print("[Flow] %s  %s" % ["ok   " if good else "WRONG", what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _until(done: Callable, at_most: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while not bool(done.call()) and Time.get_ticks_msec() - t0 < int(at_most * 1000.0):
		await _wait(0.05)


## The button on screen with this text (null = there isn't one).
func _button(text: String) -> Button:
	for n: Node in get_tree().root.find_children("*", "Button", true, false):
		var b := n as Button
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func _press(text: String) -> void:
	var b: Button = _button(text)
	if b == null:
		_say("there is a \"%s\" button to press" % text, false)
		return
	b.pressed.emit()


func _picture(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(file))
