extends SceneTree
## godot --headless --path . --script res://tests/test_ocean_goals.gd
## Buy refits and chart stops, then Continue from memory. No player files.

const Save = preload("res://scripts/resources/VoyageSave.gd")
const OCEAN_FOUR_REFITS: Array[StringName] = [&"pump_charter", &"fleet_charter", &"salvo_charter"]
## Test the price and effect of each expansion purchase independently of its tab.
const RIG_TOOLS: Array[StringName] = [
	&"storm_coil", &"fan_nozzle", &"magnet_throw", &"arc_reach", &"cut_length", &"arc_load",
	&"vortex_cast", &"arc_charge", &"cut_recovery", &"crane_reel", &"laser_echo",
]
const RIG_BOAT: Array[StringName] = [&"bow_breaker", &"bow_range", &"bow_reload"]
const RIG_AUTOMATION: Array[StringName] = [
	&"auto_echo", &"echo_limit", &"echo_cooldown", &"belt_batch", &"drone_dispatch", &"boom_reach",
]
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
	_test_shop_pages()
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
	_test_refit_limits()
	await _test_rig()
	_reset()
	for id: StringName in OCEAN_FOUR_REFITS:
		_check(_state.progress.level(id) == 0 and _state.progress.stat(_shop.find(id).stat, 1.0) == 1.0,
				"New Game clears %s and its bonus" % id)
	_check(not _state.progress.owns_tool(&"channel_cutter") and not _state.progress.owns_tool(&"wake_net"),
			"New Game clears Ocean+ gear")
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
	for ocean: int in range(2, 7):
		_state.set_percent(100.0)
		_check_locks(ocean)
		_check(_state.start_new_ocean(), "start Ocean %d" % ocean)
		var p: Progress = _state.progress
		var cost: float = 0.0
		for u: UpgradeDef in _shop.upgrades:
			if u.requires_ocean != ocean or u.id in OCEAN_FOUR_REFITS or u.id in RIG_TOOLS \
					or u.id in RIG_BOAT or u.id in RIG_AUTOMATION:
				continue
			# Crew and other original gear have their own tests.
			if u.id in [&"relay_crew", &"storm_eye", &"solar_lens"]:
				continue
			var bill: float = Progress.price(u, 0, u.max_level, _state.pace)
			var before: float = _state.coins
			_check(_state.buy(u, Progress.BUY_MAX) == u.max_level and _state.coins == before - bill,
					"exact payment for %s" % u.id)
			cost += bill
		_check(p.slot_of(&"channel_cutter") >= 0 and p.slot_of(&"wake_net") < 0, "only cutter needs a slot")
		if ocean == 4:
			var wallet: float = _state.coins
			await _buy_ocean_four(1)
			_check(not _state.start_new_ocean(), "an unfinished ocean cannot be skipped")
			_check_refits(1)
			_continue()
			_check_refits(1)
			await _buy_ocean_four(Progress.BUY_MAX)
			cost += wallet - _state.coins
		print("  Ocean %d permanent purchases in this run: %.0f" % [ocean, cost])
		if ocean < 4:
			continue
		_check_refits(3)
		var balance: float = _state.coins
		_continue()
		p = _state.progress
		_check(_state.coins == balance and p.ocean_number == ocean, "Continue keeps Ocean %d and its balance" % ocean)
		_check_refits(3)
		_check(p.owns_tool(&"wake_net") and p.slot_of(&"channel_cutter") >= 0, "Continue restores tools")
		if ocean == 5:
			_check(p.stat(echo.stat, 0.0) == 500.0 and is_equal_approx(p.stat(&"early_sonar", 0.0), 0.08),
					"Ocean 5 doubles Echo and unlocks Sonar earlier")
			var bad: Dictionary = {"levels": p.levels.duplicate(), "ocean_number": ocean,
					"slots": p.saved_slots(), "active_slot": p.active_slot}
			bad.levels[&"pump_charter"] = 4
			_check(Save.unpack_progress(bad, _shop) == null, "a fourth refit level invalidates the receipt")


## A full set of upgrades must not silently lose a rack or run into
## the per-frame vacuum limit even on a 30 fps machine.
func _test_refit_limits() -> void:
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
			_check(target != Vector2.INF, "maxed charges leave a target for rack %d on side %s" % [rack, side])
			chosen.append(target)
	var hose := CleanupTool.create(p.tool_of_kind(&"vacuum"), p)
	var feel := load("res://data/feel.tres") as FeelDef
	_check(hose.suction_rate() <= float(feel.vacuum_max_per_frame * 30), "maxed pump fits the 30 fps budget")


