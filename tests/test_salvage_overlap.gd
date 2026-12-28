extends SceneTree
## godot --headless --path . --script res://tests/test_salvage_overlap.gd
## Every piece Echo or the Wake Net finds is already in the Cutter's planned lane.

const DT: float = 1.0 / 60.0
var _hauls: Dictionary[StringName, int] = {}
var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _record(_where: Vector3, pieces: int, source: StringName) -> void:
	_hauls[source] = _hauls.get(source, 0) + pieces


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	quit(1) # A script error must not look like success.
	if DisplayServer.get_name() != "headless" or root.get_node(^"Settings").persist:
		return
	var game: Node = root.get_node(^"GameState")
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	# Keep the map small but large enough for Sonar to unlock with the strip left.
	world.balance = world.balance.duplicate()
	world.balance.grid_size = 128
	world.balance.total_trash = 110000
	# Make the ping last long enough for a net pull and the first Cutter rows.
	world.late_game = world.late_game.duplicate()
	world.late_game.pieces_per_frame = 32
	root.add_child(world)
	world.start_playing(false)
	var field: TrashField = world.field
	field.clear_nearest(Vector2.ZERO, field.total_trash, field.size)
	var shop: ShopDef = world.shop
	game.ocean_number = 5
	game.grant(shop.find(&"eco_clipper"), 1)
	world.showcase.skip()
	for id: StringName in [&"channel_cutter", &"echo_salvage", &"echo_array", &"wake_net"]:
		game.grant(shop.find(id), shop.find(id).max_level)
	var boat: Node3D = world.boat_node()
	boat.read_input = false
	boat.throttle = 1.0
	boat.velocity = Vector2.UP * 2.0
	var wake: Node = world.wake_net

	# Two types in a dense strip beside the stern. Cap the combo so the
	# expected payout is independent of which tool wins each piece.
	var value: float = 0.0
	for z: int in range(5, 26):
		for x: int in range(3, 6):
			var cell: int = field.index_of(field.world_to_cell(x, z))
			for slot: int in TrashField.SLOTS:
				field.add_piece(cell, slot % 2)
				value += field.types[slot % 2].value
	field.clear_dirty()
	var count: int = field.remaining
	var combo: Combo = game.combo
	value *= combo.add(100.0)
	var cutter := CleanupTool.create(shop.find(&"channel_cutter").grants_tool, game.progress)
	var big: Node = world.big_tools
	var sonar: Node = world.sonar
	var recycler: Node = world.recycler
	root.get_node(^"EventBus").connect(&"bulk_collected", _record)
	_check(big.fire_cutter(Vector2.ZERO, Vector2(0, 32), cutter) and sonar.ping(), "Both jobs launched")
	for frame: int in 120:
		boat.call(&"_physics_process", DT)
		wake.call(&"_physics_process", DT)
		big.call(&"_process", DT)
		sonar.call(&"_process", DT)
		field.clear_dirty() # Acknowledge removals as the renderer normally would.
	var echo: int = _hauls.get(&"echo_salvage", 0)
	var net: int = _hauls.get(&"wake_net", 0)
	var cut: int = _hauls.get(&"cutter", 0)
	_check(echo == 500 and net > 0 and cut > 0 and net + echo + cut == count, "Each pickup reported once")
	_check(field.remaining == 0 and not big.is_busy(&"cutter") and game.pieces_collected == count,
			"All planned cells emptied without duplicate credit")
	_check(recycler.bulk_pieces == count and is_equal_approx(recycler.bulk_value, value), "Exactly one haul per piece")
	for frame: int in 360:
		recycler.call(&"_physics_process", DT)
	_check(game.pieces_recycled == count and is_equal_approx(game.coins, value * recycler.value_multiplier()),
			"Recycler pays each piece once, including the Ocean 5 bonus")
	print("Salvage overlap: %s, %d failed" % [_hauls, _failed])
	quit(1 if _failed > 0 else 0)
