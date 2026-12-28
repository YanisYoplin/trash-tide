extends SceneTree
## Use the same buttons and controller routing as the live store. No save or game window.
const FleetLog = preload("res://scripts/systems/FleetLog.gd")
var _failed: int = 0
var _checks: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0, true, false, true).timeout.connect(quit.bind(1))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	if DisplayServer.get_name() != "headless" or root.get_node(^"Settings").get(&"persist"):
		quit(1)
		return
	var state: Node = root.get_node(^"GameState")
	var shop: ShopDef = load("res://data/shop.tres")
	state.reset_progress(load("res://data/balance.tres"), shop)
	state.ocean_number = FleetLog.RULES.oceans[-1]
	state.grant(shop.find(&"horizon"), 1)
	state.add_coins(20_000_000_000.0)
	var book: FleetLog = state.fleet
	InputDefaults.using_pad = true
	var screen: Node = load("res://scripts/ui/ShopScreen.gd").new()
	root.add_child(screen)
	screen.setup(shop, load("res://data/late_game.tres"))
	screen._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen._root.size = Vector2(1280, 720)
	screen.show_tab(screen.FLEET_TAB)
	screen.open()
	await process_frame
	await process_frame
	var bench: Control = screen._fleet
	var purse: float = state.coins
	_check(screen._pad_target == bench.ships[0], "Fleet opens on first ship")
	for i: int in FleetLog.IDS.size():
		if i > 0:
			screen.pad_navigate(JOY_BUTTON_DPAD_RIGHT)
		_check(bench.selected == i and state.coins == purse, "preview costs nothing")
		screen.pad_navigate(JOY_BUTTON_DPAD_DOWN)
		_check(screen._pad_target == bench.commission, "down to commission")
		screen.pad_navigate(JOY_BUTTON_A)
		screen.pad_navigate(JOY_BUTTON_A)
		purse -= FleetLog.RULES.hull_prices[i]
		_check(book.owned(i) and screen._pad_target == bench.orders[0] and state.coins == purse, "launch, double confirm, focus Auto")
		for j: int in range(1, FleetLog.Order.size()):
			screen.pad_navigate(JOY_BUTTON_DPAD_RIGHT)
			_check(book.orders[i] == j - 1, "only previewing order")
			screen.pad_navigate(JOY_BUTTON_A)
			_check(book.orders[i] == j and state.coins == purse, "change order for free")
		screen.pad_navigate(JOY_BUTTON_DPAD_DOWN)
		for part: int in range(1, FleetLog.Part.size()):
			if part > 1:
				screen.pad_navigate(JOY_BUTTON_DPAD_RIGHT)
			if part == FleetLog.Part.SPECIAL:
				screen.pad_navigate(JOY_BUTTON_A)
				_check(state.coins == purse and not book.special(i), "sea trial locked")
				book.credit(i, FleetLog.RULES.sea_trials[i])
				screen._refresh_all()
			var bill: float = book.price(i, part, state.pace)
			_check(screen._foot.text.contains(Economy.group_digits(roundi(bill))), "controller shows exact price")
			purse -= bill
			screen.pad_navigate(JOY_BUTTON_A)
			_check(book.rank(i, part) == 1 and state.coins == purse, "buy fitting once")
		await process_frame
		await process_frame
		_check(bench.get_combined_minimum_size().x <= screen._scroll.size.x and screen._panel.get_combined_minimum_size().x <= 1256.0,
				"Fleet fits largest UI scale: %.0f in %.0f" % [bench.get_combined_minimum_size().x, screen._scroll.size.x])
		screen.pad_navigate(JOY_BUTTON_DPAD_UP)
		screen.pad_navigate(JOY_BUTTON_DPAD_UP)
		_check(screen._pad_target == bench.ships[i], "up returns to same ship")
	screen.close()
	_check(not state.buy_fleet(0, FleetLog.Part.GEAR) and not state.order_fleet(0, FleetLog.Order.AUTO), "no stale menu actions")
	screen.queue_free()
	await process_frame
	state.reset_progress(load("res://data/balance.tres"), shop)
	_check(state.fleet.count() == 0, "fresh start leaves all ships uncommissioned")
	print("Fleet shop: %d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)
