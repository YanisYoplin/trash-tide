extends SceneTree
## godot --headless --path . --script res://tests/test_deck_crew.gd -- --capture
## Small, real grid, deckhands and Recycler. No save file or scene startup.

const Cast = preload("res://scripts/systems/CrewCast.gd")
const RULES: CrewDef = preload("res://data/crew.tres")
var _failed: int = 0
var _announced: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _bulk(_where: Vector3, pieces: int, source: StringName) -> void:
	if source == &"crew":
		_announced += pieces


func _run() -> void:
	quit(1) # Don't leave a broken test running forever.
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
	can.is_metal = true
	balance.trash_types = [bottle, can]
	game.reset_progress(balance, shop)
	var p: Progress = game.progress
	var field := TrashField.new()
	field.generate(balance)
	p.apply(shop.find(&"hire_crew"), 4)
	_check(CrewDef.estimated_intake(p) == 0.0, "No workers or Night Shift income on a hull without stations")
	p.apply(shop.find(&"harbor_sentinel"), 1)
	var hands: float = CrewDef.estimated_intake(p)
	_check(hands > 0.0 and CrewDef.active_count(p, p.boat) == 2 and CrewDef.equipment(p, 0).kind == &"hands",
			"The Sentinel has two stations; missing tools fall back to hands")
	_check(not CrewDef.assign(p, -1, &"hands") and not CrewDef.assign(p, 2, &"hands")
			and not CrewDef.assign(p, 0, &"net") and p.crew_tools.is_empty(), "Invalid stations and unowned gear are refused")
	var rig := Node3D.new()
	root.add_child(rig)
	var world: Node = load("res://scripts/world/World.gd").new()
	var boat: Node3D = load("res://scripts/entities/Boat.gd").new()
	rig.add_child(boat)
	boat.set(&"boat_def", p.boat)
	world.set(&"_boat", boat)
	world.field = field
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	rig.add_child(recycler)
	recycler.call(&"setup", RecyclerDef.new(), FeelDef.new(), field.types)
	var big: Node3D = load("res://scripts/systems/BigTools.gd").new()
	rig.add_child(big)
	big.set(&"field", field)
	big.set(&"recycler", recycler)
	world.big_tools = big
	var crew: Node3D = load("res://scripts/systems/DeckCrew.gd").new()
	rig.add_child(crew)
	game.set_state(game.State.TITLE)
	crew.call(&"setup", world)
	_tick(crew, 60)
	_check(crew.call(&"count") == 0 and not crew.visible, "No live crew at the title")
	game.set_state(game.State.PLAYING)
	_tick(crew, 1)
	_check(crew.call(&"count") == 2 and crew.visible and crew.process_mode == Node.PROCESS_MODE_PAUSABLE,
			"The two hired sailors appear in play and obey pause")
	p.apply(shop.find(&"horizon"), 1)
	boat.set(&"boat_def", p.boat)
	for id: StringName in [&"scoop_net", &"grabber_stick", &"magnet_pulse", &"vacuum_hose"]:
		p.apply(shop.find(id), 1)
	var base: float = CrewDef.estimated_intake(p)
	var net: CleanupTool = CleanupTool.create(CrewDef.equipment(p, 0), p)
	var reach: float = RULES.reach(net)
	p.apply(shop.find(&"crew_speed"), 25)
	p.apply(shop.find(&"crew_reach"), 25)
	_check(base > hands and is_equal_approx(CrewDef.estimated_intake(p), base * p.stat(&"crew_speed", 1.0))
			and is_equal_approx(RULES.reach(net), reach + p.stat(&"crew_reach", 0.0)), "Upgrades use the live shop stats")
	_tick(crew, 1)
	_check(crew.call(&"count") == 4, "Horizon activates the two extra hires")
	var workers: Array = crew.get(&"_workers")
	for i: int in workers.size():
		var w: RefCounted = workers[i]
		var line: Cast = w.get(&"line")
		var model: Node3D = w.get(&"model")
		_check(line.tool.def.kind == CrewDef.SPECIALTIES[i] and model.position == p.boat.crew_stations[i]
				and model.get_child_count() >= 5, "Station %d moves to its new deck mark with a visible tool" % i)
	_test_casts(p, balance)
	for i: int in 4:
		var feet: Vector3 = p.boat.crew_stations[i]
		var cell: int = field.index_of(field.world_to_cell(signf(feet.x) * 8.0, feet.z))
		for k: int in 8:
			field.add_piece(cell, 1 if i == 2 else 0)
	game.hold_push(0)
	var start: int = game.pieces_collected
	var combo: Combo = game.combo
	combo.add(10.0)
	var active: ToolDef = p.active_tool()
	root.get_node(^"EventBus").connect(&"bulk_collected", _bulk)
	game.set_state(game.State.CINEMATIC)
	_tick(crew, 100)
	_check(field.removed == 0 and not crew.visible, "Cinematics don't run the crew")
	game.set_state(game.State.SHOP)
	var first_model: Node3D = workers[0].model
	var gear: Node3D = first_model.call(&"tip_node")
	var rest: Vector3 = gear.position
	workers[0].timer = 0.0 # End the break after the earlier empty search.
	_tick(crew, 11)
	_check(gear.position.distance_to(rest) > 0.5 and field.removed == 0,
			"The worker casts a visible net before the first paid strike")
	var other: RefCounted = workers[1]
	_check(CrewDef.assign(p, 0, &"vacuum"), "A second station can borrow the vacuum mid-cast")
	_tick(crew, 1)
	_check(workers[0].model != first_model and workers[0].model.get(&"_kind") == &"vacuum"
			and workers[0].line.tool.def.kind == &"vacuum" and workers[1] == other and field.removed == 0,
			"Switching cancels the unpaid cast, changes the prop and leaves the other sailor alone")
	_tick(crew, 15)
	var remaining_wait: float = workers[0].timer + workers[0].rest
	_check(crew.call(&"station_catches", 0) > 0 and workers[0].line.types.size() > 0, "The replacement hose lands a real catch")
	for kind: StringName in [&"net", &"hands", &"magnet", &"net"]:
		CrewDef.assign(p, 0, kind)
		_tick(crew, 1)
	_check(is_equal_approx(workers[0].timer, remaining_wait - 4.0 / 60.0), "Rapid swaps cannot reset a paid cast's cooldown")
	_check(crew.call(&"station_catches", 0) == 0 and crew.get(&"pieces_collected") > 0,
			"Only the station's comparison tally resets on a swap")
	_tick(crew, 69)
	var before: int = field.removed
	_check(before > 0 and before < 32, "The crew actually works while shopping")
	game.set_state(game.State.PLAYING)
	_tick(crew, 700)
	var value: float = 24.0 * bottle.value + 8.0 * can.value
	_check(field.remaining == 0 and field.removed == 32 and _announced == 32 and game.pieces_collected == start + 32,
			"Each real removal is reported and credited exactly once")
	_check(recycler.get(&"bulk_pieces") == 32 and is_equal_approx(recycler.get(&"bulk_value"), value)
			and game.coins == 0.0 and combo.count == 10.0 and game.hold.size() == 1 and active == p.active_tool(),
			"No combo earned or borrowed, no instant coins, no effects on full hold or tool selection")
	for i: int in 600:
		recycler.call(&"_physics_process", 1.0 / 60.0)
	_check(game.pieces_recycled == 32 and is_equal_approx(game.coins, value * recycler.call(&"value_multiplier")),
			"The Recycler pays once and only once, including after the sea is empty")
	_test_inheritance(world, crew, p, rig)
	world.free()
	rig.free()
	quit(1 if _failed > 0 else 0)


