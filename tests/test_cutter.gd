extends SceneTree
## godot --headless --path . --script res://tests/test_cutter.gd -- --capture
## Exercise the exact edges on a small grid, then use the real hotbar and sea.

const Sweep = preload("res://scripts/systems/CutterSweep.gd")
const CUTTER: ToolDef = preload("res://data/tools/channel_cutter.tres")
const DT: float = 1.0 / 60.0
var _failed: int = 0
var _reported: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _run() -> void:
	quit(1) # A script error must not look like a passing test.
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on():
		printerr("Run headless with -- --capture so saves and live chats stay off.")
		return
	if _geometry() and _play() and _failed == 0:
		quit(0)


func _geometry() -> bool:
	var b := BalanceDef.new()
	b.grid_size = 32
	b.total_trash = 0
	b.min_per_cell = 0
	b.lucky_duck_distance = 0.0
	b.trash_types = [TrashType.new()]
	var field := TrashField.new()
	field.generate(b)
	var def := CUTTER.duplicate() as ToolDef
	def.reach = 15.0
	def.area_radius = 2.25
	var tool := CleanupTool.create(def, null)
	var shot := Sweep.new()
	var a := Vector2(-4.25, 3.5)
	var axis := Vector2(0.6, -0.8)
	var far: Vector2 = a + axis * 100.0
	_check(not shot.has_target(field, a, far, def.area_radius) and not shot.launch(field, a, far, tool),
			"An empty lane pointed past the map edge does not spend a shot")
	# Use all 32 bits of every cell, then check the exact rectangle independently.
	for cell: int in field.count.size():
		for slot: int in TrashField.SLOTS:
			field.add_piece(cell, 0)
	_check(shot.launch(field, a, far, tool) and is_equal_approx(shot.distance, def.reach), "Long aim clamps to reach")
	var types := PackedInt32Array()
	var keys := PackedInt32Array()
	var stolen: int = field.index_of(field.world_to_cell(2.0, -4.0))
	field.remove_piece(stolen, 0) # Another collector beats the wave.
	shot.step(field, def.strike_time, 0, types, keys)
	_check(types.is_empty() and shot.front < def.reach, "No budget: the crest waits rather than racing ahead")
	var peak: int = 0
	for i: int in 1000:
		var before: int = shot.taken
		shot.step(field, DT, 7, types, keys)
		peak = maxi(peak, shot.taken - before)
		if shot.is_done():
			break
	var wrong: int = 0
	for i: int in field.count.size():
		for slot: int in TrashField.SLOTS:
			var d: Vector2 = field.slot_position(i, slot) - a
			var inside: bool = d.dot(axis) >= 0.0 and d.dot(axis) <= def.reach and absf(d.cross(axis)) <= def.area_radius
			if field.is_slot_alive(i, slot) == inside:
				wrong += 1
	_check(wrong == 0 and shot.is_done() and not shot.has_target(field, a, a + axis * def.reach, def.area_radius),
			"Diagonal cut leaves every piece outside the sides, stern and far end untouched")
	_check(peak == 7 and shot.taken == field.removed - 1 and shot.taken == keys.size() and not types.has(-1),
			"Tiny frame budget resumes mid-cell and never credits the stolen piece")
	def.pieces_per_action = 45
	# Start in a full row clear of the first shot's diagonal.
	var full := Vector2(12.0, 10.0)
	shot.launch(field, full, full + Vector2.LEFT * def.reach, tool)
	shot.step(field, def.strike_time, 200, types, keys)
	_check(shot.taken == 45 and shot.is_done() and shot.front < 1.0, "A capped shot stops next to the ship, not at the far end")
	return true


func _tap(player: Node) -> void:
	var event := InputEventAction.new()
	event.action = &"grab"
	event.pressed = true
	player._unhandled_input(event)
	event.pressed = false
	player._unhandled_input(event)


