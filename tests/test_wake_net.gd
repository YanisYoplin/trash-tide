extends SceneTree
## godot --headless --path . --script res://tests/test_wake_net.gd
## Two real banks of trash, the actual winch and the actual Recycler. No saves.

const STEP: float = 1.0 / 60.0
var _failures: int = 0
var _reported: int = 0
var _field := TrashField.new()
var _net: Node3D


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", label)
	else:
		print("PASS: ", label)


func _on_haul(_at: Vector3, pieces: int, source: StringName) -> void:
	if source == &"wake_net":
		_reported += pieces


func _fill(x: float, z: float, count: int = 1, ty: int = 0) -> int:
	var i: int = _field.index_of(_field.world_to_cell(x, z))
	for k: int in count:
		_field.add_piece(i, ty)
	return i


func _tick(frames: int) -> void:
	for i: int in frames:
		_net.call(&"_physics_process", STEP)


func _run() -> void:
	quit(1) # A script error mustn't pass silently.
	var game: Node = root.get_node(^"GameState")
	var shop := load("res://data/shop.tres") as ShopDef
	var balance := BalanceDef.new()
	balance.grid_size = 64
	balance.min_per_cell = 0
	balance.total_trash = 0
	balance.lucky_duck_distance = 0.0
	var bottle := TrashType.new()
	bottle.value = 3.0
	var can := TrashType.new()
	can.value = 5.0
	balance.trash_types = [bottle, can]
	_field.generate(balance)
	game.reset_progress(balance, shop)
	var p: Progress = game.progress
	var purchase: UpgradeDef = shop.find(&"wake_net")
	game.ocean_number = 3
	_check(not p.is_unlocked(purchase, 100.0), "The dinghy can't buy a Wake Net")
	p.apply(shop.find(&"eco_clipper"), 1)
	game.ocean_number = 2
	_check(not p.is_unlocked(purchase, 100.0), "Tier 5 still waits for Ocean 3")
	game.ocean_number = 3
	_check(p.is_unlocked(purchase, 0.0), "A Clipper can buy it at the start of Ocean 3")
	WaveMath.configure(load("res://data/ocean.tres") as OceanDef)
	var rig := Node3D.new()
	root.add_child(rig)
	var boat: Node3D = load("res://scripts/entities/Boat.gd").new()
	rig.add_child(boat)
	boat.set(&"boat_def", p.boat)
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	rig.add_child(recycler)
	recycler.call(&"setup", RecyclerDef.new(), FeelDef.new(), _field.types)
	var tools: Node3D = load("res://scripts/systems/BigTools.gd").new()
	rig.add_child(tools)
	tools.set(&"field", _field)
	tools.set(&"recycler", recycler)
	_net = load("res://scripts/entities/WakeNet.gd").new()
	rig.add_child(_net)
	_net.call(&"setup", LateGameDef.new(), _field, boat, tools, null)
	root.get_node(^"EventBus").connect(&"bulk_collected", _on_haul)
	game.set_state(game.State.PLAYING)
	var port: int = _fill(-5.5, 8.5, 32)
	var starboard: int = _fill(5.5, 8.5, 32, 1)
	var fringe: int = _fill(9.5, 8.5)
	_fill(0.5, 8.5) # Centre of wake, between nets.
	_fill(4.5, -8.5) # Bow.
	_fill(-4.5, 11.5) # Behind trailing edge.
	boat.set(&"velocity", Vector2.UP * 4.0)
	_tick(60)
	_check(not _net.visible and _field.removed == 0, "No gear or removals without a purchase")
	p.apply(purchase, 1)
	_net.call(&"refresh")
	_check(p.slot_of(&"wake_net") < 0 and _net.process_mode == Node.PROCESS_MODE_PAUSABLE,
			"The passive gear takes no slot and obeys pause")
	game.set_state(game.State.TITLE)
	_tick(60)
	game.set_state(game.State.CINEMATIC)
	_tick(60)
	game.set_state(game.State.PLAYING)
	boat.set(&"velocity", Vector2.ZERO)
	boat.set(&"throttle", 1.0)
	_tick(60)
	_check(not _net.visible and _field.removed == 0, "Title, cinematics and pushing while stuck never tow")
	boat.set(&"velocity", Vector2.UP * 4.0)
	game.hold_push(0)
	var before: int = game.pieces_collected
	var combo: Combo = game.combo
	combo.add(4.0)
	combo.tick(0.5)
	var time_left: float = combo.time_left
	_tick(8)
	_net.call(&"_process", STEP)
	_check(_net.visible and _field.removed == 0 and _net.get_child(0).get_child_count() == 2,
			"The two batches of ropes and floats appear before the first catch")
	_tick(1)
	_check(_field.count[port] == 21 and _field.count[starboard] == 21, "First 22 pieces split evenly")
	game.set_state(game.State.SHOP)
	_tick(9)
	_check(_field.removed == 45 and _reported == 45, "Next 23 arrive while shopping; no lost half-pieces")
	_tick(90)
	_check(_field.removed == 64 and _field.remaining == 4 and _reported == 64 and game.pieces_collected == before + 64,
			"Only both astern strips are paid once; the bow, centre, far side and tail stay put")
	var value: float = 32.0 * (bottle.value + can.value) * combo.multiplier()
	_check(recycler.get(&"bulk_pieces") == 64 and is_equal_approx(recycler.get(&"bulk_value"), value)
			and game.coins == 0.0 and game.hold.size() == 1 and combo.count == 4.0 and combo.time_left == time_left,
			"Real types reach the bulk lane without touching the hold or adding to or refreshing a streak")
	for i: int in 600:
		recycler.call(&"_physics_process", STEP)
	_check(game.pieces_recycled == 64 and is_equal_approx(game.coins, value * recycler.call(&"value_multiplier")),
			"The Recycler applies the Ocean 3 bonus and pays once")
	p.apply(shop.find(&"wake_width"), 5)
	_net.call(&"refresh")
	_tick(9)
	_check(_field.count[fringe] == 0 and _field.removed == 65, "Outriggers reach the far bank, not farther aft")
	p.apply(shop.find(&"horizon"), 1)
	p.apply(shop.find(&"wake_rate"), 5)
	boat.set(&"boat_def", p.boat)
	boat.call(&"place", 0.0, 0.0, PI * 0.5)
	boat.global_position = Vector3.DOWN * 3.0
	boat.reset_physics_interpolation()
	boat.set(&"velocity", Vector2.LEFT * 5.0)
	_net.call(&"refresh")
	_fill(17.5, -13.5, 32)
	_fill(17.5, -12.5, 32)
	_tick(9)
	_net.call(&"_process", STEP)
	_check(_field.removed == 110 and _reported == 110 and _net.get(&"pieces_collected") == 110,
			"Turned Horizon uses both winches' full 45-piece limit on one bank even below a swell")
	var gear: Node3D = _net.get_child(0) as Node3D
	# Headless rendering doesn't store MultiMesh transforms. Check the knot
	# positions the rig passes into the batch instead.
	var front: PackedVector3Array = gear.get(&"_front")
	var outer: Vector3 = front[front.size() - 1]
	var expected := Vector3(p.boat.hull_half_length, 0.0,
			-p.boat.hull_half_width - purchase.grants_tool.area_radius * p.stat(&"wake_width", 1.0))
	expected += WaveMath.displacement(expected.x, expected.z, WaveMath.shader_time)
	_check(Vector2(outer.x, outer.z).distance_to(Vector2(expected.x, expected.z)) < 0.01
			and outer.y > expected.y and outer.y < expected.y + 0.3,
			"Outer float marks the upgraded edge on the water, not the submerged deck")
	_tick(90)
	_check(_field.remaining == 3 and _reported == 129, "An empty bank can't pay a second time")
	# Cross the edge of the map. Only a sliver of the starboard net is in bounds.
	boat.call(&"place", 24.0, -12.0, 0.0)
	boat.set(&"velocity", Vector2.UP * 4.0)
	_fill(31.5, 5.5)
	_tick(9)
	_check(_reported == 130 and _field.remaining == 3, "The map edge clips, not wraps, a wide net")
	# At 36 m/s the ship moves 5.4 metres between reels. This piece crosses
	# the whole 3 m net before that interval is up.
	boat.call(&"place", 0.0, 0.0, 0.0)
	boat.set(&"velocity", Vector2.UP * 36.0)
	var crossed: int = _fill(9.5, 14.5)
	for i: int in 9:
		boat.position.z -= 36.0 * STEP
		_tick(1)
	_check(_reported == 131 and _field.count[crossed] == 0, "A fast pass doesn't skip the water between ticks")
	boat.set(&"boat_def", shop.starting_boat)
	_net.call(&"refresh")
	_tick(60)
	_check(not _net.visible, "Even a free grant can't fit the nets on a small hull")
	rig.free()
	quit(1 if _failures > 0 else 0)