func _tick(crew: Node, frames: int) -> void:
	for i: int in frames:
		crew.call(&"_physics_process", 1.0 / 60.0)


## Drive one worker at a time so we can check the exact contents of each batch.
func _test_inheritance(world: Node, crew: Node, p: Progress, rig: Node) -> void:
	var field: TrashField = world.field
	var big: Node = world.big_tools
	world.late_game = load("res://data/late_game.tres")
	world.perks_def = load("res://data/perks.tres")
	big.late = world.late_game
	var coil: Node = load("res://scripts/systems/StormCoil.gd").new()
	rig.add_child(coil)
	big.coil = coil
	coil.setup(big)
	var player: Node = load("res://scripts/systems/PlayerControl.gd").new()
	rig.add_child(player)
	world.player_control = player
	CrewDef.assign(p, 1, &"net")
	crew.refresh()
	var workers: Array = crew._workers
	var net: CleanupTool = workers[0].line.tool
	var size_before: float = net.area_radius()
	var interval: float = RULES.cycle(net)
	var hose: CleanupTool = workers[3].line.tool
	var angle: float = hose.cone_half_angle()
	var magnet: CleanupTool = workers[2].line.tool
	var load_before: int = RULES.capacity(magnet)
	for id: StringName in [&"channel_cutter", &"storm_coil", &"cut_recovery", &"net_size", &"quick_hands",
			&"fan_nozzle", &"magnet_throw", &"vacuum_power", &"magnet_strength"]:
		p.apply(p.shop.find(id), p.shop.find(id).max_level)
	crew.refresh()
	_check(workers[0].line.tool == net and net.area_radius() > size_before and RULES.cycle(net) < interval
			and workers[1].line.tool.area_radius() == net.area_radius(), "Both assigned nets improve without a re-equip")
	_check(RULES.capacity(magnet) > load_before and RULES.reach(magnet) > 40.0
			and hose.cone_half_angle() > angle and RULES.capacity(hose) > RULES.pieces_per_tick,
			"Magnet Sling, Fan Nozzle and late capacity upgrades aren't clipped at the old limits")
	var cutter: CleanupTool = CleanupTool.create(p.tool_of_kind(&"cutter"), p)
	cutter.start_cooldown()
	player._cutter = cutter
	player._refund_left = cutter.cooldown() * p.stat(&"cut_recovery", 0.0)
	player._refund_per_piece = player._refund_left / float(big.late.hot_swap_pieces)
	var add: Dictionary[StringName, float] = {Progress.PERK_NET_MAGNET: 1.0}
	p.set_skill_mods(add, {})
	field.clear_dirty()
	var start: int = field.removed
	var cell: int = field.index_of(field.world_to_cell(-8.0, 0.0))
	field.add_piece(cell, 0)
	var outer: int = field.index_of(field.world_to_cell(-11.0, 0.0))
	player._hovered = Vector2i(outer, field.add_piece(outer, 1))
	player._pending.append(Vector2i(outer, field.add_piece(outer, 1)))
	field.add_piece(outer, 0)
	for i: int in world.perks_def.net_magnet_pieces + 1:
		field.add_piece(outer, 1)
	# Station zero faces left. Switching it away and back starts a new search.
	CrewDef.assign(p, 0, &"hands")
	crew.refresh()
	CrewDef.assign(p, 0, &"net")
	crew.refresh()
	var sailor: RefCounted = workers[0]
	crew._work(sailor)
	crew._work(sailor)
	_check(field.removed == start + 1 and sailor.line.continuing, "A real scoop earns a second pass")
	crew._work(sailor)
	var net_total: int = 1 + world.perks_def.net_magnet_pieces
	_check(field.removed == start + net_total and not sailor.line.continuing and field.remaining == 4
			and field.is_slot_alive(outer, 0) and field.is_slot_alive(outer, 1) and field.is_slot_alive(outer, 2)
			and coil.charge() == 0.0 and cutter.charge() == 0.0,
			"Mesh takes only spare metal up to its own limit, without powering the Rig")
	for kind: StringName in [&"magnet", &"vacuum"]:
		CrewDef.assign(p, 0, kind)
		crew.refresh()
		sailor = workers[0]
		for x: int in range(8, 12):
			cell = field.index_of(field.world_to_cell(-float(x), 0.0))
			for i: int in 28:
				field.add_piece(cell, 1 if kind == &"magnet" else 0)
		crew._work(sailor)
		var before: int = field.removed
		var lim: int = big.late.pieces_per_frame
		big.late = big.late.duplicate()
		world.late_game = big.late
		big.late.pieces_per_frame = field.pending_removed.size()
		crew._work(sailor)
		_check(field.removed == before, "A full frame defers the catch")
		big.late.pieces_per_frame = lim
		var peak: int = 0
		for tick: int in 100:
			field.clear_dirty()
			crew._work(sailor)
			peak = maxi(peak, field.pending_removed.size())
			if not sailor.line.continuing:
				break
		var eligible: int = field.removed - start - net_total
		_check(peak <= RULES.pieces_per_tick and field.removed - before > peak and not sailor.line.continuing
				and coil._stored == eligible and is_equal_approx(cutter.charge(), eligible * player._refund_per_piece / cutter.cooldown())
				and big.recycler.bulk_pieces == field.removed - start and _announced == field.removed,
				"%s: %d real pieces over bounded ticks, one payment and one charge per piece" % [kind, field.removed - before])