func _play() -> bool:
	var game: Node = root.get_node(^"GameState")
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.start_playing(false)
	var shop: ShopDef = world.shop
	game.ocean_number = 2
	game.grant(shop.find(&"eco_clipper"), 1)
	world.showcase.skip()
	game.grant(shop.find(CUTTER.id), 1)
	var p: Progress = game.progress
	var player: Node = world.player_control
	var tool: CleanupTool = player.tool
	var big: Node = world.big_tools
	var field: TrashField = world.field
	var recycler: Node = world.recycler
	var lane: MeshInstance3D = big.get_node(^"ChannelCutter")
	world.tool_hands.advance(1.0)
	_check(p.active_tool() == CUTTER and tool.reaches_from_boat() and world.tool_hands.kind == CUTTER.kind,
			"Buying the Cutter puts the remote in the captain's hand and selects its slot")
	world.view.snap_to(0.0, 35.0)
	player._process(DT)
	_tap(player)
	_check(not lane.visible and tool.ready_to_use(), "A sky shot doesn't fire")
	world.view.look_at_point(Vector3(0.0, 0.0, -30.0))
	player._process(0.1)
	_check(lane.visible and player.aim() == &"grab" and is_equal_approx(lane.global_basis.z.length(), tool.reach()),
			"The preview extends beyond a close aim point to full reach")
	root.get_node(^"EventBus").connect(&"bulk_collected", func(_at: Vector3, pieces: int, source: StringName) -> void:
		if source == CUTTER.kind:
			_reported += pieces)
	var start: int = field.removed
	var money: float = game.coins
	while not game.is_hold_full():
		game.hold_push(0)
	var collected: int = game.pieces_collected
	_tap(player)
	_tap(player)
	_check(big.is_busy(CUTTER.kind) and player.tool_charge() == 0.0 and not tool.ready_to_use(),
			"Repeated presses with a full hold start one sweep and spend the charge")
	game.select_tool(p.slot_of(&"bare_hands"))
	world.view.snap_to(90.0, -30.0)
	var peak: int = 0
	for i: int in 600:
		field.clear_dirty() # Acknowledge the last frame's removals like TrashRenderer.
		var before: int = field.removed
		big._process(DT)
		player._process(DT)
		peak = maxi(peak, field.removed - before)
		if not big.is_busy(CUTTER.kind):
			break
	var n: int = field.removed - start
	_check(not lane.visible and n > 0 and n <= tool.max_pieces() and peak <= world.late_game.pieces_per_frame,
			"Sweep ends within both limits: %d pieces, peak %d per frame" % [n, peak])
	_check(_reported == n and game.pieces_collected - collected == n and recycler.bulk_pieces == n
			and game.is_hold_full() and game.coins == money, "Only real catches go to bulk, without instant coins")
	# Use the actual collision and steering rules, including slipping out of
	# any partly cleared cells under the stern after changing ships.
	var boat: Node3D = world.boat_node()
	boat.read_input = false
	boat.throttle = 1.0
	var route_clear: bool = true
	for metres: int in range(8, 26):
		if not boat.fits(0.0, -float(metres), 0.0):
			route_clear = false
	_check(route_clear, "The whole Clipper fits down the lane before it ploughs any trash")
	for i: int in 300:
		boat.sail_step(DT)
	var at: Vector3 = boat.global_position
	_check(at.z < -12.0 and boat.fits(at.x, at.z, boat.heading),
			"Clipper sailed %.1f m into the gap after the captain turned away and switched tools" % -at.z)
	game.select_tool(p.slot_of(CUTTER.id))
	_check(player.tool == tool and tool.charge() > 0.0 and tool.charge() < 1.0, "Off-slot cooldown ticks without resetting")
	for i: int in 600:
		recycler._physics_process(DT)
	_check(recycler.waiting() == 0 and game.coins > money, "The Recycler pays the whole sweep")
	game.ocean_number = 4
	game.grant(shop.find(&"cutter_size"), 1)
	game.grant(shop.find(&"quick_hands"), 1)
	game.grant(shop.find(&"cutter_reload"), 1)
	var expected: float = CUTTER.cooldown * p.stat(Progress.COOLDOWN_MULT, 1.0) * p.stat(&"cutter_reload", 1.0)
	_check(tool.area_radius() > CUTTER.area_radius and tool.max_pieces() > CUTTER.pieces_per_action
			and is_equal_approx(tool.cooldown(), expected) and expected < CUTTER.cooldown, "Width, capacity and stacked reload upgrades apply")
	world.set_first_person(false)
	InputDefaults.using_pad = true
	game.grant(shop.find(&"cut_recovery"), 6)
	player.camera_rig.snap_to(90.0, 40.0, 30.0)
	player._process(CUTTER.cooldown)
	_tap(player)
	_check(big.is_busy(CUTTER.kind), "The chase camera's controller aim fires the recharged tool")
	game.select_tool(p.slot_of(&"bare_hands"))
	_check(player.cutter_charge() == 0.0, "Hot Swap shows the empty charge off slot")
	player._refund_cutter(floori(world.late_game.hot_swap_pieces * 0.5))
	_check(is_equal_approx(player.cutter_charge(), 0.45), "half a batch earns half the refund")
	player._refund_cutter(world.late_game.hot_swap_pieces * 2)
	_check(is_equal_approx(player.cutter_charge(), 0.9), "extra catches can't exceed the shot's cap")
	InputDefaults.using_pad = false
	# Make all three jobs compete for the same per-frame allowance.
	var vortex: bool = big.fire(&"whirlpool", Vector3(30.0, 0.0, -30.0), 14.0, 3000)
	var laser: bool = big.fire(&"laser", Vector3(-30.0, 0.0, -30.0), 14.0, 3000)
	peak = 0
	for i: int in 600:
		field.clear_dirty() # Acknowledge the last frame's removals like TrashRenderer.
		var before: int = field.removed
		big._process(DT)
		peak = maxi(peak, field.removed - before)
		if not big.is_busy(CUTTER.kind) and not big.is_busy(&"laser") and not big.is_busy(&"whirlpool"):
			break
	_check(vortex and laser and peak <= world.late_game.pieces_per_frame and not big.is_busy(CUTTER.kind)
			and _reported > n, "Laser, whirlpool and Cutter share the removal budget")
	world.free()
	return true
