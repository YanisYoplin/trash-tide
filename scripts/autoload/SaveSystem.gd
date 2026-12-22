extends Node
## One continuing voyage, including New Ocean+. The ship and skills must be
## restored BEFORE World builds the deck. The hold and Recycler come later,
## once those nodes exist. No purchase, milestone or win show is replayed.

const Save = preload("res://scripts/resources/VoyageSave.gd")
const RULES: SaveDef = preload("res://data/save.tres")
const SAVE_VERSION: int = Save.SAVE_VERSION
const SAVE_PATH: String = "user://savegame.dat"
const BACKUP_COUNT: int = Save.BACKUP_COUNT
const COUNTERS: Array[StringName] = [&"ocean_number", &"ocean_start_pieces", &"pieces_collected",
	&"pieces_recycled", &"golden_ducks", &"eco_points", &"lifetime_eco_points"]
const TOTALS: Array[StringName] = [&"coins", &"lifetime_coins", &"play_time_seconds",
	&"ocean_time_seconds", &"ocean_start_coins", &"best_combo"]

var _files := Save.new(SAVE_PATH)
var _world: World
var _normal_game: bool = false
var _pending: Dictionary = {}
var _task: int = -1
var _requested: bool = false
var _rotate: bool = true
var _protected: bool = false
var _next_save: int = 0
var _notice: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # save even behind a pause menu
	GameState.features[&"saves"] = true
	_normal_game = _is_normal_game()
	if _normal_game:
		EventBus.milestone_reached.connect(_milestone)
	set_process(_normal_game)


func _is_normal_game() -> bool:
	if not Settings.persist or DisplayServer.get_name() == "headless" or Engine.is_editor_hint():
		return false
	for arg: String in OS.get_cmdline_args():
		if arg in ["--script", "-s", "--editor", "--import", "--quit", "--quit-after"]:
			return false
	# World is ready before Main's capture script. Never rely on a flag set
	# by that script to protect the real voyage.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			return false
	return true


func has_save() -> bool:
	if not _normal_game or not Settings.persist:
		return false
	if FileAccess.file_exists(_files.primary):
		return true
	for i: int in range(1, BACKUP_COUNT + 1):
		if FileAccess.file_exists(backup_path(i)):
			return true
	return false


func backup_path(index: int) -> String:
	return _files.backup_path(index)


## After reset_progress, before generating the seeded ocean. Read newest
## first. A failed candidate never partially changes GameState.
func prepare_run() -> bool:
	_world = null
	_pending = {}
	_requested = false
	GameState.features[&"saves"] = true
	if not _normal_game or not Settings.persist:
		return false
	_finish_write()
	_notice = ""
	_protected = false
	_rotate = true
	var found: bool = false
	for i: int in range(BACKUP_COUNT + 1):
		var path: String = _files.primary if i == 0 else backup_path(i)
		if not FileAccess.file_exists(path):
			continue
		found = true
		var data: Dictionary = Save.read(path)
		if data.get("save_version") is int and data.save_version > SAVE_VERSION:
			# Never replace a newer game's progress with a blank or older run.
			_notice = "This voyage needs a newer game. Autosave is off to protect it."
			_protected = true
			return false
		if _restore_progress(data):
			_pending = data
			if i > 0:
				_rotate = false
				_notice = "Your last save was damaged. We restored a backup."
			return true
	if found:
		_protected = true
		_notice = "Couldn't read your saves. Autosave is off. Reset in Voyage to start over."
	return false


