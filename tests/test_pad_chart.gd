extends SceneTree
## godot --headless --path . --script res://tests/test_pad_chart.gd
## Test the chart's press-only interface. test_pad_menus covers the router.

var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0, true, false, true).timeout.connect(quit.bind(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	if DisplayServer.get_name() != "headless" or root.get_node(^"Settings").get(&"persist"):
		quit(1)
		return
	var state: Node = root.get_node(^"GameState")
	var data := load("res://data/skill_tree.tres") as SkillTreeDef
	state.reset_progress(load("res://data/balance.tres"), load("res://data/shop.tres"), data)
	var screen: Node = load("res://scripts/ui/SkillTreeScreen.gd").new()
	root.add_child(screen)
	screen.setup(data, load("res://data/perks.tres"))
	InputDefaults.using_pad = true
	screen.open()
	await process_frame
	var chart: Control = screen._chart
	_check(get_first_node_in_group(&"pad_chart") == screen and chart.pad_stop == data.find(&"captain"),
			"opening with a controller highlights the Captain")
	# Walk the actual directional choices, including locked and outer routes.
	var reachable: Array[SkillNodeDef] = [chart.pad_stop]
	var cursor: int = 0
	while cursor < reachable.size():
		for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var stop: SkillNodeDef = chart.neighbor(reachable[cursor], direction)
			if not reachable.has(stop):
				reachable.append(stop)
		cursor += 1
	_check(reachable.size() == data.nodes.size(), "every stop is reachable by direction alone")
	var arms: SkillNodeDef = data.find(&"long_arms")
	screen.pad_navigate(JOY_BUTTON_DPAD_UP)
	_check(chart.pad_stop == arms and screen._tip_node == arms, "selection and inspection agree")
	screen.pad_navigate(JOY_BUTTON_A)
	_check(not state.skills.is_owned(arms.id), "no points, no purchase")
	state.add_eco_points(arms.cost)
	screen.pad_navigate(JOY_BUTTON_A)
	screen.pad_navigate(JOY_BUTTON_A)
	_check(state.eco_points == 0 and state.skills.owned_count() == 1, "stop charged exactly once")
	screen.pad_navigate(JOY_BUTTON_LEFT_SHOULDER)
	_check(chart.pad_stop.branch == SkillNodeDef.Branch.STREAMER, "branch wraps backwards")
	screen.pad_navigate(JOY_BUTTON_RIGHT_SHOULDER)
	var initial_zoom: float = chart.zoom
	screen.pad_navigate(JOY_BUTTON_X)
	_check(chart.zoom > initial_zoom and chart.pad_stop == arms, "zoom preserves selection")
	screen.pad_cursor(true)
	_check(chart.pad_stop == null and not screen._tooltip.visible, "cursor takes over the chart")
	var motion := InputEventMouseMotion.new()
	motion.device = -7
	motion.position = chart.to_screen(Vector2.ZERO)
	chart.call(&"_gui_input", motion)
	_check(screen._tip_node == data.find(&"captain") and InputDefaults.using_pad, "virtual cursor hover")
	screen.pad_cursor(false)
	_check(chart.pad_stop == arms and screen._tip_node == arms, "leaving cursor restores focus")
	screen.pad_navigate(JOY_BUTTON_Y)
	screen.pad_navigate(JOY_BUTTON_DPAD_RIGHT)
	screen.pad_navigate(JOY_BUTTON_DPAD_DOWN)
	state.add_eco_points(CaptainMastery.RULES.first_cost)
	screen.pad_navigate(JOY_BUTTON_A)
	_check(state.mastery.total_rank() == 0 and screen._rank_ring.is_visible_in_tree(), "locked preview, no debit")
	screen.pad_navigate(JOY_BUTTON_Y)
	for stop: SkillNodeDef in data.nodes:
		state.grant_skill(stop)
	screen.pad_navigate(JOY_BUTTON_Y)
	screen.pad_navigate(JOY_BUTTON_A)
	screen.pad_navigate(JOY_BUTTON_A)
	_check(state.mastery.rank(&"charges") == 1 and state.eco_points == 0, "selected card retained, paid once")
	screen.close()
	_check(get_first_node_in_group(&"pad_chart") == null and not screen.pad_navigate(JOY_BUTTON_A),
			"closed chart ignores the controller")
	InputDefaults.using_pad = false
	screen.queue_free()
	await process_frame
	print("Sea Chart controller: %d failures" % _failed)
	quit(int(_failed > 0))
