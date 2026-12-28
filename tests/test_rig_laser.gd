extends SceneTree
## godot --headless --path . --script res://tests/test_rig_laser.gd -- --capture
## Two real shots, the shared removal queue and the Recycler. No voyage or saves.

const Echo = preload("res://scripts/systems/LaserEcho.gd")
const DT: float = 1.0 / 60.0
var _failed: int = 0
var _main: int = 0
var _echo: int = 0
var _field := TrashField.new()


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _on_haul(_where: Vector3, n: int, source: StringName) -> void:
	if source == &"laser":
		_main += n
	elif source == &"laser_echo":
		_echo += n


func _fill(x: float, n: int, ty: int) -> int:
	var cell: int = _field.index_of(_field.world_to_cell(x, 0.5))
	for i: int in n:
		_field.add_piece(cell, ty)
	return cell


func _run() -> void:
	quit(1) # Script errors must not pass silently.
	var game: Node = root.get_node(^"GameState")
	var balance := BalanceDef.new()
	balance.grid_size = 64
	balance.total_trash = 0
	balance.min_per_cell = 0
	balance.lucky_duck_distance = 0.0
	var bottle := TrashType.new()
	bottle.value = 3.0
	var can := TrashType.new()
	can.value = 5.0
	balance.trash_types = [bottle, can]
	_field.generate(balance)
	game.reset_progress(balance, load("res://data/shop.tres"))
	game.set_state(game.State.PLAYING)
	root.get_node(^"EventBus").connect(&"bulk_collected", _on_haul)
	var rig := Node3D.new()
	root.add_child(rig)
	var ocean: Node3D = load("res://scripts/world/Ocean.gd").new()
	var view: Node3D = load("res://scripts/systems/FirstPersonCamera.gd").new()
	var camera: Node3D = load("res://scripts/systems/CameraRig.gd").new()
	var juice: Node = load("res://scripts/systems/Juice.gd").new()
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	var big: Node3D = load("res://scripts/systems/BigTools.gd").new()
	for part: Node in [ocean, view, camera, juice, recycler, big]:
		rig.add_child(part)
	WaveMath.configure(load("res://data/ocean.tres"))
	ocean.call(&"setup", load("res://data/ocean.tres"), 4.0, 0)
	var feel := load("res://data/feel.tres") as FeelDef
	var late := LateGameDef.new()
	late.pieces_per_frame = 10
	late.big_clear_hitstop = 0.0
	juice.set(&"feel", feel)
	juice.call(&"_build_splashes")
	juice.call(&"_build_canvas")
	recycler.call(&"setup", RecyclerDef.new(), feel, _field.types)
	big.call(&"setup", late, _field, null, recycler, juice, ocean, view, camera)
	var p: Progress = game.progress
	p.apply(p.shop.find(&"storm_coil"), 1)
	var beam: int = _fill(0.5, 1, 0)
	var band: int = _fill(5.5, 25, 1)
	var beyond: int = _fill(7.5, 1, 0)
	_field.clear_dirty()
	big.call(&"fire", &"laser", Vector3.ZERO, 4.2, 100)
	for i: int in 120:
		big.call(&"_process", DT)
		_field.clear_dirty()
	_check(_main == 1 and _echo == 0 and _field.count[band] == 25 and not big.is_busy(&"laser"),
			"Stock laser still stops at the beam edge")
	var upgrade: UpgradeDef = p.shop.find(&"laser_echo")
	p.apply(upgrade, upgrade.max_level)
	_check(is_equal_approx(p.stat(&"laser_echo", 0.0), 0.5), "Max Aftershock adds half the shot radius")
	_fill(0.5, 2, 0)
	big.call(&"fire", &"laser", Vector3.ZERO, 4.2, 100)
	big.call(&"_process", late.laser_charge_seconds)
	_check(_main == 3 and _echo == 0 and _field.count[band] == 25, "Beam hits before the aftershock")
	_field.clear_dirty()
	_fill(0.5, 1, 0) # The middle refills before the ring forms.
	_fill(-5.5, 1, 1) # A new piece lands in the band after firing.
	big.call(&"_process", late.laser_burn_seconds + DT)
	_check(big.is_busy(&"laser") and not big.fire(&"laser", Vector3.ZERO, 4.2, 100),
			"A second shot cannot replace an active aftershock")
	# Another collector takes four targets after the ring has been planned.
	for slot: int in 4:
		_field.remove_piece(band, slot)
	big.call(&"_process", feel.magnet_pulse_time)
	_check(_field.pending_removed.size() == 10 and _echo == 6, "Only the remaining six frame slots are spent")
	for i: int in 5:
		_field.clear_dirty()
		big.call(&"_process", DT)
	_check(_echo == 22 and _field.count[band] == 0 and _field.count[beam] == 1 and _field.count[beyond] == 1
			and not big.is_busy(&"laser"), "The live 4.2–6.3 m band clears once, never the centre or distant water")
	var coil: Node = big.get(&"coil")
	_check(coil.get(&"_stored") == _main, "Only the primary beam charges the coil")
	var combo: Combo = game.combo
	var first: float = bottle.value * (1.0 + late.laser_combo_weight * combo.step)
	var value: float = first + (2.0 * bottle.value + 22.0 * can.value) * combo.multiplier()
	_check(game.pieces_collected == 25 and recycler.bulk_pieces == 25 and is_equal_approx(recycler.bulk_value, value),
			"Both sources queue only their actual catch at its real value")
	for i: int in 600:
		recycler.call(&"_physics_process", DT)
	_check(game.pieces_recycled == 25 and is_equal_approx(game.coins, value * recycler.value_multiplier()),
			"No immediate or double payment")
	rig.free()
	_test_edges(balance)
	quit(1 if _failed > 0 else 0)


func _test_edges(balance: BalanceDef) -> void:
	_field.generate(balance)
	var inner: int = _fill(4.5, 32, 0)
	var outer: int = _fill(5.5, 32, 0)
	var shot := ClearJob.new(_field, Vector2.ZERO, 4.5, 1000)
	var ring := Echo.new(_field, shot, 0.25)
	var types := PackedInt32Array()
	var keys := PackedInt32Array()
	for i: int in 40:
		ring.step(_field, DT, DT, 2, types, keys)
	var correct: bool = ring.is_done() and not keys.is_empty()
	for cell: int in [inner, outer]:
		for slot: int in TrashField.SLOTS:
			var d: float = _field.slot_position(cell, slot).length()
			var inside: bool = d > 4.5 and d <= 5.625
			if _field.is_slot_alive(cell, slot) == inside:
				correct = false
	_check(correct, "Each partially covered cell respects both radii even over many frames")
	_field.generate(balance)
	var target: int = _fill(7.5, 20, 1)
	var limited := Echo.new(_field, ClearJob.new(_field, Vector2.ZERO, 6.0, 10), 0.5)
	types.clear()
	keys.clear()
	limited.step(_field, DT, DT, 0, types, keys)
	_check(types.is_empty() and not limited.is_done(), "No budget means wait, not a lost pulse")
	limited.step(_field, DT, DT, 100, types, keys)
	_check(limited.is_done() and types.size() == 5 and _field.count[target] == 15,
			"At half radius gain the aftershock can take at most half the beam's capacity")