func _restore_progress(data: Dictionary) -> bool:
	if not data.get("ocean_number") is int or data.ocean_number < 1 or not data.get("ocean_seed") is int:
		return false
	var base := load("res://data/balance.tres") as BalanceDef
	var balance: BalanceDef = GameState.ocean_balance(base, data.ocean_number, data.ocean_seed)
	if not _valid_data(data, balance):
		return false
	var progress: Progress = Save.unpack_progress(data, GameState.progress.shop)
	if progress == null:
		return false
	var skills := SkillTree.new(GameState.skills.def)
	for id: Variant in data.skills:
		if not id is StringName or skills.def.find(id) == null:
			return false
		skills.buy(skills.def.find(id))
	var adds: Dictionary[StringName, float] = {}
	var multipliers: Dictionary[StringName, float] = {}
	skills.collect_mods(adds, multipliers)
	progress.set_skill_mods(adds, multipliers)
	var capacity: int = maxi(int(progress.stat(Progress.HOLD_CAPACITY, balance.starting_hold_capacity)), 1)
	if data.hold.size() > capacity or not Save.unpack_grid(data, balance):
		return false
	GameState.progress = progress
	GameState.skills = skills
	GameState._apply_skills()
	for key: StringName in COUNTERS:
		GameState.set(key, data[key])
	for key: StringName in TOTALS:
		GameState.set(key, data[key])
	GameState.ocean_seed = data.ocean_seed
	GameState.combo.best = GameState.best_combo
	GameState.hold = data.hold
	GameState.tips_seen.clear()
	for id: StringName in data.tips:
		GameState.tips_seen[id] = true
	GameState.milestone_times.assign(data.times)
	GameState.milestones.reached = data.reached
	GameState.percent_cleaned = 100.0 * float(data.removed) / float(data.total)
	return true


## Don't trust a save's types, array lengths, indices or floating point
## values. Never index the shop, tool list or trash definitions unchecked.
func _valid_data(data: Dictionary, balance: BalanceDef) -> bool:
	if not data.get("save_version") is int or data.save_version != SAVE_VERSION:
		return false
	for key: StringName in COUNTERS:
		if not data.get(key) is int or data[key] < 0:
			return false
	for key: StringName in TOTALS:
		if not data.get(key) is float or not is_finite(data[key]) or data[key] < 0.0:
			return false
	for key: String in ["timestamp", "day", "bulk_value", "lump_coins"]:
		if not data.get(key) is float or not is_finite(data[key]) or data[key] < 0.0:
			return false
	for key: String in ["grinder", "whirlpool", "bulk_pieces", "lump_pieces", "reached"]:
		if not data.get(key) is int or data[key] < 0:
			return false
	if data.ocean_number == 0 or data.day > 1.0 or data.reached > GameState.milestones.count() \
			or data.ocean_start_coins > data.lifetime_coins or data.ocean_start_pieces > data.pieces_collected \
			or not data.get("offline") is Dictionary or not data.get("changing_boat") is bool:
		return false
	if not data.get("pose") is Vector3 or not data.pose.is_finite():
		return false
	var edge: float = balance.grid_size * balance.cell_size * 0.5
	if absf(data.pose.x) > edge or absf(data.pose.y) > edge:
		return false
	if not data.get("skills") is Array or not data.get("tips") is Array or not data.get("times") is Dictionary:
		return false
	for tip: Variant in data.tips:
		if not tip is StringName:
			return false
	for key: Variant in data.times:
		if not key is StringName or not data.times[key] is float or not is_finite(data.times[key]):
			return false
	for key: String in ["hold", "queue", "bags"]:
		if not data.get(key) is PackedInt32Array:
			return false
		for ty: int in data[key]:
			if ty < 0 or ty >= balance.trash_types.size():
				return false
	for key: String in ["hold", "queue"]:
		var combos: Variant = data.get(key + "_combo")
		if not combos is PackedFloat32Array or combos.size() != data[key].size():
			return false
		for combo: float in combos:
			if not is_finite(combo) or combo <= 0.0:
				return false
	return true


## Called after generate(), before creating the renderer and minimap.
func restore_field(field: TrashField, boat: Boat) -> bool:
	if _pending.is_empty() or not _pending.has("alive"):
		return false
	if field.size != _pending["size"] or field.field_seed != _pending.ocean_seed:
		_protected = true
		_notice = "This ocean doesn't match the save. Autosave is off to protect it."
		_pending = {}
		return false
	Save.apply_grid(_pending, field)
	_pending.erase("alive")
	var pose: Vector3 = _pending.pose
	boat.place(pose.x, pose.y, pose.z)
	boat.reset_physics_interpolation()
	return true


