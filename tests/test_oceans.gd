extends SceneTree
## Run with --headless --script res://tests/test_oceans.gd. Never open a
## player's voyage or connect a real chat, even for the full scene test.

var _checks: int = 0
var _failed: int = 0
var _state: Node


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	# A failed scene or script load shouldn't leave the test running forever.
	create_timer(45.0, true, false, true).timeout.connect(quit.bind(1))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist:
		printerr("Ocean tests need a non-persistent headless run.")
		quit(1)
		return
	for source: StringName in [&"twitch_on", &"tiktok_on", &"social_on", &"streamerbot_on", &"custom_on"]:
		settings.set(source, false)
	_state = root.get_node(^"GameState")
	var base := load("res://data/balance.tres") as BalanceDef
	_test_layouts(base)
	_test_records(base)
	await _test_world()
	print("New Ocean+ checks: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_layouts(base: BalanceDef) -> void:
	var rules := load("res://data/ocean_progression.tres") as OceanProgressionDef
	var ark := load("res://data/boats/ocean_ark.tres") as BoatDef
	var layout_seed: int = base.field_seed
	var seeds: Dictionary[int, bool] = {}
	var previous: int = base.grid_size
	var original: int = base.total_trash
	for number: int in range(1, 9):
		var b: BalanceDef = rules.for_ocean(base, number, layout_seed)
		_check(not seeds.has(layout_seed), "new seed on ocean %d" % number)
		seeds[layout_seed] = true
		_check(b.grid_size == previous, "growth stops at the size limit on ocean %d" % number)
		_check(b.total_trash == roundi(float(original) * pow(float(previous) / base.grid_size, 2.0)), "same density")
		_check(is_equal_approx(rules.multiplier(number), 1.0 + (number - 1) * rules.bonus_per_clear), "permanent bonus")
		if number == 1:
			_check(b.start_pocket_radius == base.start_pocket_radius and b.lucky_duck_distance == base.lucky_duck_distance,
					"first ocean unchanged")
		elif number == 2 or number == 8:
			var field := TrashField.new()
			field.generate(b)
			_check(field.remaining == b.total_trash and field.removed == 0, "fresh field")
			_check(field.lucky_duck().x >= 0, "starter duck outside the bay")
			var clear: bool = true
			for point: Vector2 in HullShape.footprint(ark):
				clear = clear and field.is_navigable(field.world_to_cell(point.x, point.y))
			_check(clear, "whole Ocean Ark fits")
			var restored := TrashField.new()
			restored.generate(_state.ocean_balance(base, number, layout_seed))
			_check(restored.count == field.count and restored.type_mix == field.type_mix, "same seed regenerates the sea")
		previous = mini(previous + rules.cells_per_clear, rules.max_side)
		layout_seed = rules.next_seed(layout_seed)
	_check(base.total_trash == original and base.grid_size < previous, "base balance not modified")
	_state.reset_progress(base, null, null, load("res://data/milestones.tres"))
	_state.ocean_number = 2
	_state.ocean_grid_size = 448
	for side: int in [480, 512, 512]:
		_state.set_percent(100.0)
		var preview: int = _state.next_grid_override()
		_check(_state.start_new_ocean() and preview == side and _state.ocean_grid_size == side,
				"imported ocean grows to the preview size without shrinking at the cap")


func _test_records(base: BalanceDef) -> void:
	var shop := load("res://data/shop.tres") as ShopDef
	var tree := load("res://data/skill_tree.tres") as SkillTreeDef
	var awards := load("res://data/milestones.tres") as MilestonesDef
	_state.reset_progress(base, shop, tree, awards)
	_state.set_percent(99.99999)
	_check(not _state.start_new_ocean(), "no rounded-up win")
	_state.grant(shop.find(&"ocean_ark"), 1)
	_state.grant(shop.find(&"vacuum_hose"), 1)
	_state.grant(shop.find(&"black_hole_recycler"), 1)
	_state.grant(shop.find(&"longer_arms"), 3)
	_state.grant_skill(tree.find(&"long_arms"))
	var p: Progress = _state.progress
	_state.equip_tool(shop.find(&"vacuum_hose").grants_tool, 4)
	var slots: Array[ToolDef] = p.slots.duplicate()
	_state.add_coins(1200.0)
	_state.add_coins(-500.0)
	_state.play_time_seconds = 91.0
	_state.ocean_time_seconds = 91.0
	_state.hold_push(0)
	_state.pieces_recycled = 76
	_state.count_collected(76)
	var best: float = _state.combo.add(10.0)
	root.get_node(^"EventBus").emit_signal(&"jackpot_found", 0, Vector3.ZERO)
	var old_seed: int = base.field_seed
	for number: int in range(2, 9):
		_state.set_percent(100.0)
		var eco: int = _state.eco_points
		var bonus: float = _state.next_ocean_multiplier()
		_check(_state.start_new_ocean() and not _state.start_new_ocean(), "one move per earned win")
		_check(_state.ocean_number == number and _state.ocean_seed != old_seed and _state.ocean_multiplier() == bonus,
				"next ocean matches the preview")
		old_seed = _state.ocean_seed
		_check(_state.progress == p and p.active_slot == 4 and p.slots == slots and p.boat.tier == 8
				and p.recycler == shop.find(&"black_hole_recycler").grants_recycler and p.level(&"longer_arms") == 3,
				"ship, gear, upgrade levels and equipped tools retained")
		_check(_state.eco_points == eco and _state.skills.is_owned(&"long_arms"), "Eco Points and skills retained")
		_check(_state.coins == 700.0 and _state.lifetime_coins == 1200.0 and _state.ocean_start_coins == 1200.0,
				"spending is not deducted from the earnings baseline")
		_check(_state.pieces_collected == 77 and _state.ocean_start_pieces == 77 and _state.pieces_recycled == 76
				and _state.best_combo == best and _state.golden_ducks == 1 and _state.play_time_seconds == 91.0,
				"lifetime records retained")
		_check(_state.ocean_time_seconds == 0.0 and _state.hold.is_empty() and not _state.combo.is_active()
				and _state.percent_cleaned == 0.0 and _state.milestones.reached == 0, "fresh voyage counters")
	_state.mastery.restore({"sweep": 2})
	_state.reset_progress(base, shop, tree, awards)
	_check(_state.mastery.total_rank() == 0, "New Game clears mastery ranks")
	_check(_state.ocean_number == 1 and _state.ocean_seed == base.field_seed and _state.best_combo == 1.0
			and _state.ocean_multiplier() == 1.0 and _state.golden_ducks == 0, "full reset is different from prestige")


func _test_world() -> void:
	# Use the actual scene, camera, milestone queue, summary buttons and Main's
	# deferred scene swap. No capture flags: they would start DevCapture too.
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var world: Node = main.get_node(^"World")
	world.view.capture_allowed = false
	while not _state.is_playing():
		await process_frame
	world.preview_milestone(_state.milestones.count() - 1)
	await process_frame
	_check(world.wildlife.is_dancing() and _state.is_playing(), "preview does not award a win")
	world.wildlife.stop_dance()
	world.milestone_show.skip_all()
	world.show_win_summary()
	_check(not paused and world.is_first_person(), "no stats until really clean")
	var field: TrashField = world.field
	# Fast-forward to the last piece, then use the real milestone listener.
	_state.set_percent(99.99)
	world.milestone_show.skip_all()
	_check(world.player_control.grab(field.lucky_duck()), "a duck is still on its way to the hand")
	field.clear_nearest(Vector2.ZERO, field.total_trash, float(field.size))
	world.recycler.accept_bulk(20, 200.0)
	world.shop_screen.open()
	world._physics_process(0.0)
	await process_frame
	_check(_state.ocean_complete() and world.shop_screen.is_open() and not world.wildlife.is_dancing(),
			"a win while shopping queues the ending until the shop closes")
	world.shop_screen.close()
	await process_frame
	_check(world.wildlife.is_dancing() and not _state.is_playing(), "earned dance locks input")
	_check(not world._can_start_chat_event({"kind": "sabotage", "tier": 1}), "the last piece closes chat dispatch")
	world.wildlife.stop_dance()
	var summary: Node = world.win.screen
	_check(summary.is_open() and not _state.is_playing() and _state.coins > 0.0 and not world.recycler.is_busy(),
			"summary takes over after paying final cargo")
	_check(_state.golden_ducks == 1 and _state.pieces_recycled == 21, "last duck and bulk haul paid once")
	summary.emit_signal(&"keep_sailing")
	await process_frame
	_check(not paused and _state.is_playing() and world.is_first_person(), "keep sailing restores controls")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_N
	key.pressed = true
	world._unhandled_input(key)
	_check(summary.is_open() and not _state.is_playing(), "N reopens stats")
	var cash: float = _state.coins
	var first_seed: int = field.field_seed
	summary.emit_signal(&"new_ocean_wanted")
	get_first_node_in_group(&"story_dialog").call(&"_answer", false)
	await process_frame
	_check(summary.is_open() and _state.ocean_number == 1, "cancel keeps the current ocean")
	summary.emit_signal(&"new_ocean_wanted")
	get_first_node_in_group(&"story_dialog").call(&"_answer", true)
	await process_frame
	var next: Node = main.get_node(^"World")
	_check(not is_instance_valid(world) and not paused and _state.is_playing(), "old world retired and play restored")
	_check(_state.ocean_number == 2 and next.field.size > field.size and next.field.field_seed != first_seed
			and next.field.removed == 0 and _state.coins == cash and not next.view.capture_allowed, "new map, same player")
	await _test_second_win(main, next)
	main.queue_free()
	await process_frame


func _test_second_win(main: Node, world: Node) -> void:
	var shop: ShopDef = _state.progress.shop
	_state.grant(shop.find(&"ocean_ark"), 1)
	world.showcase.skip()
	_state.grant(shop.find(&"vacuum_hose"), 1)
	_state.grant(shop.find(&"claw_crane"), 1)
	_state.grant(shop.find(&"black_hole_recycler"), 1)
	_state.equip_tool(shop.find(&"vacuum_hose").grants_tool, 4)
	world.set_first_person(false)
	var field: TrashField = world.field
	_state.set_percent(99.99)
	world.milestone_show.skip_all()
	# Two simultaneous Cleanup Bombs are still in the air when the water goes clean.
	for viewer: String in ["Helper", "Friend"]:
		world.stream.push({"source": "sim", "user": viewer, "kind": "help", "forced_tier": 2})
	world.stream._process(0.0)
	field.clear_nearest(Vector2.ZERO, field.total_trash, float(field.size))
	world._physics_process(0.0)
	_check(world.chat_events.running() == 2 and not _state.ocean_complete(), "wait for both active chat events")
	world.stream.push({"source": "sim", "user": "Later", "kind": "sabotage"})
	world.stream._process(10.0)
	_check(world.stream.queue.waiting.size() == 1, "no new dumps at zero pieces")
	world.chat_events._process(5.0)
	world.chat_events._process(5.0)
	world._physics_process(0.0)
	await process_frame
	_check(world.stream.stats.help_events == 2 and world.wildlife.is_dancing(), "credit chat before the dance")
	var session: Node = world.stream
	var rules: ChatRules = session.rules
	var clock: float = session.clock
	world.wildlife.stop_dance()
	world.win.screen.emit_signal(&"new_ocean_wanted")
	var confirm: Node = get_first_node_in_group(&"story_dialog")
	confirm.call(&"_answer", true)
	confirm.call(&"_answer", true)
	await process_frame
	var next: Node = main.get_node(^"World")
	_check(_state.ocean_number == 3 and next.field.size > field.size and not paused, "second transition, double-click safe")
	_state.ocean_time_seconds = 65.0
	_state.play_time_seconds = 5788.0
	var lines := PackedStringArray()
	main.get_node(^"DebugOverlay").call(&"_add_pace_lines", lines)
	var text: String = "\n".join(lines)
	_check(text.contains("Ocean 3   cleanup time 1:05") and text.contains("1.50x")
			and text.contains("removed/s") and not text.contains("late"), "repeat ocean pace uses this ocean's clock and bonus")
	_check(next.boat_node().boat_def.tier == 8 and next.boat_node().fits(0.0, 0.0, 0.0) and next.cranes.size() == 1,
			"retained Ocean Ark and crane are aboard and clear of trash")
	_check(_state.progress.active_slot == 4 and next.player_control.tool.def == shop.find(&"vacuum_hose").grants_tool
			and next.recycler.def == shop.find(&"black_hole_recycler").grants_recycler, "held tool and machine restored")
	_check(next.stream.queue.waiting.size() + next.chat_events.running() == 1, "queued chat gifts survive the swap")
	_check(next.stream == session and next.stream.rules == rules and next.stream.clock >= clock
			and next.stream.stats.help_events == 2, "session, leaderboard and cooldowns survive the swap")
	_check(next.stream.events == next.chat_events and get_first_node_in_group(&"stream_manager") == session,
			"chat is attached to the new ocean and can still be found by Settings")
