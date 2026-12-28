extends SceneTree
## Run headless with --script res://tests/test_offline_income.gd -- --capture
## Works entirely in memory. No save files, real clock changes or world scene.

var _failures: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, description: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: " + description)
	else:
		print("PASS: " + description)


func _run() -> void:
	# Load only after the autoloads (including GameState) have entered the tree.
	var game: Node = root.get_node(^"GameState")
	var income := load("res://scripts/systems/OfflineIncome.gd") as GDScript
	var world_code := load("res://scripts/world/World.gd") as GDScript
	if not income.can_instantiate() or not world_code.can_instantiate():
		quit(1)
		return
	var world: Node = world_code.new()
	var balance := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	var chart := load("res://data/skill_tree.tres") as SkillTreeDef
	var rules := load("res://data/offline_income.tres") as Resource
	world.late_game = load("res://data/late_game.tres")
	world.perks_def = load("res://data/perks.tres")
	var field := TrashField.new()
	field.types = balance.trash_types.duplicate()
	field.remaining = balance.total_trash
	field.total_trash = balance.total_trash
	world.field = field
	game.reset_progress(balance, shop, chart)
	var p: Progress = game.progress
	p.apply(shop.find(&"trawler"), 1)
	p.apply(shop.find(&"cleaner_drones"), 1)
	_check(_rate(income, world) == 0.0, "Automation alone doesn't grant Night Shift")
	income.resume(world, {"coins_per_second": 1.0e30}, 60.0)
	_check(game.coins == 0.0, "An edited receipt can't unlock Night Shift")
	game.grant_skill(chart.find(&"night_shift"))
	var base: float = _rate(income, world)
	_check(base > 0.0, "Night Shift pays for Trawler drones")
	print("  Base drones, full shift: %s coins" % Economy.format_big(base * rules.max_hours * 3600.0))
	game.add_coins(1.0e8)
	p.apply(shop.find(&"orbital_laser"), 1)
	p.apply(shop.find(&"vacuum_hose"), 1)
	p.apply(shop.find(&"conveyor_belt"), 1)
	p.apply(shop.find(&"claw_crane"), 1)
	var jackpot := TrashType.new()
	jackpot.is_jackpot = true
	jackpot.value = 1.0e9
	field.types.append(jackpot)
	_check(_rate(income, world) == base, "Payout spikes, jackpots and manual tools don't inflate the rate")
	var receipt: Dictionary = income.snapshot(world)
	var before: float = game.coins
	for invalid: float in [-1.0, 0.0, NAN, INF]:
		income.resume(world, receipt, invalid)
	for bad: Variant in ["a", null, -1.0, NAN, INF]:
		income.resume(world, {"coins_per_second": bad}, 60.0)
	_check(game.coins == before, "Invalid times and malformed rates pay nothing")
	var cap: float = rules.max_hours * 3600.0
	income.resume(world, receipt, cap * 10.0)
	income.resume(world, receipt, cap * 10.0)
	_check(game.coins == before + floorf(cap * base), "Hours are capped and each receipt pays only once")
	_check(game.lifetime_coins == game.coins and game.eco_points == 0 and game.pieces_collected == 0
			and game.pieces_recycled == 0 and field.remaining == field.total_trash and field.removed == 0,
			"Only the wallet and lifetime coin total change")
	before = game.coins
	income.resume(world, {"coins_per_second": 1.0e30}, 60.0)
	_check(game.coins == before + floorf(60.0 * base), "Edited rate cannot exceed restored gear's output")
	p.apply(shop.find(&"black_hole_recycler"), 1)
	var drones: float = _rate(income, world)
	p.apply(shop.find(&"drone_count"), 1)
	_check(_rate(income, world) > drones, "More drones improve steady pay")
	drones = _rate(income, world)
	game.grant_skill(chart.find(&"crane_autopilot"))
	var crane: float = _rate(income, world)
	_check(crane > drones, "A crane needs its automation skill")
	p.apply(shop.find(&"depth_charges"), 1)
	var racks: float = _rate(income, world)
	_check(racks > crane, "Mounted depth charges contribute")
	p.apply(shop.find(&"eco_clipper"), 1)
	p.apply(shop.find(&"sweeper_booms"), 1)
	p.apply(shop.find(&"autopilot"), 1)
	_check(_rate(income, world) == racks, "Cruise Control doesn't keep booms fed")
	p.apply(shop.find(&"autopilot"), 1)
	var full: float = _rate(income, world)
	_check(full > racks, "Trash Seeker can run mounted booms")
	p.apply(shop.find(&"channel_cutter"), 1)
	_check(_rate(income, world) == full, "Channel Cutter needs the captain")
	p.apply(shop.find(&"wake_net"), 1)
	_check(_rate(income, world) > full, "Trash Seeker tows the Wake Net")
	full = _rate(income, world)
	game.ocean_number = 2
	_check(is_equal_approx(_rate(income, world), full * game.ocean_multiplier()), "New Ocean+ applies exactly once")
	game.ocean_number = 1
	p.recycler = shop.starting_recycler
	var limited: float = _rate(income, world)
	p.apply(shop.find(&"drone_count"), 1)
	_check(limited < full and _rate(income, world) == limited, "Collectors can't outrun the Recycler")
	field.remaining = 1
	_check(_rate(income, world) < limited, "A near-empty ocean slows the crew")
	field.remaining = 0
	_check(_rate(income, world) == 0.0, "Completed oceans don't pay")
	field.remaining = field.total_trash
	p.reset()
	_check(_rate(income, world) == 0.0, "Night Shift with no automatic gear earns nothing")
	p.apply(shop.find(&"cleaner_drones"), 1)
	_check(_rate(income, world) == 0.0, "A dinghy can't carry drones")
	p.reset()
	p.apply(shop.find(&"harbor_sentinel"), 1)
	p.apply(shop.find(&"black_hole_recycler"), 1)
	p.apply(shop.find(&"scoop_net"), 1)
	_check(_rate(income, world) == 0.0, "Empty crew stations don't work overnight")
	p.apply(shop.find(&"hire_crew"), 2)
	var pair: float = _rate(income, world)
	p.apply(shop.find(&"crew_speed"), 10)
	_check(pair > 0.0 and _rate(income, world) > pair, "Trained deckhands earn more on Night Shift")
	var trained: float = _rate(income, world)
	_check(CrewDef.assign(p, 1, &"net") and _rate(income, world) > trained,
			"Sharing the net with a second deckhand improves Night Shift")
	var shared: float = _rate(income, world)
	p.apply(shop.find(&"net_size"), 5)
	var larger: float = _rate(income, world)
	game.grant_skill(chart.find(&"magnetic_mesh"))
	_check(larger > shared and _rate(income, world) > larger,
			"Night Shift includes upgraded nets and their extra metal sweep")
	p.reset()
	_check(p.crew_tools.is_empty(), "A new game forgets crew assignments")
	world.free()
	_test_summary(game, rules.summary_seconds)
	quit(1 if _failures > 0 else 0)


func _test_summary(game: Node, lifetime: float) -> void:
	var popup := load("res://scripts/ui/OfflineSummary.gd") as GDScript
	var card: PanelContainer = popup.new(123.0, 7200.0, true, lifetime)
	game.set_state(game.State.BOOT)
	card._process(lifetime * 2.0)
	_check(not card.visible and not card.is_queued_for_deletion(), "A long splash never hides a reward")
	game.set_state(game.State.PLAYING)
	card._process(lifetime * 0.5)
	_check(card.visible and card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Summary appears without blocking play")
	game.set_state(game.State.SHOP)
	card._process(lifetime)
	_check(not card.visible and not card.is_queued_for_deletion(), "Menus pause the summary")
	game.set_state(game.State.PLAYING)
	card._process(lifetime)
	_check(card.is_queued_for_deletion(), "Summary expires on its own")
	card.free()


func _rate(income: GDScript, world: Node) -> float:
	var receipt: Dictionary = income.snapshot(world)
	return float(receipt.get("coins_per_second", 0.0))
