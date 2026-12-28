extends SceneTree
## godot --headless --path . --script res://tests/test_bow_breaker.gd
## Isolated rig: no World, saves, inputs or chat adapters. Real shop, sailing,
## trash grid, Channel Cutter preview, bulk collection and Recycler.

const DT: float = 1.0 / 60.0
var _failed: int = 0
var _reported: int = 0
var _field := TrashField.new()
var _late := LateGameDef.new()
var _boat: Node3D
var _wave: Node3D
var _crest: MeshInstance3D


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _fill(x: float, z: float, n: int = 1) -> int:
	var cell: int = _field.index_of(_field.world_to_cell(x, z))
	for slot: int in n:
		_field.add_piece(cell, 0)
	return cell


func _tick(frames: int) -> void:
	for frame: int in frames:
		_wave.call(&"_process", DT)
		if _field.pending_removed.size() > _late.pieces_per_frame:
			_check(false, "Shared frame limit exceeded")
		_field.clear_dirty() # The renderer normally acknowledges these.


func _on_bulk(_where: Vector3, count: int, source: StringName) -> void:
	if source == &"bow_breaker":
		_reported += count


func _run() -> void:
	quit(1) # A script error must never be mistaken for success.
	var game: Node = root.get_node(^"GameState")
	var shop := load("res://data/shop.tres") as ShopDef
	var balance := BalanceDef.new()
	balance.grid_size = 128
	balance.min_per_cell = 0
	balance.total_trash = 0
	balance.lucky_duck_distance = 0.0
	var bottle := TrashType.new()
	bottle.value = 3.0
	balance.trash_types = [bottle]
	_field.generate(balance)
	WaveMath.configure(load("res://data/ocean.tres") as OceanDef)
	game.reset_progress(balance, shop)
	game.ocean_number = 3
	var p: Progress = game.progress
	p.apply(shop.find(&"eco_clipper"), 1)
	p.apply(shop.find(&"channel_cutter"), 1)
	var rig := Node3D.new()
	root.add_child(rig)
	_boat = load("res://scripts/entities/Boat.gd").new()
	_boat.set(&"boat_def", p.boat)
	_boat.set(&"field", _field)
	_boat.set(&"read_input", false)
	rig.add_child(_boat)
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	rig.add_child(recycler)
	recycler.call(&"setup", p.recycler, FeelDef.new(), _field.types)
	var big: Node3D = load("res://scripts/systems/BigTools.gd").new()
	rig.add_child(big)
	big.call(&"setup", _late, _field, null, recycler, null, null, null, null)
	_wave = load("res://scripts/entities/BowBreaker.gd").new()
	rig.add_child(_wave)
	_wave.call(&"setup", big, _boat)
	_crest = _wave.get_node(^"Crest") as MeshInstance3D
	root.get_node(^"EventBus").connect(&"bulk_collected", _on_bulk)
	game.set_state(game.State.PLAYING)
	# Six full-width rows, too many pieces for the first level.
	for row: int in 6:
		for x: int in range(-3, 3):
			_fill(float(x) + 0.5, -7.5 - float(row), 16)
	var side: int = _fill(4.5, -8.5)
	var stern: int = _fill(0.5, 9.5)
	var far: int = _fill(0.5, -26.5)
	_boat.set(&"throttle", 1.0)
	_tick(30)
	_check(_wave.get(&"waves") == 0 and _field.removed == 0, "No purchase, no waves")
	var held_tool: ToolDef = p.active_tool()
	p.apply(shop.find(&"bow_breaker"), 1)
	_check(p.active_tool() == held_tool and p.slot_of(&"bow_breaker") < 0, "No hotbar slot or tool switch")
	game.set_state(game.State.TITLE)
	_tick(30)
	game.set_state(game.State.PLAYING)
	_boat.set(&"throttle", -1.0)
	_tick(30)
	_boat.set(&"throttle", 0.0)
	_tick(400)
	_check(_wave.get(&"waves") == 0 and not _crest.visible, "Title, reverse and idle cannot fire")
	big.call(&"preview_cutter", true, Vector2.ZERO, Vector2.RIGHT * 40.0, 6.0)
	var preview := big.get_node(^"ChannelCutter") as MeshInstance3D
	var aim: Transform3D = preview.global_transform
	game.hold_push(0)
	var combo: Combo = game.combo
	combo.add(3.0)
	combo.tick(0.3)
	var time_left: float = combo.time_left
	_late.pieces_per_frame = 10
	_boat.set(&"throttle", 1.0)
	_check(not _boat.call(&"fits", 0.0, -1.0, 0.0), "The bank blocks a stationary Clipper")
	_tick(1)
	_check(_wave.get(&"waves") == 1 and _crest.visible and _field.removed == 0,
			"Forward pressure launches a visible wave before taking anything")
	var start: Vector3 = _crest.global_position
	paused = true
	_tick(60)
	paused = false
	_check(_wave.process_mode == Node.PROCESS_MODE_PAUSABLE and _crest.global_position == start and _field.removed == 0,
			"Real pause freezes the launched wave")
	# Another collector takes a full frame, then nine more pieces, from
	# this same bank. The visible crest should wait at the first row.
	var stolen: int = _field.index_of(_field.world_to_cell(-2.5, -7.5))
	for slot: int in 10:
		_field.remove_piece(stolen, slot)
	_wave.call(&"_process", 0.1)
	_check(_field.removed == 10 and _reported == 0 and _crest.global_position.z > -8.0,
			"A full frame leaves the wave at its first row")
	_field.clear_dirty()
	stolen = _field.index_of(_field.world_to_cell(-1.5, -7.5))
	for slot: int in 9:
		_field.remove_piece(stolen, slot)
	_tick(1)
	_check(_field.removed == 20 and _reported == 1, "Only one spare removal this frame; no credit for the other nineteen")
	_boat.call(&"place", 0.0, 0.0, PI * 0.5)
	_tick(20)
	_check(_crest.visible and _crest.global_position.z < start.z and is_zero_approx(_crest.global_position.x),
			"A turn mid-wave does not drag the crest away from its lane")
	_tick(120)
	_check(_reported == 450 and _wave.get(&"pieces_collected") == 450 and _field.removed == 469 and not _crest.visible,
			"First level stops at 450 actual catches and retires its crest")
	_check(preview.visible and preview.global_transform == aim and preview.material_override != _crest.material_override,
			"The captain's Cutter preview is unchanged")
	_check(_boat.call(&"fits", 0.0, -4.0, 0.0) and _field.count[side] == 1 and _field.count[stern] == 1,
			"The Clipper fits through the gap before ploughing; side and stern untouched")
	var value: float = 450.0 * bottle.value * combo.multiplier()
	_check(recycler.get(&"bulk_pieces") == 450 and is_equal_approx(recycler.get(&"bulk_value"), value)
			and game.coins == 0.0 and game.hold.size() == 1 and combo.count == 3.0 and combo.time_left == time_left,
			"Only bulk receives cargo; the live combo is neither extended nor increased")
	for frame: int in 360:
		recycler.call(&"_physics_process", DT)
	_check(game.pieces_recycled == 450 and is_equal_approx(game.coins, value * recycler.call(&"value_multiplier")),
			"The Recycler pays the actual catches once at this ocean's rate")
	_boat.call(&"place", 0.0, 0.0, 0.0)
	_tick(200)
	_check(_wave.get(&"waves") == 1, "No second launch before the six-second reload")
	_tick(80)
	var bank: int = 6 * 6 * 16 - 19 # Six rows minus the other collector's catch.
	_check(_wave.get(&"waves") == 2 and _field.count[far] == 1 and _reported == bank,
			"Reload clears the rest without exceeding the original bow range")
	_tick(400)
	_check(_wave.get(&"waves") == 2, "An empty lane spends no shots")
	# Fit a wider ship, turn west, and let real Cruise Control power the wave.
	game.ocean_number = 8
	p.apply(shop.find(&"horizon"), 1)
	p.apply(shop.find(&"bow_breaker"), 4)
	p.apply(shop.find(&"bow_range"), 6)
	p.apply(shop.find(&"bow_reload"), 5)
	_boat.call(&"change_def", p.boat)
	_boat.call(&"place", 0.0, 0.0, PI * 0.5)
	var pilot := Autopilot.new(DeckDef.new(), _field)
	pilot.level = 1
	_boat.set(&"autopilot", pilot)
	_boat.set(&"read_input", true)
	_boat.set(&"at_helm", false)
	pilot.engage(1.0, PI * 0.5)
	game.set_state(game.State.SHOP)
	_boat.call(&"sail_step", DT)
	_late.pieces_per_frame = 180
	var long_shot: int = _fill(-56.5, 5.5)
	var beyond: int = _fill(-59.5, 0.5)
	_tick(60)
	_check(_wave.get(&"waves") == 3 and _crest.visible and _field.count[long_shot] == 1,
			"Cruise Control launches in Shop; distant trash waits for the wave to arrive")
	_tick(30)
	_check(not _crest.visible and _field.count[long_shot] == 0 and _field.count[beyond] == 1,
			"A turned Horizon reaches the edge of its full-width 42 m channel, not beyond")
	for row: int in 20:
		for z: int in range(-6, 6):
			_fill(-16.5 - float(row), float(z) + 0.5, 10)
	_tick(90)
	# The captain also picked up one bottle by hand before the first launch.
	_check(_wave.get(&"waves") == 4 and _reported == bank + 1 + 2250 and _reported + 1 == game.pieces_collected
			and _boat.call(&"fits", -17.0, 0.0, PI * 0.5), "Max reload and power open a navigable 2,250-piece lane")
	rig.free()
	quit(1 if _failed > 0 else 0)
