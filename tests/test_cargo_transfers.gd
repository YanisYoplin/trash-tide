extends SceneTree
## Headless regression checks for cargo moving between the hands, cranes and Recycler.
## godot --headless --path . --script res://tests/test_cargo_transfers.gd

var _failed: bool = false


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		printerr("FAIL: ", message)
	else:
		print("PASS: ", message)


func _run() -> void:
	# A failed script load must not leave the test running forever.
	quit(1)
	var state: Node = root.get_node(^"GameState")
	var balance := load("res://data/balance.tres") as BalanceDef
	state.call(&"reset_progress", balance, load("res://data/shop.tres"))
	var feel := load("res://data/feel.tres") as FeelDef
	var field := TrashField.new()
	field.types = balance.trash_types
	var rig := Node3D.new()
	rig.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(rig)
	# Only loose copies are needed, not a whole ocean of instances.
	var visuals := TrashRenderer.new()
	rig.add_child(visuals)
	visuals.types = field.types
	for t: TrashType in field.types:
		visuals.meshes.append(TrashModels.build(t.mesh_builder))
		visuals.free_materials.append(null)
		visuals.view_materials.append(null)
	var hands := DeckhandHands.new()
	rig.add_child(hands)
	hands.setup(load("res://data/hands.tres"), visuals)
	var pile := HoldPile.new()
	rig.add_child(pile)
	# Load scripts that depend on autoloads after the first frame.
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	rig.add_child(recycler)
	recycler.call(&"setup", RecyclerDef.new(), feel, field.types)
	var juice: Node3D = load("res://scripts/systems/Juice.gd").new()
	rig.add_child(juice)
	# An empty flight pool delivers pieces immediately to the real Recycler queue.
	juice.set(&"recycler", recycler)
	var view: Node3D = load("res://scripts/systems/FirstPersonCamera.gd").new()
	rig.add_child(view)
	view.set(&"def", FirstPersonDef.new())
	var player: Node = load("res://scripts/systems/PlayerControl.gd").new()
	rig.add_child(player)
	player.set(&"field", field)
	player.set(&"recycler", recycler)
	player.set(&"pile", pile)
	player.set(&"juice", juice)
	player.set(&"view", view)
	player.set(&"hands", hands)
	hands.released.connect(Callable(player, &"_on_hand_released"))
	player.set(&"_hand_combo", 2.0)
	var stick := load("res://data/tools/grabber_stick.tres") as ToolDef
	for ty: int in [0, 1]:
		player.set(&"first_person", true)
		hands.visible = true
		state.call(&"hold_push", ty)
		hands.start_grab(ty, 0.0, 0.5, 1.0, Vector3.FORWARD, Basis.IDENTITY)
		if ty == 0:
			for i: int in 3: # reach, close, pull; try the next deposit mid-reach
				hands.advance(1.0)
		player.set(&"first_person", false)
		hands.visible = false
		player.call(&"_press_deposit_key")
		player.call(&"_on_tool_changed", stick, 1)
		_check(player.get(&"_pending_tool") == stick, "the hands finish their drop before swapping tools")
		player.set(&"_pending_tool", null)
		for i: int in 6:
			hands.advance(1.0)
		_check(hands.is_idle() and (state.get(&"hold") as PackedInt32Array).is_empty(), "no ghost piece after V and E")
	_check(recycler.get(&"queue") == PackedInt32Array([0, 1]) and recycler.get(&"queue_combo") == PackedFloat32Array([2, 2]),
			"third-person deposits while carrying and reaching arrive once at their original combo")

	var crane_script: GDScript = load("res://scripts/entities/DeckCrane.gd")
	var old: Node3D = crane_script.new()
	rig.add_child(old)
	old.call(&"setup", load("res://data/tools/claw_crane.tres"), juice, visuals, feel, Vector3.ZERO)
	_test_clearance(old, crane_script.get_script_constant_map())
	var cranes: Array = player.get(&"cranes").duplicate()
	cranes.append(old)
	player.call(&"set_cranes", cranes)
	var job: RefCounted = player.get(&"_crane_jobs")[0]
	var sound := func(_at: Vector3) -> void: pass
	old.connect(&"clamped", sound)
	var extra: Node3D = crane_script.new()
	rig.add_child(extra)
	cranes.append(extra)
	player.call(&"set_cranes", cranes)
	_check(player.get(&"_crane_jobs")[0] == job and old.is_connected(&"clamped", sound),
			"buying another crane keeps the original crane's target and sound")
	var cargo: Array[Vector4] = [Vector4(2, 0, 0.5, 1), Vector4(3, 0, 0.5, 1)]
	old.call(&"load_pieces", cargo, 3.0)
	player.call(&"set_cranes", cranes)
	_check(recycler.call(&"waiting") == 2, "ordinary purchases don't unload an active crane")
	# World detaches and queues the old machines for deletion before set_cranes.
	for c: Node3D in cranes:
		rig.remove_child(c)
		c.queue_free()
	cranes.clear()
	var replacement: Node3D = crane_script.new()
	rig.add_child(replacement)
	replacement.call(&"setup", load("res://data/tools/claw_crane.tres"), juice, visuals, feel, Vector3.ZERO)
	cranes.append(replacement)
	player.call(&"set_cranes", cranes)
	_check(recycler.get(&"queue") == PackedInt32Array([0, 1, 2, 3]) and recycler.get(&"queue_combo") == PackedFloat32Array([2, 2, 3, 3]),
			"replacing one loaded crane and one empty crane keeps exactly the catch, including combos")
	replacement.call(&"load_pieces", cargo, 3.0)
	replacement.call(&"_drop_load")
	cranes.clear()
	player.call(&"set_cranes", cranes)
	_check(recycler.call(&"waiting") == 6, "retiring a crane after a normal drop doesn't duplicate it")
	rig.free()
	quit(1 if _failed else 0)


func _test_clearance(crane: Node3D, constants: Dictionary) -> void:
	var shop := load("res://data/shop.tres") as ShopDef
	var models: Array[RecyclerDef] = [shop.starting_recycler]
	for upgrade: UpgradeDef in shop.upgrades:
		if upgrade.grants_recycler != null:
			models.append(upgrade.grants_recycler)
	var checks: int = 0
	for upgrade: UpgradeDef in shop.upgrades:
		var boat: BoatDef = upgrade.grants_boat
		if boat == null:
			continue
		crane.scale = Vector3.ONE * boat.crane_scale
		for mount: Vector3 in boat.crane_mounts:
			crane.position = mount
			for model: RecyclerDef in models:
				var hopper: Vector3 = boat.recycler_mount + RecyclerModels.layout(model.model_builder).hopper_top
				var aim: Vector3 = hopper + Vector3.UP * float(constants["HOPPER_CLEARANCE"])
				var pose: Vector4 = crane.call(&"_aim_for", aim)
				var length: float = float(constants["JIB_ROOT"]) + ToolModels.CRANE_JIB_INNER + pose.z
				var tip: float = ToolModels.CRANE_MAST_HEIGHT + float(constants["JIB_RISE"]) + sin(pose.y) * length
				var claw_y: float = mount.y + boat.crane_scale * (tip - pose.w - ToolModels.CRANE_FINGER)
				if not is_equal_approx(claw_y, aim.y) or pose.z > float(constants["MAX_EXTEND"]) + 0.00001:
					_check(false, "claw clearance on %s with %s" % [boat.boat_id, model.id])
					return
				checks += 1
	_check(checks > 0, "claw clears raised hoppers within telescope travel (%d combinations)" % checks)
