extends SceneTree
## godot --headless --path . --script res://tests/test_evolutions.gd
## The real machines, stepped separately so no other tool can steal a catch.

const Evolution = preload("res://scripts/systems/GearEvolution.gd")
var _checks: int = 0
var _failed: int = 0
var _state: Node
var _world: Node
var _field: TrashField
var _recycler: Node
var _progress: Progress


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	quit(1) # A script error should not hang or report success.
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.get(&"persist") or settings.call(&"any_chat_on"):
		return
	_state = root.get_node(^"GameState")
	_world = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_world.call(&"start_playing")
	_field = _world.get(&"field")
	_recycler = _world.get(&"recycler")
	_progress = _state.get(&"progress")
	_progress.apply(_progress.shop.find(&"ocean_ark"), 1)
	_world.call(&"swap_boat", _progress.boat)
	_check(Evolution.hint(&"bigger_pockets", _progress).is_empty(), "no unrelated hint")
	for group: Array[StringName] in [Evolution.CRANE, Evolution.CHARGES, Evolution.BOOMS, Evolution.DRONES]:
		_test_levels(group)
	_world.call(&"_refresh_late_gear")
	_world.call(&"_refresh_deck_gear")
	var start: int = _field.removed
	var collected: int = _state.get(&"pieces_collected")
	var recycled: int = _state.get(&"pieces_recycled")
	var coins: float = _state.get(&"coins")
	if not _test_claw() or not _test_charges() or not _test_booms() or not _test_drones():
		return
	var taken: int = _field.removed - start
	_check(_state.get(&"pieces_collected") == collected + taken and _recycler.call(&"waiting") == taken,
			"every piece leaves the grid, counts and enters the Recycler exactly once")
	var owed: float = _recycler.call(&"waiting_coins")
	for i: int in 360:
		_recycler.call(&"_physics_process", 1.0 / 60.0)
	_check(_state.get(&"pieces_recycled") == recycled + taken and owed > 0.0
			and is_equal_approx(_state.get(&"coins"), coins + owed), "both lanes pay the quoted amount exactly once")
	print("Gear evolutions: %d passed, %d failed; %d pieces, %.1f coins" % [_checks - _failed, _failed, taken, owed])
	_world.free()
	quit(1 if _failed > 0 else 0)


func _test_levels(group: Array[StringName]) -> void:
	var preview: String = Evolution.hint(group[0], _progress)
	for id: StringName in group:
		var u: UpgradeDef = _progress.shop.find(id)
		_progress.apply(u, u.max_level)
		_check(not preview.is_empty() and not preview.contains("\n"), "short preview for %s" % id)
	var restored := Progress.new(_progress.shop)
	restored.restore(_progress.saved_levels(), _progress.saved_slots(), _progress.active_slot)
	for id: StringName in group:
		var status: String = Evolution.hint(id, restored)
		_check(Evolution.active(group, restored) and not status.is_empty() and status != preview, "restored %s" % id)
		restored.levels[id] -= 1
		_check(not Evolution.active(group, restored) and Evolution.hint(id, restored) == preview, "one short: %s" % id)
		restored.levels[id] += 1


func _test_claw() -> bool:
	var player: Node = _world.get(&"player_control")
	var claw: CleanupTool = CleanupTool.create(_progress.tool_of_kind(&"crane"), _progress)
	var at := Vector2(10.5, 0.5)
	var metal: int = 0
	while not _field.types[metal].is_metal:
		metal += 1
	# A guaranteed metal target beyond the normal claw.
	var cell: int = _field.index_of(_field.world_to_cell(at.x + ceilf(claw.area_radius()) + 1.0, at.y))
	_field.add_piece(cell, metal)
	var before: int = _field.removed
	_check(player.call(&"auto_crane", claw, at), "autopilot dispatch")
	var k: int = 0
	var cranes: Array = player.get(&"cranes")
	while not cranes[k].call(&"is_busy"):
		k += 1
	var base: int = player.get(&"_crane_jobs")[k].targets.size()
	player.call(&"_on_crane_clamped", Vector3(at.x, 0.0, at.y), k)
	var bonus: int = _field.removed - before - base
	_check(base > 0 and bonus > 0 and bonus <= Evolution.DEF.magnet_limit and _recycler.call(&"waiting") == bonus,
			"magnet is extra; ordinary catch stays on the crane")
	var sweep: Evolution = player.get(&"_magnet")
	var all_metal: bool = true
	for ty: int in sweep.types:
		all_metal = all_metal and _field.types[ty].is_metal
	_check(all_metal and sweep.types.size() == bonus, "magnet only pulls metal")
	cranes[k].call(&"unload_before_removal")
	return true


