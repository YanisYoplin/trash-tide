extends SceneTree
## godot --headless --path . --script res://tests/test_echo.gd -- --capture
## A small real ocean, the shop upgrades and the Recycler. No save or world scene.

const DT: float = 1.0 / 60.0
var _failed: int = 0
var _pings: int = 0
var _reported: int = 0
var _messages: Array[String] = []


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	quit(1) # A script error must not look like success.
	var bus: Node = root.get_node(^"EventBus")
	bus.connect(&"sonar_pinged", func(_n: int) -> void: _pings += 1)
	bus.connect(&"toast_requested", func(text: String, _kind: StringName) -> void: _messages.append(text))
	bus.connect(&"bulk_collected", func(_at: Vector3, n: int, source: StringName) -> void:
		if source == &"echo_salvage":
			_reported += n)
	var game: Node = root.get_node(^"GameState")
	var balance := load("res://data/balance.tres").duplicate() as BalanceDef
	balance.grid_size = 98 # Includes partial chunks at the edge.
	balance.total_trash = 5453
	balance.min_per_cell = 0
	balance.lucky_duck_distance = 0.0
	var field := TrashField.new()
	field.generate(balance)
	field.clear_nearest(Vector2.ZERO, field.total_trash, field.size)
	# One dense strip and two remote singles. 607 out of 6,060 remaining:
	# we need to collect one more piece before Sonar can work at 90%.
	for i: int in 605:
		field.add_piece(i % 20, 0)
	var corner: int = field.size * field.size - 1
	field.add_piece(corner, 1)
	field.add_piece(field.size - 1, 1)
	field.clear_dirty()

	var rig := Node3D.new()
	root.add_child(rig)
	var boat: Node3D = load("res://scripts/entities/Boat.gd").new()
	var juice: Node = load("res://scripts/systems/Juice.gd").new()
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	var big: Node3D = load("res://scripts/systems/BigTools.gd").new()
	var sonar: Node3D = load("res://scripts/systems/Sonar.gd").new()
	for part: Node in [boat, juice, recycler, big, sonar]:
		rig.add_child(part)
	WaveMath.configure(load("res://data/ocean.tres"))
	var feel := load("res://data/feel.tres") as FeelDef
	var late := load("res://data/late_game.tres").duplicate() as LateGameDef
	juice.set(&"feel", feel)
	juice.call(&"_build_splashes")
	juice.call(&"_build_canvas")
	recycler.call(&"setup", RecyclerDef.new(), feel, field.types)
	big.set(&"field", field)
	big.set(&"recycler", recycler)
	sonar.call(&"setup", late, field, boat, juice)
	sonar.set(&"big_tools", big)
	_check(not sonar.is_unlocked() and sonar._unlock_text() == "98", "No progress yet: original unlock and hint")
	var shop := load("res://data/shop.tres") as ShopDef
	game.reset_progress(balance, shop)
	game.set_state(game.State.PLAYING)
	game.ocean_number = 5
	var p: Progress = game.progress
	p.apply(shop.find(&"early_sonar"), 4)
	_check(sonar._unlock_text() == "90" and not sonar.ping() and _pings == 0, "Deep Sounder still refuses one piece before 90%")
	field.remove_piece(0, 0)
	field.clear_dirty()
	_check(sonar.is_unlocked() and sonar.ping(), "The hint and real unlock agree at exactly 90%")
	sonar.call(&"_process", late.sonar_cooldown)
	_check(field.remaining == 606 and _reported == 0 and _messages.is_empty(), "Ordinary Sonar only tracks, even on Ocean 5")

	p.apply(shop.find(&"echo_salvage"), 1)
	var combo: Combo = game.combo
	combo.add(3.0)
	var budget: int = late.pieces_per_frame
	late.pieces_per_frame = 10
	_check(sonar.ping() and not sonar.ping() and _pings == 2, "Only accepted manual pings fire the sound signal")
	field.remove_piece(field.size - 1, 0) # A drone beats us to one target.
	sonar.call(&"_process", DT)
	_check(field.count[corner] == 0 and _reported == 9 and field.pending_removed.size() == 10,
			"A far straggler goes first, skipping a stale target and sharing the frame budget")
	for i: int in 6:
		field.clear_dirty() # The renderer normally acknowledges the changes here.
		sonar.call(&"_process", DT)
	_check(_reported == 50 and field.remaining == 555 and not sonar.ping(), "One level takes exactly 50, then waits for cooldown")
	_check(_messages.size() == 1 and _messages[0].contains("50 pieces") and sonar.nearest_piece().is_finite(),
			"One result for the whole ping and a fresh bearing to a survivor")
	late.pieces_per_frame = budget
	p.apply(shop.find(&"echo_salvage"), 4)
	p.apply(shop.find(&"echo_array"), 4)
	sonar.call(&"_process", late.sonar_cooldown)
	_check(sonar.ping(), "A new manual ping works after cooldown")
	for i: int in 5:
		field.clear_dirty()
		sonar.call(&"_process", DT)
		_check(field.pending_removed.size() <= budget, "Max ping stays inside the budget on frame %d" % (i + 1))
	_check(_reported == 550 and field.remaining == 55, "Echo Array doubles max capacity to 500 without auto-repeating")
	field.clear_dirty()
	sonar.call(&"_process", late.sonar_cooldown)
	_check(sonar.ping(), "The last few pieces are still eligible")
	sonar.call(&"_process", DT)
	sonar.call(&"_process", late.sonar_cooldown)
	var beacons := PackedVector3Array()
	sonar.call(&"beacons", beacons)
	_check(field.percent_cleaned() == 100.0 and field.remaining == 0 and not sonar.ping() and _pings == 4,
			"Real 100% completion; no more pings or payments")
	_check(sonar.nearest_piece() == Vector2.INF and beacons.is_empty() and sonar.pillar_count() == 0
			and _messages.size() == 3 and _messages.back().contains("55 pieces") and not _messages.back().contains("arrow"),
			"No ghost markers or arrow prompt, just the actual final catch")
	var value: float = 604.0 * field.types[0].value + field.types[1].value
	_check(_reported == 605 and game.pieces_collected == 605 and recycler.bulk_pieces == 605
			and combo.count == 3.0 and game.coins == 0.0 and is_equal_approx(recycler.bulk_value, value * combo.multiplier()),
			"Actual types enter the Recycler once, using but never increasing the combo")
	for i: int in 600:
		recycler.call(&"_physics_process", DT)
	_check(game.pieces_recycled == 605 and is_equal_approx(game.coins, value * combo.multiplier() * recycler.value_multiplier()),
			"The Recycler pays once, including the final haul and Ocean 5 bonus")
	if not _test_repeat(game, sonar, field, balance, late):
		rig.free()
		return
	rig.free()
	print("Echo Salvage: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)


# Keep the real Renderer budget, but advance the clock separately from it.
func _frames(sonar: Node3D, field: TrashField, count: int, seconds: float = 0.0) -> void:
	for frame: int in count:
		field.clear_dirty()
		sonar.call(&"_process", seconds)


func _test_repeat(game: Node, sonar: Node3D, field: TrashField, balance: BalanceDef, late: LateGameDef) -> bool:
	# Start exactly at 90%, with enough pieces for several full-size catches.
	balance.total_trash = 51000
	field.generate(balance)
	field.clear_nearest(Vector2.ZERO, 45900, field.size)
	game.ocean_number = 8
	var p: Progress = game.progress
	var shop: ShopDef = p.shop
	p.apply(shop.find(&"auto_echo"), 1)
	_pings = 0
	_reported = 0
	_messages.clear()
	late.pieces_per_frame = 250
	var fast: float = late.sonar_cooldown * 0.5
	var press := InputEventAction.new()
	press.action = &"sonar_ping"
	press.pressed = true
	_frames(sonar, field, 1, late.sonar_cooldown)
	_check(sonar.is_unlocked() and not sonar.repeating and _pings == 0, "Buying Auto Echo doesn't fire it")
	var center: int = field.index_of(field.world_to_cell(0.0, 0.0))
	var slot: int = field.add_piece(center, 0)
	_check(not sonar.ping() and not sonar.repeating, "A chat dump above the threshold blocks starting Auto Echo")
	field.remove_piece(center, slot)
	sonar.call(&"_unhandled_input", press)
	_check(sonar.repeating and _pings == 1 and is_zero_approx(sonar.charge()), "One press starts the repeater")
	slot = field.add_piece(center, 0)
	_frames(sonar, field, 1)
	_check(_reported == 0 and sonar.repeating and not sonar.is_unlocked(), "A chat drop also suspends a catch already in progress")
	field.remove_piece(center, slot)

	game.set_state(game.State.PAUSED)
	sonar.call(&"_unhandled_input", press)
	_frames(sonar, field, 1, late.sonar_cooldown)
	_check(not sonar.ping() and sonar.repeating and is_zero_approx(sonar.charge()) and _reported == 0,
			"Pause freezes input, recharge and collection")
	game.set_state(game.State.SHOP)
	sonar.call(&"_unhandled_input", press)
	for id: StringName in [&"echo_limit", &"echo_cooldown"]:
		p.apply(shop.find(id), shop.find(id).max_level)
	_frames(sonar, field, 2, fast * 0.5)
	_check(sonar.repeating and _reported == 500 and is_equal_approx(sonar.charge(), 0.5) and _messages.size() == 1,
			"Shop ignores the key but finishes the original 500-piece ping on its original timer")
	_check(sonar.nearest_piece().is_finite() and _messages.size() == 1 and _messages[0].contains("stop"),
			"The bearing returns after chat and the first result explains how to stop")

	_frames(sonar, field, 1, fast)
	_check(_pings == 2 and _reported == 750 and is_zero_approx(sonar.charge()), "Shop starts the next ping when charged")
	# Don't acknowledge these removals. Other tools can use up an entire frame,
	# even for longer than the new, shorter recharge time.
	sonar.call(&"_process", fast)
	_check(_pings == 2 and _reported == 750 and is_equal_approx(sonar.charge(), 1.0), "A full budget stalls work, not the clock")
	_frames(sonar, field, 5)
	_check(_pings == 2 and _reported == 2000 and _messages.size() == 1,
			"A charged repeater waits for the whole 500 + 1000 catch without a second toast")
	game.set_state(game.State.PLAYING)
	_frames(sonar, field, 1)
	_frames(sonar, field, 1, fast * 0.5)
	_check(_pings == 3 and _reported == 2500 and is_equal_approx(sonar.charge(), 0.5), "Repeat uses half the normal cooldown")
	sonar.call(&"_unhandled_input", press)
	_check(not sonar.repeating and not sonar.ping() and _messages.size() == 2 and _messages.back().contains("restart"),
			"Press during recharge stops repeating, explains restart and cannot bypass cooldown")
	_frames(sonar, field, 1, fast)
	_check(not sonar.ping() and not sonar.repeating and _pings == 3, "A manual restart cannot replace a busy job either")
	_frames(sonar, field, 4, fast)
	_check(_reported == 3500 and _pings == 3 and _messages.size() == 2, "Stopping finishes just the pending automatic catch")

	_check(sonar.ping() and sonar.repeating, "A fresh manual ping restarts Auto Echo")
	_frames(sonar, field, 6)
	_check(_reported == 5000 and field.remaining == 100 and _messages.size() == 3, "Manual pings also get exactly 1500 pieces")
	# Chat can temporarily relock Sonar. Nothing should fire out of range,
	# and taking those pieces away restores the original manual choice.
	for i: int in 6000:
		field.add_piece(1000 + i % 300, 0)
	_frames(sonar, field, 1, fast)
	_check(not sonar.is_unlocked() and sonar.repeating and _pings == 4 and _reported == 5000, "Chat suspends automatic pings")
	field.clear_nearest(Vector2.ZERO, field.remaining - 100, field.size)
	_frames(sonar, field, 2, fast)
	_check(field.remaining == 0 and _reported == 5100 and _pings == 5 and not sonar.repeating and _messages.size() == 3,
			"The first eligible repeat cleans up once and switches itself off without extra text")
	field.add_piece(center, 0)
	_frames(sonar, field, 1, fast)
	_check(field.remaining == 1 and _pings == 5 and not sonar.repeating, "A later chat drop cannot restart a finished repeater")
	return true
