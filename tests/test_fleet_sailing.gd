extends SceneTree
## godot --headless --path . --script res://tests/test_fleet_sailing.gd
## Step real ships, flagship tools and Recycler separately. This lets us check
## exactly who took each piece, including before the first coin is paid.

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const DT: float = 1.0 / 60.0
var _game: Node
var _world: Node
var _fleet: Node3D
var _book: FleetLog
var _field: TrashField
var _recycler: Node
var _hauls: Dictionary[StringName, int] = {}
var _failed: int = 0
var _largest_take: int = 0
var _earned: float = 0.0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _record(_where: Vector3, pieces: int, source: StringName) -> void:
	_hauls[source] = _hauls.get(source, 0) + pieces


func _run() -> void:
	quit(1) # A script error must not look like success.
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on() \
			or root.get_node(^"SaveSystem").enabled():
		printerr("Run this isolated test with --headless.")
		return
	_game = root.get_node(^"GameState")
	_world = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	# Use the New Ocean+ entry point, but seed the empty sea ourselves below.
	_world.fresh_ocean = true
	_world.balance = _world.balance.duplicate()
	_world.balance.grid_size = 128
	_world.balance.min_per_cell = 0
	_world.balance.total_trash = 0
	_world.balance.lucky_duck_distance = 0.0
	_world.late_game = _world.late_game.duplicate()
	_world.late_game.pieces_per_frame = 8 # Stretch the competing shots across several fleet sweeps.
	var shop: ShopDef = _world.shop
	_game.reset_progress(_world.balance, shop, _world.skill_tree, _world.milestones_def)
	_game.ocean_number = 5
	_game.ocean_grid_size = _world.balance.grid_size
	for id: StringName in [&"horizon", &"channel_cutter", &"orbital_laser"]:
		_game.grant(shop.find(id), 1)
	root.add_child(_world)
	_world.start_playing(false)
	_field = _world.field
	_recycler = _world.recycler
	_fleet = _world.fleet
	_book = _game.fleet
	root.get_node(^"EventBus").connect(&"bulk_collected", _record)
	_game.add_coins(1_000_000_000.0)
	_check(not _game.buy_fleet(0, FleetLog.Part.HULL), "No commissioning from the deck")
	_world.shop_screen.open()
	for i: int in 2:
		var wallet: float = _game.coins
		var price: float = _book.price(i, FleetLog.Part.HULL, _game.pace)
		_check(_game.buy_fleet(i, FleetLog.Part.HULL) and _game.coins == wallet - price,
				"Launch ship %d for the quoted price" % i)
	if _book.count() != 2:
		return
	_game.add_coins(-_game.coins) # Count the tiny payouts from zero, not against a billion.
	_tick(180)
	_check(_field.remaining == 0 and _fleet.targets[0] == Vector2.INF and _fleet.targets[1] == Vector2.INF
			and _hauls.is_empty() and _recycler.waiting() == 0, "No targets or earnings on empty water")
	if not _sparse_orders() or not _shared_bank(shop):
		return
	_check(_largest_take > 0 and _largest_take <= FleetLog.RULES.take_budget,
			"Both ships share the fleet's per-tick catch limit")
	print("Fleet sailing: %s, landed %s, largest tick %d, %d failed" % [
			_hauls, _fleet.landed, _largest_take, _failed])
	quit(1 if _failed > 0 else 0)


func _tick(frames: int) -> void:
	for frame: int in frames:
		var before: int = _field.remaining
		_fleet.call(&"_physics_process", DT)
		_largest_take = maxi(_largest_take, before - _field.remaining)
		_field.clear_dirty() # Acknowledge changes as the renderer normally would.


