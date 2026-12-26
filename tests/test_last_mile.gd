extends SceneTree
## godot --headless --path . --script res://tests/test_last_mile.gd
## Isolated sea. Run the real steering and waterline checks, never a save.

const DT: float = 1.0 / 60.0
var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0).timeout.connect(func() -> void: quit(1))


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	var boat_script := load("res://scripts/entities/Boat.gd") as GDScript
	var boat := boat_script.new() as Node3D
	root.add_child(boat)
	var skiff := load("res://data/boats/fishing_skiff.tres") as BoatDef
	var ark := load("res://data/boats/ocean_ark.tres") as BoatDef
	_test_pass(boat, skiff, 0.5, 8.0, 24.0)
	_test_pass(boat, skiff, 0.5, 3.0, 13.0)
	_test_pass(boat, skiff, -45.5, 4.0, 18.0)
	_test_pass(boat, ark, 0.5, 17.0, 38.0)
	_test_blocked_turn(boat, skiff)
	_test_changes(skiff)
	_test_sonar(boat)
	boat.free()
	print("Last mile: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _empty() -> TrashField:
	var balance := BalanceDef.new()
	balance.grid_size = 98 # Partial chunks at the edge.
	balance.min_per_cell = 0
	balance.total_trash = 0
	var f := TrashField.new()
	f.generate(balance)
	return f


func _drop(f: TrashField, x: float, z: float, pieces: int = 1) -> int:
	var i: int = f.index_of(f.world_to_cell(x, z))
	for _n: int in pieces:
		f.add_piece(i, 0)
	return i


func _test_pass(boat: Node3D, d: BoatDef, x: float, ahead: float, distance: float) -> void:
	var f: TrashField = _empty()
	var deck := load("res://data/deck.tres") as DeckDef
	var pilot := Autopilot.new(deck, f)
	pilot.level = 2
	var lone: int = _drop(f, x, 0.5 - ahead)
	var patch: int = _drop(f, x, 0.5 - distance, 3)
	boat.call(&"change_def", d)
	boat.set(&"field", f)
	boat.set(&"autopilot", pilot)
	boat.call(&"place", x, 0.5, 0.0)
	boat.set(&"at_helm", false)
	var fits: bool = true
	var sideways: float = 0.0
	var bumps: int = boat.get(&"bumps")
	for tick: int in 60 * 30:
		boat.call(&"sail_step", DT)
		if tick == 0:
			_expect(pilot.target == f.cell_center(f.cell_of_index(patch)), d.display_name + " charts the patch, not empty water")
		var pos: Vector3 = boat.global_position
		fits = fits and bool(boat.call(&"fits", pos.x, pos.z, boat.get(&"heading")))
		sideways = maxf(sideways, absf(pos.x - x))
	var seg: Vector4 = HullShape.hull_segment(d, boat.global_position, float(boat.get(&"heading")))
	var gap: float = HullShape.distance_to_segment(f.cell_center(f.cell_of_index(patch)), seg) - d.waterline_half_width
	var note: String = "%s x=%.1f (side %.2f m, gap %.2f m)" % [d.display_name, x, sideways, gap]
	_expect(fits and bumps == int(boat.get(&"bumps")) and sideways > d.waterline_half_width, "clear detour: " + note)
	_expect(f.count[lone] == 1 and f.count[patch] == 3 and f.removed == 0, "nothing shoved or credited: " + note)
	_expect(gap > 0.0 and gap < deck.seek_stop_gap + 0.6 and absf(float(boat.call(&"forward_speed"))) < 0.4,
			"stops in collecting range: " + note)
	for slot: int in 3:
		f.remove_piece(patch, slot)
	boat.call(&"sail_step", DT)
	_expect(pilot.target == f.cell_center(f.cell_of_index(lone)), "returns for last piece: " + note)
	boat.set(&"at_helm", true)


## The skiff fits at its starting angle, but its bow can't turn through the
## lone piece. Stop for that catch instead of steering forever at the patch.
func _test_blocked_turn(boat: Node3D, skiff: BoatDef) -> void:
	var f: TrashField = _empty()
	var pilot := Autopilot.new(load("res://data/deck.tres") as DeckDef, f)
	pilot.level = 2
	var lone: int = _drop(f, 0.5, -1.5)
	var patch: int = _drop(f, 1.5, -12.5, 3)
	boat.call(&"change_def", skiff)
	boat.set(&"field", f)
	boat.set(&"autopilot", pilot)
	boat.call(&"place", 0.5, 0.9, deg_to_rad(40.0))
	boat.set(&"at_helm", false)
	_expect(boat.call(&"fits", 0.5, 0.9, deg_to_rad(40.0)) and not boat.call(&"fits", 0.5, 0.9, 0.0),
			"skiff starts clear but can't swing through north")
	for _tick: int in 60 * 30:
		boat.call(&"sail_step", DT)
	_expect(pilot.target == f.cell_center(f.cell_of_index(lone)) and is_zero_approx(float(boat.get(&"steer")))
			and is_zero_approx(float(boat.get(&"throttle"))), "wait for the nearby catch instead of forcing the turn")
	_expect(f.count[lone] == 1 and f.count[patch] == 3 and f.removed == 0, "no shove or free collection")
	f.remove_piece(lone, 0)
	boat.call(&"sail_step", DT)
	_expect(pilot.target == f.cell_center(f.cell_of_index(patch)), "resume the patch after the catch")
	boat.set(&"at_helm", true)


func _test_changes(d: BoatDef) -> void:
	var f: TrashField = _empty()
	var pilot := Autopilot.new(load("res://data/deck.tres") as DeckDef, f)
	pilot.level = 2
	var lone: int = _drop(f, 0.5, -7.5)
	var patch: int = _drop(f, 0.5, -22.5, 2)
	pilot.command(Vector3.ZERO, 0.0, d, DT)
	f.remove_piece(patch, 0)
	f.remove_piece(patch, 1)
	pilot.command(Vector3.ZERO, 0.0, d, DT)
	_expect(pilot.target == f.cell_center(f.cell_of_index(lone)), "helper took the patch mid-turn; go straight to the final piece")
	_drop(f, 0.5, -22.5, 2)
	_drop(f, -0.5, -7.5)
	pilot.engage(0.0, 0.0)
	pilot.command(Vector3.ZERO, 0.0, d, DT)
	_expect(pilot.target.y == -7.5, "never detour around a group")
	# A tiny chart leaves just one lane wide enough for the skiff.
	var b := BalanceDef.new()
	b.grid_size = 8
	b.min_per_cell = 0
	b.total_trash = 0
	f.generate(b)
	_drop(f, 0.5, 0.5)
	_drop(f, 0.5, -3.5, 3)
	pilot.engage(0.0, 0.0)
	var cmd: Vector2 = pilot.command(Vector3(0.5, 0.0, 3.0), 0.0, d, DT)
	_expect(pilot.target == Vector2(0.5, 0.5) and cmd == Vector2.ZERO, "neither side fits: wait for collection")


func _test_sonar(boat: Node3D) -> void:
	var f: TrashField = _empty()
	var late := load("res://data/late_game.tres") as LateGameDef
	var sonar_script := load("res://scripts/systems/Sonar.gd") as GDScript
	var sonar := sonar_script.new() as Node3D
	var juice_script := load("res://scripts/systems/Juice.gd") as GDScript
	var juice := juice_script.new() as Node
	root.add_child(juice)
	juice.set(&"feel", load("res://data/feel.tres"))
	juice.call(&"_build_splashes")
	juice.call(&"_build_canvas")
	root.add_child(sonar)
	sonar.call(&"setup", late, f, boat, juice)
	_expect(f.nearest_piece(Vector2.ZERO).x < 0, "empty water has no Sonar target")
	var left: int = _drop(f, -1.5, -1.5, 32)
	var right: int = _drop(f, -0.5, -1.5, 32)
	# First pair straddle a chunk boundary. Check against every live slot,
	# including bit 31, not just the piece in the nearest cell centre.
	for step: int in 41:
		var aim := Vector2(-1.2 + step * 0.01, -1.35)
		var actual: Vector2i = f.nearest_piece(aim)
		var dist2: float = INF
		for i: int in [left, right]:
			for slot: int in 32:
				dist2 = minf(dist2, aim.distance_squared_to(f.slot_position(i, slot)))
		_expect(actual.x >= 0 and aim.distance_squared_to(f.slot_position(actual.x, actual.y)) == dist2,
				"nearest actual slot at %s" % aim)
	f.clear_nearest(Vector2.ZERO, 64, 4.0)
	# Leave enough removed pieces for a second drop to stay under 2%.
	_drop(f, 1.5, 1.5, 32)
	_drop(f, 2.5, 1.5, 32)
	f.clear_nearest(Vector2.ZERO, 64, 4.0)
	var corner: int = _drop(f, 48.5, 48.5)
	boat.call(&"place", 0.0, 0.0, 0.0)
	_expect(sonar.call(&"nearest_piece") == Vector2.INF, "no pointer before a ping")
	_expect(bool(sonar.call(&"ping")), "a successful ping starts tracking")
	_expect(not bool(sonar.call(&"ping")), "the pointer doesn't bypass Sonar's cooldown")
	_expect(sonar.call(&"nearest_piece") == f.slot_position(corner, 0), "ping reaches the far corner")
	var next: int = f.index_of(f.world_to_cell(6.0, 0.0))
	f.move_piece(corner, 0, next)
	_expect(sonar.call(&"nearest_piece") == Vector2.INF, "a shoved piece leaves no stale pointer")
	sonar.call(&"_update_nearest", 1.0 / late.sonar_updates)
	_expect(sonar.call(&"nearest_piece") == f.slot_position(next, 0), "tracks the new slot without another ping")
	var closer: int = _drop(f, -2.5, 0.5)
	sonar.call(&"_update_nearest", DT)
	_expect(sonar.call(&"nearest_piece") == f.slot_position(next, 0), "no new search between scheduled checks")
	sonar.call(&"_update_nearest", 1.0 / late.sonar_updates)
	_expect(sonar.call(&"nearest_piece") == f.slot_position(closer, 0), "tracks a closer chat drop")
	boat.call(&"place", 3.0, 0.0, 0.0)
	sonar.call(&"_update_nearest", 1.0 / late.sonar_updates)
	_expect(sonar.call(&"nearest_piece") == f.slot_position(next, 0), "sailing changes which piece is nearest")
	f.remove_piece(next, 0)
	sonar.call(&"_update_nearest", 1.0 / late.sonar_updates)
	_expect(sonar.call(&"nearest_piece") == f.slot_position(closer, 0), "tracks the last actual piece")
	f.remove_piece(closer, 0)
	_expect(sonar.call(&"nearest_piece") == Vector2.INF, "finishing clears the pointer")
	sonar.free()
	juice.free()
