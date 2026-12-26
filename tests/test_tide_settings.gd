extends SceneTree
## godot --headless --path . --script res://tests/test_tide_settings.gd
## Open just the menu, without a world, live chat adapters or a player save.

var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0, true, false, true).timeout.connect(quit.bind(1))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on():
		printerr("Use --headless without saved settings or chat connections.")
		quit(1)
		return
	var path: String = "user://test_tide_settings_%d.cfg" % OS.get_process_id()
	var prices: Dictionary = {"twitch": {"hungry_whale": 800}}
	var old := ConfigFile.new()
	old.set_value("stream", "event_prices", prices)
	old.set_value("stream", "like_trash", false)
	old.set_value("stream", "follow_trash", false)
	_check(old.save(path) == OK and settings.load_from(path), "read a pre-Team Tides settings file")
	_check(_defaults(settings), "older settings keep the original timing and power with Team Tides off")
	await _test_menu(settings)
	_check(not settings.free_chat_commands and not settings.like_trash and not settings.follow_trash
			and not settings.any_chat_on(), "setting up Team Tides doesn't enable commands, balloons or live chats")
	_check(settings.save_to(path) == OK, "save to a separate test file")
	var settings_script := settings.get_script() as GDScript
	var restored: Node = settings_script.new()
	_check(restored.load_from(path, false) and _defaults(restored), "captures ignore all four stream options")
	_check(restored.load_from(path) and restored.team_tides and restored.event_gap == 1.0
			and is_equal_approx(restored.event_power, 1.05) and is_equal_approx(restored.dump_power, 0.95),
			"the toggle and both independent power adjustments survive a restart along with the gap")
	_check(restored.event_prices == prices, "changing the pace or power never edits a viewer's price")
	_test_bounds(restored, path)
	restored.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Tide settings: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _defaults(settings: Node) -> bool:
	return not settings.team_tides and settings.event_gap == 0.0 \
			and settings.event_power == 1.0 and settings.dump_power == 1.0


func _test_menu(settings: Node) -> void:
	var menu: CanvasLayer = load("res://scripts/ui/SettingsMenu.gd").new()
	root.add_child(menu)
	menu.open()
	var tabs: TabContainer = menu.get(&"_tabs")
	tabs.current_tab = tabs.get_tab_idx_from_control(tabs.get_node(^"Stream") as Control)
	await process_frame
	var nav: RefCounted = load("res://scripts/ui/PadMenuNav.gd").new()
	nav.enter(menu)
	var toggle := root.gui_get_focus_owner() as CheckBox
	_check(toggle != null and not toggle.button_pressed, "Team Tides is reachable before connecting a chat")
	nav.navigate(menu, JOY_BUTTON_A)
	await process_frame
	_check(settings.team_tides and is_instance_valid(toggle) and toggle.has_focus(true) and toggle.text == "On",
			"select toggles Team Tides without losing the controller highlight")
	for key: StringName in [&"event_gap", &"event_power", &"dump_power"]:
		nav.navigate(menu, JOY_BUTTON_DPAD_DOWN)
		var slider := root.gui_get_focus_owner() as HSlider
		var gap: bool = key == &"event_gap"
		_check(slider != null and slider.min_value == (0.0 if gap else 50.0)
				and slider.max_value == (15.0 if gap else 150.0), "%s has the full range" % key)
		nav.navigate(menu, JOY_BUTTON_DPAD_LEFT if key == &"dump_power" else JOY_BUTTON_DPAD_RIGHT)
	menu.close()
	menu.queue_free()
	await process_frame


func _test_bounds(settings: Node, path: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stream", "team_tides", "yes")
	settings.team_tides = false
	for high: bool in [true, false]:
		var number: int = 99 if high else -99
		cfg.set_value("stream", "event_gap", number)
		cfg.set_value("stream", "event_power", number)
		cfg.set_value("stream", "dump_power", -number)
		_check(cfg.save(path) == OK and settings.load_from(path) and not settings.team_tides
				and settings.event_gap == (15.0 if high else 0.0) and settings.event_power == (1.5 if high else 0.5)
				and settings.dump_power == (0.5 if high else 1.5), "bad toggle ignored, hand-edited numbers clamped")
	settings.event_gap = INF
	settings.event_power = NAN
	settings.dump_power = -INF
	settings.call(&"_sanitize")
	_check(_defaults(settings), "invalid numbers fall back to normal timing and power")
