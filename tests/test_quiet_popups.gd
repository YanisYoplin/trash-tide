extends SceneTree
## godot --headless --path . --script res://tests/test_quiet_popups.gd
## Exercise the real popup pool and signals without waiting for animation frames.

var _failed: int = 0
var _checks: int = 0
var _juice: Node


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _active() -> PackedStringArray:
	var words := PackedStringArray()
	for item: RefCounted in _juice.get(&"_popups"):
		if item.get(&"time") >= 0.0:
			words.append((item.get(&"label") as Label).text)
	return words


func _run() -> void:
	quit(1) # Also fail if the scene or scripts can't load.
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.get(&"persist") or settings.call(&"any_chat_on"):
		printerr("Run this isolated test with --headless.")
		return
	var modes: Dictionary = (settings.get_script() as GDScript).get_script_constant_map()[&"Popups"]
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.call(&"start_playing")
	_juice = world.get(&"juice")
	var bus: Node = root.get_node(^"EventBus")
	var state: Node = root.get_node(^"GameState")
	var hud: Node = world.get(&"hud")
	if _juice == null or world.get(&"sonar") == null:
		printerr("World failed to set up the popup test.")
		return
	var camera: Camera3D = root.get_camera_3d()
	var at: Vector3 = camera.global_transform * Vector3(0, 0, -5)

	settings.set(&"popups", modes.BIG_ONLY)
	world.view.release_mouse()
	hud._process(0.4)
	_expect(hud._look_box.visible and hud._hint_alpha == 0.0, "click-to-look has the hint area to itself")
	world.view.take_mouse()
	hud._process(0.4)
	_expect(not hud._look_box.visible and hud._hint_alpha > 0.0 and hud._tiller_action == "Walk",
			"one grab hint after capture, with Walk in the footer")
	var show_node: Node = world.milestone_show
	show_node.play(1)
	show_node._process(0.0)
	_expect(hud._milestone_line.visible and hud._milestone_detail.text.contains("Fish") and not show_node._layer.visible,
			"a reward replaces the progress readout rather than covering the view")
	show_node.skip_all()
	_expect(not hud._milestone_line.visible and hud._left_label.visible, "progress returns after the show")
	settings.set(&"popups", modes.ALL)
	settings.set(&"streamer_mode", true)
	show_node.play(1)
	show_node._process(0.0)
	_expect(hud._milestone_line.visible and not show_node._layer.visible, "gift alerts stay clear even on All")
	show_node.skip_all()
	settings.set(&"streamer_mode", false)
	show_node.play(1)
	show_node._process(0.0)
	_expect(not hud._milestone_line.visible and show_node._layer.visible, "solo All keeps the big celebration")
	show_node.skip_all()
	bus.emit_signal(&"action_refused", &"hold_full", at)
	bus.emit_signal(&"action_refused", &"too_far", at)
	_expect(_active().is_empty() and hud.get(&"_hold_warn") > 0.0,
			"refusals keep the HUD warning without adding floating words, even on All")
	for repeat: int in 10:
		bus.emit_signal(&"perk_triggered", &"bonus_coins", at)
		bus.emit_signal(&"perk_triggered", &"grinder", at)
	_expect(_active().size() == 2 and not _juice.call(&"_announcing"), "repeating perks share small labels")
	_juice.call(&"flavor_popup", "ZAP!", at, Color.WHITE, true)
	bus.emit_signal(&"piece_recycled", 0, 2.0, at, 2.0)
	bus.emit_signal(&"bulk_recycled", 50, 100.0, at)
	_expect(_active().count("+102") == 1, "All rolls combo and bulk rewards into one tally")
	_expect(_juice.call(&"_announcing"), "a big payout does not cut an announcement short")
	_juice.call(&"flavor_popup", "Another effect", at, Color.WHITE, true)
	_expect(_active().has("ZAP!") and _juice.get(&"_queue_text").is_empty(), "effects never build a backlog")

	settings.set(&"popups", modes.BIG_ONLY)
	_juice.call(&"_update_popups", 0.0)
	_expect(_active().is_empty(), "switching to Big only retires active extras and boosted tally")
	for perk: StringName in [&"crit", &"bonus_coins", &"grinder", &"whirlpool", &"ram", &"lucky_duck"]:
		bus.emit_signal(&"perk_triggered", perk, at)
	bus.emit_signal(&"bulk_recycled", 100, 200.0, at)
	_juice.call(&"flavor_popup", "ZAP!", at, Color.WHITE, true)
	_expect(_active().is_empty(), "no routine perk, effect or payout text on Big only")
	_expect(is_equal_approx(hud.get(&"_in_flight"), 302.0), "coins still animate in both modes")
	_juice.call(&"_update_coins", 2.0)
	_expect(is_zero_approx(hud.get(&"_in_flight")), "all animated coins arrive")
	var ducks: int = state.get(&"golden_ducks")
	for repeat: int in 2:
		bus.emit_signal(&"jackpot_found", 0, at)
	_expect(_active() == PackedStringArray(["JACKPOT!"]) and _juice.get(&"_queue_text").is_empty(),
			"back-to-back ducks share one jackpot show")
	_expect(state.get(&"golden_ducks") == ducks + 2, "both ducks still count")

	settings.set(&"popups", modes.OFF)
	_juice.call(&"_update_popups", 0.0)
	_juice.set(&"_jackpot_shown_at", -1000000)
	bus.emit_signal(&"jackpot_found", 0, at)
	_expect(_active().is_empty() and state.get(&"golden_ducks") == ducks + 3, "Off hides jackpot words, not rewards")
	var sonar: Node = world.get(&"sonar")
	sonar.call(&"ping")
	sonar.call(&"ping")
	_expect(_active().size() == 1 and _active()[0].contains("Sonar"), "repeated Sonar refusal stays readable on Off")
	state.call(&"grant", load("res://data/upgrades/shredder.tres"), 1)
	for repeat: int in 2:
		_juice.call(&"popup", "THE SEA PARTS!", at, Color.WHITE, true, true)
	_expect(_active().has("NEW RECYCLER!") and _juice.get(&"_queue_text") == PackedStringArray(["THE SEA PARTS!"]),
			"equipment and safety notices survive Off, without duplicate announcements")
	# Let the purchase message finish before advancing the queue.
	_juice.call(&"_update_popups", 2.0)
	_juice.call(&"_update_popups", 0.0)
	_expect(_active() == PackedStringArray(["THE SEA PARTS!"]), "safety notice gets its own turn")
	# A local signal, never a connection to a real channel.
	var stream_hud: Node = world.get(&"stream_hud")
	var stream_def: StreamDef = stream_hud.get(&"def")
	bus.emit_signal(&"stream_event", {"source": "tiktok", "user": "Test sailor", "kind": "help",
			"amount": 500, "raw_type": "gift", "shown": "sent 5 Roses", "def": stream_def.help_events[0]})
	var cards: Array = stream_hud.get(&"_cards")
	_expect(cards.size() == 1 and cards[0].who.text == "Test sailor" and "5 Roses" in cards[0].how.text,
			"Off still acknowledges the viewer and the gift on the alert card")
	settings.set(&"streamer_mode", true)
	world.shop_screen.open()
	stream_hud._on_thanks("Fern", 1)
	stream_hud._process(stream_def.alert_seconds * 2.0)
	_expect(not stream_hud._receipt.visible, "gift thanks wait behind the shop")
	world.shop_screen.close()
	stream_hud._process(0.01)
	_expect(stream_hud._receipt.is_visible_in_tree() and stream_hud._receipt.text.contains("Fern"),
			"the thank-you starts on deck")
	var gift := {"def": stream_def.help_events[0], "user": "Pear", "users": [["Pear", 1, "tiktok"]],
			"paid": {"tiktok": 1}}
	for i: int in 3:
		bus.emit_signal(&"stream_event_finished", gift, 100 + i)
	for i: int in 5:
		stream_hud._result("Free balloon")
	stream_hud._process(stream_def.alert_seconds)
	world.shop_screen.open()
	stream_hud._process(stream_def.alert_seconds * 2.0)
	world.shop_screen.close()
	for i: int in 3:
		_expect(stream_hud._receipt.text.begins_with("Pear cleared %d" % (100 + i)),
				"shopping and free events preserve paid receipt %d" % i)
		stream_hud._process(stream_def.alert_seconds)
	world.shop_screen.open()
	for i: int in stream_def.max_waiting + 1:
		bus.emit_signal(&"stream_event_finished", gift, 7)
	gift.def = stream_def.sabotage_events[0]
	bus.emit_signal(&"stream_event_finished", gift, 11)
	_expect(stream_hud._gift_results.size() == stream_def.max_waiting, "paid receipts stay bounded during long shopping trips")
	world.shop_screen.close()
	for i: int in stream_def.max_waiting + 1:
		stream_hud._process(stream_def.alert_seconds)
	_expect(stream_hud._receipt.text == "2 more acts: 7 cleared, 11 added", "overflow keeps both actual totals")
	print("Quiet popups: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)