## Buy all three together, then swap input methods for the remaining two
## levels after Continue. The ocean's payout bonus never changes these bills.
func _buy_ocean_four(want: int) -> void:
	InputDefaults.using_pad = true
	var screen: Node = load("res://scripts/ui/ShopScreen.gd").new()
	root.add_child(screen)
	screen.setup(_shop, load("res://data/late_game.tres"))
	screen.open()
	await process_frame
	if want == Progress.BUY_MAX:
		screen.pad_navigate(JOY_BUTTON_X) # x10
		screen.pad_navigate(JOY_BUTTON_X) # MAX
	_check(screen._want == want, "shop selects the requested amount")
	var p: Progress = _state.progress
	var old: int = 0 if want == 1 else 1
	var count: int = 1 if want == 1 else 2
	for id: StringName in OCEAN_FOUR_REFITS:
		var u: UpgradeDef = _shop.find(id)
		screen.show_tab(UpgradeDef.Category.TOOLS if id == &"pump_charter" else UpgradeDef.Category.AUTOMATION)
		await process_frame
		var button: Button = null
		for card: Object in screen._cards:
			if card.upgrade == u:
				button = card.buy
				break
		_check(button != null and button.is_visible_in_tree(), "%s has a buy button in Ocean 4" % id)
		if button == null:
			continue
		var wallet: float = _state.coins
		var short: float = Progress.price(u, old, 1, _state.pace) - 1.0
		_state.coins = short
		screen._refresh_all()
		_check(button.disabled and _state.buy(u, want) == 0 and p.level(id) == old and _state.coins == short,
				"one coin short cannot buy %s" % id)
		var bill: float = Progress.price(u, old, count, _state.pace)
		if want == Progress.BUY_MAX:
			_check(p.plan(u, want, bill - 1.0, _state.pace).x == 1.0, "MAX only quotes affordable levels for %s" % id)
		# Leave enough for all three on x1 to catch a double purchase.
		# On MAX offer exactly the cost of the two remaining levels.
		_state.coins = wallet if want == 1 else bill
		screen._refresh_all()
		_check(not button.disabled, "enough coins enable %s" % id)
		var use_pad: bool = id != &"fleet_charter" if want == 1 else id == &"fleet_charter"
		if use_pad:
			screen._pad_select(button)
			screen.pad_navigate(JOY_BUTTON_A)
		else:
			button.pressed.emit()
		var left: float = wallet - bill if want == 1 else 0.0
		_check(not screen.has_node(^"StoryDialog") and p.level(id) == old + count and _state.coins == left,
				"one press buys %d level(s) of %s for exactly %.0f coins" % [count, id, bill])
		if want == Progress.BUY_MAX:
			_state.coins += wallet - bill
	screen.close()
	screen.queue_free()
	InputDefaults.using_pad = false
	await process_frame


func _check_refits(level: int) -> void:
	var p: Progress = _state.progress
	var earlier: Array[StringName] = [&"riptide_pump", &"cargo_wings", &"broadside"]
	var gear: Array[StringName] = [&"vacuum_hose", &"cleaner_drones", &"depth_charges"]
	for i: int in OCEAN_FOUR_REFITS.size():
		var u: UpgradeDef = _shop.find(OCEAN_FOUR_REFITS[i])
		if level == 1:
			_check(u.requires_ocean == 4 and u.requires == gear[i] and u.max_level == 3
					and u.base_cost == 12000000.0 and u.growth == 1.35, "%s keeps its unlock, levels and prices" % u.id)
			var step: float = 0.25 if u.id == &"fleet_charter" else 0.2
			_check(is_equal_approx(u.value_at(1), 1.0 + step) and is_equal_approx(u.value_at(2), 1.0 + 1.5 * step)
					and is_equal_approx(u.value_at(3), 1.0 + 1.75 * step), "%s keeps its diminishing bonuses" % u.id)
		var tool := CleanupTool.create(_shop.find(gear[i]).grants_tool, p)
		var expected: float = _shop.find(earlier[i]).value_at(3) * u.value_at(level)
		_check(p.level(u.id) == level and is_equal_approx(tool.size_multiplier(), expected),
				"Ocean %d: %s level %d stacks once with %s" % [p.ocean_number, u.id, level, earlier[i]])
		_check(p.is_finished(u) == (level == 3), "%s is finished only at level 3" % u.id)
		if level == 3:
			var wallet: float = _state.coins
			_check(_state.buy(u, 1) == 0 and _state.coins == wallet, "cannot buy a fourth level of %s" % u.id)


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


