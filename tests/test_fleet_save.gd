extends "res://tests/test_voyage_migration.gd"
## godot --headless --path . --script res://tests/test_fleet_save.gd
## Reuse the migration suite's isolated files, disabled chat and real title hooks.

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const DINGHY: int = FleetLog.Ship.DINGHY
const LAST: int = FleetLog.Ship.MOTHERSHIP


func _exercise() -> bool:
	# Produce a pre-fleet voyage with a similarly named, temporary drone rental.
	var world: Node = _scene.instantiate()
	_state.reset_progress(world.balance, world.shop, world.skill_tree, world.milestones_def)
	_state.ocean_number = FleetLog.RULES.oceans[LAST]
	for id: StringName in [&"horizon", &"cleaner_drones", &"fleet_charter"]:
		_state.progress.apply(world.shop.find(id), 1)
	world.fresh_ocean = true
	_saves.defer_until_play = true
	root.add_child(world)
	var legacy: Dictionary = _saves._snapshot(world)
	world.free()
	_expect(_write_native(legacy, 5) and not Save.read(_files.primary).has("fleet"), "genuine pre-fleet v5 record")
	var original: String = FileAccess.get_sha256(_files.primary)
	world = _title()
	_expect(_saves.has_loaded_game() and _state.progress.level(&"fleet_charter") == 1
			and _state.fleet.count() == 0 and _state.coins == 123.0
			and FileAccess.get_sha256(_files.primary) == original, "v5 keeps the rental and starts with no retired ships")
	_saves.begin_play()
	_expect(_saves._finish_write() and FileAccess.get_sha256(_files.primary.get_basename() + "_before_migration.dat") == original,
			"Continue archives v5 byte-for-byte")
	var migrated: Dictionary = Save.read(_files.primary)
	_expect(migrated.get("save_version") == 6 and migrated.get("fleet") == {}, "v6 writes even an empty log")
	world.start_playing(false)
	_state.set_state(_state.State.SHOP)
	_state.add_coins(20_000_000_000.0)
	var logbook: FleetLog = _state.fleet
	for i: int in FleetLog.IDS.size():
		_expect(_state.buy_fleet(i, FleetLog.Part.HULL), "launch ship %d" % i)
	_expect(_state.buy_fleet(DINGHY, FleetLog.Part.ENGINE) and _state.buy_fleet(DINGHY, FleetLog.Part.ENGINE)
			and _state.buy_fleet(LAST, FleetLog.Part.REACH) and _state.buy_fleet(LAST, FleetLog.Part.GEAR),
			"different upgrades on the first and last ships")
	_expect(_state.order_fleet(DINGHY, FleetLog.Order.NORTH_WEST) and _state.order_fleet(LAST, FleetLog.Order.DOCK),
			"save a patrol and a docked ship")
	# Older catches count toward sea trials. A new load goes through the real
	# bulk lane: Continue must neither lose it nor submit it a second time.
	var previous: int = FleetLog.RULES.sea_trials[DINGHY] - 1
	logbook.credit(DINGHY, previous)
	_state.count_collected(previous)
	var haul := PackedInt32Array()
	var field: TrashField = world.field
	for i: int in field.count.size():
		if field.take_from_cell(i, Vector2.ZERO, INF, 1, haul) > 0:
			break
	world.big_tools.haul(haul, Vector3.ZERO, &"fleet", 0.0)
	logbook.credit(DINGHY, haul.size())
	_expect(_state.buy_fleet(DINGHY, FleetLog.Part.SPECIAL), "signature unlocked by the saved catch")
	var purse: float = _state.coins
	var expected: Dictionary = logbook.snapshot()
	var pending: float = world.recycler.bulk_value
	_expect(_saves.save_now(), "worker finishes save during shopping")
	var saved: Dictionary = Save.read(_files.primary)
	_expect(saved.get("fleet") == expected and saved.get("coins") == purse and saved.get("bulk_pieces") == 1,
			"disk contains the full log, exact purse and pending cargo")
	var isolated: Dictionary = _saves._snapshot(world)
	logbook.credit(DINGHY, 100)
	logbook.set_order(LAST, FleetLog.Order.ESCORT)
	_expect(isolated.fleet == expected, "next tick cannot change the worker's copy")
	world.free()
	_state.set_state(_state.State.TITLE)
	world = _title()
	_expect(_saves.has_loaded_game() and _state.fleet != logbook and _state.fleet.snapshot() == expected
			and _state.coins == purse and not world.fleet.can_process(), "reload before Continue, without spending or working")
	_saves.begin_play()
	_expect(_saves._finish_write() and world.field.alive == field.alive and world.recycler.bulk_pieces == 1
			and world.recycler.bulk_value == pending and _state.pieces_collected == previous + 1
			and _state.fleet.special(DINGHY) and _state.fleet.catches[DINGHY] == previous + 1,
			"one removal, one cargo entry and one catch after Continue")
	_reject_bad_records(saved)
	var damaged: Dictionary = _saves._snapshot(world)
	damaged.fleet.leaky_dinghy.order = -1
	damaged.coins = 0.0
	world.free()
	_files.write(damaged)
	_expect(_files.success, "damaged order with a valid file checksum")
	world = _title()
	_expect(_saves.has_loaded_game() and _saves._recovered_slot == 1 and _state.fleet.snapshot() == expected
			and _state.coins == purse, "bad order recovers the entire previous checkpoint")
	var future: Dictionary = _saves._snapshot(world)
	world.free()
	_state.set_percent(100.0)
	_expect(_state.start_new_ocean() and _state.progress.active_charter() == null and _state.fleet.snapshot() == expected,
			"New Ocean+ ends the drone charter, not Fleet Command")
	_expect(_write_native(future, Save.SAVE_VERSION + 1), "future file ahead of a valid v6 backup")
	var protected_digest: String = FileAccess.get_sha256(_files.primary)
	world = _title()
	_saves.begin_play()
	_expect(_saves.is_protected() and not _saves.has_loaded_game() and _state.fleet.count() == 0
			and not _saves.save_now() and not _saves.start_new_game() and FileAccess.get_sha256(_files.primary) == protected_digest,
			"a newer primary cannot be replaced by a v6 backup or a fresh game")
	world.free()
	return true


