extends SceneTree
## Headless regression: a busy Recycler should bounce, never flip or spread across the deck.
## godot --headless --path . --script res://tests/test_recycler_stability.gd

const TICK: float = 1.0 / 60.0
var _failed: bool = false


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		printerr("FAIL: ", message)


func _run() -> void:
	quit(1) # A script error must not leave the test running forever.
	var shop := load("res://data/shop.tres") as ShopDef
	var models: Array[RecyclerDef] = [shop.starting_recycler]
	for upgrade: UpgradeDef in shop.upgrades:
		if upgrade.grants_recycler != null:
			models.append(upgrade.grants_recycler)
	_check(models.size() >= 5, "all five Recycler models are available")
	for model: RecyclerDef in models:
		_exercise(model, shop)
	if not _failed:
		print("PASS: all Recycler models stayed on deck, settled, and paid both lanes in full.")
	quit(1 if _failed else 0)


func _exercise(model: RecyclerDef, shop: ShopDef) -> void:
	var state: Node = root.get_node(^"GameState")
	var balance := load("res://data/balance.tres") as BalanceDef
	var feel := load("res://data/feel.tres") as FeelDef
	var late := load("res://data/late_game.tres") as LateGameDef
	var crane := load("res://data/tools/claw_crane.tres") as ToolDef
	state.call(&"reset_progress", balance, shop)
	var machine: Node3D = load("res://scripts/entities/Recycler.gd").new()
	root.add_child(machine)
	machine.call(&"setup", model, feel, balance.trash_types, null, late)
	var footprint: AABB = machine.call(&"deck_box")
	var spinner := machine.get_node(^"Spinner") as MeshInstance3D
	var core := machine.get_node(^"Core") as MeshInstance3D
	var label: String = model.display_name + ": "
	# DeckCrane drops unshown pieces in one tick. Use the real starting load.
	var queued: int = crane.pieces_per_action - feel.crane_shown_pieces
	for i: int in queued:
		machine.call(&"accept", 0, 2.0)
	var lowest: float = 1.0
	var widest: float = 1.0
	for i: int in 18:
		machine.call(&"_physics_process", TICK)
		lowest = minf(lowest, machine.basis.y.y)
		widest = maxf(widest, machine.basis.x.x)
	print(label, "%d simultaneous drops: minimum height %.3fx, maximum width %.3fx" % [queued, lowest, widest])
	_check(lowest < 0.95 and lowest >= 1.0 - feel.recycler_squash and widest <= 1.0 + feel.recycler_squash,
			label + "a full crane gives one visible, bounded bounce")

	# Four cranes, continuous bulk hauls and drone nudges. Pop a fresh copy
	# of this model into place mid-burst, including some very long ticks.
	var bulk: int = 0
	var stable: bool = true
	var load_width: float = 1.0
	for i: int in 180:
		if i % 20 == 0:
			for k: int in 4 * crane.pieces_per_action:
				machine.call(&"accept", 0, 2.0)
				queued += 1
		if i == 120:
			machine.call(&"set_model", model.duplicate())
		machine.call(&"accept_bulk", 1000, 1250.0)
		bulk += 1000
		machine.call(&"nudge")
		var dt: float = 20.0 * TICK if i >= 120 and i < 124 else TICK # F3 fast-forward
		machine.call(&"_physics_process", dt)
		machine.call(&"_process", dt)
		var axes: Basis = machine.basis
		if i < 120:
			load_width = maxf(load_width, absf(axes.x.x))
		# Allow the upgrade's brief grow-in and overshoot. All axes must
		# stay positive: even one inside-out frame can break interpolation.
		var box: AABB = machine.call(&"deck_box")
		stable = stable and axes.is_finite() and axes.x.x > 0.0 and axes.y.y > 0.0 and axes.z.z > 0.0 \
				and axes.x.x < 1.5 and axes.y.y < 1.5 and axes.z.z < 1.5 and box.is_equal_approx(footprint) \
				and spinner.global_transform.is_finite() and core.global_transform.is_finite()
	print(label, "peak width before upgrade under sustained load %.3fx" % load_width)
	_check(stable and load_width <= 1.0 + feel.recycler_squash,
			label + "body, core, spinner and deck footprint remain stable under load and during upgrades")
	for i: int in ceili((late.pay_within_seconds + late.payout_seconds + 2.0) / TICK):
		machine.call(&"_physics_process", TICK)
	_check(machine.scale.distance_to(Vector3.ONE) < 0.01,
			label + "returns to idle size")
	var expected: float = (queued * balance.trash_types[0].value * 2.0 + bulk * 1.25) * model.value_multiplier
	_check(state.get(&"pieces_recycled") == queued + bulk and absf(float(state.get(&"coins")) - expected) < 0.01,
			label + "both lanes pay every piece at its original value")
	machine.free()