## Buy every Rig card at its first opportunity, using the same prices as the
## shop. Level zero must never change a tool on an older voyage.
func _test_rig() -> void:
	_reset()
	_state.ocean_number = 2
	var p: Progress = _state.progress
	var cards: Array[UpgradeDef] = []
	for tab: int in [UpgradeDef.Category.TOOLS, UpgradeDef.Category.BOAT, UpgradeDef.Category.AUTOMATION]:
		var expected: Array[StringName] = RIG_TOOLS
		if tab == UpgradeDef.Category.BOAT:
			expected = RIG_BOAT
		elif tab == UpgradeDef.Category.AUTOMATION:
			expected = RIG_AUTOMATION
		var page: Array[UpgradeDef] = _shop.page(tab, 10)
		for id: StringName in expected:
			var u: UpgradeDef = _shop.find(id)
			_check(page.has(u), "%s is on its equipment tab" % id)
			cards.append(u)
			p.ocean_number = u.requires_ocean
			_check(not p.is_unlocked(u, 100.0), "%s needs its actual gear" % u.id)
			_check(p.stat(u.stat, -1.0) == u.value_at(0), "%s starts at level zero" % u.id)
	p.ocean_number = 2
	for id: StringName in [&"horizon", &"vacuum_hose", &"channel_cutter", &"magnet_pulse", &"orbital_laser",
			&"whirlpool_generator", &"claw_crane", &"conveyor_belt", &"sweeper_booms", &"cleaner_drones", &"echo_salvage"]:
		_state.grant(_shop.find(id), 1)
	var bar: PackedStringArray = p.saved_slots()
	var hose := CleanupTool.create(p.tool_of_kind(&"vacuum"), p)
	var cutter := CleanupTool.create(p.tool_of_kind(&"cutter"), p)
	var magnet := CleanupTool.create(p.tool_of_kind(&"magnet"), p)
	var vortex := CleanupTool.create(p.tool_of_kind(&"whirlpool"), p)
	var starting_load: int = cutter.max_pieces()
	var levels: int = 0
	var total: float = 0.0
	for ocean: int in range(3, 11):
		_state.set_percent(100.0)
		_check_locks(ocean)
		_check(_state.start_new_ocean(), "advance to Rig ocean %d" % ocean)
		var cost: float = 0.0
		for u: UpgradeDef in cards:
			if u.requires_ocean != ocean:
				continue
			_state.coins = u.base_cost - 1.0
			_check(_state.buy(u, Progress.BUY_MAX) == 0 and _state.coins == u.base_cost - 1.0,
					"%s rejects a short purse" % u.id)
			var bill: float = Progress.price(u, 0, u.max_level, _state.pace)
			_state.coins = bill
			_check(_state.buy(u, Progress.BUY_MAX) == u.max_level and _state.coins == 0.0,
					"%s exact MAX checkout" % u.id)
			_check(is_equal_approx(p.stat(u.stat, -1.0), u.value_at(u.max_level)), "%s live effect" % u.id)
			cost += bill
			levels += u.max_level
		print("  Rig Ocean %d: %.2f" % [ocean, cost])
		total += cost
	_check(cards.size() == 20 and levels == 101, "all twenty cards ready")
	print("Rig: %d cards, %d levels, %.2f coins" % [cards.size(), levels, total])
	_check(is_equal_approx(rad_to_deg(hose.cone_half_angle()), 53.0), "fan adds 25 degrees each side")
	_check(magnet.reach() == magnet.def.reach + 36.0 and vortex.reach() == vortex.def.reach + 72.0,
			"both aiming upgrades reach across the gap")
	_check(cutter.reach() == cutter.def.reach + 60.0 and cutter.max_pieces() > starting_load,
			"longer cutter carries more")
	_continue()
	_state.set_percent(100.0)
	_check(_state.start_new_ocean() and _state.progress.saved_slots() == bar, "Ocean 11 keeps every hotbar slot")
	for u: UpgradeDef in cards:
		_check(_state.progress.is_maxed(u), "Continue and New Ocean+ keep %s" % u.id)
	await _rig_pad()