func _sparse_orders() -> bool:
	var nw: int = _field.index_of(_field.world_to_cell(-52, -49))
	var se: int = _field.index_of(_field.world_to_cell(50, 47))
	_field.add_piece(nw, 0)
	var hover := Vector2i(se, _field.add_piece(se, 1))
	var pending := Vector2i(se, _field.add_piece(se, 0))
	_field.add_piece(se + 1, 1)
	_check(_game.order_fleet(0, FleetLog.Order.NORTH_WEST) and _game.order_fleet(1, FleetLog.Order.DOCK),
			"Send only the Dinghy northwest")
	var combo: Combo = _game.combo
	combo.add(10.0)
	var start: Vector2 = _fleet.positions[0]
	var goal: Vector2 = _field.cell_center(_field.cell_of_index(nw))
	for frame: int in 600:
		_tick(1)
		if _fleet.targets[0] != Vector2.INF:
			break
	var target: Vector2 = _fleet.targets[0]
	_check(_fleet.can_process() and _fleet.is_physics_processing() and _fleet.active(0)
			and not _fleet.active(1) and target.distance_to(goal) < _field.cell_size,
			"A lone piece far from the flagship becomes the active ship's target")
	_tick(60)
	var at: Vector2 = _fleet.positions[0]
	_check(at.distance_to(goal) < start.distance_to(goal) and _field.remaining == 4,
			"The ship sails toward its target in the shop instead of collecting remotely")
	var visible_hull: bool = false
	for child: Node in _fleet.get_children():
		var hull := child.get_node_or_null(^"Hull") as MeshInstance3D
		if hull != null and hull.is_visible_in_tree() and hull.mesh != null:
			var pos: Vector3 = hull.global_position
			if Vector2(pos.x, pos.z).is_equal_approx(at):
				visible_hull = true
	_check(visible_hull, "A real hull follows the Dinghy's map position")
	var menu: Node = load("res://scripts/ui/SettingsMenu.gd").new()
	root.add_child(menu)
	menu.open()
	_check(paused and not _fleet.can_process() and not _game.order_fleet(0, FleetLog.Order.AUTO),
			"Settings pause fleet processing and block shop orders")
	_tick(120)
	_check(_fleet.positions[0] == at and _field.remaining == 4, "Paused ships neither sail nor collect")
	menu.close()
	_tick(2400)
	_check(_world.shop_screen.is_open() and _field.count[nw] == 0 and _field.remaining == 3
			and _fleet.landed[0] == 1 and _fleet.landed[1] == 0, "Northwest only, even after the sector empties")
	_check(_game.order_fleet(0, FleetLog.Order.DOCK) and _game.order_fleet(1, FleetLog.Order.STRAYS),
			"Recall the Skiff for stray patrol")
	_world.shop_screen.close()
	var player: Node = _world.player_control
	player._hovered = hover
	player._pending.append(pending)
	_tick(1200)
	_check(_field.remaining == 2 and _field.is_slot_alive(se, hover.y) and _field.is_slot_alive(se, pending.y),
			"The Skiff leaves both the captain's aim and a swing in progress alone")
	player._hovered = Vector2i(-1, -1)
	player._pending.clear()
	_tick(600)
	_check(_field.remaining == 0 and _fleet.landed[0] == 1 and _fleet.landed[1] == 3
			and _fleet.landed == _book.catches and _hauls.get(&"fleet", 0) == 4,
			"Released pieces become eligible; only the ship that landed each piece gets credit")
	_check(combo.count == 10.0 and _game.hold.is_empty(), "Fleet work doesn't build combo or visit the hold")
	var value: float = 2.0 * (_field.types[0].value + _field.types[1].value)
	_pay(4, value)
	return true


func _shared_bank(shop: ShopDef) -> bool:
	# Every can is in the Cutter's lane. The laser also covers its far end.
	for x: int in range(22, 30):
		for z: int in range(-2, 2):
			var cell: int = _field.index_of(_field.world_to_cell(x, z))
			for slot: int in TrashField.SLOTS:
				_field.add_piece(cell, 1)
	var count: int = _field.remaining
	var prior: int = _hauls.get(&"fleet", 0)
	_world.shop_screen.open()
	_check(_game.order_fleet(0, FleetLog.Order.AUTO) and _game.order_fleet(1, FleetLog.Order.DENSE),
			"Both ships redeploy after the sea refills")
	_world.shop_screen.close()
	var multiplier: float = _game.combo.add(100.0) # Cap the captain's bonus before either shot.
	for frame: int in 1800:
		_tick(1)
		if _field.remaining < count:
			break
	var at_launch: int = _field.remaining
	var big: Node = _world.big_tools
	var cutter := CleanupTool.create(shop.find(&"channel_cutter").grants_tool, _game.progress)
	var laser := CleanupTool.create(shop.find(&"orbital_laser").grants_tool, _game.progress)
	_check(big.fire_cutter(Vector2.ZERO, Vector2(40, 0), cutter)
			and big.fire(&"laser", Vector3(29, 0, 0), laser.area_radius(), laser.max_pieces()),
			"Both flagship tools launch into a patch already being swept")
	for frame: int in 360:
		_tick(1)
		big.call(&"_process", DT)
	var ships: int = _hauls.get(&"fleet", 0) - prior
	var cut: int = _hauls.get(&"cutter", 0)
	var zap: int = _hauls.get(&"laser", 0)
	_check(ships > count - at_launch and cut > 0 and zap > 0 and ships + cut + zap == count,
			"Fleet, laser and Cutter all win pieces after launch, with no missing or repeated hauls")
	_check(_field.remaining == 0 and not big.is_busy(&"laser") and not big.is_busy(&"cutter")
			and _book.catches == _fleet.landed and _fleet.landed[0] + _fleet.landed[1] == prior + ships,
			"The fleet never claims flagship catches or keeps working an empty bank")
	_pay(count, _field.types[1].value * (ships + (cut + zap) * multiplier))
	return true


func _pay(count: int, value: float) -> void:
	_check(is_equal_approx(_game.coins, _earned), "The fleet never mints coins outside the Recycler")
	_check(_game.pieces_collected == _field.removed and _game.pieces_recycled == _field.removed - count
			and _recycler.bulk_pieces == count and is_equal_approx(_recycler.bulk_value, value),
			"One Recycler entry per real removal; only the captain's tools earn combo pay")
	for frame: int in 360:
		_recycler.call(&"_physics_process", DT)
	_earned += value * _recycler.value_multiplier()
	_check(_recycler.waiting() == 0 and _game.pieces_recycled == _field.removed
			and is_equal_approx(_game.coins, _earned),
			"The Recycler pays each piece once with the Ocean 5 bonus")
