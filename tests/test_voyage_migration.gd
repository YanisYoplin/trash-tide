extends SceneTree
## godot --headless --path . --script res://tests/test_voyage_migration.gd
## Run the real load hooks on isolated fixtures, never on a player's files.

const Save = preload("res://scripts/resources/VoyageSave.gd")
var _files: Save
var _saves: Node
var _state: Node
var _scene: PackedScene
var _failed: int = 0
var _checks: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	quit(1)
	if DisplayServer.get_name() != "headless":
		return
	_saves = root.get_node(^"SaveSystem")
	_state = root.get_node(^"GameState")
	var settings: Node = root.get_node(^"Settings")
	if _saves.get(&"_normal_game") != false:
		return
	settings.set(&"persist", false)
	for key: StringName in [&"twitch_on", &"tiktok_on", &"social_on", &"streamerbot_on", &"custom_on"]:
		settings.set(key, false)
	if settings.call(&"any_chat_on"):
		return
	_files = Save.new("user://test_migration_%d_%d.dat" % [OS.get_process_id(), Time.get_ticks_usec()])
	_saves.set(&"_files", _files)
	if _saves.get(&"_files") != _files:
		return
	_saves.set(&"_normal_game", true)
	settings.set(&"persist", true)
	_scene = load("res://scenes/World.tscn") as PackedScene
	if not _exercise():
		_failed += 1
	_saves.call(&"_finish_write")
	_saves.set(&"_normal_game", false)
	settings.set(&"persist", false)
	_expect(_files.erase(), "scratch files removed")
	for suffix: String in ["_before_migration", "_before_migration_2", "_before_migration_3", "_before_migration_4", "_before_migration_5", "_before_migration_6", "_before_migration_7", "_before_new_game"]:
		var archive := Save.new(_files.primary.get_basename() + suffix + ".dat")
		_expect(archive.erase(), "scratch archive removed")
	print("Voyage migration: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _title() -> Node:
	_saves.set(&"defer_until_play", true)
	var world: Node = _scene.instantiate()
	root.add_child(world)
	_saves.call(&"_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_saves.call(&"_process", 0.0)
	_expect(not _saves.call(&"save_now") and _saves.get(&"_task") == -1, "no title writes even on focus loss")
	return world


func _exercise() -> bool:
	var world: Node = _title()
	_expect(not _saves.call(&"has_save") and not _saves.call(&"has_loaded_game"), "a first visit creates nothing")
	world.free()
	var legacy: Dictionary = _ttide()
	var backup: String = SaveCodec.backup_path(_files.primary, 2)
	_expect(SaveCodec.write_file(backup, legacy) == OK, "TTIDE backup fixture")
	var original: String = FileAccess.get_sha256(backup)
	var broken: Dictionary = legacy.duplicate(true)
	broken.field.types["keys"] = PackedInt32Array([-1])
	broken.game.coins = 9.0
	_expect(SaveCodec.write_file(_files.primary, broken) == OK, "malformed primary fixture")
	var before: String = FileAccess.get_sha256(_files.primary)
	var archive := Save.new(_files.primary.get_basename() + "_before_migration.dat")
	world = _title()
	_expect(_saves.call(&"has_loaded_game") and _state.get(&"coins") == 400.0, "newest valid backup wins without paying yet")
	_expect(not world.drones.can_process() and not world.recycler.can_process() and not world.perks.can_process(),
			"automation is idle behind the title even on a saved ship")
	_expect(not FileAccess.file_exists(archive.primary) and FileAccess.get_sha256(_files.primary) == before,
			"archive and conversion wait for Continue")
	var field: TrashField = world.get(&"field")
	_expect(field.size == 448 and field.field_seed == 4567 and field.removed == 1000 and field.remaining == 2
			and field.is_slot_alive(0, 31) and field.slot_type(0, 31) == 3, "larger TTIDE sea, high bit and sparse override")
	var p: Progress = _state.get(&"progress")
	var skills: SkillTree = _state.get(&"skills")
	_expect(p.boat.tier == 3 and p.recycler.tier == 2 and p.active_slot == 2 and p.active_tool().id == &"scoop_net"
			and p.owns_tool_kind(&"drones") and skills.is_owned(&"night_shift"), "gear, slot order and skills")
	_expect(_state.get(&"ocean_number") == 2 and _state.get(&"play_time_seconds") == 3700.0
			and _state.get(&"ocean_time_seconds") == 800.0 and _state.get(&"pieces_collected") == 984
			and _state.get(&"best_combo") == 2.5 and _state.get(&"eco_points") == 12
			and _state.get(&"tips_seen").has(&"sea_chart") and _state.get(&"milestone_times").has(&"first_sail"), "captain statistics")
	var stats: StreamStats = world.get(&"stream").get(&"stats")
	_expect(stats.helped == 16 and stats.top(&"help", 1) == [["Sam", 16, "twitch"]], "title credits keep the leaderboard")
	_saves.call(&"begin_play")
	_expect(_saves.call(&"_finish_write") and _state.get(&"coins") > 400.0, "Night Shift paid only on Continue")
	var purse: float = _state.get(&"coins")
	_saves.call(&"begin_play")
	var pile: HoldPile = world.get(&"hold_pile")
	_expect(_state.get(&"coins") == purse and pile.count() == 1 and pile.piece_combo(0) == 1.5
			and world.get(&"recycler").get(&"bulk_value") == 750.0, "receipt and cargo delivered once")
	_expect(FileAccess.get_sha256(archive.primary) == before and FileAccess.get_sha256(archive.backup_path(2)) == original,
			"both originals archived byte-for-byte")
	world.free()
	var converted: Dictionary = Save.read(_files.primary)
	_expect(converted.save_version == Save.SAVE_VERSION and converted.stream.helped == 16 and converted.coins == purse,
			"native checkpoint includes chat and pay")
	world = _title()
	field = world.get(&"field")
	_expect(field.size == 448 and field.slot_type(0, 31) == 3 and _state.get(&"coins") == purse,
			"imported footprint survives another launch")
	_expect(_saves.call(&"start_new_game") and not _saves.call(&"has_save") and not _saves.call(&"save_now"),
			"confirmed New Game detaches and clears all active slots")
	var old: String = _saves.call(&"old_game_path")
	_expect(Save.read(old).get("coins") == purse, "New Game protects previous voyage")
	world.free()
	world = _title()
	_expect(not _saves.call(&"has_loaded_game") and _state.get(&"coins") == 0.0, "reload after New Game starts blank")
	var native: Dictionary = _saves.call(&"_snapshot", world)
	world.free()
	_expect(_write_native(native.duplicate(true), 2), "Phase 9 fixture without mastery")
	world = _title()
	_expect(_saves.call(&"has_loaded_game") and _state.get(&"coins") == 123.0
			and _state.get(&"mastery").snapshot().is_empty(), "Phase 9 keeps the purse and starts without ranks")
	_saves.call(&"begin_play")
	_expect(_saves.call(&"_finish_write") and Save.read(_files.primary).has("mastery"), "new checkpoint includes ranks")
	world.free()
	_expect(_write_native(native.duplicate(true), 3), "v3 fixture with mastery")
	var v3_digest: String = FileAccess.get_sha256(_files.primary)
	world = _title()
	_expect(_saves.call(&"has_loaded_game") and _state.get(&"coins") == 123.0
			and FileAccess.get_sha256(_files.primary) == v3_digest, "v3 title stays read-only")
	_saves.call(&"begin_play")
	_expect(_saves.call(&"_finish_write") and Save.read(_files.primary).save_version == Save.SAVE_VERSION
			and FileAccess.get_sha256(_files.primary.get_basename() + "_before_migration_3.dat") == v3_digest,
			"Continue archives v3 intact and marks the active save too new for a v3 reader")
	world.free()
	_expect(_write_native(native.duplicate(true), 4), "v4 fixture before Ocean 4 refits")
	var v4_digest: String = FileAccess.get_sha256(_files.primary)
	world = _title()
	_expect(_saves.has_loaded_game() and _state.progress.level(&"pump_charter") == 0
			and FileAccess.get_sha256(_files.primary) == v4_digest, "v4 title leaves the file alone, no free refit")
	_saves.begin_play()
	_expect(_saves._finish_write() and Save.read(_files.primary).save_version == Save.SAVE_VERSION
			and FileAccess.get_sha256(_files.primary.get_basename() + "_before_migration_4.dat") == v4_digest,
			"v4 kept intact before a new save")
	world.free()
	_expect(_write_native(native.duplicate(true), 1), "8.5 fixture")
	world = _title()
	_expect(_saves.call(&"has_loaded_game") and _state.get(&"coins") == 123.0 and not _state.get(&"won"),
			"8.5 native save loads with defaults for new fields")
	_saves.call(&"begin_play")
	_expect(_saves.call(&"_finish_write") and Save.read(_files.primary).get("save_version") == Save.SAVE_VERSION,
			"8.5 upgraded after starting play")
	world.free()
	# A paid pump from the first preview should work on every map with no new bill.
	world = _scene.instantiate()
	_state.reset_progress(world.balance, world.shop, world.skill_tree, world.milestones_def)
	_state.ocean_number = 4
	_state.progress.apply(world.shop.find(&"eco_clipper"), 1)
	_state.progress.apply(world.shop.find(&"vacuum_hose"), 1)
	_state.progress.apply(world.shop.find(&"pump_charter"), 2)
	world.fresh_ocean = true
	_saves.defer_until_play = true # Don't start a new autosave over our fixture.
	root.add_child(world)
	var old_pump: Dictionary = _saves._snapshot(world)
	world.free()
	_expect(_write_native(old_pump.duplicate(true), 5), "v5 pump fixture")
	world = _title()
	_expect(_saves.has_loaded_game() and _state.progress.level(&"pump_charter") == 2
			and _state.coins == 123.0, "old pump levels cost nothing to keep")
	_saves.begin_play()
	_expect(_saves._finish_write() and Save.read(_files.primary).save_version == Save.SAVE_VERSION,
			"old pump written in current format")
	world.free()
	_state.set_percent(100.0)
	_expect(_state.start_new_ocean() and _state.progress.level(&"pump_charter") == 2,
			"old pump is permanent on the next ocean")
	_expect(_write_native(old_pump, 7), "permanent v7 pump fixture")
	world = _title()
	_expect(_saves.has_loaded_game() and _state.progress.level(&"pump_charter") == 2
			and _state.progress.level(&"storm_coil") == 0, "v7 keeps purchases, no free Rig gear")
	_saves.begin_play()
	_state.grant(world.shop.find(&"storm_coil"), 2)
	_expect(_saves.save_now() and _saves._finish_write() and Save.read(_files.primary).save_version == 8,
			"Rig purchase saved as v8")
	world.free()
	world = _title()
	_expect(_saves.has_loaded_game() and _state.progress.level(&"storm_coil") == 2
			and _state.progress.level(&"pump_charter") == 2, "Continue restores both generations of gear")
	world.free()
	# A preview build already used v6 for ships, which this branch cannot save.
	_expect(_write_native(native.duplicate(true), 6), "fleet preview fixture")
	var fleet_digest: String = FileAccess.get_sha256(_files.primary)
	world = _title()
	_expect(_saves.is_protected() and not _saves.has_loaded_game() and not _saves.save_now()
			and FileAccess.get_sha256(_files.primary) == fleet_digest, "never overwrite a fleet voyage")
	world.free()
	# The valid older backup must not overwrite a newer game's progress.
	_expect(_write_native(native, Save.SAVE_VERSION + 1), "newer native fixture")
	var newer_digest: String = FileAccess.get_sha256(_files.primary)
	world = _title()
	_saves.call(&"begin_play")
	_expect(_saves.call(&"is_protected") and not _saves.call(&"has_loaded_game") and not _saves.call(&"start_new_game")
			and not _saves.call(&"save_now") and FileAccess.get_sha256(_files.primary) == newer_digest,
			"newer native file protected from backup fallback, autosave and New Game")
	world.free()
	var future: PackedByteArray = SaveCodec.pack(legacy)
	future.encode_u32(SaveCodec.MAGIC.length(), SaveCodec.VERSION + 1)
	var file := FileAccess.open(_files.primary, FileAccess.WRITE)
	file.store_buffer(future)
	file.close()
	world = _title()
	_saves.call(&"begin_play")
	_expect(_saves.call(&"is_protected") and not _saves.call(&"has_loaded_game") and not _saves.call(&"start_new_game")
			and not _saves.call(&"save_now") and FileAccess.get_file_as_bytes(_files.primary) == future,
			"newer TTIDE file protected from backup fallback, autosave and New Game")
	world.free()
	return true


## Match the old compressed framing, not the current version written by Save.write().
func _write_native(data: Dictionary, version: int) -> bool:
	if version < 3:
		data.erase("mastery")
	if version == 1:
		for key: String in ["won", "stream", "grid_override"]:
			data.erase(key)
	data.save_version = version
	data.coins = 123.0
	data.lifetime_coins = 123.0
	data.runs = Save.encode_masks(data.alive)
	data.erase("alive")
	var file := FileAccess.open_compressed(_files.primary, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null or not file.store_buffer(var_to_bytes(data)):
		return false
	file.close()
	var digest: PackedByteArray = FileAccess.get_sha256(_files.primary).hex_decode()
	file = FileAccess.open(_files.primary, FileAccess.READ_WRITE)
	file.seek_end()
	var ok: bool = file.store_buffer(digest)
	file.close()
	return ok


func _ttide() -> Dictionary:
	# Only two pieces remain; keep a signed mask with slot 31 set.
	return {
		"saved_at": Time.get_unix_time_from_system() - 3600.0, "time_of_day": 0.42,
		"game": {"ocean": 2, "won": false, "play_time": 800.0, "total_play_time": 3700.0,
			"coins": 400.0, "lifetime_coins": 89000.0, "income": 10.0, "collected": 984,
			"recycled": 976, "ducks": 6, "best_combo": 2.5, "eco": 12, "lifetime_eco": 22,
			"levels": {"trawler": 1, "scoop_net": 1, "shredder": 1, "cleaner_drones": 1},
			"slots": PackedStringArray(["bare_hands", "", "scoop_net"]), "slot": 2,
			"skills": PackedStringArray(["captain", "night_shift"]), "milestones": 1,
			"times": {"first_sail": 5.0}, "tips": PackedStringArray(["sea_chart"])},
		"field": {"size": 448, "seed": 4567, "total": 1002, "removed": 1000, "lucky_cell": 0, "lucky_slot": 0,
			"alive": PackedInt32Array([1, -2147483647, 448 * 448 - 1, 0]),
			"types": {"keys": PackedInt32Array([31]), "types": PackedByteArray([3])}},
		"boat": {"x": 1.0, "z": -1.0, "heading": 0.2}, "pile": PackedFloat32Array([2, 0, 0.4, 1, 1.5]),
		"recycler": {"pieces": 7, "value": 750.0}, "stream": {"helped": 16, "helpers": {"twitch\tSam": 16}},
	}