func _rig_pad() -> void:
	_reset()
	_state.ocean_number = 10
	_state.grant(_shop.find(&"vacuum_hose"), 1)
	_state.add_coins(15000000000.0)
	InputDefaults.using_pad = true
	var screen: Node = load("res://scripts/ui/ShopScreen.gd").new()
	root.add_child(screen)
	screen.setup(_shop, load("res://data/late_game.tres"))
	screen._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen._root.size = Vector2(1280.0, 720.0)
	screen.open()
	await process_frame
	screen.pad_navigate(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	_check(screen._tab_buttons.size() == 6 and screen._tab == UpgradeDef.Category.CREW, "Ocean 10 wraps to Crew")
	screen.pad_navigate(JOY_BUTTON_RIGHT_SHOULDER)
	await process_frame
	var width: float = screen._panel.get_combined_minimum_size().x
	_check(width <= 1256.0 and screen._grid.columns == 3, "Tools fits at 150%% (need %.0f px)" % width)
	_check(screen._cards[0].upgrade.id == &"channel_cutter", "new Hot Swap puts the Cutter group first")
	for card: Object in screen._cards:
		if card.upgrade.id == &"storm_coil":
			screen._pad_select(card.buy)
	_check(screen._pad_hint().contains("Storm Coil"), "controller finds the coil in Tools")
	screen.pad_navigate(JOY_BUTTON_A)
	_check(_state.progress.level(&"storm_coil") == 1, "one controller press buys the coil")
	screen.close()
	screen.queue_free()
	InputDefaults.using_pad = false
	await process_frame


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


## Every purchase has one home. Keep distant unlocks out of sight and
## give the first voyage the same shopping list as before New Ocean+.
func _test_shop_pages() -> void:
	_check(UpgradeDef.Category.size() == 6, "same six shop tabs for the whole voyage")
	for ocean: int in range(1, 12):
		var shown: Array[UpgradeDef] = []
		for tab: int in UpgradeDef.Category.size():
			shown.append_array(_shop.page(tab, ocean))
		var last: int = 1 if ocean == 1 else ocean + 1
		for u: UpgradeDef in _shop.upgrades:
			_check(shown.count(u) == int(u.requires_ocean <= last), "Ocean %d: %s shown once or still hidden" % [ocean, u.id])
	var tools: Array[UpgradeDef] = _shop.page(UpgradeDef.Category.TOOLS, 5)
	var automation: Array[UpgradeDef] = _shop.page(UpgradeDef.Category.AUTOMATION, 5)
	_check(tools.has(_shop.find(&"channel_cutter")) and tools.has(_shop.find(&"pump_charter")), "aimed gear in Tools")
	for id: StringName in [&"wake_net", &"wing_booms", &"echo_array", &"early_sonar", &"fleet_charter", &"salvo_charter"]:
		_check(automation.has(_shop.find(id)), "%s in Automation" % id)
	_check(_shop.page(UpgradeDef.Category.CREW, 3).has(_shop.find(&"relay_crew")), "Relay Crew in Crew")
	var cutter: int = tools.find(_shop.find(&"channel_cutter"))
	_check(tools[cutter + 1].id == &"cutter_size" and tools[cutter + 2].id == &"cutter_reload", "Cutter gear stays together")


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
	_check(screen._tab_buttons.size() == 6 and screen._tab == UpgradeDef.Category.CREW,
			"left from Tools wraps to Crew on later voyages")
	var panel: Control = screen._panel
	var min_width: float = panel.get_combined_minimum_size().x
	_check(min_width <= 1256.0 and screen._grid.columns == 3, "shop fits at 150%% (need %.0f px)" % min_width)
	var coins: float = _state.coins
	for card: Object in screen._cards:
		if card.upgrade.id == &"relay_crew":
			screen._pad_select(screen._pad_card_target(card))
	screen.pad_navigate(JOY_BUTTON_A)
	_check(_state.coins == coins and screen._pad_hint().contains("Ocean 3"),
			"a locked crew refit explains the next ocean and spends nothing")
	screen.pad_navigate(JOY_BUTTON_RIGHT_SHOULDER)
	_check(screen._tab == UpgradeDef.Category.TOOLS, "right from Crew wraps to Tools")
	for card: Object in screen._cards:
		if card.upgrade == pump:
			screen._pad_select(screen._pad_card_target(card))
	screen.pad_navigate(JOY_BUTTON_A)
	_check(_state.progress.level(pump.id) == 1 and _state.coins == coins - pump.base_cost,
			"controller buys the selected refit once")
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
