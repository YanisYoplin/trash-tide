extends SceneTree
## godot --headless --path . --script res://tests/test_storm_coil.gd
## Exercise the actual captain -> BigTools -> coil -> Recycler path on a tiny sea.

const DT: float = 1.0 / 60.0
var _failed: int = 0
var _reported: int = 0
var _field := TrashField.new()
var _coil: Node3D
var _late := LateGameDef.new()


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS: ", what)
	else:
		_failed += 1
		printerr("FAIL: ", what)


func _frames(count: int) -> void:
	for frame: int in count:
		_field.clear_dirty() # Acknowledge removals like the renderer.
		_coil.call(&"_process", DT)
		if _field.pending_removed.size() > _late.pieces_per_frame:
			_check(false, "Exceeded the shared budget on frame %d" % frame)
			return


func _patch(x: int, z: int, pieces: int, ty: int = 0) -> void:
	var start: int = _field.index_of(_field.world_to_cell(x, z))
	for k: int in pieces:
		# Four by three cells fit in one strike even from a corner.
		var index: int = start + k % 4 + _field.size * ((k >> 2) % 3)
		_field.add_piece(index, ty)


func _run() -> void:
	quit(1) # A script error must not look like success.
	var game: Node = root.get_node(^"GameState")
	var shop := load("res://data/shop.tres") as ShopDef
	var balance := load("res://data/balance.tres").duplicate() as BalanceDef
	balance.grid_size = 128
	balance.total_trash = 8000
	balance.min_per_cell = 0
	balance.lucky_duck_distance = 0.0
	_field.generate(balance)
	_field.clear_nearest(Vector2.ZERO, _field.total_trash, _field.size)
	_field.clear_dirty()
	game.reset_progress(balance, shop)
	game.set_state(game.State.PLAYING)
	var progress: Progress = game.progress
	var combo: Combo = game.combo
	var mult: float = combo.add(3.0)
	var big: Node3D = load("res://scripts/systems/BigTools.gd").new()
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	root.add_child(big)
	big.add_child(recycler)
	recycler.setup(RecyclerDef.new(), load("res://data/feel.tres"), _field.types)
	_late.pieces_per_frame = 11
	big.setup(_late, _field, null, recycler, null, null, null, null)
	_coil = big.coil
	root.get_node(^"EventBus").connect(&"bulk_collected", func(_at: Vector3, n: int, source: StringName) -> void:
		if source == &"storm_coil":
			_reported += n)
	_coil.feed(Vector3.ZERO, 600)
	_check(_coil.charge() == 0.0, "No precharging before purchase")
	progress.apply(shop.find(&"storm_coil"), 2)
	# First two patches are one jump apart; the third is out of reach.
	_patch(8, 0, 80)
	_patch(23, 0, 80, 1)
	_patch(50, 0, 1)
	var catch_types := PackedInt32Array()
	var cell: int = _field.index_of(_field.world_to_cell(0.0, 0.0))
	for k: int in 601:
		var slot: int = _field.add_piece(cell, 0)
		catch_types.append(_field.remove_piece(cell, slot))
	big.haul(catch_types.slice(0, 1), Vector3.ZERO, &"drones", 0.0)
	big.haul(catch_types.slice(1, 600), Vector3(-50, 0, 0), &"vacuum", 0.0)
	_coil.feed(Vector3.ZERO, 0)
	_frames(60)
	_check(is_equal_approx(_coil.charge(), 599.0 / 600.0) and _reported == 0,
			"Neither passive gear, empty inputs nor time finish a charge")
	game.set_state(game.State.SHOP)
	big.haul(catch_types.slice(600), Vector3.ZERO, &"laser", 0.0)
	_check(_coil.charge() == 1.0, "A manual job can finish charging in the shop")
	# One piece already taken this frame. At most ten more may go.
	_field.remove_piece(_field.index_of(_field.world_to_cell(50.0, 0.0)), 0)
	_coil.call(&"_process", DT)
	_check(_reported == 10 and _field.pending_removed.size() == 11 and _coil.strikes == 1,
			"First strike starts from the latest haul and shares this frame's allowance")
	game.set_state(game.State.PAUSED)
	_coil.feed(Vector3.ZERO, 600)
	_frames(90)
	_check(_reported == 10 and _coil.charge() == 0.0, "Pause freezes an unfinished strike and ignores input")
	game.set_state(game.State.PLAYING)
	_frames(120)
	_check(_reported == 160 and _coil.pieces_collected == 160 and _coil.strikes == 2 and _field.remaining == 0,
			"Two separate clumps, one strike apiece despite splitting each across frames")
	var value: float = (681.0 * _field.types[0].value + 80.0 * _field.types[1].value) * mult
	_check(recycler.bulk_pieces == 761 and game.pieces_collected == 761 and combo.count == 3.0
			and is_equal_approx(recycler.bulk_value, value) and _coil.charge() == 0.0,
			"Real types queued once through the bulk lane; no combo or coil feedback")
	for frame: int in 600:
		recycler.call(&"_physics_process", DT)
	_check(game.pieces_recycled == 761 and is_equal_approx(game.coins, value * recycler.value_multiplier()),
			"The Recycler pays the expected amount exactly once")
	_patch(50, 0, 1)
	_coil.feed(Vector3.ZERO, 600)
	_frames(60)
	_check(_reported == 160 and _coil.charge() == 1.0 and not _coil.is_processing(),
			"Clean water holds the charge without polling or hitting distant trash")
	_patch(8, 0, 1)
	_frames(120)
	_check(_reported == 160, "New trash can't wake a dormant coil")
	_coil.feed(Vector3.ZERO, 1)
	_frames(90)
	_check(_reported == 161 and _coil.strikes == 3 and _field.remaining == 1,
			"A fresh catch wakes a stored charge; no second strike on empty water")
	_field.clear_nearest(Vector2.ZERO, _field.remaining, _field.size)
	for id: StringName in [&"storm_coil", &"arc_charge", &"arc_load", &"arc_reach"]:
		progress.apply(shop.find(id), shop.find(id).max_level)
	_late.pieces_per_frame = 180
	for k: int in 5:
		_patch(-36 + k * 23, 0, 320)
	_coil.feed(Vector3(-60, 0, 0), 299) # One piece of change from the last shot.
	_frames(240)
	_check(_field.remaining == 0 and _reported == 1761 and _coil.strikes == 8 and _coil.charge() == 0.0,
			"Upgraded charge, reach and load: five 320-piece jumps across wide gaps without recursion")
	for k: int in 6:
		_patch(-36 + k * 17, 0, 320)
	_coil.feed(Vector3(-52, 0, 0), 30000)
	_frames(180)
	_check(_coil.strikes == 13 and _reported == 3361 and _field.remaining == 320
			and _coil.charge() == 0.0 and not _coil.is_processing(),
			"An oversized haul cannot leave a running chain or an idle scan")
	big.free()
	print("Storm Coil: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)
