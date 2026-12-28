extends SceneTree
## godot --headless --path . --script res://tests/test_ocean_goals.gd
## Buy refits and chart stops, then Continue from memory. No player files.

const Save = preload("res://scripts/resources/VoyageSave.gd")
const EXTRA_STOPS: Array[StringName] = [
	&"seine_stitch", &"full_draw", &"second_wind", &"high_water",
	&"hard_over", &"wide_wake", &"sky_baskets", &"last_patrol",
]

var _state: Node
var _shop: ShopDef
var _chart: SkillTreeDef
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


func _reset() -> void:
	_state.reset_progress(load("res://data/balance.tres"), _shop, _chart, load("res://data/milestones.tres"))


func _run() -> void:
	if DisplayServer.get_name() != "headless" or root.get_node(^"Settings").get(&"persist"):
		quit(1)
		return
	_state = root.get_node(^"GameState")
	_shop = load("res://data/shop.tres") as ShopDef
	_chart = load("res://data/skill_tree.tres") as SkillTreeDef
	_test_first_route()
	_reset()
	_state.add_coins(500000000.0)
	_state.grant(_shop.find(&"horizon"), 1)
	_state.grant(_shop.find(&"scoop_net"), 1)
	_state.grant(_shop.find(&"sweeper_booms"), 1)
	_state.grant(_shop.find(&"vacuum_power"), 25)
	_state.grant(_shop.find(&"crew_speed"), 4)
	for u: UpgradeDef in _shop.upgrades:
		if u.requires_ocean in [2, 3] and u.multiplies_stat:
			_state.grant(_shop.find(u.requires), 1)
	# A captain who charted the original routes before the update.
	for stop: SkillNodeDef in _chart.nodes:
		if stop.id not in EXTRA_STOPS:
			_state.grant_skill(stop)
	_check(_state.skills.spent() == 161, "prices of the original routes are unchanged")
	_buy_stops()
	var drones := CleanupTool.create(_state.progress.tool_of_kind(&"drones"), _state.progress)
	var bag: int = drones.max_pieces()
	var pump: UpgradeDef = _shop.find(&"riptide_pump")
	var hose := CleanupTool.create(_state.progress.tool_of_kind(&"vacuum"), _state.progress)
	var rate: float = hose.suction_rate()
	_check(is_equal_approx(hose.size_multiplier(), _shop.find(&"vacuum_power").value_at(25)),
			"unbought refits leave original max levels alone")
	for ocean: int in [2, 3]:
		_state.set_percent(100.0)
		_check_locks(ocean)
		_check(_state.start_new_ocean(), "can sail to Ocean %d" % ocean)
		_check(_state.progress.ocean_number == ocean and _state.skills.is_owned(&"full_draw"),
				"the shop advances while the chart keeps earlier purchases")
		if ocean == 2:
			_continue()
			_check(_state.progress.level(pump.id) == 0 and _state.progress.is_unlocked(pump, 0.0),
					"Continue with no refits offers them at level zero")
			await _test_shop_pad(pump)
		_buy_refits(ocean)
		if ocean == 2:
			hose = CleanupTool.create(_state.progress.tool_of_kind(&"vacuum"), _state.progress)
			drones = CleanupTool.create(_state.progress.tool_of_kind(&"drones"), _state.progress)
			_check(is_equal_approx(hose.suction_rate(), rate * pow(pump.value_at(pump.max_level), 2)),
					"pump multiplies the maxed hose's real suction rate")
			_check(drones.max_pieces() > bag and is_equal_approx(drones.size_multiplier(),
					_shop.find(&"cargo_wings").value_at(3) * _chart.find(&"sky_baskets").value),
					"Cargo Wings and Sky Baskets stack on the working drones")
	var total: int = _state.skills.spent()
	var multiplier: float = _state.combo.max_multiplier
	_continue()
	_check(_state.skills.spent() == total and _state.skills.owned_count() == _chart.nodes.size() - 1,
			"all new and original stops survive Continue")
	_check(_state.progress.ocean_number == 3 and _state.ocean_number == 3
			and is_equal_approx(_state.combo.max_multiplier, multiplier), "Ocean 3 and combo cap restored")
	for u: UpgradeDef in _shop.upgrades:
		if u.requires_ocean in [2, 3] and u.multiplies_stat:
			_check(_state.progress.is_maxed(u), "%s survives Continue" % u.id)
	await _test_expansion()
	_test_charter_limits()
	_reset()
	_check(_state.progress.active_charter() == null and not _state.progress.owns_tool(&"channel_cutter")
			and not _state.progress.owns_tool(&"wake_net"), "New Game clears Ocean+ gear and charter")
	_check(_state.progress.ocean_number == 1 and _state.progress.level(pump.id) == 0
			and _state.skills.owned_count() == 0, "New Game resets the shop and all purchases")
	print("Ocean goals: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(int(_failed > 0))


## Exercise the real checkout, not grants, including a MAX worth more than
## a 32-bit float can represent exactly. All balances are in memory.
func _test_expansion() -> void:
	_reset()
	_state.grant(_shop.find(&"eco_clipper"), 1)
	for id: StringName in [&"vacuum_hose", &"cleaner_drones", &"depth_charges", &"sweeper_booms", &"magnet_pulse"]:
		_state.grant(_shop.find(id), 1)
	_state.add_coins(2000000000.0)
	var echo: UpgradeDef = _shop.find(&"echo_salvage")
	_check(_state.buy(echo, 1) == 0, "Echo waits for the late game")
	_state.set_percent(90.0)
	_check(_state.buy(echo, 10) == 5 and _state.progress.stat(echo.stat, 0.0) == 250.0, "Echo opens in Ocean 1")
	var pump: UpgradeDef = _shop.find(&"pump_charter")
	for ocean: int in range(2, 7):
		_state.set_percent(100.0)
		_check_locks(ocean)
		_check(_state.start_new_ocean(), "start Ocean %d" % ocean)
		var p: Progress = _state.progress
		_check(p.active_charter() == null, "no automatic renewal on Ocean %d" % ocean)
		var cost: float = 0.0
		for u: UpgradeDef in _shop.upgrades:
			if u.requires_ocean != ocean or u.charter:
				continue
			# Crew and other original gear have their own tests.
			if u.id in [&"relay_crew", &"storm_eye", &"solar_lens"]:
				continue
			var bill: float = Progress.price(u, 0, u.max_level, _state.pace)
			var before: float = _state.coins
			_check(_state.buy(u, Progress.BUY_MAX) == u.max_level and _state.coins == before - bill,
					"exact payment for %s" % u.id)
			cost += bill
		print("  Ocean %d permanent purchases in this run: %.0f" % [ocean, cost])
		_check(p.slot_of(&"channel_cutter") >= 0 and p.slot_of(&"wake_net") < 0, "only cutter needs a slot")
		if ocean < 4:
			continue
		var rental: UpgradeDef = [pump, _shop.find(&"fleet_charter"), _shop.find(&"salvo_charter")][ocean - 4]
		var price: float = rental.base_cost * _state.ocean_multiplier()
		_state.voyage_field = TrashField.new()
		_check(_state.buy(rental, 1) == 0, "last chat act can't sell a rental on empty water")
		_state.voyage_field = null
		var original: float = p.stat(rental.stat, 1.0)
		var wallet: float = _state.coins
		_state.coins = price - 1.0
		_check(_state.buy(rental, 1) == 0 and _state.coins == price - 1.0, "one coin short cannot sign")
		_state.coins = price
		if ocean == 4:
			await _sign_with_pad()
		else:
			_check(_state.buy(rental, Progress.BUY_MAX) == 1, "one charter at MAX")
		_check(_state.coins == 0.0 and p.active_charter() == rental and not p.is_finished(rental),
				"charge exact ocean price, active terms stay visible")
		_state.coins = wallet - price
		_check(not _state.start_new_ocean() and p.active_charter() == rental, "failed trip keeps the charter")
		_continue()
		p = _state.progress
		_check(p.active_charter() == rental and is_equal_approx(p.stat(rental.stat, 1.0), original * rental.value_at(1)),
				"Continue restores %s once" % rental.id)
		_check(p.owns_tool(&"wake_net") and p.slot_of(&"channel_cutter") >= 0, "Continue restores tools")
		for u: UpgradeDef in _shop.upgrades:
			if u.charter and u != rental:
				_check(_state.buy(u, 1) == 0 and _state.coins == wallet - price, "cannot stack %s" % u.id)
		var full_price: float = Progress.price(rental, 0, rental.max_level, _state.pace) * _state.ocean_multiplier()
		_check(_state.buy(rental, Progress.BUY_MAX) == 2 and _state.coins == wallet - full_price
				and _state.buy(rental, 1) == 0, "only the signed charter can be upgraded, with exact MAX price")
		_continue()
		p = _state.progress
		_check(p.is_maxed(rental) and is_equal_approx(p.stat(rental.stat, 1.0), original * rental.value_at(3)),
				"all charter levels survive Continue")
		if ocean == 5:
			_check(p.stat(echo.stat, 0.0) == 500.0 and is_equal_approx(p.stat(&"early_sonar", 0.0), 0.08),
					"Ocean 5 doubles Echo and unlocks Sonar earlier")
			var bad: Dictionary = {"levels": p.levels.duplicate(), "ocean_number": ocean,
					"slots": p.saved_slots(), "active_slot": p.active_slot}
			bad.levels[pump.id] = 1
			_check(Save.unpack_progress(bad, _shop) == null, "a second charter invalidates the receipt")


## A full set of upgrades must not silently lose a rack or run into
## the per-frame vacuum limit even on a 30 fps machine.
func _test_charter_limits() -> void:
	var p: Progress = _state.progress
	for id: StringName in [&"horizon", &"charge_racks", &"charge_radius", &"quick_hands", &"vacuum_power"]:
		_state.grant(_shop.find(id), _shop.find(id).max_level)
	for id: StringName in [&"wide_sweep", &"packed_nets", &"full_draw"]:
		_state.grant_skill(_chart.find(id))
	var late := load("res://data/late_game.tres") as LateGameDef
	var balance := load("res://data/balance.tres").duplicate() as BalanceDef
	balance.grid_size = 96
	balance.total_trash = 100000
	var field := TrashField.new()
	field.generate(balance)
	var charges := CleanupTool.create(p.tool_of_kind(&"charges"), p)
	var radius: float = charges.area_radius()
	var near: float = p.boat.waterline_half_width + late.charge_range_min + radius * 0.5
	for side: float in [-1.0, 1.0]:
		var chosen := PackedVector2Array()
		for rack: int in p.boat.charge_mounts.size():
			var target := ChargeAim.find_target(field, late, Vector2.ZERO, 0.0, side, near, charges.reach(), radius, chosen)
			_check(target != Vector2.INF, "Salvo Charter leaves a target for rack %d on side %s" % [rack, side])
			chosen.append(target)
	p.end_charter()
	_state.grant(_shop.find(&"pump_charter"), 3)
	var hose := CleanupTool.create(p.tool_of_kind(&"vacuum"), p)
	var feel := load("res://data/feel.tres") as FeelDef
	_check(hose.suction_rate() <= float(feel.vacuum_max_per_frame * 30), "Pump Charter fits the 30 fps budget")


func _sign_with_pad() -> void:
	InputDefaults.using_pad = true
	var screen: Node = load("res://scripts/ui/ShopScreen.gd").new()
	root.add_child(screen)
	screen.setup(_shop, load("res://data/late_game.tres"))
	screen.show_tab(UpgradeDef.Category.OCEAN_PLUS)
	screen.open()
	await process_frame
	var before: float = _state.coins
	screen._want = Progress.BUY_MAX
	for attempt: int in 3:
		for card: Object in screen._cards:
			if card.upgrade.id == &"pump_charter":
				screen._pad_select(card.buy)
		screen.pad_navigate(JOY_BUTTON_A)
		var box: Node = screen.get_node_or_null(^"StoryDialog")
		_check(box != null and _state.coins == before, "controller asks before spending")
		if box != null:
			# Cancel, then try confirming while paused, then let the live shop
			# earn enough for extra levels after it has quoted just one.
			paused = attempt == 1
			if attempt == 2:
				_state.coins += before * 3.0
			box._answer(attempt > 0)
			paused = false
			if attempt == 2:
				_check(_state.coins == before * 3.0, "MAX honors the original quote as the shop earns")
				_state.coins -= before * 3.0
		await process_frame
	screen.close()
	screen.queue_free()
	InputDefaults.using_pad = false
	await process_frame


func _check_locks(ocean: int) -> void:
	var coins: float = _state.coins
	var points: int = _state.eco_points
	var reason: String = "Ocean %d" % ocean
	for u: UpgradeDef in _shop.upgrades:
		if u.requires_ocean == ocean:
			_check(_state.buy(u, Progress.BUY_MAX) == 0 and _state.progress.lock_reason(u, 100.0).contains(reason),
					"even at 100%%, %s waits for the next ocean" % u.id)
	_check(_state.coins == coins and _state.eco_points == points, "locked purchases spend nothing")


func _buy_refits(ocean: int) -> void:
	var p: Progress = _state.progress
	var active: int = 0
	var automatic: int = 0
	var budget: float = 0.0
	for u: UpgradeDef in _shop.upgrades:
		if u.requires_ocean != ocean or not u.multiplies_stat:
			continue
		var old: int = p.level(u.id)
		var coins: float = _state.coins
		var before: float = p.stat(u.stat, 1.0)
		var cost: float = Progress.price(u, old, u.max_level - old, _state.pace)
		budget += Progress.price(u, 0, u.max_level, _state.pace)
		_check(_state.buy(u, Progress.BUY_MAX) == u.max_level - old and _state.coins == coins - cost,
				"MAX charges the remaining levels of %s" % u.id)
		_check(is_equal_approx(p.stat(u.stat, 1.0), before * u.value_at(u.max_level) / u.value_at(old))
				and p.stat(u.stat, 1.0) > before, "%s stacks with existing levels" % u.id)
		var tool: ToolDef = _shop.find(u.requires).grants_tool
		if tool != null and not tool.passive:
			active += 1
		else:
			automatic += 1
	_check(active > 0 and automatic > 0, "Ocean %d offers aimed and automatic gear" % ocean)
	print("  Ocean %d refits: %s coins" % [ocean, Economy.format_big(budget)])


## Take one route from the Captain using only milestone points, without a single ocean clear.
func _test_first_route() -> void:
	_reset()
	_state.set_percent(25.0)
	var draw: SkillNodeDef = _chart.find(&"full_draw")
	_check(not _state.buy_skill(draw) and _state.skills.lock_reason(draw, _state.eco_points, _state.has_feature).contains("Seine Stitch"),
			"Full Draw explains the missing route, not a later ocean")
	for id: StringName in [&"long_arms", &"wide_sweep"]:
		_check(_state.buy_skill(_chart.find(id)), "start the route with %s" % id)
	_check(not _state.buy_skill(_chart.find(&"magnetic_mesh")), "the net still matters")
	_state.grant(_shop.find(&"scoop_net"), 1)
	for id: StringName in [&"magnetic_mesh", &"deep_pockets", &"seine_stitch"]:
		_check(_state.buy_skill(_chart.find(id)), "extend the route to %s" % id)
	_check(not _state.buy_skill(draw) and _state.skills.lock_reason(draw, _state.eco_points, _state.has_feature).contains("Eco Point"),
			"Full Draw waits for enough points")
	_state.set_percent(50.0)
	_check(_state.ocean_number == 1 and _state.buy_skill(draw) and _state.skills.spent() == 41,
			"Ocean 1 milestones fund the entire Full Draw path by halfway")
	_continue()
	_check(_state.ocean_number == 1 and _state.skills.is_owned(draw.id), "Continue keeps Full Draw in Ocean 1")


func _buy_stops() -> void:
	_state.add_eco_points(144)
	for id: StringName in EXTRA_STOPS:
		var stop: SkillNodeDef = _chart.find(id)
		var before: float = _state.progress.stat(stop.stat, 1.0)
		_check(_state.buy_skill(stop) and not _state.buy_skill(stop), "buy %s exactly once in Ocean 1" % stop.id)
		_check(_state.progress.stat(stop.stat, 1.0) > before, "%s improves its live stat" % stop.id)
	_check(_state.eco_points == 0, "eight extra stops cost 144 Eco Points")


func _test_shop_pad(pump: UpgradeDef) -> void:
	InputDefaults.using_pad = true
	var screen: Node = load("res://scripts/ui/ShopScreen.gd").new()
	root.add_child(screen)
	screen.setup(_shop, load("res://data/late_game.tres"))
	# At the largest UI scale the shop has 1280 x 720 logical pixels.
	screen._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen._root.size = Vector2(1280.0, 720.0)
	screen.open()
	await process_frame
	screen.pad_navigate(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	_check(screen._tab == 7, "left from Tools opens the Fleet preview")
	screen.pad_navigate(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	_check(screen._tab == UpgradeDef.Category.OCEAN_PLUS and screen._cards.size() == 12,
			"left from Fleet opens Ocean+ with the next ocean's previews")
	var panel: Control = screen._panel
	var min_width: float = panel.get_combined_minimum_size().x
	_check(min_width <= 1256.0 and screen._grid.columns == 3, "Ocean+ fits at 150%% (need %.0f px)" % min_width)
	var coins: float = _state.coins
	screen.pad_navigate(JOY_BUTTON_DPAD_DOWN)
	_check(screen._pad_hint().contains("Channel Cutter"), "second row offers the cutter by controller")
	screen.pad_navigate(JOY_BUTTON_DPAD_DOWN)
	screen.pad_navigate(JOY_BUTTON_A)
	_check(_state.coins == coins and screen._pad_hint().contains("Ocean 3"),
			"a locked refit explains the next ocean and spends nothing")
	screen.pad_navigate(JOY_BUTTON_DPAD_UP)
	screen.pad_navigate(JOY_BUTTON_DPAD_UP)
	screen.pad_navigate(JOY_BUTTON_A)
	_check(_state.progress.level(pump.id) == 1 and _state.coins == coins - pump.base_cost,
			"controller buys the selected refit once")
	screen.pad_navigate(JOY_BUTTON_RIGHT_SHOULDER)
	_check(screen._tab == 7, "right from Ocean+ returns to Fleet")
	screen.pad_navigate(JOY_BUTTON_RIGHT_SHOULDER)
	_check(screen._tab == UpgradeDef.Category.TOOLS, "right from Fleet wraps to Tools")
	var hands: Object = screen._cards.back()
	_check(hands.upgrade.grants_tool == _shop.starting_tool and not hands.buy.visible and hands.equip_row.visible,
			"displaced Bare Hands can always be equipped, never purchased")
	var wallet: float = _state.coins
	_check(_state.buy(hands.upgrade, Progress.BUY_MAX) == 0, "checkout rejects the equip-only card")
	screen._pad_select(hands.equip_row.get_child(2))
	screen.pad_navigate(JOY_BUTTON_A)
	_check(_state.coins == wallet and _state.progress.slot_of(_shop.starting_tool.id) == 1
			and not _state.progress.levels.has(_shop.starting_tool.id), "controller re-equips hands without a receipt")
	screen.close()
	screen.queue_free()
	InputDefaults.using_pad = false
	await process_frame


## Minimal valid voyage with one piece left. Use the game's Continue path,
## including its order of replacing the shop, chart and ocean counter.
func _continue() -> void:
	var saves: Node = root.get_node(^"SaveSystem")
	var p: Progress = _state.progress
	var rules: BalanceDef = _state.ocean_balance(load("res://data/balance.tres"), _state.ocean_number, _state.ocean_seed)
	var cells: int = rules.grid_size * rules.grid_size
	var overrides := PackedByteArray()
	overrides.resize(cells * TrashField.SLOTS)
	overrides.fill(TrashField.NO_OVERRIDE)
	var data: Dictionary = {
		"save_version": Save.SAVE_VERSION, "size": rules.grid_size, "ocean_seed": _state.ocean_seed,
		"total": 1, "removed": 0, "lucky": Vector2i(-1, -1), "overrides": overrides,
		"runs": PackedInt32Array([1, 1, cells - 1, 0]), "levels": p.levels.duplicate(),
		"slots": p.saved_slots(), "active_slot": p.active_slot, "skills": _state.skills.owned.keys(),
		"fleet": _state.fleet.snapshot(),
		"timestamp": 0.0, "day": 0.0, "bulk_value": 0.0, "lump_coins": 0.0, "grinder": 0,
		"whirlpool": 0, "bulk_pieces": 0, "lump_pieces": 0, "reached": 0, "offline": {},
		"changing_boat": false, "pose": Vector3.ZERO, "tips": [], "times": {},
		"hold": PackedInt32Array(), "queue": PackedInt32Array(), "bags": PackedInt32Array(),
		"hold_combo": PackedFloat32Array(), "queue_combo": PackedFloat32Array(),
	}
	for key: StringName in saves.COUNTERS + saves.TOTALS:
		data[key] = _state.get(key)
	_reset()
	_check(saves.call(&"_restore_progress", data), "existing voyage format loads")