## World builds its boat, model, cranes and active tool from the restored
## Progress. A New Ocean+ scene skips prepare_run and has no pending receipt.
func attach_world(world: World) -> void:
	if not _normal_game or not Settings.persist:
		return
	_finish_write()
	_world = world
	if _pending.has("alive"):
		# Missing restore_field hook: never replace the saved grid with a new one.
		_protected = true
		_notice = "Couldn't restore your ocean. Autosave is off to protect it."
		_pending = {}
		return
	if not _pending.is_empty():
		var saved: Dictionary = _pending
		_pending = {} # consume exactly once, including on scene changes
		_restore_cargo(world, saved)
		if saved.changing_boat:
			# Quit in the purchase animation, before the larger hull landed.
			world._scoop_hull_area(GameState.progress.boat)
		if world.day_cycle != null:
			world.day_cycle.time_of_day = saved.day
			world.day_cycle.repaint()
		var away: float = maxf(0.0, Time.get_unix_time_from_system() - float(saved.timestamp))
		OfflineIncome.resume(world, saved.offline, away)
		world.hud.refresh_progress()
	# Persist a new ocean or consumed offline receipt immediately.
	if not _protected:
		_start_write()


func _snapshot(world: World) -> Dictionary:
	var result: Dictionary = Save.grid_snapshot(world.field)
	var p: Progress = GameState.progress
	var slots := PackedStringArray()
	for tool: ToolDef in p.slots:
		slots.append(String(tool.id) if tool != null else "")
	var boat: Boat = world.boat_node()
	result.merge({"timestamp": Time.get_unix_time_from_system(), "offline": OfflineIncome.snapshot(world),
		"levels": p.levels.duplicate(), "active_slot": p.active_slot, "slots": slots,
		"skills": GameState.skills.owned.keys(), "times": GameState.milestone_times.duplicate(),
		"tips": GameState.tips_seen.keys(), "reached": GameState.milestones.reached,
		"pose": Vector3(boat.global_position.x, boat.global_position.z, boat.heading),
		"changing_boat": boat.boat_def != p.boat, "whirlpool": world.perks.whirlpool_count,
		"day": world.day_cycle.time_of_day if world.day_cycle != null else world.day_def.start_at})
	for key: StringName in COUNTERS:
		result[key] = GameState.get(key)
	for key: StringName in TOTALS:
		result[key] = GameState.get(key)
	_save_cargo(result, world)
	return result


## A quit can happen halfway through a grab or drop. Finish those animations
## in the snapshot only, so no piece disappears or pays twice. Decorative
## flights (e.g. the vacuum's spray) have already been counted in bulk.
func _save_cargo(data: Dictionary, world: World) -> void:
	var r: Recycler = world.recycler
	var queue: PackedInt32Array = r.queue.duplicate()
	var combos: PackedFloat32Array = r.queue_combo.duplicate()
	var deck: PackedInt32Array = GameState.hold.duplicate()
	var held := PackedFloat32Array()
	held.resize(deck.size())
	held.fill(1.0)
	var unmatched: PackedInt32Array = deck.duplicate()
	for i: int in world.hold_pile.count():
		_match_held(unmatched, held, int(world.hold_pile.piece_info(i).x), world.hold_pile.piece_combo(i))
	for flight: Juice.Flight in world.juice._flights:
		if not flight.active:
			continue
		if flight.goal == Juice.Goal.HOPPER:
			queue.append(flight.type_index)
			combos.append(flight.combo)
		elif flight.goal == Juice.Goal.DECK:
			_match_held(unmatched, held, flight.type_index, flight.combo)
	var hands: DeckhandHands = world.hands
	# During REACH, the field has already lost the duck but the hand hasn't
	# touched it yet. Record the same reward that touch would have earned.
	if hands._mode == DeckhandHands.Mode.REACH and world.field.types[int(hands.held_info().x)].is_jackpot:
		data.golden_ducks += 1
		data.eco_points += GameState.milestones.def.duck_eco_points
		data.lifetime_eco_points += GameState.milestones.def.duck_eco_points
	if hands._mode == DeckhandHands.Mode.DROP or (hands.is_holding() and hands._drop_pending):
		queue.append(int(hands.held_info().x))
		combos.append(world.player_control._hand_combo)
	elif hands.is_holding():
		_match_held(unmatched, held, int(hands.held_info().x), world.player_control._hand_combo)
	for crane: DeckCrane in world.cranes:
		for piece: Vector4 in crane._load:
			queue.append(int(piece.x))
			combos.append(crane._load_combo)
	var bags := PackedInt32Array()
	for drone: CleanerDrones.Drone in world.drones._drones:
		bags.append_array(drone.load_types)
	data.merge({"hold": deck, "hold_combo": held, "queue": queue, "queue_combo": combos,
		"bulk_pieces": r.bulk_pieces, "bulk_value": r.bulk_value, "grinder": r.grinder_count,
		"lump_pieces": r._lump_pieces, "lump_coins": r._lump_coins, "bags": bags})