func _test_charges() -> bool:
	var charges: Node = _world.get(&"charges")
	var late: LateGameDef = _world.get(&"late_game")
	var before: int = _field.removed
	charges.call(&"_boom", Vector3(-12.5, 0.0, 0.5))
	var job: ClearJob = charges.get(&"_jobs")[0]
	var whirl: ClearJob = charges.get(&"_undertow")
	var visible: bool = false
	var peak: int = 0
	for i: int in 180:
		var start: int = _field.removed
		var spare: int = charges.call(&"_update_jobs")
		if charges.get(&"_undertow") != null:
			charges.call(&"_update_undertow", 1.0 / 60.0, spare)
			visible = visible or charges.get(&"_eye").visible
		peak = maxi(peak, _field.removed - start)
	_check(visible and charges.get(&"_undertow") == null and not charges.get(&"_eye").visible, "spiral opens and closes")
	_check(job.taken > 0 and whirl.taken > 0 and whirl.taken <= Evolution.DEF.vortex_limit
			and _field.removed - before == job.taken + whirl.taken and peak <= late.charge_pieces_per_frame,
			"blast and aftershock share the budget")
	_check(not _world.get(&"big_tools").call(&"is_busy", &"whirlpool"), "no hotbar lockout")
	return true


func _test_booms() -> bool:
	var booms: Node = _world.get(&"booms")
	var boat: Node3D = _world.call(&"boat_node")
	booms.call(&"_place_floats", boat.global_transform)
	var before: int = _field.removed
	booms.call(&"_twin_jets", 1.0)
	_check(_field.removed == before, "no jets at rest")
	boat.set(&"throttle", 1.0)
	booms.call(&"_twin_jets", 1.0)
	var n: int = _field.removed - before
	booms.call(&"_twin_jets", 0.01)
	_check(n > 0 and n <= 2 * Evolution.DEF.jet_limit and _field.removed == before + n, "tip caps and cooldown")
	boat.set(&"throttle", 0.0)
	return true


func _test_drones() -> bool:
	var drones: Node = _world.get(&"drones")
	var d: RefCounted = drones.get(&"_drones")[0]
	var states: Dictionary = drones.get_script().get_script_constant_map()["State"]
	var before: int = _field.removed
	var waiting: int = _recycler.call(&"waiting")
	d.set(&"spot", Vector2(0.5, 25.5))
	d.set(&"pos", Vector3(0.5, 3.4, 25.5))
	drones.call(&"_scoop", d, Vector3(0.5, 0.0, 25.5))
	var bag: int = _field.removed - before
	drones.call(&"_go", d, states["BACK"])
	d.set(&"timer", Evolution.DEF.scan_interval)
	drones.call(&"_update_beam", d, 0.01)
	var bonus: int = _field.removed - before - bag
	_check(bag > 0 and bonus > 0 and bonus <= Evolution.DEF.beam_limit and d.get(&"beam").visible,
			"a return flight adds a beam catch")
	d.set(&"timer", 1.0)
	drones.call(&"_update_beam", d, 1.0)
	_check(_field.removed == before + bag + bonus and _recycler.call(&"waiting") == waiting,
			"one beam per trip; the drone owes the whole bag until drop")
	drones.call(&"_drop", d)
	drones.call(&"_drop", d)
	_check(_recycler.call(&"waiting") == waiting + bag + bonus, "only one payout for the combined bag")
	return true