func _reject_bad_records(saved: Dictionary) -> void:
	var live: FleetLog = _state.fleet
	var before: Dictionary = live.snapshot()
	var progress: Progress = _state.progress
	var purse: float = _state.coins
	# Reuse the large, read-only grid. Only the small records under test differ.
	var candidate: Dictionary = saved.duplicate()
	candidate.coins = 1.0
	candidate.erase("fleet")
	_expect(not _saves._restore_progress(candidate), "missing v6 log is not an empty fleet")
	candidate.fleet = []
	_expect(not _saves._restore_progress(candidate), "wrong log type")
	candidate.fleet = saved.fleet.duplicate(true)
	candidate.fleet.leaky_dinghy.catches = 0
	_expect(not _saves._restore_progress(candidate), "signature requires the recorded sea trials")
	candidate.fleet = saved.fleet
	candidate.ocean_number = FleetLog.RULES.oceans[LAST] - 1
	_expect(not _saves._restore_progress(candidate), "cannot commission the Mothership on an earlier sea")
	candidate.ocean_number = saved.ocean_number
	candidate.levels = saved.levels.duplicate()
	candidate.levels.erase(&"horizon")
	candidate.levels[&"harbor_sentinel"] = 1
	_expect(not _saves._restore_progress(candidate), "use the candidate flagship, not the live Horizon")
	candidate.levels = saved.levels
	candidate.fleet = {}
	candidate.removed += 1
	_expect(not _saves._restore_progress(candidate), "reject a bad grid after accepting its empty log")
	_expect(_state.fleet == live and live.snapshot() == before and _state.coins == purse and _state.progress == progress,
			"failed candidates leave the live fleet, gear and coins untouched")
