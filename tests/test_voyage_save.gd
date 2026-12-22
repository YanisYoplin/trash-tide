extends SceneTree
## Run with --headless --script res://tests/test_voyage_save.gd
## No game window, chat sources, or player saves. The test file name includes
## this process ID, and is never reused by the real SaveSystem.

const Save = preload("res://scripts/resources/VoyageSave.gd")
var _failed: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL: ", what)


func _run() -> void:
	quit(1) # A script error must not leave the test running.
	var path: String = "user://test_voyage_%d_%d.dat" % [OS.get_process_id(), Time.get_ticks_usec()]
	var files := Save.new(path)
	var b := load("res://data/balance.tres").duplicate() as BalanceDef
	_test_runs()
	_test_ocean(files, b)
	_test_backups(files)
	_expect(files.erase() and not FileAccess.file_exists(path) and not FileAccess.file_exists(files.backup_path(1)) \
			and not FileAccess.file_exists(files.backup_path(3)), "clear primary, temp and backups")
	print("Voyage save checks: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_runs() -> void:
	var masks := PackedInt32Array([0, 0, 0, 0, -1, -1, -2147483648, 1, 0])
	var runs: PackedInt32Array = Save.encode_masks(masks)
	_expect(runs == PackedInt32Array([4, 0, 2, -1, 1, -2147483648, 1, 1, 1, 0]), "RLE repeat counts")
	_expect(Save.decode_masks(runs, masks.size()) == masks, "RLE signed high bit")
	for bad: PackedInt32Array in [PackedInt32Array([3, 1, 1]), PackedInt32Array([1, 1]),
			PackedInt32Array([0, 0, 3, 1]), PackedInt32Array([-1, 0]), PackedInt32Array([2147483647, 1])]:
		_expect(Save.decode_masks(bad, 3).is_empty(), "reject broken run: %s" % str(bad))


func _test_ocean(files: Save, b: BalanceDef) -> void:
	var ocean := TrashField.new()
	ocean.generate(b)
	var middle: int = ocean.index_of(ocean.world_to_cell(0.0, 0.0))
	var lucky: Vector2i = ocean.lucky_duck()
	_expect(lucky.x >= 0 and ocean.move_piece(lucky.x, lucky.y, middle) == 0, "move lucky duck")
	var target: int = middle + 1
	_expect(ocean.move_piece(0, 0, target) == 0, "plough visible piece")
	for i: int in TrashField.SLOTS:
		ocean.add_piece(middle, i % b.trash_types.size())
	ocean.remove_piece(middle, 1)
	ocean.clear_nearest(Vector2(40, 40), 500, 10.0)
	var saved: Dictionary = Save.grid_snapshot(ocean)
	var shop := load("res://data/shop.tres") as ShopDef
	var p := Progress.new(shop)
	for id: StringName in [&"ocean_ark", &"black_hole_recycler", &"claw_crane", &"scoop_net", &"autopilot",
			&"cleaner_drones", &"extra_crane", &"quick_hands", &"bigger_pockets"]:
		var u: UpgradeDef = shop.find(id)
		p.apply(u, u.max_level)
	p.equip(p.tool_of_kind(&"net"), p.slots.size() - 1)
	var slots := PackedStringArray()
	for t: ToolDef in p.slots:
		slots.append(String(t.id) if t != null else "")
	saved.merge({"levels": p.levels.duplicate(), "slots": slots, "active_slot": p.active_slot})
	var changed: int = ocean.remove_piece(middle, 31)
	var id_task: int = WorkerThreadPool.add_task(files.write.bind(saved))
	WorkerThreadPool.wait_for_task_completion(id_task)
	_expect(files.success, "worker wrote and verified compressed file")
	var loaded: Dictionary = Save.read(files.primary)
	_expect(loaded.get("save_version") == Save.SAVE_VERSION, "version marker")
	if loaded.is_empty():
		return
	var next: Progress = Save.unpack_progress(loaded, shop)
	_expect(next != null and next.levels == p.levels and next.slots == p.slots and next.active_slot == p.active_slot
			and next.boat == p.boat and next.recycler == p.recycler and next.owns_tool_kind(&"drones"),
			"ship, Recycler, upgrades, passives, empty slots and selected tool")
	loaded.active_slot = -1
	_expect(Save.unpack_progress(loaded, shop) == null, "reject negative active slot")
	loaded.active_slot = p.active_slot
	loaded.levels[&"autopilot"] = 999
	_expect(Save.unpack_progress(loaded, shop) == null, "reject invalid level")
	var broken: Dictionary = loaded.duplicate(true)
	broken["size"] = "unknown"
	_expect(not Save.unpack_grid(broken, b), "reject malformed grid dimensions")
	broken = loaded.duplicate(true)
	broken.removed += 1
	_expect(not Save.unpack_grid(broken, b), "reject impossible total")
	broken = loaded.duplicate(true)
	broken.overrides[0] = 99
	_expect(not Save.unpack_grid(broken, b), "reject unknown dumped type")
	broken = loaded.duplicate(true)
	broken.lucky = Vector2i(-1, 0)
	_expect(not Save.unpack_grid(broken, b), "reject invalid duck address")
	if not Save.unpack_grid(loaded, b):
		_expect(false, "valid snapshot restores")
		return
	var restored := TrashField.new()
	restored.generate(b)
	Save.apply_grid(loaded, restored)
	_expect(restored.is_slot_alive(middle, 31) and restored.slot_type(middle, 31) == changed,
			"snapshot is isolated from next tick")
	restored.remove_piece(middle, 31)
	_expect(restored.count == ocean.count and restored.alive == ocean.alive and restored.chunk_counts == ocean.chunk_counts
			and restored.type_override == ocean.type_override and restored.lucky_duck() == ocean.lucky_duck()
			and restored.trash_cells == ocean.trash_cells and restored.percent_cleaned() == ocean.percent_cleaned(),
			"million-piece ocean matches after removal, plough, dump and restore")


func _test_backups(files: Save) -> void:
	for i: int in range(1, 6):
		files.write({"alive": PackedInt32Array([1]), "ocean_number": i})
		_expect(files.success, "write ocean %d" % i)
	for i: int in range(1, 4):
		_expect(Save.read(files.backup_path(i)).get("ocean_number") == 5 - i, "backup %d age" % i)
	var bad := FileAccess.open(files.primary, FileAccess.READ_WRITE)
	bad.seek(8)
	bad.store_32(0xffffffff)
	bad.close()
	_expect(Save.read(files.primary).is_empty(), "corrupt compression header is never opened")
	files.write({"alive": PackedInt32Array([1]), "ocean_number": 4}, false)
	_expect(files.success and Save.read(files.backup_path(1)).get("ocean_number") == 4,
			"recovery leaves good backup intact")
	bad = FileAccess.open(files.primary, FileAccess.WRITE)
	bad.store_32(42)
	bad.close()
	_expect(Save.read(files.primary).is_empty(), "truncated save")