func _test_casts(p: Progress, balance: BalanceDef) -> void:
	var field := TrashField.new()
	field.generate(balance)
	var line := Cast.new()
	line.tool = CleanupTool.create(p.tool_of_kind(&"magnet"), p)
	line.place(p.boat, Vector3(-0.5, 0.8, 0.0), Vector3.ZERO, PI * 0.5)
	var cell: int = field.index_of(field.world_to_cell(0.0, 8.0))
	var pending: Array[Vector2i] = []
	field.add_piece(cell, 0)
	var metal := Vector2i(cell, field.add_piece(cell, 1))
	_check(not line.scan(field, false, metal, pending), "A magnet leaves non-metal and the captain's aim alone")
	pending.append(metal)
	_check(not line.scan(field, false, Cast.MISS, pending), "A swing in progress gets first pick")
	pending.clear()
	line.cursor = 0
	_check(line.scan(field, false, Cast.MISS, pending), "An inset station reaches off the correct rail after a turn")
	field.remove_piece(cell, metal.y)
	_check(not line.scan(field, true, Cast.MISS, pending) and line.types.is_empty() and field.remaining == 1,
			"A lost target isn't paid and doesn't turn a magnet into a net")
	field.add_piece(cell, 1)
	_check(line.scan(field, true, Cast.MISS, pending) and line.types == PackedInt32Array([1]) and field.remaining == 1,
			"Only metal enters the magnet haul")
	line.tool = CleanupTool.create(p.tool_of_kind(&"stick"), p)
	field.remove_piece(cell, 0)
	field.add_piece(field.index_of(field.world_to_cell(0.0, 22.0)), 0)
	var found: bool = line.scan(field, false, Cast.MISS, pending)
	_check(not found and line.cursor > 0, "A distant target doesn't cause an unlimited search")
	for i: int in 20:
		if line.scan(field, false, Cast.MISS, pending):
			found = true
			break
	_check(found and line.scan(field, true, Cast.MISS, pending), "The next searches finish the job at upgraded range")