func _match_held(unmatched: PackedInt32Array, held: PackedFloat32Array, ty: int, combo: float) -> void:
	var i: int = unmatched.find(ty)
	if i >= 0:
		unmatched[i] = -1
		held[i] = combo


func _restore_cargo(world: World, data: Dictionary) -> void:
	var r: Recycler = world.recycler
	r.queue = data.queue
	r.queue_combo = data.queue_combo
	r.bulk_pieces = data.bulk_pieces
	r.bulk_value = data.bulk_value
	r.grinder_count = data.grinder
	world.perks.whirlpool_count = data.whirlpool
	r._lump_pieces = data.lump_pieces
	r._lump_coins = data.lump_coins
	for i: int in GameState.hold.size():
		world.hold_pile.add_piece(GameState.hold[i], 0.0, 0.0, 1.0, data.hold_combo[i])
	# Unlike the crane, a drone only credits a catch when it lands.
	if not data.bags.is_empty():
		world.big_tools.haul(data.bags, r.hopper_world_position(), &"drones", world.late_game.drone_combo_weight)


# --- Checkpoints -------------------------------------------------------------

func enabled() -> bool:
	return _normal_game and Settings.persist


func is_protected() -> bool:
	return _protected


func _can_save() -> bool:
	return enabled() and not _protected and is_instance_valid(_world) \
			and _world.is_inside_tree() and not _world.is_queued_for_deletion()


func _milestone(_index: int, _percent: float) -> void:
	# Multiple awards can be emitted by a single clear. Wait until all the
	# coins and Eco Points have been awarded, then save the final state once.
	_requested = true


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish_write()
	if _task < 0 and _can_save() and (_requested or Time.get_ticks_msec() >= _next_save):
		_start_write()
	if not _notice.is_empty() and GameState.is_playing() and is_instance_valid(_world):
		EventBus.toast_requested.emit(_notice, &"warning")
		_notice = ""


func _notification(what: int) -> void:
	if not _normal_game:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_now()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_requested = true


func _exit_tree() -> void:
	_finish_write()


func _start_write() -> void:
	_requested = false
	_next_save = Time.get_ticks_msec() + roundi(RULES.autosave_seconds * 1000.0)
	_task = WorkerThreadPool.add_task(_files.write.bind(_snapshot(_world), _rotate))


func _finish_write() -> bool:
	if _task < 0:
		return true
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _files.success:
		_rotate = true
	else:
		_notice = "Couldn't save this voyage. Check disk space and folder permissions."
	return _files.success


## Quit waits for the latest snapshot, not just a possibly older autosave.
func save_now() -> bool:
	if not _can_save():
		return false
	_finish_write()
	_start_write()
	return _finish_write()


## Called only after both confirmations. Stop the writer before deleting,
## then detach the old scene so even a close request can't resurrect it.
func reset_save() -> bool:
	if not _normal_game or not Settings.persist:
		return false
	_finish_write()
	if not _files.erase():
		return false
	_world = null
	_pending = {}
	_requested = false
	_protected = false
	_notice = ""
	return true
