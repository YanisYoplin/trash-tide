extends SceneTree
## godot --headless --path . --script res://tests/test_rig_automation.gd
## Exercise the live drone clock, the floats and actual removals. No saves.

var _failed: int = 0
var _field := TrashField.new()
var _shop: ShopDef
var _late: LateGameDef
var _progress: Progress
var _boat: Node3D
var _recycler: Node3D


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", label)


func _run() -> void:
	quit(1) # Fail if a script error interrupts the test.
	var game: Node = root.get_node(^"GameState")
	_shop = load("res://data/shop.tres") as ShopDef
	_late = load("res://data/late_game.tres") as LateGameDef
	var balance := BalanceDef.new()
	balance.grid_size = 128
	balance.total_trash = 0
	balance.min_per_cell = 0
	balance.lucky_duck_distance = 0.0
	_field.generate(balance)
	game.reset_progress(balance, _shop)
	_progress = game.progress
	for id: StringName in [&"horizon", &"cleaner_drones", &"sweeper_booms"]:
		_progress.apply(_shop.find(id), 1)
	WaveMath.configure(load("res://data/ocean.tres") as OceanDef)
	_boat = load("res://scripts/entities/Boat.gd").new()
	_boat.set(&"boat_def", _progress.boat)
	root.add_child(_boat)
	_recycler = load("res://scripts/entities/Recycler.gd").new()
	root.add_child(_recycler)
	_recycler.call(&"setup", RecyclerDef.new(), FeelDef.new(), _field.types)
	if not _test_dispatch() or not _test_sweep():
		return
	_boat.free()
	_recycler.free()
	print("Rig automation: %d failures" % _failed)
	quit(int(_failed > 0))


func _add(x: float, z: float) -> int:
	var cell: int = _field.index_of(_field.world_to_cell(x, z))
	_field.add_piece(cell, 0)
	return cell


func _test_dispatch() -> bool:
	var upgrade: UpgradeDef = _shop.find(&"drone_dispatch")
	for level: int in range(upgrade.max_level + 1):
		var drones: Node3D = load("res://scripts/entities/CleanerDrones.gd").new()
		root.add_child(drones)
		drones.call(&"setup", _late, _field, _boat, _recycler, null, null, null, null)
		# The fleet finds nothing. Buy while it is already waiting on deck.
		drones.call(&"_process", 0.01)
		if level > 0:
			_progress.apply(upgrade, 1)
			drones.call(&"refresh")
		var before: int = _field.removed
		var delay: float = 1.0 - 0.12 * float(level)
		var left: int = _add(-20.5, -20.5)
		var right: int = _add(20.5, -20.5)
		drones.call(&"_process", _late.drone_rest_seconds * delay * 0.99)
		_check(drones.call(&"busy_count") == 0, "Level %d still rests before its deadline" % level)
		drones.call(&"_process", _late.drone_rest_seconds * delay * 0.02)
		_check(drones.call(&"busy_count") == 1, "Level %d sends the first drone on time" % level)
		var step: float = _late.drone_launch_gap * delay * 0.99
		drones.call(&"_process", step)
		var first: RefCounted = drones.get(&"_drones")[0]
		var velocity: Vector3 = first.get(&"vel")
		_check(drones.call(&"busy_count") == 1 and is_equal_approx(velocity.length(), step * _late.drone_acceleration),
				"Level %d keeps the launch stagger and ordinary flight acceleration" % level)
		drones.call(&"_process", _late.drone_launch_gap * delay * 0.02)
		_check(drones.call(&"busy_count") == 2, "Level %d sends the second drone on time" % level)
		# Working drones go directly from the hopper to a new spot.
		var states: Dictionary = drones.get_script().get_script_constant_map()["State"]
		drones.call(&"_go", first, states["DROP"])
		drones.call(&"_process", _late.drone_drop_seconds * delay * 0.99)
		_check(first.get(&"state") == states["DROP"], "Level %d waits at the hopper" % level)
		drones.call(&"_process", _late.drone_drop_seconds * delay * 0.02)
		_check(first.get(&"state") == states["OUT"] and _field.removed == before,
				"Level %d relaunches without collecting a target early" % level)
		drones.free()
		_field.remove_piece(left, 0)
		_field.remove_piece(right, 0)
	return true


func _test_sweep() -> bool:
	# Stack both older length upgrades. Turn sideways so the new reach must
	# follow the bow, not a fixed direction on the grid.
	for id: StringName in [&"boom_size", &"wing_booms"]:
		var card: UpgradeDef = _shop.find(id)
		_progress.apply(card, card.max_level)
	var pilot := Autopilot.new()
	_boat.set(&"autopilot", pilot)
	var booms: Node3D = load("res://scripts/entities/SweeperBooms.gd").new()
	root.add_child(booms)
	booms.call(&"setup", _late, _field, _boat, null, null, null)
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	var upgrade: UpgradeDef = _shop.find(&"boom_reach")
	var base: float = pilot.sweep_reach
	var start: int = _field.removed
	for level: int in range(1, upgrade.max_level + 1):
		var reach: float = base + 2.0 * float(level)
		var next: int = _add(-reach + 1.0, 0.5)
		_boat.set(&"throttle", 1.0)
		_check(not booms.call(&"_collect", 0.2, xf), "Level %d bank starts out of reach" % level)
		_progress.apply(upgrade, 1)
		booms.call(&"refresh")
		_check(is_equal_approx(pilot.sweep_reach, reach), "Level %d adds exactly two metres for Trash Seeker" % level)
		_boat.set(&"throttle", 0.0)
		_check(not booms.call(&"_collect", 0.2, xf), "No sweep at rest even after buying reach")
		_boat.set(&"throttle", 1.0)
		_check(booms.call(&"_collect", 0.2, xf) and _field.count[next] == 0 and _field.removed == start + level,
				"Level %d reaches a new bank and counts one real catch" % level)
	booms.call(&"_place_floats", xf)
	var mount: Vector3 = _progress.boat.boom_mount
	var width: float = mount.x + (pilot.sweep_reach + mount.z) * tan(deg_to_rad(_late.boom_angle_deg))
	var tip: Node3D = booms.get_node(^"Tip1")
	var expected := Vector3(-pilot.sweep_reach, 0.0, -width)
	expected += WaveMath.displacement(expected.x, expected.z, WaveMath.shader_time)
	_check(tip.global_position.distance_to(expected) < 0.001, "The actual float reaches the upgraded corner")
	var corner: int = _add(-pilot.sweep_reach + 1.0, -width + 2.0)
	var beyond: int = _add(-pilot.sweep_reach - 1.0, 0.5)
	var side: int = _add(-pilot.sweep_reach + 1.0, width + 2.0)
	_check(booms.call(&"_collect", 0.2, xf) and _field.count[corner] == 0 and _field.count[beyond] == 1
			and _field.count[side] == 1 and _field.remaining == 2, "Catch inside the tip, not ahead or outside")
	_check(not booms.call(&"_collect", 0.2, xf), "The same bank can't pay twice")
	booms.free()
	return true
