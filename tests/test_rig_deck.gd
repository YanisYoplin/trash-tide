extends SceneTree
## godot --headless --path . --script res://tests/test_rig_deck.gd
## Run the real crane, conveyor and Recycler without loading an ocean or save.

const STEP: float = 1.0 / 60.0
var _failed: bool = false
var _clamps: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		printerr("FAIL: ", label)
	else:
		print("PASS: ", label)


func _run() -> void:
	quit(1) # A failed script load mustn't pass silently.
	var game: Node = root.get_node(^"GameState")
	var balance := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	game.reset_progress(balance, shop)
	game.set_state(game.State.PLAYING)
	var p: Progress = game.progress
	var reel: UpgradeDef = shop.find(&"crane_reel")
	var lanes: UpgradeDef = shop.find(&"belt_batch")
	_check(reel != null and lanes != null, "Both deck upgrades are listed in the shop")
	if reel == null or lanes == null:
		return
	var rig := Node3D.new()
	rig.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(rig)
	var visuals := TrashRenderer.new()
	rig.add_child(visuals)
	visuals.types = balance.trash_types
	var drops: Array[StringName] = []
	for t: TrashType in visuals.types:
		visuals.meshes.append(TrashModels.build(t.mesh_builder))
		visuals.free_materials.append(null)
		drops.append(StringName("drop_" + t.sound))
	var feel := FeelDef.new()
	var model := RecyclerDef.new()
	model.queue_capacity = 8
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	rig.add_child(recycler)
	recycler.call(&"setup", model, feel, visuals.types)
	var juice: Node3D = load("res://scripts/systems/Juice.gd").new()
	rig.add_child(juice)
	juice.set(&"recycler", recycler)
	juice.set(&"renderer", visuals)
	juice.set(&"feel", feel)
	juice.set(&"_drop_sounds", drops)

	var crane: Node3D = load("res://scripts/entities/DeckCrane.gd").new()
	rig.add_child(crane)
	var claw := load("res://data/tools/claw_crane.tres") as ToolDef
	crane.call(&"setup", claw, juice, visuals, feel, recycler.call(&"hopper_local"))
	crane.connect(&"clamped", _clamped)
	var normal: float = _trip(crane)
	p.apply(reel, reel.max_level)
	var fast: float = _trip(crane)
	# Each of the six phases can round up by one tick.
	var trip: float = claw.strike_time + claw.recover_time
	_check(absf(normal - trip) < STEP * 6 and absf(fast - trip * 0.60) < STEP * 6 and _clamps == 2,
			"Rapid Reel shortens the real trip to 60% with one clamp per job")

	var pile := HoldPile.new()
	rig.add_child(pile)
	pile.setup(visuals, p.boat)
	var belt: Node3D = load("res://scripts/entities/Conveyor.gd").new()
	rig.add_child(belt)
	belt.call(&"setup", pile, recycler, juice, feel, p.boat)
	game.hold_capacity = 10
	var expected: float = 0.0
	for i: int in 10:
		var ty: int = i % 2
		var combo: float = 1.0 + float(i) * 0.25
		game.hold_push(ty)
		pile.add_piece(ty, 0.0, 0.5, 1.0, combo)
		expected += visuals.types[ty].value * combo
	var interval: float = 1.0 / p.stat(Progress.BELT_SPEED, 1.0) + STEP
	belt.call(&"_physics_process", interval)
	_check(pile.count() == 9 and recycler.call(&"waiting") == 1, "Stock belt carries one piece per pickup")
	p.apply(lanes, lanes.max_level)
	# One decorative flight, then five real riders. Later pickups must still
	# work when all six visuals are busy, but can't steal a rider's place.
	feel.flying_pool_size = 6
	juice.call(&"_build_flights")
	juice.call(&"launch_show", 0, 0.0, 0.5, 1.0, Vector3.ZERO, 0.0, 1.0, 0.1)
	belt.call(&"_physics_process", interval)
	_check(pile.count() == 4 and game.hold.size() == 4 and juice.call(&"free_flights") == 0,
			"Five pieces leave together, freeing five hold slots")
	belt.call(&"_physics_process", interval)
	belt.call(&"_physics_process", interval)
	_check(pile.count() == 2 and game.hold.size() == 2 and recycler.call(&"waiting") == 3,
			"Only two more fit; five riders reserve space and the decorative flight does not")
	var flights: Array = juice.get(&"_flights")
	for flight: RefCounted in flights:
		juice.call(&"_arrive", flight)
	_check(recycler.call(&"waiting") == 8 and game.coins == 0.0, "The queue fills without paying early")
	recycler.call(&"_physics_process", 5.0)
	belt.call(&"_physics_process", STEP)
	for flight: RefCounted in flights:
		if flight.get(&"active"):
			juice.call(&"_arrive", flight)
	recycler.call(&"_physics_process", 5.0)
	_check(pile.count() == 0 and game.hold.is_empty() and recycler.call(&"waiting") == 0
			and game.pieces_recycled == 10 and is_equal_approx(game.coins, expected * recycler.call(&"value_multiplier")),
			"Blocked belt resumes; the Recycler pays each original type and combo exactly once")
	rig.free()
	quit(1 if _failed else 0)


func _clamped(_where: Vector3) -> void:
	_clamps += 1


func _trip(crane: Node3D) -> float:
	var elapsed: float = 0.0
	var stages: Array = crane.get(&"_stages")
	var joined: bool = true
	crane.call(&"grab_at", Vector3(8.0, 0.0, 0.0))
	while crane.call(&"is_busy") and elapsed < 5.0:
		crane.call(&"_physics_process", STEP)
		elapsed += STEP
		var previous: float = 0.0
		for stage: Node3D in stages:
			var reach: float = -stage.position.z
			if reach - previous >= ToolModels.CRANE_STAGE_LENGTH:
				joined = false
			previous = reach
	_check(joined, "The telescoping sections overlap throughout the trip")
	return elapsed
